import Foundation

/// 洞察卡（趋势页）
public struct Insight: Identifiable, Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case positive, neutral, warning
    }

    public let id: String
    public let kind: Kind
    public let title: String
    public let detail: String

    public init(id: String, kind: Kind, title: String, detail: String) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
    }
}

public enum InsightsGenerator {
    /// 生成周/月洞察（规则模板，全部可解释）
    public static func generate(
        hrvThisWeek: [Double],
        hrvLastWeek: [Double],
        restingHRThisWeek: [Double],
        restingHRLastWeek: [Double],
        sleepThisWeek: [Double],
        stressOverloadDays: Int,
        calendar: Calendar = .current
    ) -> [Insight] {
        var insights: [Insight] = []

        // HRV 周对比
        if let thisMean = mean(hrvThisWeek), let lastMean = mean(hrvLastWeek), lastMean > 0 {
            let pct = (thisMean - lastMean) / lastMean * 100
            if abs(pct) >= 5 {
                let up = pct > 0
                insights.append(Insight(
                    id: "hrv_week",
                    kind: up ? .positive : .warning,
                    title: up ? "HRV 在回升" : "HRV 有所下降",
                    detail: String(format: "本周 HRV 均值较上周%+.0f%%（%.0fms → %.0fms）", pct, lastMean, thisMean)
                ))
            }
        }

        // 静息心率周对比
        if let thisMean = mean(restingHRThisWeek), let lastMean = mean(restingHRLastWeek), lastMean > 0 {
            let pct = (thisMean - lastMean) / lastMean * 100
            if abs(pct) >= 3 {
                let up = pct > 0
                insights.append(Insight(
                    id: "rhr_week",
                    kind: up ? .warning : .positive,
                    title: up ? "静息心率升高" : "静息心率下降",
                    detail: String(format: "本周均值 %0.0fbpm，较上周%+.0f%%", thisMean, pct)
                ))
            }
        }

        // 睡眠
        if let sleepMean = mean(sleepThisWeek) {
            if sleepMean < 7.0 {
                insights.append(Insight(
                    id: "sleep_week",
                    kind: .warning,
                    title: "睡眠偏少",
                    detail: String(format: "本周平均 %.1f 小时，建议争取 7 小时以上", sleepMean)
                ))
            } else {
                insights.append(Insight(
                    id: "sleep_week",
                    kind: .positive,
                    title: "睡眠达标",
                    detail: String(format: "本周平均 %.1f 小时，继续保持", sleepMean)
                ))
            }
        }

        // 过载天数
        if stressOverloadDays > 0 {
            insights.append(Insight(
                id: "overload",
                kind: .warning,
                title: "压力过载 \(stressOverloadDays) 天",
                detail: "过载日多与熬夜、咖啡因或高强度日程相关，试着在过载日的次日降低强度"
            ))
        } else {
            insights.append(Insight(
                id: "overload",
                kind: .positive,
                title: "本周无过载日",
                detail: "压力管理做得不错"
            ))
        }

        return insights
    }

    static func mean(_ values: [Double]) -> Double? {
        let valid = values.filter { $0.isFinite }
        guard !valid.isEmpty else { return nil }
        return valid.reduce(0, +) / Double(valid.count)
    }
}
