import WidgetKit
import SwiftUI
import HealthCore
import DesignSystem

// MARK: - 时间线

/// 每 30 分钟刷新一次读取共享快照；快记通过主 App/手表落地，小组件本身不写健康数据。
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: Date(), snapshot: SharedSnapshotStore.load() ?? .sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: SharedSnapshotStore.load() ?? .sample)
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date())!
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: IWySnapshot
}

// MARK: - 视图

struct SnapshotWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        switch family {
        case .systemSmall: smallView
        case .systemMedium: mediumView
        default: smallView
        }
    }

    private var snapshot: IWySnapshot { entry.snapshot }

    private var smallView: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "heart.circle.fill")
                    .foregroundStyle(IWyTheme.color(for: snapshot.recoveryBand))
                    .font(.caption)
                Text("iWy")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            HStack(alignment: .center, spacing: 8) {
                Text("\(snapshot.recoveryScore)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(IWyTheme.color(for: snapshot.recoveryBand))
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.recoveryBand.label)
                        .font(.caption2.weight(.semibold))
                    if let hr = snapshot.heartRate {
                        Text(String(format: "♥ %.0f", hr))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.pink)
                    }
                }
                Spacer()
            }
        }
        .widgetBackground()
    }

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                Text("\(snapshot.recoveryScore)")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(IWyTheme.color(for: snapshot.recoveryBand))
                Text(snapshot.recoveryBand.label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 5) {
                if let hr = snapshot.heartRate {
                    row(icon: "heart.fill", color: .pink, text: String(format: "%.0f bpm", hr))
                }
                if let hrv = snapshot.latestHRV {
                    row(icon: "waveform.path.ecg", color: .red, text: String(format: "%.0f ms", hrv))
                }
                if let sleep = snapshot.sleepHours {
                    row(icon: "moon.zzz.fill", color: .indigo, text: String(format: "%.1f h", sleep))
                }
                row(icon: "drop.fill", color: .blue,
                    text: "\(Int(snapshot.waterCups))/\(Int(snapshot.waterTarget)) 杯")
            }
            Spacer()
        }
        .widgetBackground()
    }

    private func row(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(color)
                .frame(width: 14)
            Text(text)
                .font(.caption.monospacedDigit())
        }
    }
}

// MARK: - Widget 定义

struct IWySnapshotWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "iwy.snapshot.widget", provider: SnapshotProvider()) { entry in
            SnapshotWidgetView(entry: entry)
        }
        .configurationDisplayName("iWy 恢复快照")
        .description("恢复分、心率、睡眠与饮水一目了然。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 快记小组件（点按写共享标记，由主 App 消化）

struct QuickLogProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickLogEntry {
        QuickLogEntry(date: Date())
    }
    func getSnapshot(in context: Context, completion: @escaping (QuickLogEntry) -> Void) {
        completion(QuickLogEntry(date: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickLogEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .hour, value: 4, to: Date())!
        completion(Timeline(entries: [QuickLogEntry(date: Date())], policy: .after(next)))
    }
}

struct QuickLogEntry: TimelineEntry {
    let date: Date
}

struct QuickLogWidgetView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "drop.fill")
                .font(.title2)
                .foregroundStyle(.blue)
            Text("+1 杯水")
                .font(.caption.weight(.semibold))
        }
        .widgetBackground()
        .widgetURL(URL(string: "iwy://quicklog/water"))
    }
}

// MARK: - Bundle

@main
struct IWyWidgets: WidgetBundle {
    var body: some Widget {
        IWySnapshotWidget()
    }
}

// MARK: - 兼容（iOS 17 无 .containerBackground modifier 的写法）

extension View {
    func widgetBackground() -> some View {
        containerBackground(for: .widget) {
            Color.clear
        }
    }
}
