import Foundation
@preconcurrency import Tun2SocksKit

/// Асинхронный запуск hev-socks5-tunnel в отдельном потоке.
/// Повторяет интеграцию из официального примера SwByeDPI.
extension Socks5Tunnel {

    private static var tunnelThread: Thread?

    static func run(with config: Socks5Tunnel.Config) async -> Int32 {
        var resultCode: Int32 = 0

        let thread = Thread {
            let code = Socks5Tunnel.run(withConfig: config)
            if code != 0 {
                resultCode = code
            }
        }
        thread.name = "C0RDPI-Tun2Socks"
        tunnelThread = thread
        thread.start()

        // Даём туннелю время подняться и вернуть ошибку конфигурации, если она есть.
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        return resultCode
    }

    static func stopTunnel() {
        tunnelThread?.cancel()
        tunnelThread = nil
        Socks5Tunnel.quit()
    }
}
