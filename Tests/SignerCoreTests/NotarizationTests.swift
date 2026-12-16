import Foundation
import Testing

@testable import SignerCore

private let receiptID = UUID(uuidString: "12D3FD1A-35AD-4534-8587-771A0D945722")!

private final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [String] = []
    var calls: [String] { lock.withLock { events } }

    func service(statuses: [String] = ["Accepted"], fail: String = "", hash: String = "abc") -> NotaryService {
        NotaryService(
            run: { [self] tool, args in
                let action = tool == "xcrun" ? args.prefix(2).joined(separator: " ") : tool
                let count = lock.withLock {
                    events.append(action)
                    return events.filter { $0 == action }.count
                }
                if action == fail { throw SigningError("test error", "测试错误") }
                switch action {
                case "codesign" where args.first == "-dvvv":
                    return Data(
                        "CodeDirectory v=20500 flags=0x10000(runtime)\nAuthority=Developer ID Application: Test\nTimestamp=now\nCDHash=\(hash)"
                            .utf8)
                case "ditto":
                    #expect(args.starts(with: ["-c", "-k", "--keepParent"]))
                case "notarytool submit", "notarytool info":
                    #expect(args.contains("--keychain-profile"))
                    #expect(args.contains("test profile"))
                    #expect(args.contains("json"))
                    if action == "notarytool submit" {
                        #expect(args.contains("--no-wait"))
                        return Data("{\"id\":\"\(receiptID)\"}".utf8)
                    }
                    let status = statuses[min(count - 1, statuses.count - 1)]
                    return Data("{\"id\":\"\(receiptID)\",\"status\":\"\(status)\"}".utf8)
                case "notarytool log":
                    return Data(#"{"issues":[{"path":"Example","message":"Missing timestamp"}]}"#.utf8)
                case "spctl":
                    #expect(args.starts(with: ["--assess", "--type", "execute"]))
                default: break
                }
                return Data()
            }, delay: {}, attempts: 3)
    }
}

private func withApp(_ operation: (URL) async throws -> Void) async throws {
    let mock = files.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".app")
    try files.createDirectory(at: mock, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: mock) }
    try await operation(mock)
}

@Test func signingModesRestrictIdentities() {
    let dev = Identity(id: "1", name: "Apple Development: Test")
    let distribution = Identity(id: "2", name: "Developer ID Application: Test")
    #expect(SigningMode.local.accepts(.local))
    #expect(!SigningMode.local.accepts(dev))
    #expect(!SigningMode.developer.accepts(.local))
    #expect(SigningMode.developer.accepts(dev))
    #expect(SigningMode.developer.accepts(distribution))
    #expect(!SigningMode.notarize.accepts(.local))
    #expect(!SigningMode.notarize.accepts(dev))
    #expect(SigningMode.notarize.accepts(distribution))
}

@Test func acceptedRequiresTicketAndAssessment() async throws {
    try await withApp { app in
        let recorder = Recorder()
        let service = recorder.service(statuses: ["In Progress", "Accepted"])
        try service.checkProfile("test profile")
        let job = try service.submit(app, profile: "test profile", progress: { _ in })
        #expect(job.id == receiptID)
        try await service.finish(job, progress: { _ in })
        #expect(
            recorder.calls.filter { $0 != "codesign" } == [
                "--find stapler", "notarytool history", "ditto", "notarytool submit",
                "notarytool info", "notarytool info", "stapler staple", "stapler validate", "spctl",
            ])
    }
}

@Test func rejectionShowsAppleDiagnostic() async throws {
    try await withApp { app in
        let recorder = Recorder()
        let service = recorder.service(statuses: ["Invalid"])
        let job = try service.submit(app, profile: "test profile", progress: { _ in })
        do {
            try await service.finish(job, progress: { _ in })
            Issue.record("Expected notarization rejection")
        } catch let error as NotaryRejection {
            #expect(error.localizedDescription.contains("Missing timestamp"))
        }
        #expect(recorder.calls.last == "notarytool log")
    }
}

@Test func resumeAfterTimeoutWithoutSecondUpload() async throws {
    try await withApp { app in
        let first = Recorder().service(statuses: ["In Progress"])
        let job = try first.submit(app, profile: "test profile", progress: { _ in })
        await #expect(throws: SigningError.self) { try await first.finish(job, progress: { _ in }) }
        let restored = try JSONDecoder().decode(NotaryJob.self, from: JSONEncoder().encode(job))
        let second = Recorder()
        try await second.service().finish(restored, progress: { _ in })
        #expect(!second.calls.contains("notarytool submit"))
        #expect(second.calls.last == "spctl")
    }
}

@Test func changedAppBlocksStapling() async throws {
    try await withApp { app in
        let job = try Recorder().service().submit(app, profile: "test profile", progress: { _ in })
        let second = Recorder()
        await #expect(throws: SigningError.self) {
            try await second.service(hash: "new").finish(job, progress: { _ in })
        }
        #expect(!second.calls.contains("stapler staple"))
    }
}

@Test(arguments: ["stapler staple", "stapler validate", "spctl"])
func distributionFailuresPropagate(step: String) async throws {
    try await withApp { app in
        let recorder = Recorder()
        let service = recorder.service(fail: step)
        let job = try service.submit(app, profile: "test profile", progress: { _ in })
        await #expect(throws: SigningError.self) { try await service.finish(job, progress: { _ in }) }
        #expect(recorder.calls.last == step)
    }
}

@Test func preventInvalidSubmissions() throws {
    let recorder = Recorder()
    let service = recorder.service()
    #expect(throws: SigningError.self) { try service.checkProfile(" ") }
    #expect(throws: SigningError.self) {
        try service.submit(URL(fileURLWithPath: "/placeholder.ipa"), profile: "test profile", progress: { _ in })
    }
    #expect(recorder.calls.isEmpty)
}

@Test func gatekeeperToolCanLaunch() throws {
    // Exercise the real executable location, independent of the Mac's policy settings.
    let status = try Tool.run("spctl", ["--status"], checking: false)
    #expect(!status.text.isEmpty || !status.diagnostic.isEmpty)
}
