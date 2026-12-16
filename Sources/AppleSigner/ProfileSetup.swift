import SignerCore
import SwiftUI

struct ProfileSetup: View {
    let model: Model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var checking = false
    @State private var failure: Phrase?
    @State private var copied = false

    private var profile: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var command: String {
        let quoted = profile.replacingOccurrences(of: "'", with: "'\\''")
        return "xcrun notarytool store-credentials '\(quoted)'"
    }
    private var invalid: Bool {
        profile.isEmpty || profile.hasPrefix("-") || profile.contains(where: \.isNewline)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Label(model.text(.profileTitle), systemImage: "key").font(.title2.bold())
            Text(model.text(.profileIntro))
                .fixedSize(horizontal: false, vertical: true)
            TextField(model.text(.profileName), text: $name).textFieldStyle(.roundedBorder)
                .disabled(checking).onChange(of: name) {
                    copied = false
                    failure = nil
                }
            Divider()
            Text(model.text(.firstTime)).font(.headline)
            Text(model.text(.profileInstructions))
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(command).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                Spacer()
                Button(copied ? model.text(.copied) : model.text(.copyCommand)) {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(command, forType: .string)
                }.disabled(invalid)
            }.padding(12).background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
            Link(model.text(.manageAccount), destination: URL(string: "https://account.apple.com/")!)
            if let failure {
                ScrollView {
                    Text(model.text(failure)).font(.callout).foregroundStyle(.red).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.frame(maxHeight: 82)
            }
            HStack {
                Text(model.text(.saveNameOnly)).font(.caption).foregroundStyle(.secondary)
                Spacer()
                if checking { ProgressView().controlSize(.small) }
                Button(model.text(.cancel)) { dismiss() }.keyboardShortcut(.cancelAction).disabled(checking)
                Button(model.text(.verifyAndSave)) { validate() }.keyboardShortcut(.defaultAction).disabled(
                    checking || invalid)
            }
        }.lineSpacing(3).padding(26).frame(width: 510)
            .onAppear { name = model.notaryProfile.isEmpty ? "AppleSigner" : model.notaryProfile }
            .interactiveDismissDisabled(checking)
    }

    private func validate() {
        checking = true
        let value = profile
        Task {
            defer { checking = false }
            do {
                try await Task.detached { try NotaryService().checkProfile(value) }.value
                model.notaryProfile = value
                dismiss()
            } catch { failure = Phrase(error: error) }
        }
    }
}
