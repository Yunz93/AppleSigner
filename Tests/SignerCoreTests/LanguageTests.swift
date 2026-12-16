import Foundation
import Testing

@testable import SignerCore

@Test func followsPreferredLanguagesInOrder() {
    let language = AppLanguage.system
    #expect(language.resolved(preferences: ["fr-FR", "zh-Hans-CN", "en"]) == .chinese)
    #expect(language.resolved(preferences: ["en-GB", "zh-CN"]) == .english)
    #expect(language.resolved(preferences: ["zh-Hant-TW"]) == .chinese)
    #expect(language.resolved(preferences: ["de-DE", "fr-FR"]) == .english)
    #expect(language.resolved(preferences: []) == .english)
}

@Test func savedLanguageOverridesSystemUntilReset() {
    #expect(AppLanguage(saved: nil) == .system)
    #expect(AppLanguage(saved: "unknown") == .system)
    #expect(AppLanguage(saved: "en").resolved(preferences: ["zh-CN"]) == .english)
    #expect(AppLanguage(saved: "zh-Hans").resolved(preferences: ["en-US"]) == .chinese)
    #expect(AppLanguage(saved: "system").resolved(preferences: ["zh-CN"]) == .chinese)
}

@Test func signingErrorsCanChangeLanguageWithoutChangingDiagnostics() {
    let diagnostic = "Demo.app: invalid signature"
    let message = Phrase(error: SigningError("Failed — \(diagnostic)", "失败 — \(diagnostic)"))
    #expect(AppLanguage.english(message) == "Failed — Demo.app: invalid signature")
    #expect(AppLanguage.chinese(message) == "失败 — Demo.app: invalid signature")
    let external = NSError(domain: "Test", code: 42, userInfo: [NSLocalizedDescriptionKey: diagnostic])
    #expect(Phrase(error: external) == Phrase(verbatim: diagnostic))
}
