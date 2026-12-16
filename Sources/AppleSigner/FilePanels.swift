import AppKit
import UniformTypeIdentifiers

extension Model {
    func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle, UTType(filenameExtension: "ipa") ?? .zip]
        panel.treatsFilePackagesAsDirectories = false
        panel.prompt = text(.choose)
        if panel.runModal() == .OK { receive(panel.urls) }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = text(.chooseOutput)
        if panel.runModal() == .OK {
            destination = panel.url
            report = nil
        }
    }

    func chooseProfiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [UTType(filenameExtension: "mobileprovision") ?? .data]
        panel.prompt = text(.chooseProfiles)
        if panel.runModal() == .OK {
            profiles = panel.urls
            report = nil
        }
    }

    func reveal(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            message = .missingFile
        }
    }
}
