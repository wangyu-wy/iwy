import SwiftUI
import HealthCore
import SyncKit
import DesignSystem

/// 手表 App 入口。收到快照后存入 App Group 供表盘组件读取。
@main
struct IWyWatchApp: App {
    @StateObject private var watchModel = WatchModel.shared

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                OverviewView()
            }
            .environmentObject(watchModel)
        }
    }
}

/// 手表端状态：快照展示 + 快记 outbox。
/// 快记先落本地 outbox，SyncSession 可达即发、不可达由 transferUserInfo 兜底。
@MainActor
final class WatchModel: ObservableObject {
    static let shared = WatchModel()

    @Published var snapshot: IWySnapshot?
    @Published var outboxCount = 0
    @Published var lastSent: Date?

    private let session = SyncSession()
    private let defaults = UserDefaults.standard

    private init() {
        // 优先 App Group 缓存（表盘组件写的），否则本地 key
        snapshot = SharedSnapshotStore.load()
        if snapshot == nil, let data = defaults.data(forKey: "iwy.watch.snapshot") {
            snapshot = try? JSONDecoder().decode(IWySnapshot.self, from: data)
        }

        session.onSnapshot = { [weak self] snap in
            Task { @MainActor in
                self?.snapshot = snap
                if let data = try? JSONEncoder().encode(snap) {
                    UserDefaults.standard.set(data, forKey: "iwy.watch.snapshot")
                }
                SharedSnapshotStore.save(snap)
            }
        }
        session.activate()
    }

    /// 快记：本地立即计数 + 发送
    func quickLog(_ kind: HabitKind, amount: Double = 1) {
        let message = QuickLogMessage.message(kind: kind, date: Date(), amount: amount, source: .watch)
        session.sendQuickLog(message)
        lastSent = Date()
        outboxCount += 1
    }
}
