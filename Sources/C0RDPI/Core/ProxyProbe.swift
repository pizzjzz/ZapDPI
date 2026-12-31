import Foundation
import SwByeDPI

/// Результат реальной проверки прокси-запроса через SOCKS5 ByeDPI.
struct ProxyProbeResult: Equatable {
    let success: Bool
    let statusCode: Int?
    let elapsed: TimeInterval
    let message: String
}

/// Проверка обхода: выполняет HTTP-запрос через локальный SOCKS5-прокси,
/// поднятый ядром ByeDPI. Использует фабрику сессий из SwByeDPI.
enum ProxyProbe {

    static let defaultTestURL = URL(string: "https://www.gstatic.com/generate_204")!

    static func run(
        host: String,
        port: Int,
        testURL: URL = ProxyProbe.defaultTestURL,
        timeout: UInt16 = 8
    ) async -> ProxyProbeResult {
        let session = SBDURLSessionUtil.initSocksProxySession(
            addr: host,
            port: UInt16(clamping: port),
            timeoutIntervalForResourceInS: timeout,
            ephemeral: true
        )

        let start = Date()
        do {
            let (_, response) = try await session.data(from: testURL)
            let elapsed = Date().timeIntervalSince(start)
            let http = response as? HTTPURLResponse
            let code = http?.statusCode

            // Любой HTTP-ответ означает, что TLS/HTTP-сессия прошла через прокси
            // и DPI не оборвал соединение.
            return ProxyProbeResult(
                success: true,
                statusCode: code,
                elapsed: elapsed,
                message: code.map { "HTTP \($0) за \(String(format: "%.2f", elapsed)) с" }
                    ?? "Соединение установлено за \(String(format: "%.2f", elapsed)) с"
            )
        } catch {
            let elapsed = Date().timeIntervalSince(start)
            return ProxyProbeResult(
                success: false,
                statusCode: nil,
                elapsed: elapsed,
                message: error.localizedDescription
            )
        }
    }
}
