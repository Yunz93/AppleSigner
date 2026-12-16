import Foundation

public enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case english = "en"
    case chinese = "zh-Hans"

    public init(saved: String?) {
        self = saved.flatMap(Self.init(rawValue:)) ?? .system
    }

    public func resolved(preferences: [String] = Locale.preferredLanguages) -> Self {
        guard self == .system else { return self }
        for identifier in preferences {
            switch Locale.Language(identifier: identifier).languageCode?.identifier {
            case "zh": return .chinese
            case "en": return .english
            default: continue
            }
        }
        return .english
    }

    public func callAsFunction(_ phrase: Phrase) -> String {
        switch self {
        case .english: phrase.english
        case .chinese: phrase.chinese
        case .system: resolved()(phrase)
        }
    }
}

/// Resolve text at display time so a language change also updates in-flight tasks.
/// File names, certificate names and diagnostics from external tools stay verbatim.
public struct Phrase: Sendable, Equatable {
    public let english: String
    public let chinese: String

    public init(_ english: String, _ chinese: String) {
        self.english = english
        self.chinese = chinese
    }

    public init(verbatim value: String) { self.init(value, value) }

    public init(error: Error) {
        if let issue = error as? LocalizedIssue {
            self = issue.message
        } else {
            self.init(verbatim: error.localizedDescription)
        }
    }
}

public protocol LocalizedIssue: LocalizedError {
    var message: Phrase { get }
}

extension LocalizedIssue {
    public var errorDescription: String? { AppLanguage.system(message) }
}
