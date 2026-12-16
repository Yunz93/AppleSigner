import Foundation

public struct SigningError: LocalizedError, Sendable {
    public let errorDescription: String?
    public init(_ message: String) { errorDescription = message }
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
    static func run(_ name: String, _ arguments: [String], at directory: URL? = nil,
                    checking: Bool = true, keepResponse: Bool = false) throws -> ToolResult {
        try Task.checkCancellation()
        let process = Process()
        let directoryForTool = name == "spctl" ? "/usr/sbin" : "/usr/bin"
        process.executableURL = URL(fileURLWithPath: "\(directoryForTool)/\(name)")
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LC_ALL": "en_US.UTF-8",
                               "HOME": NSHomeDirectory(), "COPYFILE_DISABLE": "1"]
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
            throw SigningError("\(name) 执行失败（\(result.status)）\n" +
                (diagnostic.isEmpty ? String(result.text.prefix(2048)) : diagnostic))
        }
        return result
    }
}

public struct Identity: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public static let local = Identity(id: "-", name: "临时签名（Ad Hoc）")
    public var developerID: Bool { name.hasPrefix("Developer ID Application:") }
    public var mobile: Bool {
        ["Apple Development:", "Apple Distribution:", "iPhone Developer:", "iPhone Distribution:"]
            .contains(where: name.hasPrefix)
    }
    public static func available() throws -> [Identity] {
        parse(try Tool.run("security", ["find-identity", "-v", "-p", "codesigning"]).text)
    }
    static func parse(_ listing: String) -> [Identity] {
        var seen = Set<String>()
        return listing.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\"", maxSplits: 2)
            guard fields.count >= 2, let hash = fields[0].split(separator: " ").last,
                  hash.count == 40, hash.allSatisfy(\.isHexDigit),
                  seen.insert(String(hash)).inserted else { return nil }
            return Identity(id: String(hash), name: String(fields[1]))
        }
    }
}

typealias Plist = [String: Any]

func plist(_ data: Data) throws -> Plist {
    guard let value = try PropertyListSerialization.propertyList(from: data, format: nil) as? Plist else {
        throw SigningError("无法读取属性列表。")
    }
    return value
}
