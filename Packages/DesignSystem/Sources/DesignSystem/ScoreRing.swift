import SwiftUI
import HealthCore

/// 大号分数环（今日页 / 小组件共用）
public struct ScoreRing: View {
    public let score: Int
    public let color: Color
    public var lineWidth: CGFloat = 18
    public var size: CGFloat = 140
    public var subtitle: String = ""

    public init(score: Int, color: Color, lineWidth: CGFloat = 18, size: CGFloat = 140, subtitle: String = "") {
        self.score = score
        self.color = color
        self.lineWidth = lineWidth
        self.size = size
        self.subtitle = subtitle
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(score) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text("\(score)")
                    .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: size * 0.09, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("恢复分 \(score)，满分 100")
    }
}

/// 小尺寸状态点（列表/卡片角落）
public struct StatusDot: View {
    public let color: Color
    public var size: CGFloat = 10

    public init(color: Color, size: CGFloat = 10) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

/// 通用卡片容器
public struct IWyCard<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: .rect(cornerRadius: 16))
    }
}
