import AppKit
import UniformTypeIdentifiers

extension Model {
    func open() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle, UTType(filenameExtension: "ipa") ?? .zip]
        panel.treatsFilePackagesAsDirectories = false
        panel.prompt = "选择"
        if panel.runModal() == .OK { receive(panel.urls) }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "选择输出目录"
        if panel.runModal() == .OK {
            destination = panel.url
            report = nil
        }
    }

    func chooseProfiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [UTType(filenameExtension: "mobileprovision") ?? .data]
        panel.prompt = "选择描述文件"
        if panel.runModal() == .OK {
            profiles = panel.urls
            report = nil
        }
    }

    func reveal(_ url: URL) {
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            message = "找不到这个文件，它可能已被移动或删除。"
        }
    }
}
