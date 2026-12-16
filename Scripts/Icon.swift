import SwiftUI

@main
struct ExportIcon {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let icon = Mark().scaleEffect(0.805)
            .shadow(color: .black.opacity(0.26), radius: 2, y: 2)
        let renderer = ImageRenderer(content: icon)
        let dir = URL(fileURLWithPath: CommandLine.arguments[1])
        for size in [16, 32, 128, 256, 512] {
            for factor in 1...2 {
                renderer.scale = CGFloat(size * factor) / 100
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                else { throw CocoaError(.fileWriteUnknown) }
                let filename = "icon_\(size)x\(size)" + (factor == 2 ? "@2x" : "") + ".png"
                try png.write(to: dir.appendingPathComponent(filename))
            }
        }
    }
}
