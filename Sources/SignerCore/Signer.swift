import Foundation

public struct SignOptions: Sendable {
    public let identity: Identity
    public let profiles: [URL]
    public let directory: URL
    public init(identity: Identity, profiles: [URL] = [], directory: URL) {
        self.identity = identity
        self.profiles = profiles
        self.directory = directory
    }
}

public struct Report: Sendable {
    public static let validSignature = "Valid signature"
    public let file: URL
    public let bundleID: String
    public let count: Int
    public let authority: String
}

public enum Signer {
    public typealias Progress = @Sendable (Phrase) -> Void

    public static func perform(
        _ input: URL, sign options: SignOptions? = nil,
        progress: Progress = { _ in }
    ) throws -> Report {
        let source = input.resolvingSymlinksInPath()
        let ext = source.pathExtension.lowercased()
        let mobile = ext == "ipa"
        guard mobile || ext == "app", files.isReadableFile(atPath: source.path) else {
            throw SigningError("Choose a readable macOS .app or iOS .ipa file.", "请选择可读取的 macOS .app 或 iOS .ipa 文件。")
        }
        if mobile, let options, !options.identity.mobile {
            throw SigningError(
                "iOS apps require an Apple Development or Apple Distribution identity.",
                "iOS 应用需要 Apple Development 或 Apple Distribution 签名身份。")
        }
        let parent = (options?.directory ?? files.temporaryDirectory).resolvingSymlinksInPath()
        if !mobile, options != nil {
            var relationship = FileManager.URLRelationship.other
            try files.getRelationship(&relationship, ofDirectoryAt: source, toItemAt: parent)
            guard relationship == .other else {
                throw SigningError("Choose an output folder outside the original app.", "输出目录不能位于原应用内。")
            }
        }
        let work = parent.appendingPathComponent(".AppleSigner-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(
            at: work, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: work) }
        let staged = work.appendingPathComponent(source.lastPathComponent)
        let content = work.appendingPathComponent("Contents")
        var tree: BundleTree
        if mobile {
            progress(Phrase("Unpacking IPA…", "正在解包 IPA…"))
            tree = try BundleTree.unpack(source, to: content)
        } else {
            if options != nil {
                progress(Phrase("Copying app…", "正在创建应用副本…"))
                try files.copyItem(at: source, to: staged)
            }
            tree = try BundleTree(app: options == nil ? source : staged, mobile: false)
        }
        if let options {
            try sign(tree, options, work, progress)
            if mobile {
                progress(Phrase("Repacking IPA…", "正在重新打包 IPA…"))
                try BundleTree.pack(content, to: staged)
                try files.removeItem(at: content)
                tree = try BundleTree.unpack(staged, to: content)
            }
        }
        progress(Phrase("Verifying signatures…", "正在验证签名完整性…"))
        let authority = try verify(tree, work, expected: options?.identity)
        try Task.checkCancellation()
        let result = options == nil ? source : try publish(staged, in: parent)
        return Report(file: result, bundleID: tree.bundleID, count: tree.items.count, authority: authority)
    }

    // Avoid a check-then-rename race. A concurrent export or a dangling link also reserves its name.
    private static func publish(_ staged: URL, in directory: URL) throws -> URL {
        let stem = staged.deletingPathExtension().lastPathComponent + "-signed"
        let suffix = "." + staged.pathExtension.lowercased()
        var number = 1
        while true {
            try Task.checkCancellation()
            let name = stem + (number == 1 ? "" : "-\(number)") + suffix
            let output = directory.appendingPathComponent(name)
            if renamex_np(staged.path, output.path, UInt32(RENAME_EXCL)) == 0 { return output }
            let failure = errno
            guard failure == EEXIST else {
                throw SigningError(
                    "Export failed (\(String(cString: strerror(failure)))). Choose another folder and try again.",
                    "输出失败：\(String(cString: strerror(failure)))。请选择其他目录后重试。")
            }
            number += 1
        }
    }

    private static func claims(_ item: URL, allowUnsigned: Bool = false) throws -> Plist {
        let read = try Tool.run("codesign", ["-d", "--entitlements", "-", "--xml", item.path], checking: false)
        if read.status != 0 {
            if allowUnsigned, read.diagnostic.contains("not signed at all") { return [:] }
            throw SigningError(
                "Could not read entitlements for \(item.lastPathComponent).\n\(read.diagnostic)",
                "无法读取 \(item.lastPathComponent) 的权限。\n\(read.diagnostic)")
        }
        return read.data.isEmpty ? [:] : try plist(read.data)
    }

    private static func sign(
        _ tree: BundleTree, _ options: SignOptions,
        _ work: URL, _ progress: Progress
    ) throws {
        progress(Phrase("Checking signing settings…", "正在检查签名配置…"))
        let supplied = tree.mobile ? try options.profiles.map(Profile.init(url:)) : []
        let identity = options.identity
        var permissions: [URL: URL] = [:]
        for item in tree.items where tree.needsProfile(item) {
            let id = try BundleTree.identifier(item, mobile: true)
            let embedded = item.appendingPathComponent("embedded.mobileprovision")
            var choices = supplied
            if !choices.contains(where: { $0.covers(id) }), files.fileExists(atPath: embedded.path) {
                choices.append(try Profile(url: embedded))
            }
            let selected = try Profile.choose(choices, bundleID: id, hash: identity.id)
            let entitlements = try selected.entitlements(for: id, original: claims(item, allowUnsigned: true))
            let path = work.appendingPathComponent(UUID().uuidString + ".plist")
            try PropertyListSerialization.data(fromPropertyList: entitlements, format: .xml, options: 0).write(to: path)
            try selected.raw.write(to: embedded, options: .atomic)
            permissions[item] = path
        }
        for (index, item) in tree.items.enumerated() {
            progress(
                Phrase(
                    "Signing \(index + 1)/\(tree.items.count) · \(item.lastPathComponent)",
                    "签名 \(index + 1)/\(tree.items.count) · \(item.lastPathComponent)"))
            var args = ["--force", "--sign", identity.id]
            if let path = permissions[item] {
                args += ["--entitlements", path.path, "--generate-entitlement-der"]
            } else if !tree.mobile {
                args += ["--preserve-metadata=entitlements,flags,runtime"]
            }
            if identity.developerID {
                args += ["--timestamp", "--options", "runtime"]
            } else {
                args += ["--timestamp=none"]
            }
            try Tool.run("codesign", args + [item.path])
        }
    }

    private static func verify(_ tree: BundleTree, _ work: URL, expected: Identity?) throws -> String {
        var leaf: String? = expected == .local ? nil : expected?.id
        for item in tree.items {
            var args = ["--verify", "--strict", "--all-architectures", "--verbose=2"]
            if item == tree.app { args.append("--deep") }
            try Tool.run("codesign", args + [item.path])
            if tree.mobile || leaf != nil {
                let path = work.appendingPathComponent(UUID().uuidString).path
                try Tool.run("codesign", ["-d", "--extract-certificates=\(path)", item.path])
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: path + "0")) else {
                    throw SigningError(
                        "Missing signing certificate for \(item.lastPathComponent).",
                        "\(item.lastPathComponent) 缺少签名证书。")
                }
                let hash = fingerprint(data)
                guard leaf == nil || leaf == hash else {
                    throw SigningError(
                        "The signing certificate for \(item.lastPathComponent) does not match the expected fingerprint.",
                        "\(item.lastPathComponent) 的签名证书指纹与预期不符。")
                }
                leaf = hash
                if tree.needsProfile(item) {
                    let id = try BundleTree.identifier(item, mobile: true)
                    let url = item.appendingPathComponent("embedded.mobileprovision")
                    guard files.fileExists(atPath: url.path) else {
                        throw SigningError("No embedded provisioning profile for \(id).", "\(id) 缺少内嵌描述文件。")
                    }
                    let profile = try Profile.choose([Profile(url: url)], bundleID: id, hash: hash)
                    try profile.validate(claims(item), bundleID: id)
                }
            }
        }
        let info = try Tool.run("codesign", ["-dvv", tree.app.path]).diagnostic
        if info.contains("Signature=adhoc") { return Identity.local.name }
        return info.components(separatedBy: "\n").first(where: { $0.hasPrefix("Authority=") })
            .map { String($0.dropFirst("Authority=".count)) } ?? Report.validSignature
    }
}
