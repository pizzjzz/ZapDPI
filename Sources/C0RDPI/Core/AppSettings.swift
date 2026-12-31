import Foundation
import Combine
import SwiftUI
import SwByeDPI

/// Режим работы обхода.
///
/// - `proxy`: локальный SOCKS5-прокси ByeDPI внутри приложения.
///   Работает без платного Apple Developer, пока приложение активно.
/// - `vpn`: системный Packet Tunnel (`C0RDPITunnel`), внутри которого
///   поднимается тот же ByeDPI + Tun2Socks. Требует NetworkExtension entitlement.
enum ConnectionMode: String, CaseIterable, Identifiable {
    case proxy
    case vpn

    var id: String { rawValue }

    var title: String {
        switch self {
        case .proxy: return "SOCKS-прокси"
        case .vpn: return "VPN-туннель"
        }
    }

    var shortTitle: String {
        switch self {
        case .proxy: return "Прокси"
        case .vpn: return "VPN"
        }
    }
}

/// Все настройки C0RDPI. Хранятся в `Application Support/C0RDPI/settings.json`.
///
/// Аргументы запуска ядра не хранятся как есть — они каждый раз собираются
/// через публичный API SwByeDPI (`SBDStrategy` → `SBDConfig.args`),
/// поэтому несовместимые с iOS флаги отфильтровывает сама библиотека.
final class AppSettings: ObservableObject {

    // MARK: - Публикуемые параметры

    @Published var mode: ConnectionMode { didSet { save() } }

    @Published var listenIP: String { didSet { save() } }
    @Published var listenPort: Int { didSet { save() } }
    @Published var bufferSize: Int { didSet { save() } }
    @Published var maxConnections: Int { didSet { save() } }

    @Published var ttlEnabled: Bool { didSet { save() } }
    @Published var ttl: Int { didSet { save() } }

    @Published var noDomain: Bool { didSet { save() } }
    @Published var noUDP: Bool { didSet { save() } }

    @Published var mtu: Int { didSet { save() } }
    @Published var dnsServers: String { didSet { save() } }

    /// Выбранная встроенная стратегия. Храним именно командную строку,
    /// потому что `SBDStrategy.id` — это hashValue, который меняется между запусками.
    @Published var selectedStrategyLine: String { didSet { save() } }

    @Published var useCustomStrategy: Bool { didSet { save() } }
    @Published var customCommandLine: String { didSet { save() } }

    /// Домены, для которых применяется стратегия (`--hosts`).
    /// Разделители: запятая, пробел, перевод строки, точка с запятой.
    @Published var bypassDomains: String { didSet { save() } }

    // MARK: - Константы

    static let defaultListenIP = SBDConfig.defaultListenIP
    static let defaultListenPort = Int(SBDConfig.defaultListenPort)
    static let defaultBufferSize = Int(SBDConfig.defaultBufSize)
    static let defaultMaxConnections = Int(SBDConfig.defaultMaxConn)
    static let defaultMTU = 1500
    static let defaultDNS = "1.1.1.1, 8.8.8.8"

    /// Встроенные стратегии из SwByeDPI (сгенерированы из Assets библиотеки).
    static let builtInStrategies: [SBDStrategy] = {
        Array(BuiltInDPIeStrategies.strategiesList.strategies)
            .sorted { $0.cmdArgsLine < $1.cmdArgsLine }
    }()

    static let defaultStrategyLine: String =
        builtInStrategies.first?.cmdArgsLine
        ?? "--disorder 1 --auto=torst --tlsrec 1+s"

    // MARK: - Хранилище

    private let storeURL: URL

    init() {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]
        let directory = support.appendingPathComponent("C0RDPI", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        storeURL = directory.appendingPathComponent("settings.json")

        // Значения по умолчанию.
        mode = .proxy
        listenIP = AppSettings.defaultListenIP
        listenPort = AppSettings.defaultListenPort
        bufferSize = AppSettings.defaultBufferSize
        maxConnections = AppSettings.defaultMaxConnections
        ttlEnabled = false
        ttl = 64
        noDomain = false
        noUDP = false
        mtu = AppSettings.defaultMTU
        dnsServers = AppSettings.defaultDNS
        selectedStrategyLine = AppSettings.defaultStrategyLine
        useCustomStrategy = false
        customCommandLine = ""
        bypassDomains = ""

        // Поверх — сохранённые значения.
        if let data = try? Data(contentsOf: storeURL),
           let saved = try? JSONDecoder().decode(PersistedSettings.self, from: data) {
            apply(saved)
        }
    }

