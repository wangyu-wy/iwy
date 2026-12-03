import Foundation
import HealthCore

/// 截图 / 演示用固定数据。
///
/// 只在两种场景启用：
///  1. UI 测试（`XCUIApplication.launchArguments = ["--iwy-demo"]`）
///  2. 手动演示（Xcode scheme 里勾选同样的启动参数）
///
/// 正常启动永远不会走到这里，不影响真实用户的 HealthKit 数据链路。
enum DemoData {

    // MARK: - 基线（30 天满样本，保证"出分中"而不是"学习中"）

    static let baseline = Baseline(
        sampleCount: 30,
        hrvMedian: 52, hrvP25: 45, hrvP75: 60,
        restingHRMedian: 58, restingHRP25: 55, restingHRP75: 62,
        sleepHoursMedian: 7.2,
        respiratoryMedian: 14.5
    )

    // MARK: - 恢复分（72 · 绿色 · 三个可展开因子）

    static let recovery = RecoveryScore(score: 72, band: .green, factors: [
        .init(id: "hrv", title: "HRV",
              detail: "57ms，高于基线 10% ✓",
              contribution: 0.42, weight: 0.40),
        .init(id: "rhr", title: "静息心率",
              detail: "56bpm，低于基线 3% ✓",
              contribution: 0.30, weight: 0.25),
        .init(id: "sleep", title: "睡眠",
              detail: "7.4 小时，深睡 21%",
              contribution: 0.26, weight: 0.25)
    ])

    // MARK: - 14 天日聚合（趋势页三张曲线卡）

    static func days(calendar: Calendar = .current, now: Date = Date()) -> [DayAggregates] {
        let today = calendar.startOfDay(for: now)
        let hrvSeries: [Double] = [48, 51, 47, 55, 53, 49, 58, 52, 50, 46, 54, 57, 51, 57]
        let rhrSeries: [Double] = [59, 58, 60, 57, 58, 59, 56, 58, 59, 61, 57, 56, 58, 56]
        let sleepSeries: [Double] = [6.8, 7.2, 6.5, 7.8, 7.4, 6.9, 8.1, 7.0, 6.7, 6.2, 7.5, 7.9, 7.1, 7.4]
        let respSeries: [Double] = [14.4, 14.6, 14.2, 14.8, 14.5, 14.3, 14.9, 14.4, 14.6, 14.7, 14.3, 14.2, 14.5, 14.4]
        let hrMeanSeries: [Double] = [74, 72, 76, 71, 73, 75, 70, 73, 74, 77, 72, 70, 73, 71]

        let n = hrvSeries.count
        return (0..<n).map { i in
            let offset = n - 1 - i
            let day = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            var agg = DayAggregates(date: day)
            agg.hrvMean = hrvSeries[i]
            agg.restingHRMean = rhrSeries[i]
            agg.respiratoryMean = respSeries[i]
            agg.heartRateMean = hrMeanSeries[i]
            agg.heartRateMin = rhrSeries[i] - 3
            let total = sleepSeries[i]
            agg.sleep = SleepNightSummary(
                nightOf: day,
                totalHours: total,
                deepHours: (total * 0.21 * 10).rounded() / 10,
                remHours: (total * 0.22 * 10).rounded() / 10,
                coreHours: (total * 0.53 * 10).rounded() / 10,
                awakeHours: (total * 0.04 * 10).rounded() / 10
            )
            return agg
        }
    }

    // MARK: - 今日 24 小时压力时间线（热力图）

    static func stressTimeline(calendar: Calendar = .current, now: Date = Date()) -> [(hour: Date, level: StressLevel)] {
        let today = calendar.startOfDay(for: now)
        // 凌晨睡眠 → 上午平静 → 午后一段紧张 → 15 点过载 → 傍晚回落
        let pattern: [StressLevel] = [
            .calm, .calm, .calm, .calm, .calm, .calm,      // 0–5  睡眠
            .calm, .moderate, .moderate, .calm, .moderate, .tense,   // 6–11
            .tense, .moderate, .tense, .overload, .tense, .moderate, // 12–17
            .moderate, .calm, .calm, .moderate, .calm, .calm         // 18–23
        ]
        return (0..<24).map { hour in
            let start = calendar.date(byAdding: .hour, value: hour, to: today) ?? today
            return (start, pattern[hour])
        }
    }

    // MARK: - 洞察卡

    static let insights: [Insight] = [
        .init(id: "hrv_week", kind: .positive,
              title: "HRV 在回升",
              detail: "本周 HRV 均值较上周 +8%（48ms → 52ms）"),
        .init(id: "rhr_week", kind: .positive,
              title: "静息心率下降",
              detail: "本周均值 58bpm，较上周 -3%"),
        .init(id: "sleep_week", kind: .positive,
              title: "睡眠达标",
              detail: "本周平均 7.3 小时，继续保持"),
        .init(id: "overload", kind: .warning,
              title: "压力过载 1 天",
              detail: "过载日多与熬夜、咖啡因或高强度日程相关，试着在过载日的次日降低强度")
    ]

    // MARK: - 今日快记（含连续打卡，让"我的"页解锁第一枚徽章）

    static func logs(calendar: Calendar = .current, now: Date = Date()) -> [HabitLog] {
        let today = calendar.startOfDay(for: now)
        var logs: [HabitLog] = []

        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int) -> Date {
            let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        // 今天：水 5 杯、呼吸 2 次、晒太阳 12 分钟、心情 1 次
        for i in 0..<5 {
            let source: HabitLog.Source = i % 2 == 0 ? .watch : .phone
            logs.append(HabitLog(kind: .water, date: at(0, 8 + i * 2, 10),
                                 amount: 1, source: source))
        }
        logs.append(HabitLog(kind: .breathing, date: at(0, 10, 30), amount: 1, source: .watch))
        logs.append(HabitLog(kind: .breathing, date: at(0, 16, 5), amount: 1, source: .watch))
        logs.append(HabitLog(kind: .sunlight, date: at(0, 12, 40), amount: 12, source: .phone))
        logs.append(HabitLog(kind: .mood, date: at(0, 21, 15), amount: 1, source: .watch))

        // 前 3 天喝水达标 8 杯 → streak = 3，解锁 🌱 三日新芽
        for dayOffset in 1...3 {
            for i in 0..<8 {
                logs.append(HabitLog(kind: .water, date: at(dayOffset, 8 + i, 5),
                                     amount: 1, source: .watch))
            }
        }
        return logs.sorted { $0.date < $1.date }
    }

    // MARK: - 快照（手机 → 手表 / 小组件）

    static func snapshot(recovery: RecoveryScore,
                         stress: StressLevel,
                         water: HabitProgress,
                         now: Date = Date()) -> IWySnapshot {
        IWySnapshot(
            generatedAt: now,
            recoveryScore: recovery.score,
            recoveryBandRaw: recovery.band.rawValue,
            stressRaw: stress.rawValue,
            heartRate: 71,
            latestHRV: 57,
            sleepHours: 7.4,
            waterCups: water.current,
            waterTarget: water.target
        )
    }
}
