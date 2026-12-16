import Foundation

public struct SigningError: LocalizedIssue, Sendable {
    public let message: Phrase
    public init(_ english: String, _ chinese: String) { message = Phrase(english, chinese) }
}

struct ToolResult {
    let status: Int32
    let data: Data
    let diagnostic: String
    var text: String { String(decoding: data, as: UTF8.self) }
}

enum Tool {
    // Drain stdout while the process runs. Keep diagnostics separate from binary plists.
    @discardableResult
    static func run(
        _ name: String, _ arguments: [String], at directory: URL? = nil,
        checking: Bool = true, keepResponse: Bool = false
    ) throws -> ToolResult {
        try Task.checkCancellation()
        let process = Process()
        let directoryForTool = name == "spctl" ? "/usr/sbin" : "/usr/bin"
        process.executableURL = URL(fileURLWithPath: "\(directoryForTool)/\(name)")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.environment = [
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LC_ALL": "en_US.UTF-8",
            "HOME": NSHomeDirectory(), "COPYFILE_DISABLE": "1",
        ]
        process.standardInput = FileHandle.nullDevice
        let output = Pipe()
        process.standardOutput = output
        let errorURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data().write(to: errorURL, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: errorURL) }
        let errors = try FileHandle(forUpdating: errorURL)
        defer { try? errors.close() }
        process.standardError = errors
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if !keepResponse { try Task.checkCancellation() }
        try errors.seek(toOffset: 0)
        let diagnostic = String(decoding: try errors.read(upToCount: 8192) ?? Data(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let result = ToolResult(status: process.terminationStatus, data: data, diagnostic: diagnostic)
        if checking, result.status != 0 {
            let details = diagnostic.isEmpty ? String(result.text.prefix(2048)) : diagnostic
            throw SigningError(
                "\(name) failed (\(result.status))\n\(details)",
                "\(name) 执行失败（\(result.status)）\n\(details)")
        }
        return result
    }
}

typealias Plist = [String: Any]

func plist(_ data: Data) throws -> Plist {
    guard let value = try PropertyListSerialization.propertyList(from: data, format: nil) as? Plist else {
        throw SigningError("Could not read the property list.", "无法读取属性列表。")
    }
    return value
}
