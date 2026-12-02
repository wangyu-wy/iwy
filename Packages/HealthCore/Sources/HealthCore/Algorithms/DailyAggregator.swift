import Foundation

/// 单日健康聚合（纯数据，可单测）
public struct DayAggregates: Identifiable, Codable, Equatable, Sendable {
    public let date: Date            // startOfDay
    public var hrvMean: Double?
    public var restingHRMean: Double?
    public var respiratoryMean: Double?
    public var heartRateMean: Double?
    public var heartRateMin: Double?
    public var sleep: SleepNightSummary?

    public init(date: Date) {
        self.date = date
    }

    public var id: Date { date }
}

public enum DailyAggregator {
    /// 聚合"某一天"（本地自然日）内的样本
    public static func aggregates(
        date: Date,
        hrv: [HRVSample],
        restingHR: [RestingHRSample],
        respiratory: [RespiratorySample],
        heartRate: [HeartRateSample],
        calendar: Calendar = .current
    ) -> DayAggregates {
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        var agg = DayAggregates(date: start)

        agg.hrvMean = dayMean(hrv.filter { $0.date >= start && $0.date < end })
        agg.restingHRMean = dayMean(restingHR.filter { $0.date >= start && $0.date < end })
        agg.respiratoryMean = dayMean(respiratory.filter { $0.date >= start && $0.date < end })

        let hrDay = heartRate.filter { $0.date >= start && $0.date < end }
        agg.heartRateMean = dayMean(hrDay)
        agg.heartRateMin = hrDay.map { $0.value }.min()

        return agg
    }

    /// 聚合一段日期范围 → 按天升序
    public static func aggregateRange(
        start: Date,
        end: Date,
        hrv: [HRVSample],
        restingHR: [RestingHRSample],
        respiratory: [RespiratorySample],
        heartRate: [HeartRateSample],
        calendar: Calendar = .current
    ) -> [DayAggregates] {
        var result: [DayAggregates] = []
        var day = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        while day < endDay {
            result.append(aggregates(date: day, hrv: hrv, restingHR: restingHR, respiratory: respiratory, heartRate: heartRate, calendar: calendar))
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        return result
    }

    /// 由日聚合序列构建基线（只用有 HRV 数据的天）
    public static func buildBaseline(from days: [DayAggregates]) -> Baseline {
        BaselineCalculator.build(
            hrvDaily: days.compactMap { $0.hrvMean },
            restingHRDaily: days.compactMap { $0.restingHRMean },
            sleepHours: days.compactMap { $0.sleep?.totalHours },
            respiratoryDaily: days.compactMap { $0.respiratoryMean }
        )
    }

    /// 生成某天的小时级压力输入（供 StressClassifier.dailyTimeline）
    public static func hourlyStressInputs(
        day: Date,
        hrv: [HRVSample],
        heartRate: [HeartRateSample],
        calendar: Calendar = .current
    ) -> [StressHourlyInput] {
        let start = calendar.startOfDay(for: day)
        var inputs: [StressHourlyInput] = []
        for hour in 0..<24 {
            guard let hStart = calendar.date(byAdding: .hour, value: hour, to: start),
                  let hEnd = calendar.date(byAdding: .hour, value: 1, to: hStart) else { continue }
            let hrvIn = hrv.filter { $0.date >= hStart && $0.date < hEnd }
            let hrIn = heartRate.filter { $0.date >= hStart && $0.date < hEnd }
            inputs.append(StressHourlyInput(
                hourStart: hStart,
                hrvMean: dayMean(hrvIn),
                heartRateMean: dayMean(hrIn),
                heartRateMin: hrIn.map { $0.value }.min()
            ))
        }
        return inputs
    }

    static func dayMean(_ samples: [(Double)]) -> Double? {
        guard !samples.isEmpty else { return nil }
        return samples.reduce(0, +) / Double(samples.count)
    }

    static func dayMean(_ samples: [HRVSample]) -> Double? { dayMean(samples.map { $0.value }) }
    static func dayMean(_ samples: [RestingHRSample]) -> Double? { dayMean(samples.map { $0.value }) }
    static func dayMean(_ samples: [RespiratorySample]) -> Double? { dayMean(samples.map { $0.value }) }
    static func dayMean(_ samples: [HeartRateSample]) -> Double? { dayMean(samples.map { $0.value }) }
}

/// 睡眠会话汇总（把碎片化的睡眠区间合并成"晚"）
public enum SleepSummarizer {
    /// 把连续的睡眠区间切分为会话（间隔 > 3 小时视为新会话），
    /// 归属到醒来那天（区间 end 的 startOfDay）。
    public static func sessions(from intervals: [SleepInterval], calendar: Calendar = .current) -> [SleepNightSummary] {
        let sorted = intervals.sorted { $0.start < $1.start }
        var groups: [[SleepInterval]] = []
        var current: [SleepInterval] = []

        for interval in sorted {
            if let last = current.last, interval.start.timeIntervalSince(last.end) > 3 * 3600 {
                groups.append(current)
                current = [interval]
            } else {
                current.append(interval)
            }
        }
        if !current.isEmpty { groups.append(current) }

        return groups.compactMap { group -> SleepNightSummary? in
            guard let first = group.first, let last = group.last else { return nil }
            let asleepStages: [SleepStage] = [.rem, .core, .deep]
            let asleep = group.filter { asleepStages.contains($0.stage) }
            let asleepHours = asleep.reduce(0.0) { $0 + $1.durationHours }
            guard asleepHours >= 1.0 else { return nil }  // 过滤掉午睡碎片（<1h 不算"晚"）

            func hours(_ stage: SleepStage) -> Double {
                group.filter { $0.stage == stage }.reduce(0.0) { $0 + $1.durationHours }
            }
            let nightOf = calendar.startOfDay(for: last.end)
            return SleepNightSummary(
                nightOf: nightOf,
                totalHours: asleepHours,
                deepHours: hours(.deep),
                remHours: hours(.rem),
                coreHours: hours(.core),
                awakeHours: hours(.awake)
            )
        }
    }

    /// 最近的睡眠晚（含归属日 <= given day）
    public static func latestNight(sessions: [SleepNightSummary], onOrBefore day: Date, calendar: Calendar = .current) -> SleepNightSummary? {
        let dayStart = calendar.startOfDay(for: day)
        return sessions
            .filter { calendar.startOfDay(for: $0.nightOf) <= dayStart }
            .max { $0.nightOf < $1.nightOf }
    }
}
