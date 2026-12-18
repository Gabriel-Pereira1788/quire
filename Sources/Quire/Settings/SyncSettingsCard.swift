// Ajustes → Sincronização: one switch and what happened last. The server ships in the build.
// No login: the account comes from the iCloud the Mac is signed in to.

import QuireDesignTokens
import QuireSync
import SwiftUI

struct SyncSettingsCard: View {
    @ObservedObject var sync: SyncController

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text("Sincronização").font(Q.Font.body).frame(width: 110, alignment: .leading)
                Toggle("Sincronizar com o iPhone", isOn: Binding(get: { sync.enabled },
                                                               set: { sync.enabled = $0; sync.apply() }))
                    .toggleStyle(.switch)
                    .accessibilityIdentifier("settings.syncEnabled")
                Spacer()
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            HStack(alignment: .firstTextBaseline) {
                Text("Usa a conta do iCloud deste Mac — a mesma do iPhone. Sem login. "
                     + "Antes da primeira sincronização, uma cópia da biblioteca vai para Backups.")
                    .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Q.Space.m)
                Button("Sincronizar agora") { sync.syncNow() }.disabled(!sync.enabled)
            }
            .padding(.leading, 134).padding(.trailing, 14)
            Text(sync.statusText)
                .font(Q.Font.caption).foregroundStyle(Q.Color.textSecondary)
                .padding(.leading, 134).padding(.trailing, 14).padding(.vertical, 10)
        }
    }
}
