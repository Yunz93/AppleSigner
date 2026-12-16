import Foundation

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
                seen.insert(String(hash)).inserted
            else { return nil }
            return Identity(id: String(hash), name: String(fields[1]))
        }
    }
}
