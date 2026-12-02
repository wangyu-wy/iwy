import WidgetKit
import SwiftUI
import HealthCore
import DesignSystem

/// 表盘组件（accessory widgets）：watchOS 10+ 的表盘 Complex Data 区。
/// 数据源：App Group 快照（手机下发 / 手表 App 刷新时写入）。
struct AccessorySnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> AccessoryEntry {
        AccessoryEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (AccessoryEntry) -> Void) {
        completion(AccessoryEntry(date: Date(), snapshot: SharedSnapshotStore.load() ?? .sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AccessoryEntry>) -> Void) {
        let entry = AccessoryEntry(date: Date(), snapshot: SharedSnapshotStore.load() ?? .sample)
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date())!
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct AccessoryEntry: TimelineEntry {
    let date: Date
    let snapshot: IWySnapshot
}

struct AccessorySnapshotView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AccessoryEntry

    var body: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .accessoryCorner: corner
        default: circular
        }
    }

    private var snapshot: IWySnapshot { entry.snapshot }
    private var tint: Color { IWyTheme.color(for: snapshot.recoveryBand) }

    // 圆形：分数环
    private var circular: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.3), lineWidth: 4)
            Circle()
                .trim(from: 0, to: CGFloat(snapshot.recoveryScore) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(snapshot.recoveryScore)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    // 矩形：分数 + 压力 + 心率
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "heart.circle.fill")
                    .foregroundStyle(tint)
                    .font(.caption)
                Text("\(snapshot.recoveryScore) · \(snapshot.recoveryBand.label)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
            }
            HStack(spacing: 8) {
                if let hr = snapshot.heartRate {
                    Label(String(format: "%.0f", hr), systemImage: "heart.fill")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.pink)
                }
                HStack(spacing: 3) {
                    Circle()
                        .fill(IWyTheme.color(for: snapshot.stress))
                        .frame(width: 6, height: 6)
                    Text(snapshot.stress.label)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text("💧 \(Int(snapshot.waterCups))/\(Int(snapshot.waterTarget))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    // 内联：单行文字（表盘顶部/底部条）
    private var inline: some View {
        Text("恢复 \(snapshot.recoveryScore) \(snapshot.stress.label)")
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .containerBackground(for: .widget) { Color.clear }
    }

    // 角落：分数 + 环形进度
    private var corner: some View {
        Text("\(snapshot.recoveryScore)")
            .font(.system(size: 24, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(tint)
            .widgetLabel {
                Text(snapshot.recoveryBand.label)
            }
            .containerBackground(for: .widget) { Color.clear }
    }
}

struct IWyAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "iwy.accessory.snapshot", provider: AccessorySnapshotProvider()) { entry in
            AccessorySnapshotView(entry: entry)
        }
        .configurationDisplayName("iWy 恢复分")
        .description("表盘上直接看恢复分与压力状态。")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

@main
struct IWyWatchWidgets: WidgetBundle {
    var body: some Widget {
        IWyAccessoryWidget()
    }
}
