import SignerCore
import SwiftUI

extension AppLanguage {
    func label(in language: AppLanguage) -> String {
        switch self {
        case .system: language(.followSystem)
        case .english: "English"
        case .chinese: "简体中文"
        }
    }
}

struct LanguageOptions: View {
    @Bindable var model: Model
    let text: AppLanguage

    var body: some View {
        Picker(text(.language), selection: $model.language) {
            ForEach(AppLanguage.allCases, id: \.self) { option in
                Text(option.label(in: text)).tag(option)
            }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
}
