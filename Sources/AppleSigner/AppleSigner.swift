import SwiftUI
import SignerCore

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
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开应用…") { model.open() }.keyboardShortcut("o").disabled(model.busy)
                Button("执行\(model.page.rawValue)") { model.run() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!model.page.operation || !model.ready)
            }
            CommandGroup(replacing: .help) {
                Button("AppleSigner 使用帮助") { model.showHelp = true }
            }
        }
    }
}
