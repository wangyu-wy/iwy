import Foundation
import SwiftUI
import HealthCore
import SyncKit

/// App 级状态中枢：授权状态、健康数据仓库、快照、快记日志。
/// iOS 端唯一持有方；手表通过 SyncSession 与它通信。
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    private let defaults = UserDefaults.standard
    private let health = HealthDataService()
    private let session = SyncSession()

    /// 截图 / 演示模式：`--iwy-demo` 启动参数开启。
    /// 开启后不读 HealthKit、不写真实数据，只渲染固定样例。
    /// `--iwy-onboarding` 额外让 App 停在引导页（用于截引导流程）。
    private let launchArgs = ProcessInfo.processInfo.arguments
    var isDemo: Bool { launchArgs.contains("--iwy-demo") || launchArgs.contains("--iwy-onboarding") }
    private var startsInOnboarding: Bool { launchArgs.contains("--iwy-onboarding") }

    // MARK: - Published 状态

    @Published var onboardingDone: Bool
    @Published var healthAuthorized = false
    @Published var snapshot: IWySnapshot?
    @Published var quickLogs: [HabitLog] = []
    @Published var recovery: RecoveryScore?
    @Published var stressTimeline: [(hour: Date, level: StressLevel)] = []
    @Published var insights: [Insight] = []
    @Published var dayAggregates: [DayAggregates] = []
    @Published var baseline: Baseline?
    @Published var lastSyncDate: Date?
    @Published var isRefreshing = false

    private var refreshTask: Task<Void, Never>?
    private var healthObserver: (any NSObjectProtocol)?

    init() {
        onboardingDone = defaults.bool(forKey: "iwy.onboarding.done")
        // 启动先回放本地缓存，避免白屏
        snapshot = SharedSnapshotStore.load()
        if let data = defaults.data(forKey: "iwy.quicklogs"),
           let logs = try? JSONDecoder().decode([HabitLog].self, from: data) {
            quickLogs = logs
        }
        if isDemo {
            loadDemoState()
        }
    }

    /// 用固定样例填满所有 Published 状态（截图 / 演示用）
    private func loadDemoState() {
        onboardingDone = !startsInOnboarding
        healthAuthorized = true
        let cal = Calendar.current
        let now = Date()

        baseline = DemoData.baseline
        recovery = DemoData.recovery
        dayAggregates = DemoData.days(calendar: cal, now: now)
        stressTimeline = DemoData.stressTimeline(calendar: cal, now: now)
        insights = DemoData.insights
        quickLogs = DemoData.logs(calendar: cal, now: now)
        lastSyncDate = now.addingTimeInterval(-8 * 60)
        snapshot = DemoData.snapshot(
            recovery: DemoData.recovery,
            stress: .calm,
            water: HabitsEngine.progress(for: .water, logs: quickLogs, calendar: cal),
            now: now
        )
    }

    deinit {
        refreshTask?.cancel()
        // AppModel 是应用级单例，与进程同生命周期；deinit 中 removeObserver
        // 需要 nonisolated 访问，Swift 6 严格并发下改为运行时安全兜底：
        // NotificationCenter observer 由系统在进程退出时清理，这里仅取消任务。
    }

    // MARK: - 生命周期

    func completeOnboarding() {
        defaults.set(true, forKey: "iwy.onboarding.done")
        onboardingDone = true
        if isDemo {
            if snapshot == nil { loadDemoState() }
            return
        }
        Task { await requestHealthAndRefresh() }
        startObserving()
    }

    /// 启动时（已完成引导）调用
    func startIfNeeded() {
        guard onboardingDone else { return }
        guard !isDemo else { return }   // 演示模式不吃真实数据
        Task {
            healthAuthorized = await health.checkAuthorization()
            if healthAuthorized { await refresh() }
        }
        startObserving()
    }

    private func startObserving() {
        // HealthKit 后台交付 → 前台刷新（block-based observer，避免 NSObject 依赖
        // 与 notifications 异步序列的 Sendable 限制）
        healthObserver = NotificationCenter.default.addObserver(
            forName: .iwyHealthDidUpdate,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { await self.refresh() }
        }
        // 手表快记到达：QuickLogMessage 进来，合并后转 HabitLog 存储
        session.onQuickLogs = { [weak self] messages in
            Task { @MainActor in
                guard let self else { return }
                guard !messages.isEmpty else { return }
                let (merged, _) = OutboxMerger.merge(incoming: messages, into: self.quickLogs)
                self.quickLogs = merged
                self.lastSyncDate = Date()
                self.persistQuickLogs()
                self.rebuildSnapshotFromLogs()
            }
        }
        session.activate()
    }

    // MARK: - 授权与刷新

    func requestHealthAndRefresh() async {
        do {
            try await health.requestAuthorization()
            healthAuthorized = await health.checkAuthorization()
        } catch {
            healthAuthorized = false
        }
        if healthAuthorized { await refresh() }
    }

    /// 拉取近期健康数据 → 计算基线/恢复/压力 → 生成快照并下发手表。
    func refresh() async {
        guard !isDemo else { return }   // 演示模式：数据固定，下拉刷新不改状态
        refreshTask?.cancel()
        isRefreshing = true
        let task = Task { [weak self] () -> ([DayAggregates],
                                             [HeartRateSample],
                                             Baseline,
                                             RecoveryScore,
                                             [(hour: Date, level: StressLevel)]) in
            guard let self else { return ([], [], Baseline.empty, RecoveryPlaceholder.make(), []) }
            let data = await self.health.loadRecentData()
            guard data.aggregates.count >= 2 else {
                return ([], [], Baseline.empty, RecoveryPlaceholder.make(), [])
            }

            let history = Array(data.aggregates.dropLast())   // 基线用"之前的天"
            let today = data.aggregates.last!
            let baseline = DailyAggregator.buildBaseline(from: history)

            let recovery = RecoveryCalculator.compute(
                hrvToday: today.hrvMean,
                restingHRToday: today.restingHRMean,
                lastSleep: today.sleep,
                respiratoryToday: today.respiratoryMean,
                baseline: baseline
            )

            let stress = StressClassifier.dailyTimeline(
                hours: DailyAggregator.hourlyStressInputs(
                    day: today.date,
                    hrv: [],  // HRV 样本当日极少，压力判定以心率为主
                    heartRate: data.heartRateSamples,
                    calendar: Calendar.current
                ),
                dayBaseline: baseline
            )
            return (data.aggregates, data.heartRateSamples, baseline, recovery, stress)
        }
        let result = await task.value
        isRefreshing = false

        guard !result.0.isEmpty else { return }
        let (aggregates, hrSamples, baseline, recovery, stress) = result

        self.dayAggregates = aggregates
        self.baseline = baseline
        self.recovery = recovery
        self.stressTimeline = stress

        // 周对比洞察
        let weeks = weeklyCompare(aggregates)
        self.insights = InsightsGenerator.generate(
            hrvThisWeek: weeks.hrvThis, hrvLastWeek: weeks.hrvLast,
            restingHRThisWeek: weeks.rhrThis, restingHRLastWeek: weeks.rhrLast,
            sleepThisWeek: weeks.sleepThis,
            stressOverloadDays: stress.contains { $0.level == .overload } ? 1 : 0
        )

        // 组装快照
        let today = aggregates.last!
        let latestHR = hrSamples.first?.value
        let latestHRV = aggregates.compactMap { $0.hrvMean }.last
        let water = HabitsEngine.progress(for: .water, logs: quickLogs, calendar: Calendar.current)
        let newSnapshot = SnapshotBuilder.build(
            recovery: recovery,
            stress: stress.last?.level ?? .moderate,
            heartRate: latestHR,
            latestHRV: latestHRV,
            lastSleep: today.sleep,
            water: water
        )
        self.snapshot = newSnapshot
        SharedSnapshotStore.save(newSnapshot)
        session.sendSnapshot(newSnapshot)
    }

    private func weeklyCompare(_ days: [DayAggregates]) -> (
        hrvThis: [Double], hrvLast: [Double],
        rhrThis: [Double], rhrLast: [Double],
        sleepThis: [Double]
    ) {
        let thisWeek = days.suffix(7)
        let lastWeek = days.dropLast(7).suffix(7)
        return (
            hrvThis: thisWeek.compactMap(\.hrvMean),
            hrvLast: lastWeek.compactMap(\.hrvMean),
            rhrThis: thisWeek.compactMap(\.restingHRMean),
            rhrLast: lastWeek.compactMap(\.restingHRMean),
            sleepThis: thisWeek.compactMap { $0.sleep?.totalHours }
        )
    }

    // MARK: - 快记（手机端）

    func logHabit(_ kind: HabitKind, amount: Double = 1) {
        let log = HabitLog(id: UUID(), kind: kind, date: Date(), amount: amount, revision: 1, source: .phone)
        let (merged, _) = OutboxMerger.merge(incoming: [QuickLogMessage(habitLog: log)], into: quickLogs)
        quickLogs = merged
        persistQuickLogs()
        rebuildSnapshotFromLogs()

        guard !isDemo else { return }   // 演示模式不写真实健康数据
        switch kind {
        case .water:
            Task { try? await health.saveWater(milliliters: amount * 250) }
        case .breathing:
            Task { try? await health.saveMindful(minutes: amount * 3) }
        case .sunlight:
            Task { try? await health.saveMindful(minutes: amount) }
        case .mood:
            break
        }
    }

    func progress(for kind: HabitKind) -> HabitProgress {
        HabitsEngine.progress(for: kind, logs: todayLogs())
    }

    func streak(for kind: HabitKind) -> Int {
        HabitsEngine.streak(for: kind, logs: quickLogs)
    }

    private func todayLogs() -> [HabitLog] {
        let cal = Calendar.current
        return quickLogs.filter { cal.isDateInToday($0.date) }
    }

    /// 快记变化后增量重建快照（不动恢复分，只刷新杯数）
    private func rebuildSnapshotFromLogs() {
        guard var snap = snapshot else { return }
        snap.waterCups = HabitsEngine.progress(for: .water, logs: todayLogs()).current
        snapshot = snap
        SharedSnapshotStore.save(snap)
        session.sendSnapshot(snap)
    }

    /// 发送一次最新快照（表启动/前台时调用）
    func pushSnapshot() {
        guard let snap = snapshot else { return }
        session.sendSnapshot(snap)
    }

    // MARK: - 持久化

    private func persistQuickLogs() {
        if let data = try? JSONEncoder().encode(quickLogs) {
            defaults.set(data, forKey: "iwy.quicklogs")
        }
    }
}

/// 占位恢复分（数据不足时 UI 仍可渲染）
enum RecoveryPlaceholder {
    static func make() -> RecoveryScore {
        RecoveryScore(score: 50, band: .yellow, factors: [
            .init(id: "warmup", title: "基线学习中", detail: "连续记录 7 天后开始出分", contribution: 0, weight: 1)
        ])
    }
}
