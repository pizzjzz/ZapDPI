import Foundation

/// Ключи providerConfiguration. Должны совпадать с `TunnelConfig` в приложении.
enum TunnelKeys {
    static let args = "c0rdpi.args"
    static let port = "c0rdpi.port"
    static let mtu = "c0rdpi.mtu"
    static let dns = "c0rdpi.dns"

    static let defaultPort: UInt16 = 10800
    static let defaultMTU: UInt16 = 1500
    static let tunAddress = "10.0.0.1"
}
