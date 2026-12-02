import Foundation

/// 压力四档（PRD F5）
public enum StressLevel: String, Codable, CaseIterable, Sendable {
    case calm       // 平静
    case moderate   // 一般
    case tense      // 紧张
    case overload   // 过载

    public var label: String {
        switch self {
        case .calm: return "平静"
        case .moderate: return "一般"
        case .tense: return "紧张"
        case .overload: return "过载"
        }
    }

    public var hint: String {
        switch self {
        case .calm: return "状态放松，适合专注或训练"
        case .moderate: return "压力正常，按节奏来就好"
        case .tense: return "有点紧绷，试试 1 分钟呼吸"
        case .overload: return "压力过载，先停下来休息"
        }
    }
}

/// 白天某小时的压力测量（由 HealthKitService 聚合后输入）
public struct StressHourlyInput: Sendable {
    public let hourStart: Date
    /// 该小时 HRV 样本均值（nil = 该小时无样本）
    public let hrvMean: Double?
    /// 该小时心率样本均值
    public let heartRateMean: Double?
    /// 该小时心率最小值
    public let heartRateMin: Double?

    public init(hourStart: Date, hrvMean: Double?, heartRateMean: Double?, heartRateMin: Double?) {
        self.hourStart = hourStart
        self.hrvMean = hrvMean
        self.heartRateMean = heartRateMean
        self.heartRateMin = heartRateMin
    }
}

/// 当前压力判定结果
public struct StressAssessment: Codable, Equatable, Sendable {
    public let level: StressLevel
    public let evaluatedAt: Date
    public let reasons: [String]
}

public enum StressClassifier {
    /// 对"最近 1–2 小时"的压力状态做分类。
    /// 规则（可解释、无 LLM）：
    ///  - HRV 相对白天基线显著偏低（<-25%）→ 至少紧张；< -40% → 过载
    ///  - 心率相对基线显著偏高（>+20%）且最低心率也高 → 紧张
    ///  - 两者同时成立 → 升一档（封顶过载）
    ///  - HRV 正常偏高且心率不高 → 平静
    public static func classify(
        recent: StressHourlyInput,
        dayBaseline: Baseline,
        now: Date = Date()
    ) -> StressAssessment {
        var reasons: [String] = []
        var hrvStress = false
        var hrStress = false
        var scorePoints = 0.0

        if let hrv = recent.hrvMean, dayBaseline.hrvMedian > 0 {
            let dev = (hrv - dayBaseline.hrvMedian) / dayBaseline.hrvMedian
            if dev < -0.40 {
                scorePoints += 3  // 重度骤降单信号即可达"过载"门槛（注释承诺：< -40% → 过载）
                reasons.append(String(format: "HRV %.0fms 比平时低 %.0f%%", hrv, abs(dev) * 100))
            } else if dev < -0.25 {
                scorePoints += 1
                reasons.append(String(format: "HRV %.0fms 低于平时 %.0f%%", hrv, abs(dev) * 100))
            } else if dev > 0.10 {
                scorePoints -= 1
                reasons.append(String(format: "HRV %.0fms 高于平时 %.0f%%", hrv, dev * 100))
            }
            hrvStress = dev < -0.25
        }

        if let hr = recent.heartRateMean, dayBaseline.restingHRMedian > 0 {
            let dev = (hr - dayBaseline.restingHRMedian) / dayBaseline.restingHRMedian
            let minHigh = (recent.heartRateMin ?? hr) > dayBaseline.restingHRP75
            if dev > 0.20, minHigh {
                scorePoints += 2
                reasons.append(String(format: "心率 %.0fbpm 明显高于平时", hr))
                hrStress = true
            } else if dev > 0.20 {
                scorePoints += 1
                reasons.append(String(format: "心率 %.0fbpm 偏高", hr))
            } else if dev < -0.05 {
                scorePoints -= 1
                reasons.append("心率平稳偏低")
            }
        }

        if reasons.isEmpty {
            reasons.append("数据正常，与平时一致")
        }

        // 双信号叠加升档
        if hrvStress && hrStress { scorePoints += 1 }

        let level: StressLevel
        switch scorePoints {
        case 3...:  level = .overload
        case 1..<3: level = .tense    // 任一显著信号（如 HRV -25%~-40%）即至少"紧张"
        case ..<0:  level = .calm
        default:    level = .moderate
        }

        return StressAssessment(level: level, evaluatedAt: now, reasons: reasons)
    }

    /// 全天压力时间线（趋势页热力图输入）：对每个小时打分
    public static func dailyTimeline(
        hours: [StressHourlyInput],
        dayBaseline: Baseline
    ) -> [(hour: Date, level: StressLevel)] {
        hours.map { input in
            (input.hourStart, classify(recent: input, dayBaseline: dayBaseline, now: input.hourStart).level)
        }
    }
}
