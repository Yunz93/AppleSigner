import SignerCore
import SwiftUI

struct Certificates: View {
    let model: Model
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("选择默认签名证书后，AppleSigner 会记住对应平台的设置。私钥保留在系统钥匙串中。")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if let error = model.keyError { Text(error).foregroundStyle(.red).textSelection(.enabled) }
                if model.certificates.isEmpty && !model.loading {
                    Text("未找到有效签名身份。请在 Xcode 中配置开发者账号，或在钥匙串中导入带私钥的证书，然后刷新。")
                        .padding(.vertical)
                }
                ForEach(model.certificates + [.local]) { identity in
                    VStack(alignment: .leading, spacing: 10) {
                        Label(identity.name, systemImage: identity == .local ? "macbook" : "checkmark.seal")
                            .font(.headline).textSelection(.enabled)
                        if identity != .local {
                            Text(identity.id).font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled).foregroundStyle(.secondary)
                        }
                        if identity.developerID {
                            Text("将启用强化运行时并向 Apple 请求安全时间戳。可用于自动公证。")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        if identity == .local { Text("仅限 Mac 本机测试，无开发者身份。").foregroundStyle(.secondary) }
                        HStack {
                            let chosen =
                                identity == .local
                                ? model.mode == .local : (model.mode == .developer && model.macKey == identity.id)
                            Button(chosen ? "已设为 macOS 默认" : "设为 macOS 默认") {
                                model.select(identity, mobile: false)
                            }.disabled(chosen)
                            if identity.mobile {
                                Button(model.iosKey == identity.id ? "已设为 iOS 默认" : "设为 iOS 默认") {
                                    model.select(identity, mobile: true)
                                }.disabled(model.iosKey == identity.id)
                            }
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
                }
            }.padding(.horizontal, 32).padding(.bottom, 32)
        }
    }
}

struct HistoryView: View {
    let model: Model
    var body: some View {
        if model.history.isEmpty {
            ContentUnavailableView(
                "暂无操作记录", systemImage: "clock.arrow.circlepath",
                description: Text("最近 50 次签名和验证的结果会保存在本机。")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(model.history) { entry in
                        HStack(spacing: 13) {
                            Image(
                                systemName: entry.pending == true
                                    ? "clock" : (entry.failed ? "exclamationmark.circle" : "checkmark.circle")
                            )
                            .font(.title2).foregroundStyle(
                                entry.pending == true ? Color.ink : (entry.failed ? Color.orange : .green))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(entry.file.lastPathComponent).font(.headline).lineLimit(1).truncationMode(.middle)
                                let action = entry.mode?.title ?? (entry.signed ? "签名" : "验证")
                                let state = entry.pending == true ? "待继续" : (entry.failed ? "失败" : "通过")
                                Text(action + " · " + state + "  ·  " + entry.date.formatted())
                                    .font(.callout).foregroundStyle(.secondary)
                                if let job = entry.job {
                                    Text(job.id.uuidString.lowercased()).font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary).textSelection(.enabled)
                                }
                                Text(entry.summary).font(.caption).textSelection(.enabled).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if entry.pending == true {
                                Button("继续公证") { model.resume(entry) }.disabled(model.busy)
                            }
                            Button {
                                model.reveal(entry.file)
                            } label: {
                                Image(systemName: "magnifyingglass")
                            }
                            .help("在访达中显示").accessibilityLabel("在访达中显示")
                        }.padding(.vertical, 13)
                        Divider()
                    }
                }.padding(.horizontal, 32)
            }
        }
    }
}

struct Guide: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("使用 AppleSigner").font(.title2.bold())
            Text("在「签名证书」中为各平台选择默认身份。Apple Development 用于开发测试，Developer ID Application 用于 Mac 外部分发签名，需要联网获取时间戳。")
            Text("将你有权签名且信任的应用拖到签名页。开启自动签名后，拖入 .app 会立即调用所选身份。输出文件带有 -signed 后缀。")
            Text("「签名 + 自动公证」仅用于 macOS。首次使用请配置钥匙串凭据。点击「签名并公证」会上传副本，拖入自动上传需单独开启。中断后可在「操作记录」继续已提交的任务。")
            Text("iOS 需提供未加密的开发包及匹配的描述文件。主应用与扩展的描述文件可一次多选，未匹配的目标会尝试使用内嵌文件。")
            Text("「签名验证」单独检查代码完整性。自动公证还会检查票据和本机 Gatekeeper 结果。操作记录包含文件路径，可在记录页清空。")
            HStack {
                Spacer()
                Button("完成") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }.lineSpacing(3).padding(26).frame(width: 462)
    }
}
