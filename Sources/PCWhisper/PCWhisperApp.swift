import SwiftUI

@main
struct PCWhisperApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 760, minHeight: 620)
        }
        .defaultSize(width: 880, height: 700)
        .commands {
            CommandGroup(after: .pasteboard) {
                Button("Copy Polished Message") { model.copyResult() }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .disabled(model.polishedText.isEmpty)
            }
        }
    }
}
