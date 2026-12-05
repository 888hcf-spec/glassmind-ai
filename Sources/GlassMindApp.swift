import SwiftUI
import SwiftData

@main
struct GlassMindApp: App {
    @StateObject private var providerStore = ProviderStore()
    @StateObject private var historyStore = HistoryStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(providerStore)
                .environmentObject(historyStore)
                .modelContainer(for: DebateRecord.self)
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var providerStore: ProviderStore
    @EnvironmentObject private var historyStore: HistoryStore
    @Environment(\.modelContext) private var modelContext
    @AppStorage("glassmind.appearance") private var appearance = "system"
    @State private var selection = 0

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        TabView(selection: $selection) {
            DashboardView()
                .tabItem { Label("首页", systemImage: "house") }
                .tag(0)
            DebateView()
                .tabItem { Label("圆桌", systemImage: "person.2") }
                .tag(1)
            ProvidersView()
                .tabItem { Label("模型", systemImage: "cpu") }
                .tag(2)
            HistoryView()
                .tabItem { Label("历史", systemImage: "clock") }
                .tag(3)
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
                .tag(4)
        }
        .toolbarBackground(.ultraThinMaterial, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .preferredColorScheme(colorScheme)
        .onAppear { historyStore.attach(modelContext) }
    }
}
