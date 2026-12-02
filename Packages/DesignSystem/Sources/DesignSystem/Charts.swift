import SwiftUI
import HealthCore

/// 迷你趋势图（趋势页/洞察卡内嵌）
public struct MiniTrendChart: View {
    public let values: [Double]
    public var bandLow: Double?
    public var bandHigh: Double?
    public var color: Color = .accentColor

    public init(values: [Double], bandLow: Double? = nil, bandHigh: Double? = nil, color: Color = .accentColor) {
        self.values = values
        self.bandLow = bandLow
        self.bandHigh = bandHigh
        self.color = color
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                if let low = bandLow, let high = bandHigh, high > low {
                    let scale = valueScale(includingBand: true)
                    let yLow = geo.size.height * (1 - normalized(low, scale))
                    let yHigh = geo.size.height * (1 - normalized(high, scale))
                    Rectangle()
                        .fill(color.opacity(0.10))
                        .frame(height: max(2, abs(yHigh - yLow)))
                        .position(x: geo.size.width / 2, y: (yLow + yHigh) / 2)
                }
                if values.count >= 2 {
                    Path { path in
                        let scale = valueScale(includingBand: false)
                        for (index, value) in values.enumerated() {
                            let x = geo.size.width * CGFloat(index) / CGFloat(values.count - 1)
                            let y = geo.size.height * (1 - normalized(value, scale))
                            if index == 0 {
                                path.move(to: CGPoint(x: x, y: y))
                            } else {
                                path.addLine(to: CGPoint(x: x, y: y))
                            }
                        }
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .frame(height: 80)
    }

    struct Scale { let min: Double; let max: Double }

    func valueScale(includingBand: Bool) -> Scale {
        var all = values
        if includingBand {
            if let low = bandLow { all.append(low) }
            if let high = bandHigh { all.append(high) }
        }
        let lo = (all.min() ?? 0)
        let hi = (all.max() ?? 1)
        let pad = max((hi - lo) * 0.15, 0.5)
        return Scale(min: lo - pad, max: hi + pad)
    }

    func normalized(_ value: Double, _ scale: Scale) -> Double {
        guard scale.max > scale.min else { return 0.5 }
        return min(max((value - scale.min) / (scale.max - scale.min), 0), 1)
    }
}

/// 压力热力图（7 列 × N 行，趋势页）
public struct StressHeatmap: View {
    public let cells: [(date: Date, level: StressLevel?)]
    public var columns: Int = 7

    public init(cells: [(date: Date, level: StressLevel?)], columns: Int = 7) {
        self.cells = cells
        self.columns = columns
    }

    public var body: some View {
        let rows = Int(ceil(Double(cells.count) / Double(max(columns, 1))))
        VStack(alignment: .leading, spacing: 4) {
            ForEach(0..<max(rows, 1), id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<columns, id: \.self) { col in
                        let index = row * columns + col
                        if index < cells.count, let level = cells[index].level {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(IWyTheme.color(for: level).opacity(0.85))
                                .frame(height: 16)
                        } else {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color.gray.opacity(0.15))
                                .frame(height: 16)
                        }
                    }
                }
            }
        }
    }
}
