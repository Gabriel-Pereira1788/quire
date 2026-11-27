// Builds the window and starts the root coordinator.

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var coordinator: AppCoordinator?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.overrideUserInterfaceStyle = .dark
        let coordinator = AppCoordinator(window: window, environment: AppEnvironment.make())
        coordinator.start()
        self.window = window
        self.coordinator = coordinator
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        coordinator?.flush()
    }
}
