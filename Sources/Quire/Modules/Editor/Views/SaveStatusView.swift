// "Salvo", "Salvando…" or a retry, quiet unless something went wrong.

import QuireDesignTokens
import QuireDomain
import SwiftUI

struct SaveStatusView: View {
    let state: SaveState
    var retry: () -> Void

    var body: some View {
        switch state {
        case .saved:
            Text("Salvo").font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
        case .saving:
            Text("Salvando…").font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
        case .failed(let message):
            Button(action: retry) {
                Label("Não foi possível salvar — tentar de novo", systemImage: "exclamationmark.circle")
                    .font(Q.Font.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Q.Color.dangerText)
            .help(message)
        }
    }
}
