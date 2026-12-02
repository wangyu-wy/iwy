import SwiftUI
import DesignSystem

/// 引导流程：3 页 —— 欢迎 / 数据授权说明 / 工作方式科普（基线=和过去的自己比）。
/// 完成后写入 UserDefaults 标记，App 启动时据此跳过。
struct OnboardingView: View {
    @State private var page = 0
    private let onFinish: () -> Void

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcomePage.tag(0)
                permissionPage.tag(1)
                howItWorksPage.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button(action: next) {
                Text(page == 2 ? "开始使用 iWy" : "继续")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(IWyTheme.brand)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(Color(.systemBackground))
    }

    private func next() {
        if page < 2 {
            withAnimation { page += 1 }
        } else {
            onFinish()
        }
    }

    // MARK: - Page 1 欢迎

    private var welcomePage: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "heart.circle.fill")
                .font(.system(size: 84))
                .foregroundStyle(IWyTheme.brand, IWyTheme.recovery)
            Text("iWy")
                .font(.largeTitle.bold())
            Text("看懂身体的压力与恢复，\n和过去的自己比。")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Page 2 权限

    private var permissionPage: some View {
        VStack(spacing: 24) {
            Spacer()
            Text("先授权，再说话")
                .font(.title2.bold())

            VStack(alignment: .leading, spacing: 16) {
                permissionRow(icon: "heart.fill", color: .pink,
                              title: "心率与心率变异性",
                              detail: "HRV（SDNN）与静息心率是恢复分的原料")
                permissionRow(icon: "moon.zzz.fill", color: .indigo,
                              title: "睡眠",
                              detail: "睡眠时长与深睡占比影响恢复评分")
                permissionRow(icon: "wind", color: .teal,
                              title: "呼吸率",
                              detail: "辅助判断身体负荷（可选）")
                permissionRow(icon: "drop.fill", color: .blue,
                              title: "饮水写入",
                              detail: "手表上快记的一杯水会写回健康 App")
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20))

            Text("数据只留在你的设备与 iCloud 里，我们不上传任何健康数据。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func permissionRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Page 3 工作方式

    private var howItWorksPage: some View {
        VStack(spacing: 24) {
            Spacer()
            Text("iWy 怎么工作？")
                .font(.title2.bold())

            VStack(alignment: .leading, spacing: 18) {
                stepRow(number: "1",
                        title: "建立你的基线",
                        detail: "前 7 天只是观察期。iWy 记录你 HRV、静息心率的正常波动范围。")
                stepRow(number: "2",
                        title: "和过去的自己比",
                        detail: "今天的恢复分不是和别人比赛，是你自己 30 天水平的相对位置。")
                stepRow(number: "3",
                        title: "每一分都能解释",
                        detail: "点开恢复分可以看到每个因素贡献了多少，没有黑盒。")
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number)
                .font(.title3.bold())
                .frame(width: 34, height: 34)
                .background(IWyTheme.brand.opacity(0.15))
                .foregroundStyle(IWyTheme.brand)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
