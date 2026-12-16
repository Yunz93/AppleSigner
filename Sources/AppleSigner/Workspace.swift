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
                Text(
                    model.notarizing
                        ? model.text(.notarized) : (model.page == .sign ? model.text(.signed) : model.text(.verified))
                )
                .font(.title3.bold()).padding(.vertical, 8)
                Text(report.file.lastPathComponent).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                Text(report.bundleID + "  ·  " + model.text(.components(report.count))).lineLimit(1)
                    .foregroundStyle(.secondary).padding(.top, 4)
                Text(report.displayAuthority(in: model.text)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                HStack {
                    Button(model.text(.reveal)) { model.reveal(report.file) }
                    Button(model.text(.chooseAnother)) { model.open() }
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
                    Button(model.text(.replaceFile)) { model.open() }
                    Button(model.text(.remove)) { model.source = nil }
                }.padding(.top, 16).disabled(model.busy)
            } else {
                Emblem(verify: model.page == .verify)
                Text(targeted ? model.text(.releaseToAdd) : model.text(.dropHere))
                    .font(.system(size: 18, weight: .semibold)).padding(.top, 8)
                Text(model.text(.formats))
                    .font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 6)
                Button {
                    model.open()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "folder").foregroundStyle(Color.ink)
                        Text(model.text(.chooseFile)).fontWeight(.medium)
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
                Text(model.text(.settings)).font(.system(size: 15, weight: .semibold))
                Spacer()
                Button {
                    Task { await model.refresh() }
                } label: {
                    Label(model.text(.refreshIdentities), systemImage: "arrow.clockwise").font(.system(size: 12))
                }.buttonStyle(.plain).foregroundStyle(.secondary).disabled(model.loading)
            }
            if !model.mobile {
                Picker(model.text(.signingMode), selection: $model.mode) {
                    ForEach(SigningMode.allCases, id: \.self) { mode in
                        Text(model.text(mode.title)).tag(mode)
                    }
                }.pickerStyle(.segmented).labelsHidden().controlSize(.large)
            }
            VStack(spacing: 0) {
                if model.mobile || model.mode != .local {
                    certificateRow
                    Divider().padding(.leading, 49)
                }
                if model.notarizing {
                    row("key", model.text(.notaryProfile)) {
                        Button {
                            model.showProfile = true
                        } label: {
                            HStack(spacing: 7) {
                                Text(model.notaryProfile.isEmpty ? model.text(.configureProfile) : model.notaryProfile)
                                    .lineLimit(1).truncationMode(.middle)
                                Image(systemName: "chevron.right").font(.caption)
                            }
                        }.buttonStyle(.plain).foregroundStyle(Color.ink)
                    }
                    Divider().padding(.leading, 49)
                }
                row("folder", model.text(.output)) {
                    Menu {
                        Button(model.text(.sameFolder)) {
                            model.destination = nil
                            model.report = nil
                        }
                        Button(model.text(.otherFolder)) { model.chooseFolder() }
                    } label: {
                        dropdown(model.destination?.path ?? model.text(.sameFolder))
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                        .help(model.destination?.path ?? model.text(.outputHint))
                }
                Divider().padding(.leading, 49)
                if model.mobile {
                    row("doc.badge.gearshape", model.text(.profiles)) {
                        Menu {
                            Button(model.text(.embeddedProfiles)) {
                                model.profiles = []
                                model.report = nil
                            }
                            Button(model.text(.selectProfiles)) { model.chooseProfiles() }
                        } label: {
                            dropdown(
                                model.profiles.isEmpty
                                    ? model.text(.embeddedProfiles)
                                    : model.profiles.count > 1
                                        ? model.text(.selectedFiles(model.profiles.count))
                                        : model.profiles.first?.lastPathComponent ?? "")
                        }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                    }
                } else {
                    row("bolt", model.notarizing ? model.text(.uploadOnDrop) : model.text(.signOnDrop)) {
                        Toggle(
                            model.notarizing ? model.text(.autoSubmit) : model.text(.signOnDrop), isOn: $model.autoRun
                        ).labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small).disabled(!model.configured && !model.autoRun)
                            .help(model.notarizing ? model.text(.uploadHelp) : model.text(.signHelp))
                    }
                }
            }
            .background(Color.primary.opacity(0.017), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Color.fineLine))
        }
    }

    private var certificateRow: some View {
        row("person.text.rectangle", model.text(.identity)) {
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
                Button(model.text(.showCertificates)) { model.switchTo(.keys) }
            } label: {
                dropdown(
                    model.loading
                        ? model.text(.readingKeychain)
                        : model.selected?.name
                            ?? (model.notarizing ? model.text(.selectDeveloperID) : model.text(.selectCertificate)))
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(horizontal: false, vertical: true)
                .help(model.selected?.name ?? model.text(.certificateHint))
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
