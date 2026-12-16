import SignerCore
import SwiftUI

@main
struct AppleSigner: App {
    @State private var model = Model()
    var body: some Scene {
        Window("AppleSigner", id: "main") {
            MainView(model: model)
                .task { await model.refresh() }
                .onOpenURL { model.receive([$0]) }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 878, height: 715)
        .windowResizability(.contentMinSize)
        .commands { AppleSignerCommands(model: model) }
    }
}

private struct AppleSignerCommands: Commands {
    let model: Model

    var body: some Commands {
        let text = model.text
        let actionTitle = model.actionTitle
        let busy = model.busy
        let canRun = model.page.operation && model.ready
        CommandGroup(replacing: .newItem) {
            Button(text(.openApp)) { model.open() }.keyboardShortcut("o").disabled(busy)
            Button(actionTitle) { model.run() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!canRun)
        }
        CommandGroup(after: .appSettings) {
            Menu(text(.language)) { LanguageOptions(model: model, text: text) }
        }
        CommandGroup(replacing: .help) {
            Button(text(.appHelp)) { model.showHelp = true }
        }
    }
}
