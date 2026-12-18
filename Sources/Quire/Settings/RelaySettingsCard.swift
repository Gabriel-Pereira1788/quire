// Ajustes → iPhone: whether this Mac answers the iPhone's assistant with its Claude Code.

import QuireDesignTokens
import SwiftUI

struct RelaySettingsCard: View {
    @ObservedObject var relay: MacRelay

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("iPhone").font(Q.Font.body).frame(width: 110, alignment: .leading)
                Toggle("Atender o assistente do iPhone", isOn: $relay.enabled)
                    .toggleStyle(.switch)
                    .accessibilityIdentifier("settings.relayEnabled")
                Spacer()
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            Text("Com o Quire aberto aqui, o iPhone usa o Claude Code deste Mac, com o seu plano. "
                 + "O pedido passa cifrado pelo servidor; o login do Claude não sai deste Mac.")
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 134).padding(.trailing, 14)
            Text(relay.statusText)
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .padding(.leading, 134).padding(.trailing, 14).padding(.vertical, 10)
        }
    }
}
