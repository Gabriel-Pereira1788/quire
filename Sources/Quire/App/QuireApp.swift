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

    var body: some Scene {
        Window("Quire", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 860, minHeight: 520)
                .preferredColorScheme(.dark)
                .onAppear { delegate.onTerminate = { [model] in MainActor.assumeIsolated { model.store.flush() } } }
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands { QuireCommands(model: model) }

        Settings {
            SettingsView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
        }
    }
}

struct QuireCommands: Commands {
    @ObservedObject var model: AppCoordinator

    var body: some Commands {
        SidebarCommands()          // View ▸ Show/Hide Sidebar  ⌃⌘S
        TextEditingCommands()

        CommandGroup(replacing: .newItem) {
            Button("New Document") { model.newDocument() }
                .keyboardShortcut("n")
        }
        CommandGroup(after: .newItem) {
            Button("Search Documents") { model.searchFocusRequest += 1 }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Divider()
            Button("Rename…") { model.renamingID = model.store.selectedID }
                .disabled(model.current == nil)
            Button("Move to Trash…") { model.requestDelete(nil) }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(model.current == nil)
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save") { model.store.flush() }   // autosave makes this a reassurance, not a requirement
                .keyboardShortcut("s")
        }
        CommandGroup(after: .sidebar) {
            Button(model.assistantVisible ? "Hide Assistant" : "Show Assistant") { model.toggleAssistant() }
                .keyboardShortcut("0", modifiers: [.command, .option])
        }
        CommandMenu("Assist") {
            ForEach(SelectionAction.allCases, id: \.self) { action in
                Button(action.title) { model.perform(action) }
                    .keyboardShortcut(action.key, modifiers: [.command, .option])
                    .disabled(!model.canRunSelectionAction)
            }
            Divider()
            Button("Ask Assistant") {
                if !model.assistantVisible { model.toggleAssistant() }
                model.composerFocusRequest += 1
            }
            .keyboardShortcut("k", modifiers: [.command, .option])
            Button("Stop Response") { model.assistant.cancel() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(!model.assistant.isWorking)
        }
    }
}
