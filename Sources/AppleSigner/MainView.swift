import SignerCore
import SwiftUI

struct MainView: View {
    @Bindable var model: Model
    @Environment(\.colorScheme) private var scheme
    @State private var clear = false
    @State private var targeted = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 199)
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
        .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
            model.systemLanguages = Locale.preferredLanguages
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.systemLanguages = Locale.preferredLanguages
        }
        .sheet(isPresented: $model.showProfile) { ProfileSetup(model: model) }
        .sheet(isPresented: $model.showHelp) { Guide(model: model) }
        .alert(
            model.text(.operationFailed),
            isPresented: Binding(
                get: { model.message != nil },
                set: { if !$0 { model.message = nil } })
        ) {
            Button(model.text(.ok), role: .cancel) {}
        } message: {
            if let message = model.message { Text(model.text(message)) }
        }
        .alert(model.text(.clearPrompt), isPresented: $clear) {
            Button(model.text(.cancel), role: .cancel) {}
            Button(model.text(.clear), role: .destructive) { model.history = [] }
        } message: {
            Text(model.text(.clearDetail))
        }
        .environment(\.locale, model.locale)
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
                    HStack(spacing: 10) {
                        Image(systemName: page.icon).font(.system(size: 16, weight: .medium)).frame(width: 22)
                        Text(model.text(page.title)).font(.system(size: 14, weight: active ? .semibold : .regular))
                            .frame(maxWidth: .infinity, alignment: .leading)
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
            Menu {
                LanguageOptions(model: model, text: model.text)
            } label: {
                Label(model.language.label(in: model.text), systemImage: "globe")
                    .font(.system(size: 13))
            }
            .menuStyle(.borderlessButton).menuIndicator(.visible)
            .padding(.horizontal, 13).padding(.bottom, 12)
            .help(model.text(.language)).accessibilityLabel(model.text(.language))
            Button {
                model.showHelp = true
            } label: {
                Label(model.text(.help), systemImage: "questionmark.circle")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).padding(.leading, 15).padding(.bottom, 24)
        }.padding(.horizontal, 13)
    }

    private var header: some View {
        HStack {
            Text(model.text(model.page.title)).font(.system(size: 24, weight: .bold))
            Spacer()
            if model.page == .history {
                Button(model.text(.clearHistory)) { clear = true }.disabled(model.history.isEmpty)
            } else if model.page == .keys {
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label(model.text(.refresh), systemImage: "arrow.clockwise")
                }
                .disabled(model.loading)
            } else {
                Label(
                    model.notarizing ? model.text(.appleNotary) : model.text(.onDevice),
                    systemImage: model.notarizing ? "icloud.and.arrow.up" : "lock.fill"
                )
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            }
        }
    }

    private var footerHint: String {
        if model.page == .verify { return model.text(.verifyHint) }
        if model.notarizing { return model.text(.notaryHint) }
        if !model.mobile && model.mode == .local { return model.text(.localHint) }
        return model.text(.signHint)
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
                    Text(model.text(.verificationScope)).font(.headline)
                    Label(model.text(.checkCode), systemImage: "checkmark.circle")
                    Label(model.text(.checkIPA), systemImage: "checkmark.circle")
                    Text(model.text(.verifyLimit)).foregroundStyle(.secondary)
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
                Text(model.text(model.status)).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button(model.notarizing ? model.text(.stopLocal) : model.text(.cancel)) { model.worker?.cancel() }
                    .help(model.text(.stillProcessing))
            } else {
                let sign = model.page == .sign
                Image(systemName: model.notarizing ? "icloud.and.arrow.up" : (sign ? "checkmark.shield" : "eye"))
                Text(footerHint).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .font(.system(size: 12))
                Spacer()
                Button {
                    model.run()
                } label: {
                    Label(
                        model.actionTitle,
                        systemImage: sign ? "signature" : "checkmark.shield"
                    )
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    .fixedSize().padding(.horizontal, 18).frame(minWidth: 124, minHeight: 36)
                    .background(Color.ink.opacity(model.ready ? 1 : 0.42), in: RoundedRectangle(cornerRadius: 10))
                }.buttonStyle(.plain).disabled(!model.ready).help("⌘ Return")
            }
        }
        .foregroundStyle(.secondary).padding(.horizontal, 32).frame(height: 74)
    }
}
