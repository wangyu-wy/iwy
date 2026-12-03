import SwiftUI
import HealthCore

/// 单例 App 入口。首次启动进 Onboarding，之后直接进主 Tab。
@main
struct IWyApp: App {
    @StateObject private var appModel = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if appModel.onboardingDone {
                    RootTabView()
                } else {
                    OnboardingView {
                        appModel.completeOnboarding()
                    }
                }
            }
            .environmentObject(appModel)
            // 快记小组件跳转：iwy://quicklog/water
            .onOpenURL { url in
                handleDeepLink(url)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    appModel.startIfNeeded()
                }
            }
        }
    }

    /// 小组件/表盘组件点按直达对应动作
    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "iwy" else { return }
        let parts = url.pathComponents.filter { $0 != "/" }
        if parts.count >= 2, parts[0] == "quicklog" {
            let kindRaw = parts[1]
            let kind: HabitKind?
            switch kindRaw {
            case "water": kind = .water
            case "breathing": kind = .breathing
            case "sunlight": kind = .sunlight
            case "mood": kind = .mood
            default: kind = nil
            }
            if let kind {
                appModel.logHabit(kind)
            }
        }
    }
}

/// 根 Tab：今日 / 趋势 / 手表 / 我的
struct RootTabView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("今日", systemImage: "heart.circle.fill") }
                .accessibilityIdentifier("tab.today")
            TrendsView()
                .tabItem { Label("趋势", systemImage: "chart.xychart.line") }
                .accessibilityIdentifier("tab.trends")
            WatchView()
                .tabItem { Label("手表", systemImage: "applewatch") }
                .accessibilityIdentifier("tab.watch")
            ProfileView()
                .tabItem { Label("我的", systemImage: "person.crop.circle") }
                .accessibilityIdentifier("tab.profile")
        }
        .onAppear { model.startIfNeeded() }
    }
}
