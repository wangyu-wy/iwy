import XCTest
import Foundation
@testable import HealthCore

final class BaselineTests: XCTestCase {

    func testPercentileInterpolation() {
        let values = [10.0, 20.0, 30.0, 40.0]
        XCTAssertEqual(BaselineCalculator.percentile(values, 50)!, 25, accuracy: 0.001)
        XCTAssertEqual(BaselineCalculator.percentile(values, 25)!, 17.5, accuracy: 0.001)
        XCTAssertEqual(BaselineCalculator.percentile(values, 75)!, 32.5, accuracy: 0.001)
        XCTAssertEqual(BaselineCalculator.percentile([5], 99)!, 5, accuracy: 0.001)
        XCTAssertNil(BaselineCalculator.percentile([], 50))
    }

    func testBaselineBuild() {
        let hrv = (1...30).map { Double($0) } // 1...30，中位 15.5
        let baseline = BaselineCalculator.build(
            hrvDaily: hrv,
            restingHRDaily: Array(repeating: 60.0, count: 30),
            sleepHours: Array(repeating: 7.5, count: 30),
            respiratoryDaily: Array(repeating: 14.0, count: 30)
        )
        XCTAssertEqual(baseline.sampleCount, 30)
        XCTAssertEqual(baseline.hrvMedian, 15.5, accuracy: 0.001)
        XCTAssertEqual(baseline.hrvP25, 8.25, accuracy: 0.001)
        XCTAssertEqual(baseline.hrvP75, 22.75, accuracy: 0.001)
        XCTAssertTrue(baseline.isReliable)
        XCTAssertTrue(baseline.isComplete)
    }

    func testDailyMeansGrouping() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let day1 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 8))!
        let day1b = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 22))!
        let day2 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9))!
        let samples = [
            HRVSample(value: 40, date: day1),
            HRVSample(value: 50, date: day1b),
            HRVSample(value: 60, date: day2)
        ]
        let means = BaselineCalculator.dailyMeans(of: samples, calendar: calendar)
        XCTAssertEqual(means.count, 2)
        XCTAssertEqual(means[0], 45, accuracy: 0.001)
        XCTAssertEqual(means[1], 60, accuracy: 0.001)
    }
}

final class RecoveryScoreTests: XCTestCase {

    /// 30 天稳定基线：HRV 45ms，RHR 60bpm
    func makeBaseline() -> Baseline {
        let hrv = Array(repeating: 45.0, count: 30)
        let rhr = Array(repeating: 60.0, count: 30)
        let sleep = Array(repeating: 7.5, count: 30)
        let resp = Array(repeating: 14.0, count: 30)
        return BaselineCalculator.build(hrvDaily: hrv, restingHRDaily: rhr, sleepHours: sleep, respiratoryDaily: resp)
    }

    func testAllAtBaselineGivesMiddleScore() {
        let baseline = makeBaseline()
        let sleep = SleepNightSummary(nightOf: Date(), totalHours: 7.5, deepHours: 1.2, remHours: 1.8, coreHours: 4.5, awakeHours: 0.5)
        let score = RecoveryCalculator.compute(hrvToday: 45, restingHRToday: 60, lastSleep: sleep, respiratoryToday: 14, baseline: baseline)
        // HRV/RHR 在带内 ≈ 中性；睡眠 7.5h=基线、深睡 16% → 睡眠小幅加分
        // normalized = 0.15×0.25 = 0.0375 → score = 53 → 黄带（未达绿的 67 分线）
        XCTAssertTrue((50...55).contains(score.score), "全基线应为 50–55 的中性分，实际 \(score.score)")
        XCTAssertEqual(score.band, .yellow)
        XCTAssertEqual(score.factors.count, 4)
    }

    func testLowHRVLowRHRHighGivesRed() {
        let baseline = makeBaseline()
        let sleep = SleepNightSummary(nightOf: Date(), totalHours: 5.0, deepHours: 0.3, remHours: 0.5, coreHours: 4.2, awakeHours: 1.0)
        // HRV -40%、静息心率 +15%、睡眠 5h、深睡 6%
        let score = RecoveryCalculator.compute(hrvToday: 27, restingHRToday: 69, lastSleep: sleep, respiratoryToday: 16, baseline: baseline)
        XCTAssertTrue((0...25).contains(score.score), "恶化日应为 0–25 低分，实际 \(score.score)")
        XCTAssertEqual(score.band, .red)
        // 因子里 HRV 应为负贡献
        let hrv = score.factors.first { $0.id == "hrv" }
        XCTAssertLessThan(hrv!.contribution, -0.2)
    }

