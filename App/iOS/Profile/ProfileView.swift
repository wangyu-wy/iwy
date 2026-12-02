import SwiftUI
import HealthCore
import DesignSystem

/// 我的 Tab：徽章、基线状态、数据权限入口、订阅（V1.0 全免费占位）、隐私声明。
struct ProfileView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    baselineCard
                    badgesCard
                    dataCard
                    subscriptionCard
                    privacyFooter
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("我的")
        }
    }

    // MARK: - 基线状态

    private var baselineCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("个人基线")
                    .font(.subheadline.weight(.semibold))
                if let baseline = model.baseline {
                    ProgressView(value: min(Double(baseline.sampleCount), 30), total: 30)
                        .tint(IWyTheme.brand)
                    HStack {
                        Text(baseline.isComplete
                             ? "完整基线（30 天）已建立"
                             : "已积累 \(baseline.sampleCount)/30 天")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(baseline.isReliable ? "出分中" : "学习中")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(baseline.isReliable ? IWyTheme.recovery : IWyTheme.caution)
                    }
                    if let hrvP75 = model.baseline?.hrvP75, hrvP75 > 0 {
                        Text(String(format: "HRV 正常带 %.0f–%.0f ms · 静息心率 %.0f–%.0f bpm",
                                    baseline.hrvP25, baseline.hrvP75,
                                    baseline.restingHRP25, baseline.restingHRP75))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("数据积累中，7 天后开始出分。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 徽章墙

    private var badgesCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("成就徽章")
                    .font(.subheadline.weight(.semibold))

                // 取四种习惯中最高连击作为展示（V1.0 规则）
                let streaks = HabitKind.allCases.map { model.streak(for: $0) }
                let best = streaks.max() ?? 0
                let all = HabitsEngine.badges(for: best)

                if all.isEmpty {
                    Text("连续打卡 3 天解锁第一枚徽章 🌱")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 10) {
                        ForEach(all, id: \.self) { badge in
                            Text(badge)
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(IWyTheme.recovery.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    Text("当前最高连击 \(best) 天")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 数据与权限

    private var dataCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("数据与权限")
                    .font(.subheadline.weight(.semibold))

                HStack {
                    Label("健康数据授权", systemImage: "heart.text.square.fill")
                        .font(.subheadline)
                    Spacer()
                    Text(model.healthAuthorized ? "已授权" : "未授权")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(model.healthAuthorized ? IWyTheme.recovery : IWyTheme.caution)
                }

                if !model.healthAuthorized {
                    Button("重新请求授权") {
                        Task { await model.requestHealthAndRefresh() }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                    Label("打开系统设置", systemImage: "gear")
                        .font(.subheadline)
                }

                Button("立即刷新数据") {
                    Task { await model.refresh() }
                }
                .font(.subheadline)
            }
        }
    }

    // MARK: - 订阅（V1.0 占位）

    private var subscriptionCard: some View {
        IWyCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("iWy Plus")
                    .font(.subheadline.weight(.semibold))
                Text("V1.0 全部功能免费。未来订阅将包含：长周期报告、更多自定义习惯、iCloud 同步。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Label("当前版本：免费体验版", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(IWyTheme.brand)
            }
        }
    }

    private var privacyFooter: some View {
        VStack(spacing: 4) {
            Text("iWy 不上传任何健康数据。所有计算都在设备本地完成，快照仅在你自己的 iPhone 与 Apple Watch 之间传输。")
            Text("iWy v1.0 · 本地优先")
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .padding(.top, 8)
    }
}
