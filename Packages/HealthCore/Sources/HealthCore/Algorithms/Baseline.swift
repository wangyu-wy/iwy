import Foundation

/// 恢复分色带
public enum RecoveryBand: String, Codable, CaseIterable, Sendable {
    case green, yellow, red

    public var label: String {
        switch self {
        case .green: return "恢复良好"
        case .yellow: return "注意休息"
        case .red: return "状态欠佳"
        }
    }
}

/// 30 天滚动基线：P25–P75 正常带（和过去的自己比）
public struct Baseline: Codable, Equatable, Sendable {
    public let sampleCount: Int
    public let hrvMedian: Double
    public let hrvP25: Double
    public let hrvP75: Double
    public let restingHRMedian: Double
    public let restingHRP25: Double
    public let restingHRP75: Double
    public let sleepHoursMedian: Double
    public let respiratoryMedian: Double

    public init(
        sampleCount: Int,
        hrvMedian: Double, hrvP25: Double, hrvP75: Double,
        restingHRMedian: Double, restingHRP25: Double, restingHRP75: Double,
        sleepHoursMedian: Double,
        respiratoryMedian: Double
    ) {
        self.sampleCount = sampleCount
        self.hrvMedian = hrvMedian
        self.hrvP25 = hrvP25
        self.hrvP75 = hrvP75
        self.restingHRMedian = restingHRMedian
        self.restingHRP25 = restingHRP25
        self.restingHRP75 = restingHRP75
        self.sleepHoursMedian = sleepHoursMedian
        self.respiratoryMedian = respiratoryMedian
    }

    /// 数据是否足以出分（≥7 天 = 冷启动快速基线；≥30 天 = 完整基线）
    public var isReliable: Bool { sampleCount >= 7 }
    public var isComplete: Bool { sampleCount >= 30 }

    public static let empty = Baseline(
        sampleCount: 0,
        hrvMedian: 0, hrvP25: 0, hrvP75: 0,
        restingHRMedian: 0, restingHRP25: 0, restingHRP75: 0,
        sleepHoursMedian: 0,
        respiratoryMedian: 0
    )
}

public enum BaselineCalculator {
    /// 线性插值百分位（就近秩方法），输入须非空
    public static func percentile(_ values: [Double], _ p: Double) -> Double? {
        let sorted = values.filter { $0.isFinite }.sorted()
        guard !sorted.isEmpty else { return nil }
        guard sorted.count > 1 else { return sorted[0] }
        let rank = (p / 100) * Double(sorted.count - 1)
        let lo = Int(rank.rounded(.down))
        let hi = Int(rank.rounded(.up))
        let frac = rank - Double(lo)
        if lo == hi { return sorted[lo] }
        return sorted[lo] * (1 - frac) + sorted[hi] * frac
    }

    /// 从按自然日聚合的样本序列构建基线（每个元素 = 一天的均值）
    /// - Parameters:
    ///   - hrvDaily: 每日 HRV 均值
    ///   - restingHRDaily: 每日静息心率均值
    ///   - sleepHours: 每晚睡眠总时长（按醒来那天归属）
    ///   - respiratoryDaily: 每日呼吸率均值
    public static func build(
        hrvDaily: [Double],
        restingHRDaily: [Double],
        sleepHours: [Double],
        respiratoryDaily: [Double]
    ) -> Baseline {
        // 样本数以天数最多且 ≥7 才可靠的序列为准（HRV 为主序列）
        let n = max(hrvDaily.count, restingHRDaily.count)
        guard n >= 1 else { return .empty }

        func med(_ v: [Double], _ fallback: Double = 0) -> Double { percentile(v, 50) ?? fallback }
        func p25(_ v: [Double]) -> Double { percentile(v, 25) ?? med(v) }
        func p75(_ v: [Double]) -> Double { percentile(v, 75) ?? med(v) }

        return Baseline(
            sampleCount: n,
            hrvMedian: med(hrvDaily),
            hrvP25: p25(hrvDaily),
            hrvP75: p75(hrvDaily),
            restingHRMedian: med(restingHRDaily),
            restingHRP25: p25(restingHRDaily),
            restingHRP75: p75(restingHRDaily),
            sleepHoursMedian: med(sleepHours),
            respiratoryMedian: med(respiratoryDaily)
        )
    }

    /// 把任意样本流按"自然日（本地时区）"聚合为日均值序列
    public static func dailyMeans(of samples: [HRVSample], calendar: Calendar = .current) -> [Double] {
        groupByDay(samples.map { ($0.date, $0.value) }, calendar: calendar)
            .values
            .sorted { $0.0 < $1.0 }
            .map { $0.1 }
    }

    public static func dailyMeans(of samples: [RestingHRSample], calendar: Calendar = .current) -> [Double] {
        groupByDay(samples.map { ($0.date, $0.value) }, calendar: calendar)
            .values
            .sorted { $0.0 < $1.0 }
            .map { $0.1 }
    }

    public static func dailyMeans(of samples: [RespiratorySample], calendar: Calendar = .current) -> [Double] {
        groupByDay(samples.map { ($0.date, $0.value) }, calendar: calendar)
            .values
            .sorted { $0.0 < $1.0 }
            .map { $0.1 }
    }

    /// 返回 [(代表日时间戳, 日均值)]，按天排序
    static func groupByDay(_ pairs: [(Date, Double)], calendar: Calendar) -> [(Date, Double)] {
        var buckets: [Date: [Double]] = [:]
        for (date, value) in pairs {
            let day = calendar.startOfDay(for: date)
            buckets[day, default: []].append(value)
        }
        return buckets.map { ($0.key, $1.reduce(0, +) / Double($1.count)) }
            .sorted { $0.0 < $1.0 }
    }
}