    func testGreatDayGivesGreen() {
        let baseline = makeBaseline()
        let sleep = SleepNightSummary(nightOf: Date(), totalHours: 8.5, deepHours: 1.6, remHours: 2.2, coreHours: 4.7, awakeHours: 0.3)
        let score = RecoveryCalculator.compute(hrvToday: 60, restingHRToday: 55, lastSleep: sleep, respiratoryToday: 13, baseline: baseline)
        XCTAssertTrue((75...100).contains(score.score), "优秀日应 ≥75，实际 \(score.score)")
        XCTAssertEqual(score.band, .green)
    }

    func testColdStartUnreliable() {
        let baseline = BaselineCalculator.build(
            hrvDaily: [45, 44, 46].map(Double.init),
            restingHRDaily: [60, 60, 60].map(Double.init),
            sleepHours: [7.5, 7.5, 7.5],
            respiratoryDaily: [14, 14, 14].map(Double.init)
        )
        XCTAssertFalse(baseline.isReliable)
        let score = RecoveryCalculator.compute(hrvToday: 45, restingHRToday: 60, lastSleep: nil, respiratoryToday: nil, baseline: baseline)
        XCTAssertEqual(score.score, 50)
        XCTAssertEqual(score.band, .yellow)
        XCTAssertEqual(score.factors.first?.id, "warmup")
    }

    func testNoData() {
        let score = RecoveryCalculator.compute(hrvToday: nil, restingHRToday: nil, lastSleep: nil, respiratoryToday: nil, baseline: makeBaseline())
        XCTAssertEqual(score.factors.first?.id, "nodata")
    }

    func testBandBoundaries() {
        XCTAssertEqual(RecoveryCalculator.band(for: 100), .green)
        XCTAssertEqual(RecoveryCalculator.band(for: 67), .green)
        XCTAssertEqual(RecoveryCalculator.band(for: 66), .yellow)
        XCTAssertEqual(RecoveryCalculator.band(for: 34), .yellow)
        XCTAssertEqual(RecoveryCalculator.band(for: 33), .red)
        XCTAssertEqual(RecoveryCalculator.band(for: 0), .red)
    }
}

final class StressClassifierTests: XCTestCase {

    func makeBaseline() -> Baseline {
        BaselineCalculator.build(
            hrvDaily: Array(repeating: 50.0, count: 30),
            restingHRDaily: Array(repeating: 60.0, count: 30),
            sleepHours: [7.5],
            respiratoryDaily: [14.0]
        )
    }

    func testCalm() {
        let input = StressHourlyInput(hourStart: Date(), hrvMean: 58, heartRateMean: 58, heartRateMin: 55)
        let result = StressClassifier.classify(recent: input, dayBaseline: makeBaseline())
        XCTAssertEqual(result.level, .calm)
    }

    func testOverload() {
        // HRV -44%（+3分）、心率 +25% 且最低心率高于 P75（+2分）→ 5 分过载
        let input = StressHourlyInput(hourStart: Date(), hrvMean: 28, heartRateMean: 75, heartRateMin: 70)
        let result = StressClassifier.classify(recent: input, dayBaseline: makeBaseline())
        XCTAssertEqual(result.level, .overload)
    }

    func testTense() {
        // 只 HRV 低 30%，心率正常 → 任一显著信号即"紧张"
        let input = StressHourlyInput(hourStart: Date(), hrvMean: 35, heartRateMean: 60, heartRateMin: 55)
        let result = StressClassifier.classify(recent: input, dayBaseline: makeBaseline())
        XCTAssertEqual(result.level, .tense)
    }

    func testNormalDataGivesModerate() {
        let input = StressHourlyInput(hourStart: Date(), hrvMean: 50, heartRateMean: 60, heartRateMin: 55)
        let result = StressClassifier.classify(recent: input, dayBaseline: makeBaseline())
        XCTAssertEqual(result.level, .moderate)
    }

    func testTimeline() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 0))!
        let hours = DailyAggregator.hourlyStressInputs(
            day: day,
            hrv: [
                HRVSample(value: 28, date: day.addingTimeInterval(10 * 3600 + 120)),
            ],
            heartRate: [
                HeartRateSample(value: 76, date: day.addingTimeInterval(10 * 3600 + 60)),
            ],
            calendar: calendar
        )
        let timeline = StressClassifier.dailyTimeline(hours: hours, dayBaseline: makeBaseline())
        let tenAM = timeline.first { calendar.component(.hour, from: $0.hour) == 10 }
        XCTAssertEqual(tenAM?.level, .overload)
    }
}

final class SleepAndAggregatorTests: XCTestCase {