    // MARK: - Стратегия и аргументы

    /// Стратегия до применения доменного фильтра.
    var baseStrategy: SBDStrategy {
        if useCustomStrategy {
            let line = customCommandLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty {
                return SBDStrategy(cmdLine: line)
            }
        }

        if let match = AppSettings.builtInStrategies.first(where: {
            $0.cmdArgsLine == selectedStrategyLine
        }) {
            return match
        }

        return AppSettings.builtInStrategies.first
            ?? SBDStrategy(cmdLine: AppSettings.defaultStrategyLine)
    }

    /// Домены из текстового поля, нормализованные к нижнему регистру.
    var parsedDomains: Set<String> {
        let separators = CharacterSet(charactersIn: ",\n\r\t ;")
        let items = bypassDomains
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        return Set(items)
    }

    /// Итоговая стратегия с применённым `--hosts` через библиотечный генератор.
    var activeStrategy: SBDStrategy {
        let domains = parsedDomains
        guard !domains.isEmpty else { return baseStrategy }
        return baseStrategy.generateWithAppliedDomains(domains)
    }

    /// Полные аргументы для `ByeDPI.start(args:)` — включая `-i/-p/-b/-c`.
    func launchArguments() -> [String] {
        let config = activeStrategy.generateConfig(
            listenIP: listenIP,
            listenPort: UInt16(clamping: listenPort),
            bufSize: UInt32(clamping: bufferSize),
            maxConn: UInt16(clamping: maxConnections),
            ttl: ttlEnabled ? UInt8(clamping: ttl) : nil,
            noDomain: noDomain,
            noUDP: noUDP,
            logLevel: nil
        )
        return config.args
    }

    /// DNS-серверы для туннеля.
    var dnsServerList: [String] {
        let separators = CharacterSet(charactersIn: ",\n\r\t ;")
        let list = dnsServers
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return list.isEmpty ? ["1.1.1.1", "8.8.8.8"] : list
    }

    /// Адрес SOCKS5-прокси для отображения и проверки.
    var socksHostForProbe: String {
        listenIP == "0.0.0.0" ? "127.0.0.1" : listenIP
    }

    // MARK: - Сохранение

    private func apply(_ saved: PersistedSettings) {
        if let raw = saved.mode, let value = ConnectionMode(rawValue: raw) { mode = value }
        if let value = saved.listenIP { listenIP = value }
        if let value = saved.listenPort { listenPort = value }
        if let value = saved.bufferSize { bufferSize = value }
        if let value = saved.maxConnections { maxConnections = value }
        if let value = saved.ttlEnabled { ttlEnabled = value }
        if let value = saved.ttl { ttl = value }
        if let value = saved.noDomain { noDomain = value }
        if let value = saved.noUDP { noUDP = value }
        if let value = saved.mtu { mtu = value }
        if let value = saved.dnsServers { dnsServers = value }
        if let value = saved.selectedStrategyLine { selectedStrategyLine = value }
        if let value = saved.useCustomStrategy { useCustomStrategy = value }
        if let value = saved.customCommandLine { customCommandLine = value }
        if let value = saved.bypassDomains { bypassDomains = value }
    }

    private func save() {
        let payload = PersistedSettings(
            mode: mode.rawValue,
            listenIP: listenIP,
            listenPort: listenPort,
            bufferSize: bufferSize,
            maxConnections: maxConnections,
            ttlEnabled: ttlEnabled,
            ttl: ttl,
            noDomain: noDomain,
            noUDP: noUDP,
            mtu: mtu,
            dnsServers: dnsServers,
            selectedStrategyLine: selectedStrategyLine,
            useCustomStrategy: useCustomStrategy,
            customCommandLine: customCommandLine,
            bypassDomains: bypassDomains
        )

        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: storeURL, options: .atomic)
    }

    private struct PersistedSettings: Codable {
        var mode: String?
        var listenIP: String?
        var listenPort: Int?
        var bufferSize: Int?
        var maxConnections: Int?
        var ttlEnabled: Bool?
        var ttl: Int?
        var noDomain: Bool?
        var noUDP: Bool?
        var mtu: Int?
        var dnsServers: String?
        var selectedStrategyLine: String?
        var useCustomStrategy: Bool?
        var customCommandLine: String?
        var bypassDomains: String?
    }
}
