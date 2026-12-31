import SwiftUI
import NetworkExtension
import SwByeDPI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var connection: ConnectionModel

    var body: some View {
        NavigationStack {
            Form {
                connectionSection
                proxySection
                tunnelSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Настройки")
            .contentMargins(.bottom, 104, for: .scrollContent)
        }
    }

    // MARK: - Подключение

    private var connectionSection: some View {
        Section("Подключение") {
            HStack {
                Text("Режим")
                Spacer()
                Text(settings.mode.title)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Text("Статус")
                Spacer()
                Text(connection.statusTitle)
                    .foregroundStyle(connection.statusColor)
            }

            HStack {
                Text("Порт SOCKS5")
                Spacer()
                Stepper(value: $settings.listenPort, in: 1024...65000, step: 10) {
                    Text("\(settings.listenPort)")
                        .font(.system(.body, design: .monospaced))
                        .frame(minWidth: 64, alignment: .trailing)
                }
            }

            HStack {
                Text("Адрес привязки")
                Spacer()
                TextField("127.0.0.1", text: $settings.listenIP)
                    .font(.system(.body, design: .monospaced))
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(maxWidth: 180)
            }
        }
    }

    // MARK: - Параметры ByeDPI

    private var proxySection: some View {
        Section {
            HStack {
                Text("Буфер, байт")
                Spacer()
                Stepper(value: $settings.bufferSize, in: 4096...65536, step: 4096) {
                    Text("\(settings.bufferSize)")
                        .font(.system(.body, design: .monospaced))
                        .frame(minWidth: 72, alignment: .trailing)
                }
            }

            HStack {
                Text("Макс. соединений")
                Spacer()
                Stepper(value: $settings.maxConnections, in: 64...2048, step: 64) {
                    Text("\(settings.maxConnections)")
                        .font(.system(.body, design: .monospaced))
                        .frame(minWidth: 56, alignment: .trailing)
                }
            }

            Toggle("Ограничить резолв доменов (-N)", isOn: $settings.noDomain)
            Toggle("Отключить UDP-ассоциации (-U)", isOn: $settings.noUDP)

            Toggle("Задать TTL (-g)", isOn: $settings.ttlEnabled)
            if settings.ttlEnabled {
                HStack {
                    Text("TTL")
                    Spacer()
                    Stepper(value: $settings.ttl, in: 1...128) {
                        Text("\(settings.ttl)")
                            .font(.system(.body, design: .monospaced))
                            .frame(minWidth: 40, alignment: .trailing)
                    }
                }
            }
        } header: {
            Text("Параметры ядра ByeDPI")
        } footer: {
            Text("Эти значения передаются в нативное C-ядро через SwByeDPI. Несовместимые с iOS флаги библиотека отфильтровывает автоматически.")
        }
    }

    // MARK: - Туннель

    private var tunnelSection: some View {
        Section {
            HStack {
                Text("MTU туннеля")
                Spacer()
                Stepper(value: $settings.mtu, in: 1280...1500, step: 20) {
                    Text("\(settings.mtu)")
                        .font(.system(.body, design: .monospaced))
                        .frame(minWidth: 56, alignment: .trailing)
                }
            }

            HStack(alignment: .top) {
                Text("DNS-серверы")
                Spacer()
                TextField("1.1.1.1, 8.8.8.8", text: $settings.dnsServers, axis: .vertical)
                    .font(.system(.footnote, design: .monospaced))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1...3)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(maxWidth: 200)
            }

            HStack {
                Text("Network Extension")
                Spacer()
                Text(connection.vpnStatus.displayName)
                    .foregroundStyle(.secondary)
            }

            Text("Bundle ID туннеля: \(TunnelController.providerBundleIdentifier)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
        } header: {
            Text("VPN-туннель")
        } footer: {
            Text("Системный VPN-режим использует Packet Tunnel Provider и требует платный Apple Developer с entitlement NetworkExtension. При бесплатной подписи используйте режим SOCKS-прокси.")
        }
    }

    // MARK: - О приложении

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Версия C0RDPI")
                Spacer()
                Text(Self.appVersion)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Text("Ядро ByeDPI")
                Spacer()
                Text(ByeDPI.versionCode)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Link(destination: URL(string: "https://github.com/mIwr/SwByeDPI")!) {
                Label("SwByeDPI (обёртка)", systemImage: "link")
            }

            Link(destination: URL(string: "https://github.com/hufrea/byedpi")!) {
                Label("byedpi (ядро)", systemImage: "link")
            }

            Link(destination: URL(string: "https://github.com/mIwr/SwByeDPI/tree/master/Example")!) {
                Label("Пример VPN-интеграции", systemImage: "link")
            }
        } header: {
            Text("О приложении")
        } footer: {
            Text("C0RDPI не ведёт логирование трафика и не отправляет данные на сторонние серверы. SOCKS5-прокси работает только на устройстве.")
        }
    }

    private static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppSettings())
        .environmentObject(ConnectionModel())
}
