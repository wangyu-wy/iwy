import SwiftUI
import HealthCore
import DesignSystem

/// 今日 Tab：恢复分环 + 当前压力 + 四张习惯卡 + 洞察。
struct TodayView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let snapshot = model.snapshot, let recovery = model.recovery {
                        recoveryCard(snapshot: snapshot, recovery: recovery)
                        stressCard(snapshot: snapshot)
                        habitsSection
                        if !model.insights.isEmpty {
                            insightSection
                        }
                    } else {
                        warmingUpCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("今日")
            .refreshable { await model.refresh() }
        }
    }

    // MARK: - 恢复分卡

    private func recoveryCard(snapshot: IWySnapshot, recovery: RecoveryScore) -> some View {
        IWyCard {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("恢复分")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(recovery.band.label)
                            .font(.title3.bold())
                            .foregroundStyle(IWyTheme.color(for: recovery.band))
                    }
                    Spacer()
                    if !baselineComplete {
                        Text(baselineHint)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110)
                    }
                }

                HStack(spacing: 20) {
                    ScoreRing(score: recovery.score,
                              color: IWyTheme.color(for: recovery.band),
                              size: 128,
                              subtitle: recovery.band.label)
                        .frame(width: 128, height: 128)

                    VStack(alignment: .leading, spacing: 8) {
                        if let hr = snapshot.heartRate {
                            metricRow(icon: "heart.fill", color: .pink, label: "心率", value: String(format: "%.0f bpm", hr))
                        }
                        if let hrv = snapshot.latestHRV {
                            metricRow(icon: "waveform.path.ecg", color: .red, label: "HRV", value: String(format: "%.0f ms", hrv))
                        }
                        if let sleep = snapshot.sleepHours {
                            metricRow(icon: "moon.zzz.fill", color: .indigo, label: "睡眠", value: String(format: "%.1f 小时", sleep))
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    private var baselineComplete: Bool {
        (model.baseline?.isComplete ?? false)
    }

    private var baselineHint: String {
        guard let count = model.baseline?.sampleCount else { return "" }
        return count < 7 ? "基线学习中\n\(count)/7 天" : "基线完善中\n\(count)/30 天"
    }

    private func metricRow(icon: String, color: Color, label: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 22)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
        }
    }

    // MARK: - 压力卡

    private func stressCard(snapshot: IWySnapshot) -> some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("当前压力")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    StatusDot(color: IWyTheme.color(for: snapshot.stress))
                    Text(snapshot.stress.label)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(IWyTheme.color(for: snapshot.stress))
                }
                Text(snapshot.stress.hint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                StressHeatmap(cells: heatmapCells)
            }
        }
    }

    /// 最近 7 天 × 24 小时热力图数据（从时间线取当天，历史天暂无 → 用当天）
    private var heatmapCells: [(date: Date, level: StressLevel?)] {
        model.stressTimeline.map { ($0.hour, $0.level) }
    }

    // MARK: - 习惯区

    private var habitsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今日习惯")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(HabitKind.allCases, id: \.self) { kind in
                    HabitCard(kind: kind,
                              progress: model.progress(for: kind),
                              streak: model.streak(for: kind)) {
                        model.logHabit(kind)
                    }
                }
            }
        }
    }

    // MARK: - 洞察

    private var insightSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("洞察")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            ForEach(model.insights) { insight in
                InsightCard(insight: insight)
            }
        }
    }

    // MARK: - 冷启动

    private var warmingUpCard: some View {
        IWyCard {
            VStack(spacing: 14) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 40))
                    .foregroundStyle(IWyTheme.brand)
                Text(model.isRefreshing ? "正在读取健康数据…" : "正在建立你的基线")
                    .font(.headline)
                Text("保持手表正常佩戴，iWy 会在积累 7 天数据后开始出分。\n数据只在本机处理。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - 习惯卡

struct HabitCard: View {
    let kind: HabitKind
    let progress: HabitProgress
    let streak: Int
    let onLog: () -> Void

    var body: some View {
        Button(action: onLog) {
            IWyCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(kind.emoji)
                            .font(.title2)
                        Spacer()
                        if progress.isComplete {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(IWyTheme.recovery)
                        }
                    }
                    Text(kind.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    ProgressView(value: progress.ratio)
                        .tint(progress.isComplete ? IWyTheme.recovery : IWyTheme.brand)
                    HStack {
                        Text("\(Int(progress.current))/\(Int(progress.target))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                        if streak > 0 {
                            Label("\(streak)", systemImage: "flame.fill")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 洞察卡

struct InsightCard: View {
    let insight: Insight

    private var tint: Color {
        switch insight.kind {
        case .positive: return IWyTheme.recovery
        case .warning: return IWyTheme.caution
        case .neutral: return IWyTheme.brand
        }
    }

    private var icon: String {
        switch insight.kind {
        case .positive: return "arrow.up.right.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .neutral: return "info.circle.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .font(.title3)
            VStack(alignment: .leading, spacing: 3) {
                Text(insight.title)
                    .font(.subheadline.weight(.semibold))
                Text(insight.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(tint.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