    func testSleepSessionMerge() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let base = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 23))!
        var intervals: [SleepInterval] = []
        // 23:00-07:00，每段 30 分钟，穿插 core/deep/rem
        let stages: [SleepStage] = [.core, .deep, .core, .rem, .core]
        for i in 0..<16 {
            let start = base.addingTimeInterval(Double(i) * 1800)
            intervals.append(SleepInterval(start: start, end: start.addingTimeInterval(1800), stage: stages[i % stages.count]))
        }
        let sessions = SleepSummarizer.sessions(from: intervals, calendar: calendar)
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].totalHours, 8.0, accuracy: 0.01)
        // stages 循环 [core, deep, core, rem, core]，16 段中 deep 出现在 i∈{1,6,11} 共 3 段 = 1.5h
        XCTAssertEqual(sessions[0].deepHours, 1.5, accuracy: 0.01)
        XCTAssertEqual(sessions[0].remHours, 1.5, accuracy: 0.01)   // i∈{3,8,13}
        XCTAssertEqual(sessions[0].coreHours, 5.0, accuracy: 0.01)  // 其余 10 段
    }

    func testNapFragmentFiltered() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let base = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 13))!
        let intervals = [
            SleepInterval(start: base, end: base.addingTimeInterval(1500), stage: .core) // 25 分钟
        ]
        let sessions = SleepSummarizer.sessions(from: intervals, calendar: calendar)
        XCTAssertTrue(sessions.isEmpty)
    }

    func testAggregateRange() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let day1 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 8))!
        let day3 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 8))!
        let hrv = [
            HRVSample(value: 40, date: day1),
            HRVSample(value: 50, date: day1.addingTimeInterval(3600)),
            HRVSample(value: 60, date: day3)
        ]
        let days = DailyAggregator.aggregateRange(start: day1, end: day3, hrv: hrv, restingHR: [], respiratory: [], heartRate: [], calendar: calendar)
        XCTAssertEqual(days.count, 2) // 12/1、12/2
        XCTAssertEqual(days[0].hrvMean!, 45, accuracy: 0.001)
        XCTAssertNil(days[1].hrvMean)
    }
}

final class HabitsTests: XCTestCase {

    func testProgressAndStreak() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 10))!
        func day(_ offset: Int, hour: Int = 9) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today)!
        }
        let logs: [HabitLog] = [
            HabitLog(kind: .water, date: day(-3), amount: 8, source: .phone),
            HabitLog(kind: .water, date: day(-2), amount: 8, source: .watch),
            HabitLog(kind: .water, date: day(-1), amount: 8, source: .watch),
            HabitLog(kind: .water, date: today, amount: 2, source: .watch)
        ]
        let progress = HabitsEngine.progress(for: .water, logs: logs, target: 8, calendar: calendar)
        XCTAssertEqual(progress.current, 2)
        XCTAssertFalse(progress.isComplete)
        // 昨天-前天-大前天连续 3 天
        let streak = HabitsEngine.streak(for: .water, logs: logs, target: 8, calendar: calendar, today: today)
        XCTAssertEqual(streak, 3)
        XCTAssertEqual(HabitsEngine.badges(for: 3), ["🌱 三日新芽"])
        XCTAssertEqual(HabitsEngine.badges(for: 7), ["🌱 三日新芽", "🌿 一周常青"])
    }

    func testTodayCompleteDoesNotBreakStreak() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 10))!
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today)!
        }
        let logs: [HabitLog] = [
            HabitLog(kind: .breathing, date: day(-1), amount: 3, source: .watch),
            HabitLog(kind: .breathing, date: today, amount: 3, source: .watch)
        ]
        let streak = HabitsEngine.streak(for: .breathing, logs: logs, target: 3, calendar: calendar, today: today)
        XCTAssertEqual(streak, 2)
    }
}

final class SnapshotTests: XCTestCase {
    func testSnapshotCodableRoundtrip() throws {
        let snapshot = IWySnapshot.sample
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(IWySnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.recoveryBand, .green)
        XCTAssertEqual(decoded.stress, .calm)
    }

    func testSnapshotBuilder() {
        let recovery = RecoveryScore(score: 72, band: .green, factors: [])
        let water = HabitProgress(kind: .water, current: 3, target: 8)
        let snapshot = SnapshotBuilder.build(recovery: recovery, stress: .calm, heartRate: 62, latestHRV: 48, lastSleep: nil, water: water)
        XCTAssertEqual(snapshot.recoveryScore, 72)
        XCTAssertEqual(snapshot.waterCups, 3)
        XCTAssertEqual(snapshot.waterTarget, 8)
    }
}
