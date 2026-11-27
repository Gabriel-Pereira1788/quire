// MVVM: engine choice, OpenRouter model and API key. The shared view model owns the rules.

import QuireAI
import QuireSettings
import UIKit

final class SettingsViewController: UITableViewController {
    var onDone: () -> Void = {}

    private enum Section: Int, CaseIterable { case engine, openRouter, key }

    private let settings: SettingsViewModel
    private let modelCell = TextFieldCell(style: .default, reuseIdentifier: nil)
    private let keyCell = TextFieldCell(style: .default, reuseIdentifier: nil)

    init(settings: SettingsViewModel) {
        self.settings = settings
        super.init(style: .insetGrouped)
        title = "Ajustes"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = Theme.Color.surface
        let done = UIAction { [weak self] _ in self?.save() }
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: done)
        modelCell.configure(placeholder: "openrouter/auto", text: settings.modelName, isSecure: false)
        modelCell.textField.accessibilityIdentifier = "settings.model"
        keyCell.configure(placeholder: keyPlaceholder, text: "", isSecure: true)
        keyCell.textField.accessibilityIdentifier = "settings.key"
    }

    private var keyPlaceholder: String {
        if settings.envKeyPresent { return "Usando OPENROUTER_API_KEY" }
        return settings.hasStoredKey ? "•••••••• (salva no Keychain)" : "sk-or-v1-…"
    }

    private func save() {
        settings.modelName = modelCell.textField.text ?? ""
        settings.apiKeyDraft = keyCell.textField.text ?? ""
        settings.save()
        onDone()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .engine: return AIEngine.allCases.count
        case .openRouter: return 1
        case .key: return settings.hasStoredKey ? 2 : 1
        case .none: return 0
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .engine: return "Motor de IA"
        case .openRouter: return "Modelo do OpenRouter"
        case .key: return "Chave de API"
        case .none: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .engine:
            return settings.onDeviceAvailable
                ? nil : "A IA no aparelho (Apple Intelligence) não está disponível neste aparelho."
        case .openRouter:
            return "Qualquer id de modelo do OpenRouter, por exemplo \"anthropic/claude-sonnet-4.5\". "
                + "\"openrouter/auto\" deixa o OpenRouter escolher."
        case .key:
            return "Guardada no Keychain. Os documentos só vão ao provedor quando você pede algo ao assistente. "
                + "Sem chave, o Quire funciona em modo demonstração, claramente identificado."
        case .none:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .openRouter: return modelCell
        case .key where indexPath.row == 0: return keyCell
        case .key: return actionCell(title: "Remover chave salva", destructive: true)
        default: return engineCell(AIEngine.allCases[indexPath.row])
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .engine:
            settings.applyEngine(AIEngine.allCases[indexPath.row])
            tableView.reloadSections([Section.engine.rawValue], with: .none)
        case .key where indexPath.row == 1:
            settings.removeKey()
            keyCell.configure(placeholder: keyPlaceholder, text: "", isSecure: true)
            tableView.reloadSections([Section.key.rawValue], with: .automatic)
        default: break
        }
    }

    private func engineCell(_ engine: AIEngine) -> UITableViewCell {
        let cell = UITableViewCell()
        cell.backgroundColor = Theme.Color.card
        var content = cell.defaultContentConfiguration()
        content.text = engine.title
        content.textProperties.color = Theme.Color.ink
        cell.contentConfiguration = content
        cell.accessoryType = engine == settings.engine ? .checkmark : .none
        cell.tintColor = Theme.Color.accent
        return cell
    }

    private func actionCell(title: String, destructive: Bool) -> UITableViewCell {
        let cell = UITableViewCell()
        cell.backgroundColor = Theme.Color.card
        var content = cell.defaultContentConfiguration()
        content.text = title
        content.textProperties.color = destructive ? Theme.Color.error : Theme.Color.accent
        cell.contentConfiguration = content
        return cell
    }
}
