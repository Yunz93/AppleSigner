import Foundation

public enum SigningMode: String, Codable, CaseIterable, Sendable {
    case local, developer, notarize

    public func accepts(_ identity: Identity) -> Bool {
        switch self {
        case .local: identity == .local
        case .developer: identity != .local
        case .notarize: identity.developerID
        }
    }
}

public struct NotaryJob: Codable, Sendable {
    public let id: UUID
    public let file: URL
    public let profile: String
    let cdHash: String
}

public struct NotaryRejection: LocalizedIssue, Sendable {
    public let message: Phrase
}

public struct NotaryService: Sendable {
    typealias Command = @Sendable (String, [String]) throws -> Data
    private let run: Command
    private let delay: @Sendable () async throws -> Void
    private let attempts: Int

    public init() {
        self.init(
            run: { name, args in
                // Preserve Apple's receipt even if the user stops waiting during the upload.
                let submitting = name == "xcrun" && args.starts(with: ["notarytool", "submit"])
                let output = try Tool.run(name, args, keepResponse: submitting)
                if name == "codesign", args.first == "-dvvv" { return Data(output.diagnostic.utf8) }
                return output.data
            }, delay: { try await Task.sleep(for: .seconds(15)) }, attempts: 241)
    }

    init(run: @escaping Command, delay: @escaping @Sendable () async throws -> Void, attempts: Int) {
        self.run = run
        self.delay = delay
        self.attempts = attempts
    }

    public func checkProfile(_ profile: String) throws {
        try validateName(profile)
        _ = try run("xcrun", ["--find", "stapler"])
        do {
            _ = try run("xcrun", ["notarytool", "history", "--keychain-profile", profile, "--output-format", "json"])
        } catch let error as SigningError where error.message.english.contains("No Keychain password item") {
            throw SigningError(
                "Keychain profile “\(profile)” was not found. Check the name or run the setup command in Terminal.",
                "钥匙串中找不到「\(profile)」。请确认名称，或在终端运行配置命令后重试。")
        }
    }

    private func validateName(_ profile: String) throws {
        guard !profile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !profile.hasPrefix("-"), !profile.contains(where: \.isNewline)
        else {
            throw SigningError("Enter your notarytool Keychain profile name.", "请填写 notarytool 钥匙串配置名称。")
        }
    }

    private struct Submission: Decodable {
        let id: UUID
        let status: String?
    }

    private func signatureHash(_ app: URL) throws -> String {
        guard app.pathExtension.lowercased() == "app",
            try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false
        else {
            throw SigningError("Only macOS app copies can be notarized.", "公证仅支持 macOS 应用副本。")
        }
        _ = try run("codesign", ["--verify", "--strict", "--deep", "--all-architectures", app.path])
        let details = try run("codesign", ["-dvvv", app.path])
        let lines = String(decoding: details, as: UTF8.self).components(separatedBy: .newlines)
        guard lines.contains(where: { $0.hasPrefix("Authority=Developer ID Application:") }),
            lines.contains(where: { $0.hasPrefix("Timestamp=") }),
            lines.contains(where: { $0.hasPrefix("CodeDirectory ") && $0.contains("runtime") }),
            let hash = lines.first(where: { $0.hasPrefix("CDHash=") })?.dropFirst(7),
            !hash.isEmpty
        else {
            throw SigningError(
                "Notarization requires a Developer ID Application signature, a secure timestamp and the hardened runtime.",
                "自动公证要求 Developer ID Application 签名、安全时间戳和强化运行时。")
        }
        return String(hash)
    }

