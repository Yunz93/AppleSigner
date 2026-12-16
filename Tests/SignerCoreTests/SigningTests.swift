import Foundation
import Testing

@testable import SignerCore

private func fixture(_ body: (URL, URL) throws -> Void) throws {
    let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let app = root.appendingPathComponent("测试 Sample.app")
    let mac = app.appendingPathComponent("Contents/MacOS")
    try files.createDirectory(at: mac, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: root) }
    let info = [
        "CFBundleIdentifier": "test.sample", "CFBundleExecutable": "sample",
        "CFBundlePackageType": "APPL", "CFBundleVersion": "1",
    ]
    let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
    try data.write(to: app.appendingPathComponent("Contents/Info.plist"))
    try files.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: mac.appendingPathComponent("sample"))
    try Tool.run("codesign", ["--remove-signature", mac.appendingPathComponent("sample").path])
    try body(root, app)
}

@Test func signVerifyDetectTamper() throws {
    try fixture { root, app in
        let nested = app.appendingPathComponent("Contents/Frameworks/Child.app")
        let copy = root.appendingPathComponent("nested.app")
        try files.copyItem(at: app, to: copy)
        try files.createDirectory(at: nested.deletingLastPathComponent(), withIntermediateDirectories: true)
        try files.moveItem(at: copy, to: nested)
        let options = SignOptions(identity: .local, directory: root)
        let first = try Signer.perform(app, sign: options)
        #expect(first.count == 2)
        #expect(first.authority == Identity.local.name)
        #expect(try Signer.perform(first.file).bundleID == "test.sample")
        #expect(throws: (any Error).self) { try Signer.perform(app) }
        let second = try Signer.perform(app, sign: options)
        #expect(second.file.lastPathComponent == "测试 Sample-signed-2.app")
        let resource = first.file.appendingPathComponent("Contents/Resources")
        try files.createDirectory(at: resource, withIntermediateDirectories: true)
        try Data("changed".utf8).write(to: resource.appendingPathComponent("extra"))
        #expect(throws: (any Error).self) { try Signer.perform(first.file) }
        #expect(try Signer.perform(second.file).count == 2)
    }
}

@Test func outputProtection() throws {
    try fixture { root, app in
        #expect(throws: (any Error).self) {
            try Signer.perform(app, sign: .init(identity: .local, directory: app))
        }
        try files.createSymbolicLink(at: app.appendingPathComponent("Contents/Outside"), withDestinationURL: root)
        #expect(throws: (any Error).self) {
            try Signer.perform(app, sign: .init(identity: .local, directory: root))
        }
        #expect(try files.contentsOfDirectory(atPath: root.path).count == 1)
    }
}

@Test func archiveRoundTrip() throws {
    try fixture { root, app in
        let source = root.appendingPathComponent("archive")
        let ios = source.appendingPathComponent("Payload/Example.app")
        try files.createDirectory(at: ios, withIntermediateDirectories: true)
        for name in ["Info.plist", "MacOS/sample"] {
            try files.copyItem(
                at: app.appendingPathComponent("Contents/" + name),
                to: ios.appendingPathComponent((name as NSString).lastPathComponent))
        }
        let ipa = root.appendingPathComponent("sample.ipa")
        try BundleTree.pack(source, to: ipa)
        let copy = try BundleTree.unpack(ipa, to: root.appendingPathComponent("extracted"))
        #expect(copy.bundleID == "test.sample")
        #expect(files.isExecutableFile(atPath: copy.app.appendingPathComponent("sample").path))
        #expect(throws: SigningError.self) { try Signer.perform(ipa, sign: .init(identity: .local, directory: root)) }
        #expect(throws: (any Error).self) { try Signer.perform(ipa) }
    }
}

