import SwiftUI
import HealthCore
import DesignSystem

/// 手表主页：抬腕即读——恢复分环、当前压力、今日喝水、快记入口。
struct OverviewView: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                recoverySection
                stressSection
                waterSection
                quickLogButtons
            }
        }
        .navigationTitle("iWy")
    }

    // MARK: 恢复分

    private var recoverySection: some View {
        VStack(spacing: 4) {
            if let snap = model.snapshot {
                ZStack {
                    Circle()
                        .stroke(IWyTheme.color(for: snap.recoveryBand).opacity(0.25), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: CGFloat(snap.recoveryScore) / 100)
                        .stroke(IWyTheme.color(for: snap.recoveryBand),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(snap.recoveryScore)")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(IWyTheme.color(for: snap.recoveryBand))
                        Text(snap.recoveryBand.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                }
                .frame(width: 96, height: 96)

                if let hr = snap.heartRate {
                    Label(String(format: "%.0f bpm", hr), systemImage: "heart.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.pink)
                }
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("等待 iPhone 同步")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(height: 96)
            }
        }
    }

    // MARK: 当前压力

    private var stressSection: some View {
        HStack {
            if let snap = model.snapshot {
                Circle()
                    .fill(IWyTheme.color(for: snap.stress))
                    .frame(width: 8, height: 8)
                Text(snap.stress.label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(IWyTheme.color(for: snap.stress))
            } else {
                Text("压力 —")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: 今日喝水

    private var waterSection: some View {
        HStack {
            Text("💧")
            if let snap = model.snapshot {
                Text("\(Int(snap.waterCups))/\(Int(snap.waterTarget)) 杯")
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("— 杯")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: 快记按钮

    private var quickLogButtons: some View {
        VStack(spacing: 6) {
            NavigationLink {
                QuickLogView()
            } label: {
                Label("快记", systemImage: "plus.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(IWyTheme.brand)

            // 一键喝水（最高频动作直达）
            Button {
                model.quickLog(.water)
            } label: {
                Label("+1 杯水", systemImage: "drop.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.blue)
        }
        .padding(.top, 4)
    }
}
