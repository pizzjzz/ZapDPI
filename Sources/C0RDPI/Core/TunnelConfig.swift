import Foundation

/// Ключи `providerConfiguration` NETunnelProviderProtocol.
/// Должны совпадать с `TunnelKeys` в таргете `C0RDPITunnel`.
enum TunnelConfig {
    static let argsKey = "c0rdpi.args"
    static let portKey = "c0rdpi.port"
    static let mtuKey = "c0rdpi.mtu"
    static let dnsKey = "c0rdpi.dns"

    static func configuration(from settings: AppSettings) -> [String: Any] {
        [
            argsKey: settings.launchArguments(),
            portKey: settings.listenPort,
            mtuKey: settings.mtu,
            dnsKey: settings.dnsServerList,
        ]
    }
}
