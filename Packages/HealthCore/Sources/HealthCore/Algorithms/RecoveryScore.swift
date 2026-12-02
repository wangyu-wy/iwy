import Foundation

/// 恢复分结果
public struct RecoveryScore: Codable, Equatable, Sendable {
    public let score: Int          // 0–100
    public let band: RecoveryBand
    public let factors: [Factor]

    /// 单个归因因子（"为什么"展开用）
    public struct Factor: Codable, Equatable, Identifiable, Sendable {
        public let id: String
        public let title: String      // "HRV"
        public let detail: String     // "45ms，低于基线 13%"
        public let contribution: Double // -1...1，负 = 拖低恢复分
        public let weight: Double

        public init(id: String, title: String, detail: String, contribution: Double, weight: Double) {
            self.id = id
            self.title = title
            self.detail = detail
            self.contribution = contribution
            self.weight = weight
        }
    }

    public init(score: Int, band: RecoveryBand, factors: [Factor]) {
        self.score = score
        self.band = band
        self.factors = factors
    }
}

public enum RecoveryCalculator {
    /// 权重（PRD §6.3）：HRV 40%、静息心率 25%、睡眠 25%、呼吸率 10%
    public static let weights = (hrv: 0.40, restingHR: 0.25, sleep: 0.25, respiratory: 0.10)

    /// 计算 0–100 恢复分。
    /// - Parameters:
    ///   - hrvToday: 最近一次晨间 HRV（SDNN ms）
    ///   - restingHRToday: 最近静息心率
    ///   - lastSleep: 最近一晚睡眠汇总（可 nil = 无数据）
    ///   - respiratoryToday: 最近呼吸率（可 nil）
    ///   - baseline: 个人基线
    public static func compute(
        hrvToday: Double?,
        restingHRToday: Double?,
        lastSleep: SleepNightSummary?,
        respiratoryToday: Double?,
        baseline: Baseline
    ) -> RecoveryScore {
        guard baseline.isReliable else {
            return RecoveryScore(score: 50, band: .yellow, factors: [
                .init(id: "warmup", title: "基线学习中", detail: "连续记录 7 天后开始出分", contribution: 0, weight: 1)
            ])
        }

        var factors: [RecoveryScore.Factor] = []
        var weighted: Double = 0
        var totalWeight: Double = 0

        // 1. HRV：相对基线带的偏离 → -1...1（越高越好）
        if let hrv = hrvToday, baseline.hrvP75 > 0 {
            let deviation = relativeDeviation(value: hrv, p25: baseline.hrvP25, p75: baseline.hrvP75)
            let contribution = clampUnit(hrv > baseline.hrvP75 ? deviation * 0.8 : deviation)
            factors.append(factor(
                id: "hrv", title: "HRV", weight: weights.hrv,
                value: hrv, unit: "ms", median: baseline.hrvMedian,
                contribution: contribution,
                higherIsBetter: true
            ))
            weighted += contribution * weights.hrv
            totalWeight += weights.hrv
        }

        // 2. 静息心率：越低于基线越好
        if let rhr = restingHRToday, baseline.restingHRMedian > 0 {
            let deviation = relativeDeviation(value: rhr, p25: baseline.restingHRP25, p75: baseline.restingHRP75)
            // 心率偏高 = 恢复差 → 贡献取反
            let contribution = clampUnit(-(rhr > baseline.restingHRP75 ? deviation : deviation * 0.8))
            factors.append(factor(
                id: "rhr", title: "静息心率", weight: weights.restingHR,
                value: rhr, unit: "bpm", median: baseline.restingHRMedian,
                contribution: contribution,
                higherIsBetter: false
            ))
            weighted += contribution * weights.restingHR
            totalWeight += weights.restingHR
        }

        // 3. 睡眠：时长 vs 基线 + 深睡占比
        if let sleep = lastSleep, baseline.sleepHoursMedian > 0 {
            let durationDev = (sleep.totalHours - baseline.sleepHoursMedian) / baseline.sleepHoursMedian
            let deepBonus = sleep.deepRatio >= 0.15 ? 0.15 : (sleep.deepRatio >= 0.10 ? 0 : -0.15)
            let contribution = clampUnit(durationDev * 0.7 + deepBonus)
            let percent = Int((sleep.deepRatio * 100).rounded())
            factors.append(.init(
                id: "sleep", title: "睡眠",
                detail: String(format: "%.1f 小时，深睡 %d%%", sleep.totalHours, percent),
                contribution: contribution, weight: weights.sleep
            ))
            weighted += contribution * weights.sleep
            totalWeight += weights.sleep
        }

        // 4. 呼吸率：偏高 = 压力/恢复差
        if let resp = respiratoryToday, baseline.respiratoryMedian > 0 {
            let deviation = (resp - baseline.respiratoryMedian) / baseline.respiratoryMedian
            let contribution = clampUnit(-deviation * 0.8)
            factors.append(factor(
                id: "resp", title: "呼吸率", weight: weights.respiratory,
                value: resp, unit: "brpm", median: baseline.respiratoryMedian,
                contribution: contribution,
                higherIsBetter: false
            ))
            weighted += contribution * weights.respiratory
            totalWeight += weights.respiratory
        }

        // 无任何可用因子
        guard totalWeight > 0 else {
            return RecoveryScore(score: 50, band: .yellow, factors: [
                .init(id: "nodata", title: "暂无数据", detail: "打开 HealthKit 权限后自动开始", contribution: 0, weight: 1)
            ])
        }

        // 归一化到 0–100：contribution∈[-1,1] → score∈[0,100]
        let normalized = weighted / totalWeight                    // -1...1
        let raw = (normalized + 1) / 2 * 100                       // 0...100
        let score = Int((min(max(raw, 0), 100)).rounded())

        return RecoveryScore(score: score, band: band(for: score), factors: factors)
    }

    /// 值相对基线带的位置：-1（远低于 P25）… +1（远高于 P75）
    static func relativeDeviation(value: Double, p25: Double, p75: Double) -> Double {
        let span = max(p75 - p25, 0.0001)
        if value >= p75 {
            return min((value - p75) / span, 1)
        } else if value <= p25 {
            return max((value - p25) / span, -1)
        } else {
            // 带内：-0.5...0.5 线性
            let mid = (p25 + p75) / 2
            return (value - mid) / span
        }
    }

    static func clampUnit(_ v: Double) -> Double { min(max(v, -1), 1) }

    static func factor(id: String, title: String, weight: Double, value: Double, unit: String, median: Double, contribution: Double, higherIsBetter: Bool) -> RecoveryScore.Factor {
        let diffPct = median > 0 ? ((value - median) / median * 100) : 0
        let direction = diffPct >= 0 ? "高于" : "低于"
        let good = higherIsBetter ? diffPct >= 0 : diffPct <= 0
        let detail = String(format: "%.0f%@，%s基线 %.0f%%%@", value, unit, direction, abs(diffPct), good ? " ✓" : "")
        return .init(id: id, title: title, detail: detail, contribution: contribution, weight: weight)
    }

    public static func band(for score: Int) -> RecoveryBand {
        switch score {
        case 67...: return .green
        case 34..<67: return .yellow
        default: return .red
        }
    }
}
