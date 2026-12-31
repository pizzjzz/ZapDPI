import Foundation
import NetworkExtension

/// Управление системным Packet Tunnel Provider (`C0RDPITunnel`).
///
/// Это настоящий API NetworkExtension: `NETunnelProviderManager` сохраняет
/// конфигурацию в настройки VPN и запускает зарегистрированное расширение.
/// Для работы на устройстве нужен entitlement `packet-tunnel-provider`
/// (платный Apple Developer). Без него `saveToPreferences`/`startVPNTunnel`
/// вернут ошибку — она пробрасывается в `lastError`, а не скрывается.
final class TunnelController: NSObject, ObservableObject {

    @Published var status: NEVPNStatus = .invalid
    @Published var lastError: String?

    /// Bundle ID расширения. Совпадает с `bundleID` расширения в xtool/Xcode.
    /// Вычисляется от bundle ID приложения, чтобы пережить префикс xtool
    /// (`XTL-XXXX.com.c0rdpi` → `XTL-XXXX.com.c0rdpi.tun`).
    static var providerBundleIdentifier: String {
        (Bundle.main.bundleIdentifier ?? "com.c0rdpi") + ".tun"
    }

    private var manager: NETunnelProviderManager?
    private var statusObserver: NSObjectProtocol?

    override init() {
        super.init()

        statusObserver = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let manager = notification.object as? NETunnelProviderManager else { return }
            self?.status = manager.connection.status
        }

        loadManager()
    }

    deinit {
        if let statusObserver {
            NotificationCenter.default.removeObserver(statusObserver)
        }
    }

    // MARK: - Публичное API

    func connect(settings: AppSettings) {
        lastError = nil

        if let manager {
            configureAndStart(manager, settings: settings)
            return
        }

        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            DispatchQueue.main.async {
                guard let self else { return }

                if let error {
                    self.fail(error)
                    return
                }

                let manager = managers?.first ?? NETunnelProviderManager()
                self.manager = manager
                self.status = manager.connection.status
                self.configureAndStart(manager, settings: settings)
            }
        }
    }

    func disconnect() {
        manager?.connection.stopVPNTunnel()
    }

    // MARK: - Настройка и запуск

    private func loadManager() {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            DispatchQueue.main.async {
                guard let self else { return }

                if let error {
                    self.lastError = error.localizedDescription
                    return
                }

                let manager = managers?.first
                self.manager = manager
                self.status = manager?.connection.status ?? .invalid
            }
        }
    }

    private func configureAndStart(_ manager: NETunnelProviderManager, settings: AppSettings) {
        manager.loadFromPreferences { [weak self] loadError in
            if let loadError {
                self?.fail(loadError)
                return
            }

            let protocolConfiguration = NETunnelProviderProtocol()
            protocolConfiguration.providerBundleIdentifier = Self.providerBundleIdentifier
            protocolConfiguration.serverAddress = settings.listenIP
            protocolConfiguration.providerConfiguration = TunnelConfig.configuration(from: settings)

            if #available(iOS 14.2, *) {
                protocolConfiguration.excludeLocalNetworks = true
            }

            manager.protocolConfiguration = protocolConfiguration
            manager.isEnabled = true

            manager.saveToPreferences { [weak self] saveError in
                if let saveError {
                    self?.fail(saveError)
                    return
                }

                // После первого сохранения конфигурацию нужно перезагрузить.
                manager.loadFromPreferences { reloadError in
                    if let reloadError {
                        self?.fail(reloadError)
                        return
                    }

                    do {
                        try manager.connection.startVPNTunnel(options: nil)
                        DispatchQueue.main.async {
                            self?.status = manager.connection.status
                        }
                    } catch {
                        self?.fail(error)
                    }
                }
            }
        }
    }

    private func fail(_ error: Error) {
        DispatchQueue.main.async {
            self.lastError = error.localizedDescription
            self.status = .disconnected
        }
    }
}

extension NEVPNStatus {
    var displayName: String {
        switch self {
        case .invalid: return "Не настроен"
        case .disconnected: return "Отключён"
        case .connecting: return "Подключение…"
        case .connected: return "Подключён"
        case .reasserting: return "Переподключение…"
        case .disconnecting: return "Отключение…"
        @unknown default: return "Неизвестно"
        }
    }
}
