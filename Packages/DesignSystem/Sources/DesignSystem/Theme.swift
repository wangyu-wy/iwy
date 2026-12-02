import SwiftUI

/// 语义色板（PRD §4.4）
public enum IWyTheme {
    public static let recovery = Color(red: 0.204, green: 0.780, blue: 0.349)   // #34C759 恢复绿
    public static let caution = Color(red: 1.0, green: 0.624, blue: 0.039)      // #FF9F0A 注意黄
    public static let overload = Color(red: 1.0, green: 0.216, blue: 0.373)     // #FF375F 过载红
    public static let brand = Color(red: 0.039, green: 0.518, blue: 1.0)        // #0A84FF 品牌蓝

    /// 兼容别名
    public static let recoveryGreen = recovery
    public static let cautionYellow = caution
    public static let overloadRed = overload
    public static let brandBlue = brand

    /// 恢复色带 → 颜色
    public static func color(for band: RecoveryBand) -> Color {
        switch band {
        case .green: return recoveryGreen
        case .yellow: return cautionYellow
        case .red: return overloadRed
        }
    }

    /// 压力档位 → 颜色
    public static func color(for level: StressLevel) -> Color {
        switch level {
        case .calm: return recoveryGreen
        case .moderate: return brandBlue
        case .tense: return cautionYellow
        case .overload: return overloadRed
        }
    }
}
