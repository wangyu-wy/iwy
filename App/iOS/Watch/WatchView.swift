import SwiftUI
import HealthCore
import DesignSystem

/// 手表 Tab：连接/同步状态 + 快记记录（含手表端打卡的合并结果）。
struct WatchView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statusCard
                    quickLogStats
                    recentLogsCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("手表")
        }
    }

    // MARK: - 状态卡

    private var statusCard: some View {
        IWyCard {
            VStack(spacing: 14) {
                Image(systemName: "applewatch")
                    .font(.system(size: 44))
                    .foregroundStyle(IWyTheme.brand)

                Text(syncTitle)
                    .font(.headline)

                if let last = model.lastSyncDate {
                    Text("最近同步 " + relative(last))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("手表端可查看恢复分、当前压力，并一键快记喝水、呼吸、晒太阳和心情。快记通过 WatchConnectivity 同步回手机。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var syncTitle: String {
        model.snapshot == nil ? "等待首次同步" : "已与 iPhone 配对同步"
    }

    // MARK: - 今日快记统计

    private var quickLogStats: some View {
        HStack(spacing: 12) {
            ForEach(HabitKind.allCases, id: \.self) { kind in
                miniStat(kind: kind)
            }
        }
    }

    private func miniStat(kind: HabitKind) -> some View {
        let progress = model.progress(for: kind)
        return IWyCard {
            VStack(spacing: 6) {
                Text(kind.emoji)
                    .font(.title3)
                Text("\(Int(progress.current))/\(Int(progress.target))")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(progress.isComplete ? IWyTheme.recovery : .primary)
                Text(kind.label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 最近记录

    private var recentLogsCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("最近快记")
                    .font(.subheadline.weight(.semibold))

                let recent = Array(model.quickLogs.sorted { $0.date > $1.date }.prefix(10))
                if recent.isEmpty {
                    Text("还没有记录。在手表上按一下快记按钮试试。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(recent) { log in
                        HStack(spacing: 12) {
                            Text(log.kind.emoji)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(log.kind.label)
                                    .font(.subheadline.weight(.medium))
                                Text(relative(log.date))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if log.amount > 1 {
                                Text("×\(Int(log.amount))")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            sourceTag(log.source)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func sourceTag(_ source: HabitLog.Source) -> some View {
        Text(sourceLabel(source))
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.secondary.opacity(0.12))
            .clipShape(Capsule())
            .foregroundStyle(.secondary)
    }

    private func sourceLabel(_ source: HabitLog.Source) -> String {
        switch source {
        case .watch: return "手表"
        case .phone: return "手机"
        case .widget: return "小组件"
        }
    }

    private func relative(_ date: Date) -> String {
        let fmt = RelativeDateTimeFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.unitsStyle = .abbreviated
        return fmt.localizedString(for: date, relativeTo: Date())
    }
}
