// The middle column: its header, then the document (or the welcome note when nothing is open).

import QuireDesignTokens
import SwiftUI

struct MainColumn: View {
    @EnvironmentObject private var model: AppCoordinator

    var body: some View {
        VStack(spacing: 0) {
            MainHeader(doc: model.current).id(model.current?.id)
            if let doc = model.current {
                EditorView(doc: doc).id(doc.id)
            } else {
                WelcomeView()
            }
        }
        .background(Q.Color.canvas)
    }
}