    public func submit(_ file: URL, profile: String, progress: Signer.Progress) throws -> NotaryJob {
        try validateName(profile)
        try Task.checkCancellation()
        let hash = try signatureHash(file)
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(
            at: directory, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: directory) }
        let archive = directory.appendingPathComponent(file.deletingPathExtension().lastPathComponent + ".zip")
        progress(Phrase("Archiving signed app…", "正在打包签名副本…"))
        _ = try run("ditto", ["-c", "-k", "--keepParent", file.path, archive.path])
        try Task.checkCancellation()
        progress(Phrase("Uploading to Apple…", "正在上传至 Apple 公证服务…"))
        let data = try run(
            "xcrun",
            [
                "notarytool", "submit", archive.path, "--no-wait",
                "--keychain-profile", profile, "--output-format", "json",
            ])
        guard let receipt = try? JSONDecoder().decode(Submission.self, from: data) else {
            throw SigningError(
                "No submission ID received. Check notarytool history before submitting again.",
                "未能取得公证提交编号。请先通过 notarytool history 核对提交记录，避免重复上传。")
        }
        return NotaryJob(id: receipt.id, file: file, profile: profile, cdHash: hash)
    }

    public func finish(_ job: NotaryJob, progress: Signer.Progress) async throws {
        try validateName(job.profile)
        let id = job.id.uuidString.lowercased()
        for index in 0..<attempts {
            try Task.checkCancellation()
            if index > 0 { try await delay() }
            progress(Phrase("Waiting for Apple · \(id.prefix(8))…", "等待 Apple 公证结果 · \(id.prefix(8))…"))
            let data = try run(
                "xcrun",
                [
                    "notarytool", "info", id, "--keychain-profile", job.profile,
                    "--output-format", "json",
                ])
            guard let result = try? JSONDecoder().decode(Submission.self, from: data), result.id == job.id,
                let status = result.status
            else {
                throw SigningError("Could not verify the notarization status returned by Apple.", "无法核对 Apple 返回的公证状态。")
            }
            switch status {
            case "In Progress": continue
            case "Accepted":
                try Task.checkCancellation()
                guard try signatureHash(job.file) == job.cdHash else {
                    throw SigningError(
                        "The signed app has changed. This ticket cannot be attached to it.", "签名副本已更改，无法为它附加本次公证票据。")
                }
                progress(Phrase("Accepted. Attaching the ticket…", "公证已通过，正在附加票据…"))
                _ = try run("xcrun", ["stapler", "staple", job.file.path])
                progress(Phrase("Checking ticket, signature and Gatekeeper…", "正在验证票据、签名和 Gatekeeper…"))
                _ = try run("xcrun", ["stapler", "validate", job.file.path])
                guard try signatureHash(job.file) == job.cdHash else {
                    throw SigningError(
                        "The signature changed after stapling. Check the exported app.", "附加票据后签名发生变化，请重新检查输出。")
                }
                _ = try run("spctl", ["--assess", "--type", "execute", "--verbose=2", job.file.path])
                return
            case "Invalid", "Rejected":
                let reason = rejectionLog(job)
                throw NotaryRejection(
                    message: Phrase(
                        "Apple rejected this submission (\(status)).\n\(reason.english)",
                        "Apple 未通过本次公证（\(status)）。\n\(reason.chinese)"))
            default:
                throw SigningError(
                    "Apple returned the status “\(status)”. Check again later.", "Apple 返回的公证状态为 \(status)，请稍后再次查询。")
            }
        }
        throw SigningError(
            "Timed out waiting for notarization. Apple may still be processing the request.", "等待公证已超时，Apple 仍可能在处理。")
    }

    private func rejectionLog(_ job: NotaryJob) -> Phrase {
        struct Log: Decodable {
            struct Issue: Decodable {
                let path: String?
                let message: String
            }
            let issues: [Issue]?
            let statusSummary: String?
        }
        guard
            let data = try? run(
                "xcrun",
                [
                    "notarytool", "log", job.id.uuidString.lowercased(),
                    "--keychain-profile", job.profile,
                ]),
            let log = try? JSONDecoder().decode(Log.self, from: data)
        else {
            return Phrase(
                "Could not download the log. Use notarytool log with the submission ID in History.",
                "未能下载日志，请用操作记录中的提交编号查询 notarytool log。")
        }
        let lines =
            log.issues?.prefix(5).map { [$0.path, $0.message].compactMap { $0 }.joined(separator: " · ") } ?? []
        if !lines.isEmpty { return Phrase(verbatim: lines.joined(separator: "\n")) }
        if let summary = log.statusSummary { return Phrase(verbatim: summary) }
        return Phrase("Check the Apple notarization log.", "请查看 Apple 的公证日志。")
    }
}
