import CryptoKit
import Foundation
import Security

// Match the certificate identifier used by security find-identity and codesign.
func fingerprint(_ data: Data) -> String {
    Insecure.SHA1.hash(data: data).map { String(format: "%02X", $0) }.joined()
}

struct Profile {
    let raw: Data
    let allowed: Plist
    let pattern: String
    let prefix: String
    let team: String
    let expires: Date
    let certificates: Set<String>

    init(url: URL) throws {
        let bytes = try Data(contentsOf: url)
        var decoder: CMSDecoder?
        var status = CMSSignerStatus.unsigned
        var content: CFData?
        var signer: SecCertificate?
        guard !bytes.isEmpty, CMSDecoderCreate(&decoder) == errSecSuccess, let decoder,
            bytes.withUnsafeBytes({ CMSDecoderUpdateMessage(decoder, $0.baseAddress!, $0.count) }) == errSecSuccess,
            CMSDecoderFinalizeMessage(decoder) == errSecSuccess,
            CMSDecoderCopySignerStatus(decoder, 0, SecPolicyCreateBasicX509(), true, &status, nil, nil)
                == errSecSuccess,
            status == .valid,
            CMSDecoderCopySignerCert(decoder, 0, &signer) == errSecSuccess, let signer,
            let name = SecCertificateCopySubjectSummary(signer) as String?,
            name.contains("Provisioning Profile Signing"),
            CMSDecoderCopyContent(decoder, &content) == errSecSuccess, let content
        else {
            throw SigningError(
                "Cannot verify the CMS signature or certificate chain. Download \(url.lastPathComponent) from Apple again.",
                "无法验证描述文件的 CMS 签名或证书链。请重新从 Apple 下载 \(url.lastPathComponent)。")
        }
        try self.init(fields: plist(content as Data), raw: bytes)
    }

    init(fields: Plist, raw: Data = Data()) throws {
        guard let allowed = fields["Entitlements"] as? Plist,
            let pattern = allowed["application-identifier"] as? String,
            let prefix = (fields["ApplicationIdentifierPrefix"] as? [String])?.first,
            let team = (fields["TeamIdentifier"] as? [String])?.first,
            let expires = fields["ExpirationDate"] as? Date,
            let certificates = fields["DeveloperCertificates"] as? [Data],
            (fields["Platform"] as? [String])?.contains("iOS") == true
        else {
            throw SigningError(
                "Choose a valid iOS provisioning profile (.mobileprovision).", "需要有效的 iOS 描述文件（.mobileprovision）。")
        }
        self.raw = raw
        self.allowed = allowed
        self.pattern = pattern
        self.prefix = prefix
        self.team = team
        self.expires = expires
        self.certificates = Set(certificates.map(fingerprint))
    }

    func covers(_ bundleID: String) -> Bool {
        Self.match("\(prefix).\(bundleID)", pattern)
    }

    private static func match(_ value: String, _ rule: String) -> Bool {
        rule.hasSuffix("*") ? value.hasPrefix(String(rule.dropLast())) : value == rule
    }

    static func choose(_ options: [Profile], bundleID: String, hash: String) throws -> Profile {
        let matching = options.filter { $0.covers(bundleID) }
        guard !matching.isEmpty else {
            throw SigningError(
                "No profile matches \(bundleID). Select profiles for the app and all its extensions.",
                "没有匹配 \(bundleID) 的描述文件。请一并选择主应用与扩展的描述文件。")
        }
        let active = matching.filter { $0.expires > Date() }
        guard !active.isEmpty else {
            throw SigningError("The provisioning profile for \(bundleID) has expired.", "\(bundleID) 的描述文件已过期。")
        }
        guard
            let best = active.filter({ $0.certificates.contains(hash) }).max(by: {
                if $0.pattern.count == $1.pattern.count { return $0.expires < $1.expires }
                return $0.pattern.count < $1.pattern.count
            })
        else {
            throw SigningError(
                "The profile for \(bundleID) does not include the selected certificate.", "\(bundleID) 的描述文件未包含所选签名证书。")
        }
        return best
    }

    private static func permits(_ value: Any, rule: Any) -> Bool {
        if let values = value as? [Any], let rules = rule as? [Any] {
            return values.allSatisfy { v in rules.contains { permits(v, rule: $0) } }
        }
        if let value = value as? String, let rule = rule as? String {
            return match(value, rule)
        }
        return (value as? NSObject)?.isEqual(rule) == true
    }

    func validate(_ claims: Plist, bundleID: String) throws {
        guard claims["application-identifier"] as? String == "\(prefix).\(bundleID)",
            claims["com.apple.developer.team-identifier"] as? String == team
        else {
            throw SigningError(
                "The app or team identifier for \(bundleID) does not match the profile.", "\(bundleID) 的应用或团队标识与描述文件不符。"
            )
        }
        for (key, value) in claims {
            if key == "get-task-allow", value as? Bool == false { continue }
            guard let rule = allowed[key], Self.permits(value, rule: rule) else {
                throw SigningError(
                    "The profile for \(bundleID) does not allow the entitlement \(key).",
                    "\(bundleID) 请求的权限未获描述文件授权：\(key)")
            }
        }
    }

    func entitlements(for bundleID: String, original: Plist) throws -> Plist {
        var result = original
        let newID = "\(prefix).\(bundleID)"
        let oldID = original["application-identifier"] as? String
        result["application-identifier"] = newID
        result["com.apple.developer.team-identifier"] = team
        result["get-task-allow"] = allowed["get-task-allow"] as? Bool ?? false
        if let groups = original["keychain-access-groups"] as? [String] {
            result["keychain-access-groups"] = groups.map { $0 == oldID ? newID : $0 }
        }
        if original["aps-environment"] != nil, let environment = allowed["aps-environment"] {
            result["aps-environment"] = environment
        }
        try validate(result, bundleID: bundleID)
        return result
    }
}
