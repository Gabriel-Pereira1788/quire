// Ajustes de IA: the engine, the key and the model, in plain cards. No account, nothing hidden.

import AppKit
import QuireAI
import QuireDesignTokens
import QuireSettings
import QuireSync
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppCoordinator
    @StateObject private var settings = SettingsViewModel(settings: SystemAISettings())

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            card { engines }
            card { claudeCode }
            if let sync = model.sync { card { SyncSettingsCard(sync: sync) } }
            if let relay = model.relay { card { RelaySettingsCard(relay: relay) } }
            card { credentials }
            privacy
            actions
        }
        .padding(.horizontal, 28)
        .padding(.vertical, Q.Space.xxl - 4)
        .frame(width: 640)
        .background(Q.Color.surface)
    }

    private var engines: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Motor de IA").font(.system(size: 13, weight: .semibold)).padding(.vertical, 10)
            Hairline(color: Q.Color.border)
            ForEach(settings.engines) { engine in
                Button { choose(engine) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        radio(selected: settings.engine == engine)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(engine.title).font(Q.Font.body).foregroundStyle(Q.Color.textPrimary)
                            Text(summary(engine)).font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(settings.engine == engine ? .isSelected : [])
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, Q.Space.s)
    }

    private var credentials: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Chave de API") {
                SecureField("", text: $settings.apiKeyDraft,
                            prompt: Text(settings.hasStoredKey ? "•••••••• (salva no Keychain)" : "sk-or-v1-…"))
                    .textFieldStyle(.roundedBorder)
            }
            Text(settings.envKeyPresent ? "Usando OPENROUTER_API_KEY do ambiente."
                 : "Fica no Keychain deste Mac. Só é usada no motor “Online com chave própria”.")
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .padding(.leading, 134).padding(.trailing, 14).padding(.bottom, 10)
            Hairline(color: Q.Color.border)
            row("Modelo") { TextField("openrouter/auto", text: $settings.modelName).textFieldStyle(.roundedBorder) }
        }
    }

    private var claudeCode: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Claude Code") {
                TextField("~/.local/bin/claude", text: $settings.claudePathDraft)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("settings.claudePath")
                Menu("Detectar") {
                    let found = settings.detectedClaudePaths
                    if found.isEmpty { Text("Nenhum claude encontrado nos lugares de costume") }
                    ForEach(found, id: \.self) { path in Button(path) { settings.claudePathDraft = path } }
                }
                .fixedSize()
                Button("Escolher…") { pick(directories: false) { settings.claudePathDraft = $0 } }
            }
            Hairline(color: Q.Color.border)
            row("Pasta de config.") {
                TextField("~/.claude (padrão)", text: $settings.claudeConfigDirectoryDraft)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("settings.claudeConfig")
                Button("Escolher…") { pick(directories: true) { settings.claudeConfigDirectoryDraft = $0 } }
            }
            HStack(alignment: .firstTextBaseline, spacing: Q.Space.m) {
                Text("Equivale ao CLAUDE_CONFIG_DIR: escolhe com qual conta o claude responde "
                     + "(ex.: ~/.claude-personal). O Claude só responde; não lê nem altera arquivos.")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Q.Space.m)
                Button("Testar") { Task { await settings.checkClaude() } }
                    .disabled(settings.claudeCheck == .checking)
            }
            .padding(.leading, 134).padding(.trailing, 14).padding(.bottom, 10)
            if let check = settings.claudeCheck { claudeCheck(check) }
        }
    }

    @ViewBuilder private func claudeCheck(_ check: SettingsViewModel.ClaudeCheck) -> some View {
        let (icon, text, color): (String, String, Color) = switch check {
        case .checking: ("hourglass", "Verificando…", Q.Color.textSecondary)
        case .ok(let account): ("checkmark.circle", "Conectado: \(account)", Q.Color.accent)
        case .failed(let reason): ("exclamationmark.triangle", reason, Q.Color.notice)
        }
        Label(text, systemImage: icon)
            .font(Q.Font.caption).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 134).padding(.trailing, 14).padding(.bottom, 10)
    }

    private func pick(directories: Bool, _ choose: (String) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !directories
        panel.canChooseDirectories = directories
        panel.showsHiddenFiles = true
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        choose(url.path.hasPrefix(home) ? "~" + url.path.dropFirst(home.count) : url.path)
    }

    private var privacy: some View {
        HStack(alignment: .top, spacing: Q.Space.m) {
            Image(systemName: "lock").font(.system(size: 13)).padding(.top, 1)
            Text("Seus documentos ficam neste Mac, como arquivos Markdown. Não existe conta. Quando você pede ajuda "
                 + "a uma IA online, só o trecho e o contexto necessários saem daqui, e só para gerar aquela resposta.")
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actions: some View {
        HStack {
            Button("Remover chave") { settings.removeKey(); model.assistant.reloadProvider() }
                .disabled(!settings.hasStoredKey || settings.envKeyPresent)
            Spacer()
            if settings.saved { Text("Salvo").font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary) }
            Button("Salvar") { settings.save(); model.assistant.reloadProvider() }
                .buttonStyle(.qPrimary)
                .keyboardShortcut(.defaultAction)
        }
    }

    private func choose(_ engine: AIEngine) {
        settings.applyEngine(engine)
        model.assistant.reloadProvider()
    }

    private func summary(_ engine: AIEngine) -> String {
        if engine == .onDevice && !settings.onDeviceAvailable { return "Indisponível neste Mac agora." }
        if engine == .claudeCode && settings.claudePathDraft.trimmingCharacters(in: .whitespaces).isEmpty {
            return engine.summary + " Informe o caminho abaixo."
        }
        return engine.summary
    }

    private func radio(selected: Bool) -> some View {
        Circle()
            .strokeBorder(selected ? Q.Color.accent : Q.Color.mark, lineWidth: selected ? 5 : 1)
            .frame(width: 16, height: 16)
            .padding(.top, 1)
    }

    private func row<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(label).font(Q.Font.body).frame(width: 110, alignment: .leading)
            content()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Q.Color.card, in: RoundedRectangle(cornerRadius: Q.Radius.xl))
            .overlay(RoundedRectangle(cornerRadius: Q.Radius.xl).strokeBorder(Q.Color.border))
    }
}
