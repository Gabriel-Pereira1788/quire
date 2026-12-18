// SwiftUI, hosted inside the UIKit nav stack via `UIHostingController` (see
// SettingsHostingController below). Shares `SettingsViewModel` (QuireSettings) with the
// macOS app's own SwiftUI settings screen — same source of truth, two platform shells.

import QuireAI
import QuireSettings
import QuireSync
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsViewModel
    var sync: SyncController?
    var onDone: () -> Void

    var body: some View {
        List {
            if let sync { SyncSection(sync: sync) }

            Section {
                ForEach(AIEngine.available) { engine in
                    Button {
                        settings.applyEngine(engine)
                    } label: {
                        HStack {
                            Text(engine.title)
                                .foregroundStyle(Color(Theme.Color.ink))
                            Spacer()
                            if engine == settings.engine {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color(Theme.Color.accent))
                            }
                        }
                    }
                }
            } header: {
                Text("Motor de IA")
            } footer: {
                if !settings.onDeviceAvailable {
                    Text("A IA no aparelho (Apple Intelligence) não está disponível neste aparelho.")
                }
            }

            Section {
                TextField("openrouter/auto", text: $settings.modelName)
                    .accessibilityIdentifier("settings.model")
            } header: {
                Text("Modelo do OpenRouter")
            } footer: {
                Text("Qualquer id de modelo do OpenRouter, por exemplo \"anthropic/claude-sonnet-4.5\". "
                    + "\"openrouter/auto\" deixa o OpenRouter escolher.")
            }

            Section {
                SecureField(keyPlaceholder, text: $settings.apiKeyDraft)
                    .accessibilityIdentifier("settings.key")
                if settings.hasStoredKey {
                    Button("Remover chave salva", role: .destructive) {
                        settings.removeKey()
                    }
                }
            } header: {
                Text("Chave de API")
            } footer: {
                Text("Guardada no Keychain. Os documentos só vão ao provedor quando você pede algo ao "
                    + "assistente. Sem chave, o Quire funciona em modo demonstração, claramente identificado.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Concluir") {
                    settings.save()
                    onDone()
                }
            }
        }
    }

    private var keyPlaceholder: String {
        keyPlaceholderText
    }
}

/// Sincronização: one switch; the server ships in the build. The account is the iCloud of this
/// iPhone — the same as the Mac's — so there is nothing to sign in to.
private struct SyncSection: View {
    @ObservedObject var sync: SyncController

    var body: some View {
        Section {
            Toggle("Sincronizar com o Mac", isOn: Binding(get: { sync.enabled },
                                                       set: { sync.enabled = $0; sync.apply() }))
                .accessibilityIdentifier("settings.syncEnabled")
            Button("Sincronizar agora") { sync.syncNow() }.disabled(!sync.enabled)
        } header: {
            Text("Sincronização")
        } footer: {
            Text(sync.statusText + "\nUsa a conta do iCloud deste aparelho. Sem login.")
        }
    }
}

private extension SettingsView {
    var keyPlaceholderText: String {
        if settings.envKeyPresent { return "Usando OPENROUTER_API_KEY" }
        return settings.hasStoredKey ? "•••••••• (salva no Keychain)" : "sk-or-v1-…"
    }
}
