import Foundation
import NetworkExtension
import Tun2SocksKit
import ByeDPIKit

/// Packet Tunnel Provider C0RDPI.
///
/// Внутри расширения поднимается тот же реальный SOCKS5-прокси ByeDPI
/// (нативное C-ядро через ByeDPIKit), а hev-socks5-tunnel (Tun2SocksKit)
/// заворачивает системный TUN-трафик в этот SOCKS5.
///
/// Конфигурация приходит из `NETunnelProviderProtocol.providerConfiguration`,
/// которую формирует приложение (`TunnelConfig`).
final class PacketTunnelProvider: NEPacketTunnelProvider {

    // MARK: - Жизненный цикл туннеля

    override func startTunnel(
        options: [String: NSObject]?,
        completionHandler: @escaping (Error?) -> Void
    ) {
        guard
            let protocolConfiguration = protocolConfiguration as? NETunnelProviderProtocol,
            let configuration = protocolConfiguration.providerConfiguration
        else {
            completionHandler(NSError(
                domain: NEVPNErrorDomain,
                code: NEVPNError.configurationInvalid.rawValue
            ))
            return
        }

        var args = configuration[TunnelKeys.args] as? [String] ?? []
        let port = UInt16(clamping: configuration[TunnelKeys.port] as? Int ?? Int(TunnelKeys.defaultPort))
        let mtu = UInt16(clamping: configuration[TunnelKeys.mtu] as? Int ?? Int(TunnelKeys.defaultMTU))
        let dnsServers = configuration[TunnelKeys.dns] as? [String] ?? ["1.1.1.1", "8.8.8.8"]

        guard !args.isEmpty else {
            completionHandler(NSError(
                domain: NEVPNErrorDomain,
                code: NEVPNError.configurationInvalid.rawValue
            ))
            return
        }

        // В NetworkExtension нельзя привязываться к 127.0.0.1:
        // система отбрасывает пакеты на loopback. На Wi-Fi подставляем
        // реальный адрес en0, иначе слушаем на всех интерфейсах.
        let bindAddress = resolveBindAddress(currentArgs: &args)
        let launchArgs = args

        let tunnelSettings = makeTunnelSettings(
            bindAddress: bindAddress,
            port: port,
            mtu: mtu,
            dnsServers: dnsServers
        )

        let socksConfigYAML = """
        tunnel:
          mtu: \(mtu)

        socks5:
          port: \(port)
          address: \(bindAddress)
          udp: 'udp'

        misc:
          task-stack-size: 24576
          tcp-buffer-size: 4096
          max-session-count: 1200
        """

        let socksConfig = Socks5Tunnel.Config.string(content: socksConfigYAML)

        setTunnelNetworkSettings(tunnelSettings) { [weak self] settingsError in
            if let settingsError {
                completionHandler(settingsError)
                return
            }

            Task(priority: .high) {
                // 1. Реальный ByeDPI SOCKS5-прокси с DPI-стратегией.
                if let startError = await ByeDPI.start(args: launchArgs) {
                    completionHandler(startError)
                    return
                }

                // 2. TUN -> SOCKS5.
                let tunnelCode = await Socks5Tunnel.run(with: socksConfig)

                if tunnelCode == 0 {
                    completionHandler(nil)
                } else {
                    _ = ByeDPI.forceStop()
                    completionHandler(NSError(
                        domain: NEVPNErrorDomain,
                        code: Int(tunnelCode)
                    ))
                }

                _ = self
            }
        }
    }

    override func stopTunnel(
        with reason: NEProviderStopReason,
        completionHandler: @escaping () -> Void
    ) {
        Socks5Tunnel.stopTunnel()

        if ByeDPI.proxyStarted {
            _ = ByeDPI.forceStop()
        }

        completionHandler()
    }

    override func handleAppMessage(
        _ messageData: Data,
        completionHandler: ((Data?) -> Void)?
    ) {
        completionHandler?(messageData)
    }

    // MARK: - Настройки сети

    private func makeTunnelSettings(
        bindAddress: String,
        port: UInt16,
        mtu: UInt16,
        dnsServers: [String]
    ) -> NEPacketTunnelNetworkSettings {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: bindAddress)
        settings.mtu = NSNumber(value: mtu)

        let dns = NEDNSSettings(servers: dnsServers)
        dns.matchDomains = [""]
        settings.dnsSettings = dns

        let ipv4 = NEIPv4Settings(
            addresses: [TunnelKeys.tunAddress],
            subnetMasks: ["255.255.255.0"]
        )
        ipv4.includedRoutes = [NEIPv4Route.default()]

        // Локальные сети и DNS-серверы не заворачиваем в туннель.
        ipv4.excludedRoutes = [
            NEIPv4Route(destinationAddress: "192.168.0.0", subnetMask: "255.255.0.0"),
            NEIPv4Route(destinationAddress: "172.16.0.0", subnetMask: "255.240.0.0"),
            NEIPv4Route(destinationAddress: "10.0.0.0", subnetMask: "255.0.0.0"),
            NEIPv4Route(destinationAddress: "100.64.0.0", subnetMask: "255.192.0.0"),

            NEIPv4Route(destinationAddress: "8.8.8.8", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "8.8.4.4", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "1.1.1.1", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "1.0.0.1", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "9.9.9.9", subnetMask: "255.255.255.255"),
            NEIPv4Route(destinationAddress: "149.112.112.112", subnetMask: "255.255.255.255"),
        ]

        if bindAddress != "0.0.0.0" {
            ipv4.excludedRoutes?.append(
                NEIPv4Route(destinationAddress: bindAddress, subnetMask: "255.255.255.255")
            )
        }

        settings.ipv4Settings = ipv4
        return settings
    }

    // MARK: - Адрес привязки

    /// Если в аргументах `-i` указан loopback — заменяет его на адрес en0
    /// (Wi-Fi), либо на 0.0.0.0. Возвращает итоговый адрес SOCKS5.
    @discardableResult
    private func resolveBindAddress(currentArgs args: inout [String]) -> String {
        var requestedIP = "127.0.0.1"

        if args.count >= 2, args[0] == "-i" {
            requestedIP = args[1]
        }

        let loopback: Set<String> = ["127.0.0.1", "::1", "0.0.0.0", "::"]

        guard loopback.contains(requestedIP) else {
            return requestedIP
        }

        let resolved = localWiFiIPv4Address() ?? "0.0.0.0"

        if args.count >= 2, args[0] == "-i" {
            args[1] = resolved
        } else {
            args.insert(contentsOf: ["-i", resolved], at: 0)
        }

        return resolved
    }

    /// IPv4-адрес интерфейса en0 (Wi-Fi).
    private func localWiFiIPv4Address() -> String? {
        var address: String?

        var interfaceAddresses: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaceAddresses) == 0, let first = interfaceAddresses else {
            return nil
        }

        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = pointer.pointee
            guard interface.ifa_addr.pointee.sa_family == UInt8(AF_INET) else { continue }

            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en") else { continue }

            var hostName = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(
                interface.ifa_addr,
                socklen_t(interface.ifa_addr.pointee.sa_len),
                &hostName,
                socklen_t(hostName.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            address = String(cString: hostName)

            if name == "en0" { break }
        }

        freeifaddrs(interfaceAddresses)
        return address
    }
}
