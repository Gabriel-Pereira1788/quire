import QuireDesignTokens
import QuireAI
import QuireSettings
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppCoordinator
    @StateObject private var settings = SettingsViewModel(settings: SystemAISettings())

    var body: some View {
        Form {
            Section {
                Picker("Engine", selection: $settings.engine) {
                    ForEach(AIEngine.allCases) { engine in
                        Text(engine.title).tag(engine)
                    }
                }
                .onChange(of: settings.engine) {
                    settings.applyEngine(settings.engine)
                    model.assistant.reloadProvider()
                }
                if !settings.onDeviceAvailable {
                    Text("On-device (Apple Intelligence) isn’t available on this Mac right now.")
                        .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
                }
            } header: {
                Text("AI engine")
            } footer: {
                Text("Automatic prefers OpenRouter when a key is set, falls back to on-device, then demo mode.")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
            }
            Section {
                SecureField("API key", text: $settings.apiKeyDraft,
                            prompt: Text(settings.hasStoredKey ? "•••••••• (saved in Keychain)" : "sk-or-v1-…"))
                TextField("Model", text: $settings.modelName)
                if settings.envKeyPresent {
                    Text("Using OPENROUTER_API_KEY from the environment.").font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
                }
            } header: {
                Text("OpenRouter")
            } footer: {
                Text("Your key is stored in the macOS Keychain. " +
                     "Documents are sent to the provider only when you ask the assistant something. " +
                     "Without a key, Quire runs in clearly labelled demo mode. " +
                     "Model field accepts any OpenRouter model id, e.g. " +
                     "\"anthropic/claude-sonnet-4.5\" — \"openrouter/auto\" lets OpenRouter pick.")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
            }
            HStack {
                Button("Remove key") {
                    settings.removeKey()
                    model.assistant.reloadProvider()
                }
                .disabled(!settings.hasStoredKey || settings.envKeyPresent)
                Spacer()
                if settings.saved { Text("Saved").font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary) }
                Button("Save") {
                    settings.save()
                    model.assistant.reloadProvider()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .padding(.vertical, Q.Space.m)
    }
}
