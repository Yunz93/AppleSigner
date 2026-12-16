import AppKit
import SwiftUI
import UniformTypeIdentifiers
import SignerCore

enum Page: String, CaseIterable {
    case sign = "应用签名", verify = "签名验证", keys = "签名证书", history = "操作记录"
    var icon: String {
        switch self {
        case .sign: "signature"
        case .verify: "checkmark.shield"
        case .keys: "person.text.rectangle"
        case .history: "clock.arrow.circlepath"
        }
    }
    var operation: Bool { self == .sign || self == .verify }
}

struct Record: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    let file: URL
    let signed: Bool
    let summary: String
    let failed: Bool
    var mode: SigningMode?
    var job: NotaryJob?
    var pending: Bool?
}

@MainActor @Observable final class Model {
    var page: Page = .sign
    var source: URL?
    var certificates: [Identity] = []
    var loading = false
    var keyError: String?
    var message: String?
    var report: Report?
    var status = ""
    var worker: Task<Void, Never>?
    var showProfile = false
    var mode = SigningMode(rawValue: UserDefaults.standard.string(forKey: "macMode") ?? "")
        ?? (["", "-"].contains(UserDefaults.standard.string(forKey: "macKey") ?? "") ? .local : .developer) {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "macMode")
            report = nil
        }
    }
    var notaryKey = UserDefaults.standard.string(forKey: "notaryKey") ?? "" {
        didSet { UserDefaults.standard.set(notaryKey, forKey: "notaryKey") }
    }
    var notaryProfile = UserDefaults.standard.string(forKey: "notaryProfile") ?? "" {
        didSet {
            UserDefaults.standard.set(notaryProfile, forKey: "notaryProfile")
            report = nil
        }
    }
    var autoSubmit = UserDefaults.standard.bool(forKey: "autoSubmit") {
        didSet { UserDefaults.standard.set(autoSubmit, forKey: "autoSubmit") }
    }
    var showHelp = false
    var history = (try? JSONDecoder().decode([Record].self, from: UserDefaults.standard.data(forKey: "history") ?? Data())) ?? [] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(history), forKey: "history") }
    }
    var macKey = UserDefaults.standard.string(forKey: "macKey") ?? "" {
        didSet { UserDefaults.standard.set(macKey, forKey: "macKey") }
    }
    var iosKey = UserDefaults.standard.string(forKey: "iosKey") ?? "" {
        didSet { UserDefaults.standard.set(iosKey, forKey: "iosKey") }
    }
    var automatic = UserDefaults.standard.bool(forKey: "autoMac") {
        didSet { UserDefaults.standard.set(automatic, forKey: "autoMac") }
    }
    var destination = UserDefaults.standard.url(forKey: "output") {
        didSet { UserDefaults.standard.set(destination, forKey: "output") }
    }
    var profiles = (UserDefaults.standard.stringArray(forKey: "profiles") ?? []).map { URL(fileURLWithPath: $0) } {
        didSet { UserDefaults.standard.set(profiles.map(\.path), forKey: "profiles") }
    }
    var mobile: Bool { source?.pathExtension.lowercased() == "ipa" }
    var busy: Bool { worker != nil }
    var notarizing: Bool { page == .sign && !mobile && mode == .notarize }
    var autoRun: Bool {
        get { notarizing ? autoSubmit : automatic }
        set {
            if notarizing {
                if newValue { notaryKey = selected?.id ?? "" }
                autoSubmit = newValue
            } else { automatic = newValue }
        }
    }
    var options: [Identity] {
        if mobile { return certificates.filter(\.mobile) }
        return mode == .local ? [.local] : certificates.filter(mode.accepts)
    }
    var selected: Identity? {
        if mobile { return options.first { $0.id == iosKey } }
        switch mode {
        case .local: return .local
        case .developer: return options.first { $0.id == macKey }
        case .notarize:
            if !notaryKey.isEmpty { return options.first { $0.id == notaryKey } }
            return options.first { $0.id == macKey } ?? (options.count == 1 ? options.first : nil)
        }
    }
    var configured: Bool { selected != nil && (!notarizing || !notaryProfile.isEmpty) }
    var ready: Bool {
        guard source != nil, !busy else { return false }
        return page == .verify || (configured && !loading && !(notarizing && report != nil))
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            certificates = try await Task.detached { try Identity.available() }.value
            keyError = nil
        } catch {
            certificates = []
            keyError = error.localizedDescription
        }
    }

    func switchTo(_ newPage: Page) {
        guard !busy else { return }
        if page != newPage { report = nil }
        page = newPage
    }

    func receive(_ urls: [URL], dropped: Bool = false) {
        guard !busy else { return }
        guard urls.count == 1, let url = urls.first, url.isFileURL,
              ["app", "ipa"].contains(url.pathExtension.lowercased()) else {
            message = "请一次选择一个 macOS .app 或 iOS .ipa 文件。"
            return
        }
        if !page.operation { page = .sign }
        source = url
        report = nil
        if dropped && autoRun && !mobile && page == .sign {
            if ready { run() }
            else { message = "未自动开始，请检查证书和签名配置后手动开始。" }
        }
    }

    func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle, UTType(filenameExtension: "ipa") ?? .zip]
        panel.treatsFilePackagesAsDirectories = false
        panel.prompt = "选择"
        if panel.runModal() == .OK { receive(panel.urls) }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "选择输出目录"
        if panel.runModal() == .OK { destination = panel.url; report = nil }
    }

    func chooseProfiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [UTType(filenameExtension: "mobileprovision") ?? .data]
        panel.prompt = "选择描述文件"
        if panel.runModal() == .OK { profiles = panel.urls; report = nil }
    }

    func select(_ identity: Identity, mobile: Bool) {
        if mobile { iosKey = identity.id }
        else if notarizing && identity.developerID { notaryKey = identity.id }
        else {
            mode = identity == .local ? .local : .developer
            if identity != .local { macKey = identity.id }
        }
        report = nil
    }

    func run() {
        guard page.operation, ready, let source else { return }
        let signing = page == .sign
        let options = signing ? selected.map {
            SignOptions(identity: $0, profiles: profiles, directory: destination ?? source.deletingLastPathComponent())
        } : nil
        start(source, options: options, mode: signing && !mobile ? mode : nil, resume: nil)
    }

    func resume(_ entry: Record) {
        guard !busy, entry.pending == true, let job = entry.job else { return }
        page = .sign
        source = job.file
        mode = .notarize
        start(job.file, options: nil, mode: .notarize, resume: entry)
    }

    private func start(_ input: URL, options: SignOptions?, mode: SigningMode?, resume: Record?) {
        let profile = resume?.job?.profile ?? notaryProfile
        let signing = options != nil || resume != nil
        let recordID = resume?.id ?? UUID()
        report = nil
        status = "正在准备…"
        let progress: Signer.Progress = { [weak self] text in
            Task { @MainActor in self?.status = text }
        }
        worker = Task.detached(priority: .userInitiated) { [self] in
            var file = input
            var job = resume?.job
            let service = NotaryService()
            do {
                if mode == .notarize, job == nil {
                    guard options?.identity.developerID == true, input.pathExtension.lowercased() == "app" else {
                        throw SigningError("公证需要 macOS 应用和 Developer ID Application 证书。")
                    }
                    progress("正在验证公证凭据…")
                    try service.checkProfile(profile)
                }
                var result = try Signer.perform(input, sign: options, progress: progress)
                file = result.file
                if mode == .notarize {
                    if job == nil {
                        job = try service.submit(file, profile: profile, progress: progress)
                        await record(Record(id: recordID, file: file, signed: true, summary: "已提交至 Apple",
                                            failed: false, mode: mode, job: job, pending: true))
                    }
                    guard let job else { throw SigningError("未取得公证提交编号。") }
                    try await service.finish(job, progress: progress)
                    result = try Signer.perform(file, progress: progress)
                }
                let entry = Record(id: recordID, file: file, signed: signing, summary: result.bundleID,
                                   failed: false, mode: mode, job: job)
                await finish(result, entry, nil)
            } catch {
                let cancelled = error is CancellationError
                let pending = job != nil && !(error is NotaryRejection)
                let reason = cancelled ? "已停止本机任务。" : error.localizedDescription
                let next = pending ? "\n可在「操作记录」继续公证，无需再次上传。" : ""
                let saved = options != nil && file != input ? "\n保留已签名副本 \(file.lastPathComponent)" : ""
                let entry = Record(id: recordID, file: file, signed: signing,
                                   summary: String(reason.prefix(1200)), failed: !pending,
                                   mode: mode, job: job, pending: pending)
                if cancelled && !pending && saved.isEmpty { await finish(nil, nil, nil) }
                else { await finish(nil, entry, reason + saved + next) }
            }
        }
    }

    private func finish(_ result: Report?, _ entry: Record?, _ error: String?) {
        if let entry { record(entry) }
        report = result
        message = error
        worker = nil
    }

    private func record(_ entry: Record) {
        history = [entry] + history.filter { $0.id != entry.id }.prefix(49)
    }

    func reveal(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else { message = "找不到这个文件，它可能已被移动或删除。" }
    }
}
