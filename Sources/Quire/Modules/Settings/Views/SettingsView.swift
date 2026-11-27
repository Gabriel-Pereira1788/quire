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
                Picker("Motor", selection: $settings.engine) {
                    ForEach(AIEngine.allCases) { engine in
                        Text(engine.title).tag(engine)
                    }
                }
                .onChange(of: settings.engine) {
                    settings.applyEngine(settings.engine)
                    model.assistant.reloadProvider()
                }
                if !settings.onDeviceAvailable {
                    Text("A IA no aparelho (Apple Intelligence) não está disponível neste Mac agora.")
                        .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
                }
            } header: {
                Text("Motor de IA")
            } footer: {
                Text("O automático prefere o OpenRouter quando há chave, depois a IA no aparelho "
                         + "e, por fim, o modo demonstração.")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
            }
            Section {
                SecureField("API key", text: $settings.apiKeyDraft,
                            prompt: Text(settings.hasStoredKey ? "•••••••• (saved in Keychain)" : "sk-or-v1-…"))
                TextField("Modelo", text: $settings.modelName)
                if settings.envKeyPresent {
                    Text("Usando OPENROUTER_API_KEY do ambiente.")
                        .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
                }
            } header: {
                Text("OpenRouter")
            } footer: {
                Text("Sua chave fica no Keychain do macOS. " +
                     "Os documentos só vão ao provedor quando você pede algo ao assistente. " +
                     "Sem chave, o Quire funciona em modo demonstração, claramente identificado. " +
                     "O campo aceita qualquer id de modelo do OpenRouter, por exemplo " +
                     "\"anthropic/claude-sonnet-4.5\" — \"openrouter/auto\" deixa o OpenRouter escolher.")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary)
            }
            HStack {
                Button("Remover chave") {
                    settings.removeKey()
                    model.assistant.reloadProvider()
                }
                .disabled(!settings.hasStoredKey || settings.envKeyPresent)
                Spacer()
                if settings.saved { Text("Salvo").font(Q.Font.caption).foregroundStyle(Q.Color.textTertiary) }
                Button("Salvar") {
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
