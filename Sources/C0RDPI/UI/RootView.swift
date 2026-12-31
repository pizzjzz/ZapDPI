import SwiftUI
import UIKit

enum AppTab: Int, CaseIterable, Identifiable {
    case home
    case strategies
    case settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .strategies: return "Стратегии"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .home: return "power"
        case .strategies: return "waveform"
        case .settings: return "gearshape"
        }
    }
}

struct RootView: View {
    @State private var selectedTab: AppTab = .home
    @StateObject private var settings = AppSettings()
    @StateObject private var connection = ConnectionModel()

    var body: some View {
        // Нативный TabView: на iOS 26 система сама рисует парящий Liquid Glass
        // таб-бар с морфящейся стеклянной пилюлей выбранной вкладки (как в App Store),
        // а на iOS 17–18 — стандартный таб-бар.
        TabView(selection: $selectedTab) {
            HomeView(onOpenStrategies: { selectedTab = .strategies })
                .tabItem {
                    Label(AppTab.home.title, systemImage: AppTab.home.icon)
                }
                .tag(AppTab.home)

            StrategiesView()
                .tabItem {
                    Label(AppTab.strategies.title, systemImage: AppTab.strategies.icon)
                }
                .tag(AppTab.strategies)

            SettingsView()
                .tabItem {
                    Label(AppTab.settings.title, systemImage: AppTab.settings.icon)
                }
                .tag(AppTab.settings)
        }
        .tint(.accentColor)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onChange(of: selectedTab) { _, _ in
            UISelectionFeedbackGenerator().selectionChanged()
        }
        .environmentObject(settings)
        .environmentObject(connection)
    }
}

#Preview {
    RootView()
}
