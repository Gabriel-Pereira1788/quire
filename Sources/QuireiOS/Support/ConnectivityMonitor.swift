// Tells the UI whether the network is reachable, so it can explain why an online AI is not answering.

import Network

@MainActor
final class ConnectivityMonitor {
    var onChange: () -> Void = {}
    private(set) var isOnline = true

    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.update(online) }
        }
        monitor.start(queue: DispatchQueue(label: "quire.connectivity"))
    }

    deinit { monitor.cancel() }

    private func update(_ online: Bool) {
        guard online != isOnline else { return }
        isOnline = online
        onChange()
    }
}