@Test func profilesAndEntitlements() throws {
    let cert = Data("sample".utf8)
    let fields: Plist = [
        "Platform": ["iOS"], "ExpirationDate": Date.distantFuture, "TeamIdentifier": ["NEW"],
        "ApplicationIdentifierPrefix": ["NEW"], "DeveloperCertificates": [cert],
        "Entitlements": [
            "application-identifier": "NEW.test.*", "keychain-access-groups": ["NEW.*"],
            "com.apple.developer.team-identifier": "NEW", "get-task-allow": false,
        ] as Plist,
    ]
    let p = try Profile(fields: fields)
    let id = "test.app"
    let hash = fingerprint(cert)
    #expect(try Profile.choose([p], bundleID: id, hash: hash).team == "NEW")
    #expect(throws: SigningError.self) { try Profile.choose([p], bundleID: id, hash: "wrong") }
    #expect(throws: SigningError.self) { try Profile.choose([p], bundleID: "tester.app", hash: hash) }
    var expired = fields
    expired["ExpirationDate"] = Date.distantPast
    #expect(throws: SigningError.self) { try Profile.choose([Profile(fields: expired)], bundleID: id, hash: hash) }
    let claims = try p.entitlements(
        for: id,
        original: [
            "application-identifier": "OLD.test.app",
            "keychain-access-groups": ["OLD.test.app"],
        ])
    #expect(claims["keychain-access-groups"] as? [String] == ["NEW.test.app"])
    #expect(throws: SigningError.self) { try p.entitlements(for: id, original: ["unauthorized": true]) }
}

@Test func keychainOutput() {
    let key = String(repeating: "A", count: 40)
    let identities = Identity.parse("  1) \(key) \"Apple Development: Sample (TEAM)\"\n  1 valid identities found")
    #expect(identities.first?.id == key)
    #expect(identities.first?.mobile == true)
}

@Test func standaloneHelperAndOriginalPermissions() throws {
    try fixture { root, app in
        let mac = app.appendingPathComponent("Contents/MacOS")
        let helper = mac.appendingPathComponent("worker")
        let standalone = root.appendingPathComponent("worker")
        try files.copyItem(at: mac.appendingPathComponent("sample"), to: standalone)
        let entitlement = "com.apple.security.app-sandbox"
        let permissions = root.appendingPathComponent("test.plist")
        try PropertyListSerialization.data(
            fromPropertyList: [entitlement: true],
            format: .xml, options: 0
        ).write(to: permissions)
        try Tool.run("codesign", ["-s", "-", "--entitlements", permissions.path, "--options", "runtime", app.path])
        try files.moveItem(at: standalone, to: helper)
        let result = try Signer.perform(app, sign: .init(identity: .local, directory: root))
        #expect(result.count == 2)
        try Tool.run(
            "codesign", ["--verify", "--strict", result.file.appendingPathComponent("Contents/MacOS/worker").path])
        let claims = try Tool.run("codesign", ["-d", "--entitlements", "-", "--xml", result.file.path])
        #expect(try plist(claims.data)[entitlement] as? Bool == true)
        #expect(try Tool.run("codesign", ["-dvv", result.file.path]).diagnostic.contains("runtime"))
        #expect(try Tool.run("codesign", ["--verify", helper.path], checking: false).status != 0)
    }
}

@Test func rejectInvalidArchivesAndProfiles() throws {
    try fixture { root, _ in
        let invalid = root.appendingPathComponent("invalid.ipa")
        try Data("not a zip".utf8).write(to: invalid)
        #expect(throws: SigningError.self) { try Signer.perform(invalid) }
        #expect(throws: SigningError.self) { try Profile(url: invalid) }
        let empty = root.appendingPathComponent("empty.mobileprovision")
        try Data().write(to: empty)
        #expect(throws: SigningError.self) { try Profile(url: empty) }
    }
}

@Test func existingLinkKeepsItsNameDuringExport() throws {
    try fixture { root, app in
        let reserved = root.appendingPathComponent("测试 Sample-signed.app")
        let target = root.appendingPathComponent("missing.app")
        try files.createSymbolicLink(at: reserved, withDestinationURL: target)

        let report = try Signer.perform(app, sign: .init(identity: .local, directory: root))

        #expect(report.file.lastPathComponent == "测试 Sample-signed-2.app")
        #expect(try files.destinationOfSymbolicLink(atPath: reserved.path) == target.path)
        #expect(!files.fileExists(atPath: target.path))
        #expect(try Signer.perform(report.file).bundleID == "test.sample")
    }
}
