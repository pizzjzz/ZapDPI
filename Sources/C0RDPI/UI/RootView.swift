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
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case .home:
                    HomeView(onOpenStrategies: { selectedTab = .strategies })
                case .strategies:
                    StrategiesView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassTabBar(selection: $selectedTab)
                .padding(.bottom, 10)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .environmentObject(settings)
        .environmentObject(connection)
    }
}

#Preview {
    RootView()
}
