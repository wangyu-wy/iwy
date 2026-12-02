import SwiftUI
import HealthCore
import DesignSystem

/// 快记页：四种习惯各一个大按钮，按下即发（haptic 反馈）。
struct QuickLogView: View {
    @EnvironmentObject var model: WatchModel

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                row(kind: .water, tint: .blue, icon: "drop.fill", detail: "+1 杯")
                row(kind: .breathing, tint: .teal, icon: "wind", detail: "+1 次")
                row(kind: .sunlight, tint: .orange, icon: "sun.max.fill", detail: "+10 分钟", amount: 10)
                row(kind: .mood, tint: .yellow, icon: "face.smiling", detail: "记一笔")

                if let sent = model.lastSent {
                    Text("已发送 \(sent.formatted(date: .omitted, time: .shortened))")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("快记")
    }

    private func row(kind: HabitKind, tint: Color, icon: String, detail: String, amount: Double = 1) -> some View {
        Button {
            model.quickLog(kind, amount: amount)
        } label: {
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 0) {
                    Text(kind.label)
                        .font(.system(size: 14, weight: .semibold))
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "plus.circle")
                    .foregroundStyle(tint)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }
}
