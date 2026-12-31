import Foundation
import Combine
import SwiftUI
import SwByeDPI
import NetworkExtension

/// Фаза подключения к обходу.
enum ConnectionPhase: Equatable {
    case disconnected
    case connecting
    case connected
    case disconnecting
    case error
}

/// Единая модель подключения: прокси-режим (реальный ByeDPI в процессе)
/// или VPN-режим (реальный NetworkExtension туннель).
@MainActor
final class ConnectionModel: ObservableObject {

    @Published var phase: ConnectionPhase = .disconnected
    @Published var errorMessage: String?
    @Published private(set) var proxyRunning = false
    @Published private(set) var vpnStatus: NEVPNStatus = .invalid

    let tunnel = TunnelController()

    private var cancellables = Set<AnyCancellable>()

    init() {
        tunnel.$status
            .receive(on: RunLoop.main)
            .sink { [weak self] status in
                self?.handleVPNStatus(status)
            }
            .store(in: &cancellables)

        tunnel.$lastError
            .receive(on: RunLoop.main)
            .sink { [weak self] message in
                guard let self, let message else { return }
                self.errorMessage = message
                if self.phase == .connecting {
                    self.phase = .error
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Состояние для UI

    var isBusy: Bool {
        phase == .connecting || phase == .disconnecting
    }

    var isConnected: Bool {
        phase == .connected
    }

    var statusTitle: String {
        switch phase {
        case .disconnected: return "Отключено"
        case .connecting: return "Подключение…"
        case .connected: return "Активен"
        case .disconnecting: return "Отключение…"
        case .error: return "Ошибка"
        }
    }

    var statusColor: Color {
        switch phase {
        case .connected: return .green
        case .connecting, .disconnecting: return .orange
        case .error: return .red
        case .disconnected: return .secondary
        }
    }

    // MARK: - Управление

    func connect(settings: AppSettings) {
        errorMessage = nil

        switch settings.mode {
        case .proxy:
            startProxy(settings)
        case .vpn:
            phase = .connecting
            tunnel.connect(settings: settings)
        }
    }

    /// Останавливает текущий режим. Режим передаётся явно, потому что
    /// в момент переключения пикера `settings.mode` уже может быть новым.
    func disconnect(mode: ConnectionMode) {
        errorMessage = nil

        switch mode {
        case .proxy:
            stopProxy()
        case .vpn:
            phase = .disconnecting
            tunnel.disconnect()
        }
    }

    // MARK: - SOCKS5-прокси ByeDPI

    private func startProxy(_ settings: AppSettings) {
        phase = .connecting

        let args = settings.launchArguments()

        Task { [weak self] in
            // Асинхронный API библиотеки сам ждёт ~1 c после старта потока.
            let startError = await ByeDPI.start(args: args)

            // Даём C-ядру время на bind сокета.
            try? await Task.sleep(nanoseconds: 500_000_000)

            let running = ByeDPI.proxyStarted

            await MainActor.run {
                guard let self else { return }

                if let startError {
                    self.proxyRunning = false
                    self.phase = .error
                    self.errorMessage = startError.errorDescription
                    return
                }

                if running {
                    self.proxyRunning = true
                    self.phase = .connected
                } else {
                    self.proxyRunning = false
                    self.phase = .error
                    self.errorMessage = "Ядро ByeDPI не открыло SOCKS5-порт. Проверьте аргументы стратегии и выбранный порт."
                }
            }
        }
    }

    private func stopProxy() {
        phase = .disconnecting

        // Штатная остановка через fake SOCKS Hello + закрытие server_fd.
        _ = ByeDPI.stop()

        // Если порт ещё занят — жёстко закрываем слушающий сокет.
        if ByeDPI.proxyStarted {
            _ = ByeDPI.forceStop()
        }

        proxyRunning = ByeDPI.proxyStarted
        phase = .disconnected
    }

    // MARK: - Статус VPN

    private func handleVPNStatus(_ status: NEVPNStatus) {
        vpnStatus = status

        switch status {
        case .connected:
            phase = .connected
        case .connecting, .reasserting:
            if phase != .connected {
                phase = .connecting
            }
        case .disconnecting:
            phase = .disconnecting
        case .disconnected, .invalid:
            if phase == .connecting {
                phase = (errorMessage != nil) ? .error : .disconnected
            } else if phase == .disconnecting {
                phase = .disconnected
            }
        @unknown default:
            break
        }
    }
}
