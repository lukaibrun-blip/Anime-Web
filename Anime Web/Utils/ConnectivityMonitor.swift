//
//  ConnectivityMonitor.swift
//  Anime Web
//

import Combine
import Network

final class ConnectivityMonitor: ObservableObject {
    @Published private(set) var isOnline = true
    @Published var reloadOnReconnect = false
    var onReconnected: (() -> Void)?

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "AnimeWeb.ConnectivityMonitor")
    private var wasOffline = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            DispatchQueue.main.async {
                guard let self else { return }
                let reconnected = self.wasOffline && online
                self.wasOffline = !online
                self.isOnline = online
                if reconnected && self.reloadOnReconnect {
                    self.onReconnected?()
                }
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
