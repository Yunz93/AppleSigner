import SignerCore
import SwiftUI

struct DropArea: View {
    let model: Model
    let targeted: Bool
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(spacing: 0) {
            if let report = model.report {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 44)).foregroundStyle(.green)
                Text(model.notarizing ? "公证完成，票据与分发验证通过" : (model.page == .sign ? "签名完成，验证通过" : "签名验证通过"))
                    .font(.title3.bold()).padding(.vertical, 8)
                Text(report.file.lastPathComponent).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                Text("\(report.bundleID)  ·  \(report.count) 个签名组件").lineLimit(1)
                    .foregroundStyle(.secondary).padding(.top, 4)
                Text(report.authority).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                HStack {
                    Button("在访达中显示") { model.reveal(report.file) }
                    Button("选择其他文件…") { model.open() }
                }.padding(.top, 14)
            } else if let source = model.source {
                if model.mobile {
                    Image(systemName: "iphone").font(.system(size: 48)).foregroundStyle(Color.ink).frame(height: 64)
                } else {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: source.path))
                        .resizable().frame(width: 70, height: 70)
                }
                Text(source.lastPathComponent).font(.title3.bold()).lineLimit(1).truncationMode(.middle)
                    .padding(.top, 7)
                Text(source.deletingLastPathComponent().path).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).padding(.top, 4).help(source.path)
                HStack {
                    Button("更换文件…") { model.open() }
                    Button("移除") { model.source = nil }
                }.padding(.top, 16).disabled(model.busy)
            } else {
                Emblem(verify: model.page == .verify)
                Text(targeted ? "松开以导入应用" : "将应用拖到这里")
                    .font(.system(size: 18, weight: .semibold)).padding(.top, 8)
                Text("支持 macOS (.app) 和 iOS (.ipa)")
                    .font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 6)
                Button {
                    model.open()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "folder").foregroundStyle(Color.ink)
                        Text("选择文件").fontWeight(.medium)
                        Text("⌘O").foregroundStyle(.secondary).font(.system(size: 11))
                    }
                    .padding(.horizontal, 15).frame(height: 32)
                    .background(scheme == .light ? Color.white : Color(white: 0.23), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.fineLine))
                    .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                }.buttonStyle(.plain).padding(.top, 17)
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [
                    Color.ink.opacity(targeted ? 0.14 : 0.032),
                    Color.ink.opacity(targeted ? 0.19 : 0.065),
                ],
                startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 17)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 17).strokeBorder(
                Color.ink.opacity(targeted ? 1 : 0.35),
                style: StrokeStyle(lineWidth: targeted ? 2 : 1.2, dash: [6, 5])))
    }
}

struct Configuration: View {
    @Bindable var model: Model
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("签名配置").font(.system(size: 15, weight: .semibold))
                Spacer()
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("刷新证书", systemImage: "arrow.clockwise").font(.system(size: 12))
                }.buttonStyle(.plain).foregroundStyle(.secondary).disabled(model.loading)
            }
            if !model.mobile {
                Picker("签名模式", selection: $model.mode) {
                    ForEach(SigningMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }.pickerStyle(.segmented).labelsHidden().controlSize(.large)
            }
            VStack(spacing: 0) {
                if model.mobile || model.mode != .local {
                    certificateRow
                    Divider().padding(.leading, 49)
                }
                if model.notarizing {
                    row("key", "公证凭据") {
                        Button {
                            model.showProfile = true
                        } label: {
                            HStack(spacing: 7) {
                                Text(model.notaryProfile.isEmpty ? "配置钥匙串凭据" : model.notaryProfile)
                                    .lineLimit(1).truncationMode(.middle)
                                Image(systemName: "chevron.right").font(.caption)
                            }
                        }.buttonStyle(.plain).foregroundStyle(Color.ink)
                    }
                    Divider().padding(.leading, 49)
                }
                row("folder", "输出位置") {
                    Menu {
                        Button("原文件所在目录") {
                            model.destination = nil
                            model.report = nil
                        }
                        Button("选择其他目录…") { model.chooseFolder() }
                    } label: {
                        dropdown(model.destination?.path ?? "原文件所在目录")
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                        .help(model.destination?.path ?? "在原文件旁生成带有 -signed 后缀的副本")
                }
                Divider().padding(.leading, 49)
                if model.mobile {
                    row("doc.badge.gearshape", "描述文件") {
                        Menu {
                            Button("使用内嵌描述文件") {
                                model.profiles = []
                                model.report = nil
                            }
                            Button("选择描述文件（可多选）…") { model.chooseProfiles() }
                        } label: {
                            dropdown(
                                model.profiles.isEmpty
                                    ? "使用内嵌描述文件"
                                    : model.profiles.count > 1
                                        ? "已选 \(model.profiles.count) 个文件"
                                        : model.profiles.first?.lastPathComponent ?? "")
                        }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                    }
                } else {
                    row("bolt", model.notarizing ? "拖入后自动签名并上传" : "拖入后自动签名") {
                        Toggle(model.notarizing ? "自动提交 Apple 公证" : "拖入后自动签名", isOn: $model.autoRun).labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small).disabled(!model.configured && !model.autoRun)
                            .help(model.notarizing ? "开启后，拖入 .app 会自动上传签名副本至 Apple" : "拖入 .app 后，直接用已选身份签名")
                    }
                }
            }
            .background(Color.primary.opacity(0.017), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.fineLine))
        }
    }

    private var certificateRow: some View {
        row("person.text.rectangle", "签名证书") {
            Menu {
                ForEach(model.options) { identity in
                    Button {
                        model.select(identity, mobile: model.mobile)
                    } label: {
                        if model.selected == identity {
                            Label(identity.name, systemImage: "checkmark")
                        } else {
                            Text(identity.name)
                        }
                    }
                }
                Divider()
                Button("查看签名证书…") { model.switchTo(.keys) }
            } label: {
                dropdown(
                    model.loading
                        ? "正在读取钥匙串…"
                        : model.selected?.name ?? (model.notarizing ? "选择 Developer ID Application" : "选择签名证书"))
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(horizontal: false, vertical: true)
                .help(model.selected?.name ?? "从钥匙串选择证书")
        }
    }

    private func dropdown(_ text: String) -> some View {
        HStack(spacing: 9) {
            Spacer(minLength: 4)
            Text(text).lineLimit(1).truncationMode(.middle)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .medium))
        }.foregroundStyle(.secondary).contentShape(Rectangle())
    }

    private func row<Content: View>(_ icon: String, _ name: String, @ViewBuilder trailing: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 15, weight: .medium)).foregroundStyle(Color.ink).frame(width: 20)
            Text(name).font(.system(size: 13)).fixedSize()
            Spacer(minLength: 0)
            trailing()
        }.padding(.horizontal, 17).frame(height: 44)
    }
}
