import Foundation

var files: FileManager { .default }

struct BundleTree {
    let app: URL
    let mobile: Bool
    let items: [URL]
    let bundleID: String

    init(app: URL, mobile: Bool) throws {
        self.app = app
        self.mobile = mobile
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isExecutableKey]
        var failure: Error?
        guard
            let walker = files.enumerator(
                at: app, includingPropertiesForKeys: Array(keys),
                errorHandler: { _, error in
                    failure = error
                    return false
                })
        else {
            throw SigningError("Could not read the app bundle.", "无法读取应用包。")
        }
        let base = app.resolvingSymlinksInPath().path + "/"
        var nested: [URL] = []
        var binaries: [URL] = []
        let bundles = ["app", "appex", "xpc", "framework", "plugin", "systemextension", "qlgenerator"]
        while let url = walker.nextObject() as? URL {
            try Task.checkCancellation()
            let values = try url.resourceValues(forKeys: keys)
            if values.isSymbolicLink == true {
                let destination = try files.destinationOfSymbolicLink(atPath: url.path)
                guard !mobile, !destination.hasPrefix("/"),
                    files.fileExists(atPath: url.path),
                    url.resolvingSymlinksInPath().path.hasPrefix(base)
                else {
                    throw SigningError(
                        "Unsupported link in the app bundle: \(url.lastPathComponent)",
                        "应用包含不支持的链接：\(url.lastPathComponent)")
                }
                continue
            }
            let ext = url.pathExtension.lowercased()
            if values.isDirectory == true {
                if bundles.contains(ext) || (ext == "bundle" && Self.hasExecutable(url)) {
                    nested.append(url)
                }
            } else if values.isRegularFile == true {
                if ext == "dylib" || ext == "so" {
                    nested.append(url)
                } else if !mobile, values.isExecutable == true, try Self.isMachO(url) {
                    binaries.append(url)
                }
            } else {
                throw SigningError("The app bundle contains an unsupported file type.", "应用包内包含不支持的特殊文件。")
            }
        }
        if let failure { throw failure }
        self.bundleID = try Self.identifier(app, mobile: mobile)
        // A bundle's main binary is signed with the enclosing bundle. Sign independent
        // Mach-O helper tools separately, including those without a filename extension.
        let mainBinaries = Set(
            try (nested + [app]).filter { !["dylib", "so"].contains($0.pathExtension.lowercased()) }
                .compactMap { try Self.executablePath($0) })
        nested += binaries.filter { !mainBinaries.contains($0.resolvingSymlinksInPath().path) }
        self.items = nested.sorted { $0.pathComponents.count > $1.pathComponents.count } + [app]
    }

    private static func isMachO(_ url: URL) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let bytes = try handle.read(upToCount: 4), bytes.count == 4 else { return false }
        let magic = bytes.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        let signatures: [UInt32] = [0xfeed_face, 0xfeed_facf, 0xcafe_babe, 0xcafe_babf]
        return signatures.contains(magic) || signatures.contains(magic.byteSwapped)
    }

    private static func executablePath(_ bundle: URL) throws -> String? {
        for (path, directory) in [
            ("Contents/Info.plist", "Contents/MacOS/"),
            ("Resources/Info.plist", ""), ("Info.plist", ""),
        ] {
            guard let data = try? Data(contentsOf: bundle.appendingPathComponent(path)),
                let info = try? plist(data), let name = info["CFBundleExecutable"] as? String
            else { continue }
            guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else {
                throw SigningError(
                    "Invalid executable name in \(bundle.lastPathComponent).", "无效的可执行文件名称：\(bundle.lastPathComponent)")
            }
            return bundle.appendingPathComponent(directory + name).resolvingSymlinksInPath().path
        }
        return nil
    }

    private static func hasExecutable(_ url: URL) -> Bool {
        ["Contents/Info.plist", "Info.plist"].contains { path in
            guard let data = try? Data(contentsOf: url.appendingPathComponent(path)),
                let info = try? plist(data)
            else { return false }
            return info["CFBundleExecutable"] != nil
        }
    }

    static func identifier(_ url: URL, mobile: Bool) throws -> String {
        let infoURL = url.appendingPathComponent(mobile ? "Info.plist" : "Contents/Info.plist")
        guard let data = try? Data(contentsOf: infoURL), let info = try? plist(data),
            let value = info["CFBundleIdentifier"] as? String, !value.isEmpty,
            let exec = info["CFBundleExecutable"] as? String, !exec.isEmpty,
            !exec.contains("/"), exec != ".", exec != "..",
            files.fileExists(atPath: url.appendingPathComponent(mobile ? exec : "Contents/MacOS/\(exec)").path)
        else {
            throw SigningError(
                "\(url.lastPathComponent) needs a valid Info.plist, bundle ID and executable.",
                "\(url.lastPathComponent) 缺少有效的 Info.plist、Bundle ID 或可执行文件。")
        }
        return value
    }

    static func unpack(_ input: URL, to directory: URL) throws -> BundleTree {
        let handle = try FileHandle(forReadingFrom: input)
        defer { try? handle.close() }
        guard try handle.read(upToCount: 4) == Data([80, 75, 3, 4]) else {
            throw SigningError("The IPA is not a valid ZIP archive.", "IPA 不是有效的 ZIP 文件。")
        }
        try files.createDirectory(at: directory, withIntermediateDirectories: false)
        // bsdtar's default path protections must stay enabled. Never pass -P.
        try Tool.run(
            "tar",
            [
                "-xf", input.path, "--no-same-owner", "--no-same-permissions",
                "--no-xattrs", "--no-mac-metadata", "-C", directory.path,
            ])
        let payload = directory.appendingPathComponent("Payload")
        guard (try? payload.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false else {
            throw SigningError("The IPA needs a valid Payload directory.", "IPA 缺少有效的 Payload 目录。")
        }
        let apps = try files.contentsOfDirectory(at: payload, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "app" }
        guard apps.count == 1, let app = apps.first,
            try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false
        else {
            throw SigningError("The Payload directory must contain exactly one main app.", "IPA 的 Payload 目录必须包含一个主应用。")
        }
        return try BundleTree(app: app, mobile: true)
    }

    static func pack(_ directory: URL, to output: URL) throws {
        try Tool.run("ditto", ["-c", "-k", "--norsrc", "--noextattr", "--noqtn", directory.path, output.path])
    }

    func needsProfile(_ url: URL) -> Bool {
        mobile && ["app", "appex"].contains(url.pathExtension.lowercased())
    }
}
