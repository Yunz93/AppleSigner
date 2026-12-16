import SignerCore
import SwiftUI

struct Certificates: View {
    let model: Model
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(model.text(.certificateIntro))
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if let error = model.keyError { Text(model.text(error)).foregroundStyle(.red).textSelection(.enabled) }
                if model.certificates.isEmpty && !model.loading {
                    Text(model.text(.noCertificates))
                        .padding(.vertical)
                }
                ForEach(model.certificates + [.local]) { identity in
                    VStack(alignment: .leading, spacing: 10) {
                        Label(
                            identity == .local ? model.text(.localIdentity) : identity.name,
                            systemImage: identity == .local ? "macbook" : "checkmark.seal"
                        )
                        .font(.headline).textSelection(.enabled)
                        if identity != .local {
                            Text(identity.id).font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled).foregroundStyle(.secondary)
                        }
                        if identity.developerID {
                            Text(model.text(.developerHelp))
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        if identity == .local { Text(model.text(.localHelp)).foregroundStyle(.secondary) }
                        HStack {
                            let chosen =
                                identity == .local
                                ? model.mode == .local : (model.mode == .developer && model.macKey == identity.id)
                            Button(chosen ? model.text(.macDefault) : model.text(.makeMacDefault)) {
                                model.select(identity, mobile: false)
                            }.disabled(chosen)
                            if identity.mobile {
                                Button(
                                    model.iosKey == identity.id ? model.text(.iosDefault) : model.text(.makeIOSDefault)
                                ) {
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
                model.text(.noHistory), systemImage: "clock.arrow.circlepath",
                description: Text(model.text(.historyHint))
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
                                let action = model.text(
                                    entry.mode?.title ?? (entry.signed ? .signAction : .verifyAction))
                                let state =
                                    entry.pending == true
                                    ? model.text(.pending) : (entry.failed ? model.text(.failed) : model.text(.passed))
                                Text(
                                    action + " · " + state + "  ·  "
                                        + entry.date.formatted(
                                            .dateTime.year().month().day().hour().minute().locale(model.locale))
                                )
                                .font(.callout).foregroundStyle(.secondary)
                                if let job = entry.job {
                                    Text(job.id.uuidString.lowercased()).font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary).textSelection(.enabled)
                                }
                                Text(entry.summary(in: model.text)).font(.caption).textSelection(.enabled)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if entry.pending == true {
                                Button(model.text(.resume)) { model.resume(entry) }.disabled(model.busy)
                            }
                            Button {
                                model.reveal(entry.file)
                            } label: {
                                Image(systemName: "magnifyingglass")
                            }
                            .help(model.text(.reveal)).accessibilityLabel(model.text(.reveal))
                        }.padding(.vertical, 13)
                        Divider()
                    }
                }.padding(.horizontal, 32)
            }
        }
    }
}

struct Guide: View {
    let model: Model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(model.text(.guideTitle)).font(.title2.bold())
            Text(model.text(.guideKeys))
            Text(model.text(.guideDrop))
            Text(model.text(.guideNotarize))
            Text(model.text(.guideIPA))
            Text(model.text(.guideVerify))
            HStack {
                Spacer()
                Button(model.text(.done)) { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }.lineSpacing(3).padding(26).frame(width: 510)
    }
}
