import Foundation
import HealthCore

/// AppModel 与 HealthKitService 之间的适配层：
/// 一次 loadRecentData() 拉齐最近 35 天所需的全部样本，聚合 + 汇总。
struct HealthDataService {
    private let kit = HealthKitService()
    private let calendar = Calendar.current

    /// 拉最近 35 天（30 天基线 + 当天 + 余量）。
    /// 任何一次拉取失败都不致命——返回空数据，UI 走 warmup 占位。
    func loadRecentData() async -> (aggregates: [DayAggregates],
                                    heartRateSamples: [HeartRateSample],
                                    latestHeartRate: Double?,
                                    latestHRV: Double?) {
        let end = Date()
        guard let start = calendar.date(byAdding: .day, value: -35, to: end) else {
            return ([], [], nil, nil)
        }

        let hrvSamples: [HRVSample]
        let rhrSamples: [RestingHRSample]
        let respSamples: [RespiratorySample]
        let hrSamples: [HeartRateSample]
        let sleepIntervals: [SleepInterval]
        do {
            async let hrv = try kit.fetchHRV(start: start, end: end)
            async let rhr = try kit.fetchRestingHR(start: start, end: end)
            async let resp = try kit.fetchRespiratory(start: start, end: end)
            async let hr = try kit.fetchHeartRate(start: start, end: end)
            async let sleep = try kit.fetchSleepIntervals(start: start, end: end)
            (hrvSamples, rhrSamples, respSamples, hrSamples, sleepIntervals) =
                try await (hrv, rhr, resp, hr, sleep)
        } catch {
            return ([], [], nil, nil)
        }

        let nights = SleepSummarizer.sessions(from: sleepIntervals, calendar: calendar)

        // 当天用小时级输入（压力时间线）；历史天按日聚合
        let todayStart = calendar.startOfDay(for: end)
        let todayAgg = DailyAggregator.aggregates(
            date: todayStart,
            hrv: hrvSamples,
            restingHR: rhrSamples,
            respiratory: respSamples,
            heartRate: hrSamples,
            calendar: calendar
        )
        // 当天的睡眠取"归属日 <= 今天"的最近一晚
        var todayWithSleep = todayAgg
        todayWithSleep.sleep = SleepSummarizer.latestNight(sessions: nights, onOrBefore: todayStart, calendar: calendar)

        var history = DailyAggregator.aggregateRange(
            start: start,
            end: todayStart,
            hrv: hrvSamples,
            restingHR: rhrSamples,
            respiratory: respSamples,
            heartRate: hrSamples,
            calendar: calendar
        )
        // 历史天补睡眠汇总
        for i in history.indices {
            history[i].sleep = SleepSummarizer.latestNight(
                sessions: nights, onOrBefore: history[i].date, calendar: calendar
            )
        }

        let all = history + [todayWithSleep]
        return (all, hrSamples, hrSamples.first?.value, hrvSamples.first?.value)
    }

    func checkAuthorization() async -> Bool {
        await kit.authorizationStatus()
    }

    func requestAuthorization() async throws {
        try await kit.requestAuthorization()
    }

    func saveWater(milliliters: Double) async throws {
        try await kit.saveWaterMilliliters(milliliters, at: Date())
    }

    func saveMindful(minutes: Double) async throws {
        try await kit.saveMindfulSession(minutes: minutes, at: Date())
    }
}
