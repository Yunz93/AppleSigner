import SignerCore
import SwiftUI

extension SigningMode {
    var title: String {
        switch self {
        case .local: "临时签名"
        case .developer: "开发者签名"
        case .notarize: "签名 + 自动公证"
        }
    }
}

struct ProfileSetup: View {
    let model: Model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var checking = false
    @State private var failure: String?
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
            Label("配置 Apple 公证", systemImage: "key").font(.title2.bold())
            Text("填写 notarytool 已保存的钥匙串配置名称。验证时会向 Apple 查询提交历史，不会上传应用。")
                .fixedSize(horizontal: false, vertical: true)
            TextField("钥匙串配置名称", text: $name).textFieldStyle(.roundedBorder)
                .disabled(checking).onChange(of: name) {
                    copied = false
                    failure = nil
                }
            Divider()
            Text("首次使用").font(.headline)
            Text("将下方命令复制到「终端」运行，按提示输入 Apple 账户、团队 ID 和 App 专用密码。完成后回到这里验证。")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text(command).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                Spacer()
                Button(copied ? "已复制" : "复制命令") {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(command, forType: .string)
                }.disabled(invalid)
            }.padding(12).background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
            Link("管理 Apple 账户与 App 专用密码", destination: URL(string: "https://account.apple.com/")!)
            if let failure {
                ScrollView {
                    Text(failure).font(.callout).foregroundStyle(.red).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.frame(maxHeight: 82)
            }
            HStack {
                Text("AppleSigner 只保存配置名称。").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if checking { ProgressView().controlSize(.small) }
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction).disabled(checking)
                Button("验证并保存") { validate() }.keyboardShortcut(.defaultAction).disabled(checking || invalid)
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
            } catch { failure = error.localizedDescription }
        }
    }
}
