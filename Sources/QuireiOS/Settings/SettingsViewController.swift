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
        title = "Settings"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = Theme.Color.canvas
        let done = UIAction { [weak self] _ in self?.save() }
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: done)
        modelCell.configure(placeholder: "openrouter/auto", text: settings.modelName, isSecure: false)
        modelCell.textField.accessibilityIdentifier = "settings.model"
        keyCell.configure(placeholder: keyPlaceholder, text: "", isSecure: true)
        keyCell.textField.accessibilityIdentifier = "settings.key"
    }

    private var keyPlaceholder: String {
        if settings.envKeyPresent { return "Using OPENROUTER_API_KEY" }
        return settings.hasStoredKey ? "•••••••• (saved in Keychain)" : "sk-or-v1-…"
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
        case .engine: return "AI engine"
        case .openRouter: return "OpenRouter model"
        case .key: return "API key"
        case .none: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .engine:
            return settings.onDeviceAvailable ? nil : "On-device (Apple Intelligence) isn’t available on this device."
        case .openRouter:
            return "Any OpenRouter model id, e.g. \"anthropic/claude-sonnet-4.5\". "
                + "\"openrouter/auto\" lets OpenRouter pick."
        case .key:
            return "Stored in the Keychain. Documents are sent to the provider only when you ask the assistant "
                + "something. Without a key, Quire runs in clearly labelled demo mode."
        case .none:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .openRouter: return modelCell
        case .key where indexPath.row == 0: return keyCell
        case .key: return actionCell(title: "Remove saved key", destructive: true)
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
        cell.backgroundColor = Theme.Color.raised
        var content = cell.defaultContentConfiguration()
        content.text = engine.title
        content.textProperties.color = Theme.Color.textPrimary
        cell.contentConfiguration = content
        cell.accessoryType = engine == settings.engine ? .checkmark : .none
        cell.tintColor = Theme.Color.accent
        return cell
    }

    private func actionCell(title: String, destructive: Bool) -> UITableViewCell {
        let cell = UITableViewCell()
        cell.backgroundColor = Theme.Color.raised
        var content = cell.defaultContentConfiguration()
        content.text = title
        content.textProperties.color = destructive ? Theme.Color.danger : Theme.Color.accentText
        cell.contentConfiguration = content
        return cell
    }
}
