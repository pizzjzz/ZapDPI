import SwiftUI
import UIKit
import NetworkExtension

struct HomeView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var connection: ConnectionModel

    let onOpenStrategies: () -> Void

    @State private var probeResult: ProxyProbeResult?
    @State private var isProbing = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                heroCard
                modeCard
                addressCard
                strategyCard
                if settings.mode == .proxy {
                    probeCard
                }
                if settings.mode == .vpn {
                    vpnNoticeCard
                }
                if let error = connection.errorMessage {
                    errorCard(error)
                }
                Spacer(minLength: 24)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("C0RDPI")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                Text("Обход DPI на ядре ByeDPI")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.tint)
        }
    }

    // MARK: - Главная кнопка

    private var heroCard: some View {
        VStack(spacing: 18) {
            Button {
                toggleConnection()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: buttonColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 148, height: 148)
                        .overlay(
                            Circle()
                                .stroke(.white.opacity(0.25), lineWidth: 1.5)
                        )
                        .shadow(color: buttonColors.first?.opacity(0.45) ?? .clear,
                                radius: 24, x: 0, y: 12)

                    if connection.isBusy {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(1.6)
                    } else {
                        Image(systemName: connection.isConnected ? "stop.fill" : "power")
                            .font(.system(size: 52, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(connection.isBusy)
            .scaleEffect(connection.isBusy ? 0.96 : 1)
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: connection.phase)

            VStack(spacing: 4) {
                Text(connection.statusTitle)
                    .font(.title3.weight(.bold))
                Text(statusSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .background(cardBackground)
    }

    private var buttonColors: [Color] {
        if connection.isConnected {
            return [Color(red: 0.92, green: 0.27, blue: 0.27), Color(red: 0.75, green: 0.16, blue: 0.18)]
        }
        return [Color.accentColor, Color.accentColor.opacity(0.72)]
    }

    private var statusSubtitle: String {
        switch settings.mode {
        case .proxy:
            return connection.isConnected
                ? "SOCKS5 \(settings.listenIP):\(settings.listenPort) · трафик приложений через прокси"
                : "Локальный SOCKS5-прокси с DPI-стратегией"
        case .vpn:
            return connection.isConnected
                ? "Системный туннель активен · \(connection.vpnStatus.displayName)"
                : "Packet Tunnel Provider · системный VPN"
        }
    }

    private func toggleConnection() {
        if connection.isConnected || connection.phase == .connecting {
            connection.disconnect(mode: settings.mode)
        } else {
            connection.connect(settings: settings)
        }
    }

    // MARK: - Режим

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Режим работы")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Picker("Режим", selection: modeBinding) {
                ForEach(ConnectionMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(16)
        .background(cardBackground)
    }

    private var modeBinding: Binding<ConnectionMode> {
        Binding(
            get: { settings.mode },
            set: { newMode in
                guard newMode != settings.mode else { return }
                // Сначала останавливаем текущий режим по СТАРОМУ значению.
                if connection.isConnected || connection.isBusy {
                    connection.disconnect(mode: settings.mode)
                }
                settings.mode = newMode
            }
        )
    }

    // MARK: - Адрес прокси

    private var addressCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "network")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Color.accentColor.opacity(0.14)))

            VStack(alignment: .leading, spacing: 2) {
                Text("Локальный SOCKS5")
                    .font(.subheadline.weight(.semibold))
                Text("\(settings.listenIP):\(settings.listenPort)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Circle()
                .fill(connection.proxyRunning ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 10, height: 10)
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: - Текущая стратегия

    private var strategyCard: some View {
        Button(action: onOpenStrategies) {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.purple)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.purple.opacity(0.14)))

                VStack(alignment: .leading, spacing: 3) {
                    Text(settings.useCustomStrategy ? "Своя стратегия" : "Стратегия ByeDPI")
                        .font(.subheadline.weight(.semibold))
                    Text(settings.activeStrategy.cmdArgsLine)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(cardBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Проверка обхода

    private var probeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Проверка обхода", systemImage: "checkmark.shield")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if isProbing {
                    ProgressView().scaleEffect(0.85)
                }
            }

            Button {
                Task { await runProbe() }
            } label: {
                Text(isProbing ? "Выполняется запрос…" : "Проверить через SOCKS5")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.accentColor.opacity(0.14))
                    )
            }
            .buttonStyle(.plain)
            .disabled(isProbing || !connection.proxyRunning)
            .opacity(connection.proxyRunning ? 1 : 0.5)

            if let result = probeResult {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(result.success ? .green : .red)
                    Text(result.message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if !connection.proxyRunning {
                Text("Сначала включите прокси — проверка идёт через локальный порт ByeDPI.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private func runProbe() async {
        isProbing = true
        probeResult = await ProxyProbe.run(
            host: settings.socksHostForProbe,
            port: settings.listenPort
        )
        isProbing = false
    }

    // MARK: - VPN notice

    private var vpnNoticeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Системный VPN-режим", systemImage: "info.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)

            Text("Packet Tunnel Provider требует entitlement NetworkExtension и платный Apple Developer. При бесплатной подписи используйте режим «SOCKS-прокси» — ядро ByeDPI работает в приложении по-настоящему.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Bundle ID туннеля: \(TunnelController.providerBundleIdentifier)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .background(cardBackground)
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.red.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.red.opacity(0.25), lineWidth: 1)
                )
        )
    }

    // MARK: - Общий фон карточек

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color(.secondarySystemGroupedBackground))
            .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
    }
}
