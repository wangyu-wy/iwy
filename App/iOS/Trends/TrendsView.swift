import SwiftUI
import HealthCore
import DesignSystem

/// 趋势 Tab：14 天恢复分 / HRV / 静息心率折线（带个人基线带）+ 压力热力图 + 洞察列表。
struct TrendsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if model.dayAggregates.count >= 2 {
                        recoveryTrendCard
                        hrvCard
                        restingHRCard
                        stressCard
                        if !model.insights.isEmpty {
                            insightsCard
                        }
                    } else {
                        emptyCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("趋势")
        }
    }

    // MARK: - 恢复分

    /// 由各天因子反推的简易历史恢复分（V1.0 用 HRV/RHR 相对位置近似）
    private var dailyScores: [(date: Date, score: Double)] {
        model.dayAggregates.map { day in
            let score = approximateScore(for: day)
            return (day.date, score)
        }
    }

    private func approximateScore(for day: DayAggregates) -> Double {
        guard let baseline = model.baseline, baseline.isReliable else { return 50 }
        var total = 0.0
        var weight = 0.0
        if let hrv = day.hrvMean, baseline.hrvP75 > 0 {
            total += relativePosition(hrv, p25: baseline.hrvP25, p75: baseline.hrvP75) * 0.4
            weight += 0.4
        }
        if let rhr = day.restingHRMean, baseline.restingHRP75 > 0 {
            total += relativePosition(rhr, p25: baseline.restingHRP25, p75: baseline.restingHRP75, higherIsBetter: false) * 0.25
            weight += 0.25
        }
        if let sleep = day.sleep?.totalHours, baseline.sleepHoursMedian > 0 {
            total += relativePosition(sleep, p25: baseline.sleepHoursMedian - 1, p75: baseline.sleepHoursMedian + 1) * 0.25
            weight += 0.25
        }
        guard weight > 0 else { return 50 }
        return ((total / weight) + 1) / 2 * 100
    }

    private func relativePosition(_ value: Double, p25: Double, p75: Double, higherIsBetter: Bool = true) -> Double {
        let span = max(p75 - p25, 0.001)
        var v = (value - p25) / span          // 0 = P25, 1 = P75
        v = min(max(v * 2 - 1, -1), 1)        // -1...1
        return higherIsBetter ? v : -v
    }

    private func scoreColor(_ score: Double) -> Color {
        score >= 67 ? IWyTheme.recovery : (score >= 34 ? IWyTheme.caution : IWyTheme.overload)
    }

    private var recoveryTrendCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionHeader("恢复分 · 14 天", detail: scoreSummary)
                ChartBars(points: dailyScores.suffix(14).map { ($0.date, $0.score) },
                          colorFor: { scoreColor($0) })
                HStack {
                    Text(dailyScores.first.map { "最早 " + dateText($0.date) } ?? "")
                    Spacer()
                    Text(dailyScores.last.map { "今天 " + dateText($0.date) } ?? "")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
    }

    private var scoreSummary: String {
        guard let latest = dailyScores.last else { return "" }
        return String(format: "最近 %.0f 分", latest.score)
    }

    // MARK: - HRV

    private var hrvCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionHeader("HRV（SDNN）· 14 天", detail: hrvSummary)
                MiniTrendChart(values: model.dayAggregates.compactMap(\.hrvMean).suffix(14).map(\.self),
                               bandLow: model.baseline?.hrvP25,
                               bandHigh: model.baseline?.hrvP75,
                               color: IWyTheme.brand)
                if let baseline = model.baseline, baseline.sampleCount > 0 {
                    Text(String(format: "个人基线带 %.0f–%.0f ms（P25–P75）", baseline.hrvP25, baseline.hrvP75))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var hrvSummary: String {
        guard let latest = model.dayAggregates.compactMap(\.hrvMean).last else { return "暂无数据" }
        return String(format: "最近 %.0f ms", latest)
    }

    // MARK: - 静息心率

    private var restingHRCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionHeader("静息心率 · 14 天", detail: rhrSummary)
                MiniTrendChart(values: model.dayAggregates.compactMap(\.restingHRMean).suffix(14).map(\.self),
                               bandLow: model.baseline?.restingHRP25,
                               bandHigh: model.baseline?.restingHRP75,
                               color: .pink)
                if let baseline = model.baseline, baseline.sampleCount > 0 {
                    Text(String(format: "个人基线带 %.0f–%.0f bpm", baseline.restingHRP25, baseline.restingHRP75))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var rhrSummary: String {
        guard let latest = model.dayAggregates.compactMap(\.restingHRMean).last else { return "暂无数据" }
        return String(format: "最近 %.0f bpm", latest)
    }

    // MARK: - 压力热力图

    private var stressCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 10) {
                sectionHeader("压力分布 · 今天 24 小时", detail: "每小时按心率/HRV 相对基线判定")
                StressHeatmap(cells: model.stressTimeline.map { ($0.hour, $0.level) }, columns: 6)
                HStack(spacing: 14) {
                    legend(IWyTheme.recovery, "平静")
                    legend(IWyTheme.brand, "一般")
                    legend(IWyTheme.caution, "紧张")
                    legend(IWyTheme.overload, "过载")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func legend(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            StatusDot(color: color, size: 8)
            Text(label)
        }
    }

    // MARK: - 洞察

    private var insightsCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("本周洞察", detail: "")
                ForEach(model.insights) { insight in
                    InsightCard(insight: insight)
                }
            }
        }
    }

    private var emptyCard: some View {
        IWyCard {
            VStack(spacing: 10) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 36))
                    .foregroundStyle(IWyTheme.brand)
                Text("趋势图正在积累")
                    .font(.headline)
                Text("再过几天，这里会呈现你的恢复分、HRV 与静息心率曲线。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 工具

    private func sectionHeader(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            if !detail.isEmpty {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func dateText(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "M/d"
        return fmt.string(from: date)
    }
}

/// 简易柱状图（恢复分历史）
struct ChartBars: View {
    let points: [(date: Date, value: Double)]
    let colorFor: (Double) -> Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                RoundedRectangle(cornerRadius: 2)
                    .fill(colorFor(point.value).opacity(0.85))
                    .frame(height: max(6, CGFloat(point.value) / 100 * 84))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 84)
    }
}
