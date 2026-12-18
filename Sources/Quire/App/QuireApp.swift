import SwiftUI
import AppKit
import QuireAssistant

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched via `swift run` (no bundle): become a regular foreground app.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) { onTerminate?() }
}

@main
struct QuireApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppCoordinator()

    init() {
        // Before the coordinator (and its repositories) first touch the disk.
        LegacyContainerMigration.run()
    }

    var body: some Scene {
        Window("Quire", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 860, minHeight: 520)
                .onAppear { delegate.onTerminate = { [model] in MainActor.assumeIsolated { model.store.flush() } } }
        }
        .defaultSize(width: 1440, height: 900)
        .windowStyle(.hiddenTitleBar)
        .commands { QuireCommands(model: model) }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

struct QuireCommands: Commands {
    @ObservedObject var model: AppCoordinator

    var body: some Commands {
        TextEditingCommands()

        CommandGroup(replacing: .newItem) {
            Button("Novo documento") { model.newDocument() }
                .keyboardShortcut("n")
        }
        CommandGroup(after: .newItem) {
            Button("Buscar documentos") { model.searchFocusRequest += 1 }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Divider()
            Button("Renomear…") { model.renamingID = model.store.selectedID }
                .disabled(model.current == nil)
            Button("Mover para o Lixo…") { model.requestDelete(nil) }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(model.current == nil)
        }
        CommandGroup(replacing: .saveItem) {
            Button("Salvar") { model.store.flush() }   // autosave makes this a reassurance, not a requirement
                .keyboardShortcut("s")
        }
        CommandGroup(after: .sidebar) {
            Button(model.sidebarVisible ? "Ocultar barra lateral" : "Mostrar barra lateral") { model.toggleSidebar() }
                .keyboardShortcut("s", modifiers: [.command, .control])
            Button(model.assistantVisible ? "Ocultar assistente" : "Mostrar assistente") { model.toggleAssistant() }
                .keyboardShortcut("0", modifiers: [.command, .option])
        }
        CommandMenu("Assistente") {
            ForEach(SelectionAction.allCases, id: \.self) { action in
                Button(action.title) { model.perform(action) }
                    .keyboardShortcut(action.key, modifiers: .command)
                    .disabled(!model.canRunSelectionAction)
            }
            Divider()
            Button("Perguntar ao assistente") {
                if !model.assistantVisible { model.toggleAssistant() }
                model.composerFocusRequest += 1
            }
            .keyboardShortcut("l", modifiers: .command)
            Button("Parar resposta") { model.assistant.cancel() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(!model.assistant.isWorking)
        }
    }
}
