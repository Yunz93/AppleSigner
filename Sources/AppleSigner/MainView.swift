import SignerCore
import SwiftUI

struct MainView: View {
    @Bindable var model: Model
    @Environment(\.colorScheme) private var scheme
    @State private var clear = false
    @State private var targeted = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 191)
                .background(scheme == .light ? Color(red: 0.947, green: 0.956, blue: 0.976) : Color(white: 0.13))
            Divider()
            VStack(spacing: 0) {
                header.padding(.horizontal, 32).padding(.top, 34).padding(.bottom, 21)
                switch model.page {
                case .sign, .verify: workspace
                case .history: HistoryView(model: model)
                case .keys: Certificates(model: model)
                }
            }
            .background(scheme == .light ? Color.white : Color(white: 0.105))
        }
        .frame(minWidth: 790, minHeight: 680)
        .ignoresSafeArea()
        .sheet(isPresented: $model.showProfile) { ProfileSetup(model: model) }
        .sheet(isPresented: $model.showHelp) { Guide() }
        .alert(
            "无法完成操作",
            isPresented: Binding(
                get: { model.message != nil },
                set: { if !$0 { model.message = nil } })
        ) {
            Button("好", role: .cancel) {}
        } message: {
            Text(model.message ?? "")
        }
        .alert("清空全部操作记录？", isPresented: $clear) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { model.history = [] }
        } message: {
            Text("已导出的文件将保留。清空后将无法从记录中继续未完成的公证。")
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Mark().scaleEffect(0.34).frame(width: 34, height: 34)
                    .shadow(color: .ink.opacity(0.2), radius: 2, y: 2)
                Text("AppleSigner").font(.system(size: 18, weight: .bold, design: .rounded))
            }.padding(.leading, 9).padding(.top, 48).padding(.bottom, 28)
            ForEach(Page.allCases, id: \.self) { page in
                let active = page == model.page
                Button {
                    model.switchTo(page)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: page.icon).font(.system(size: 16, weight: .medium)).frame(width: 22)
                        Text(page.rawValue).font(.system(size: 14, weight: active ? .semibold : .regular))
                        Spacer()
                    }
                    .foregroundStyle(active ? (scheme == .light ? Color.ink : .cyan) : Color.primary.opacity(0.78))
                    .padding(.horizontal, 13).frame(height: 39)
                    .background(
                        active ? Color.ink.opacity(scheme == .light ? 0.105 : 0.25) : .clear,
                        in: RoundedRectangle(cornerRadius: 9)
                    )
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(model.busy)
            }
            Spacer()
            Button {
                model.showHelp = true
            } label: {
                Label("使用帮助", systemImage: "questionmark.circle")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).padding(.leading, 15).padding(.bottom, 24)
        }.padding(.horizontal, 13)
    }

    private var header: some View {
        HStack {
            Text(model.page.rawValue).font(.system(size: 24, weight: .bold))
            Spacer()
            if model.page == .history {
                Button("清空记录") { clear = true }.disabled(model.history.isEmpty)
            } else if model.page == .keys {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
                .disabled(model.loading)
            } else {
                Label(
                    model.notarizing ? "Apple 公证服务" : "本地处理",
                    systemImage: model.notarizing ? "icloud.and.arrow.up" : "lock.fill"
                )
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            }
        }
    }

    private var footerHint: String {
        if model.page == .verify { return "仅检查签名，不修改文件" }
        if model.notarizing { return "将签名副本上传至 Apple，自动附加并验证票据" }
        if !model.mobile && model.mode == .local { return "无需证书，仅供本机测试，保留原文件" }
        return "保留原文件，签名后自动验证"
    }

    @ViewBuilder private var workspace: some View {
        VStack(spacing: 0) {
            DropArea(model: model, targeted: targeted)
                .frame(maxWidth: .infinity, minHeight: 210, maxHeight: .infinity)
                .layoutPriority(1)
            if model.page == .sign {
                Configuration(model: model).padding(.top, 22).disabled(model.busy)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("验证范围").font(.headline)
                    Label("检查应用及嵌套组件的代码签名与资源完整性", systemImage: "checkmark.circle")
                    Label("对 IPA 额外检查描述文件、证书匹配与应用权限", systemImage: "checkmark.circle")
                    Text("本地验证无法确认公证状态、设备授权或实际可安装性。").foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 28)
            }
        }
        .padding(.horizontal, 32).padding(.bottom, 24)
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in
            guard !model.busy else { return false }
            model.receive(urls, dropped: true)
            return true
        } isTargeted: {
            targeted = $0
        }
        Divider()
        HStack(spacing: 8) {
            if model.busy {
                ProgressView().controlSize(.small)
                Text(model.status).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button(model.notarizing ? "停止本机任务" : "取消") { model.worker?.cancel() }
                    .help("已提交的任务仍会在 Apple 继续处理")
            } else {
                let sign = model.page == .sign
                Image(systemName: model.notarizing ? "icloud.and.arrow.up" : (sign ? "checkmark.shield" : "eye"))
                Text(footerHint).lineLimit(2)
                    .font(.system(size: 12))
                Spacer()
                Button {
                    model.run()
                } label: {
                    Label(
                        model.notarizing ? "签名并公证" : (sign ? "开始签名" : "开始验证"),
                        systemImage: sign ? "signature" : "checkmark.shield"
                    )
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 124, height: 36)
                    .background(Color.ink.opacity(model.ready ? 1 : 0.42), in: RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain).disabled(!model.ready).help("⌘ Return")
            }
        }
        .foregroundStyle(.secondary).padding(.horizontal, 32).frame(height: 74)
    }
}
