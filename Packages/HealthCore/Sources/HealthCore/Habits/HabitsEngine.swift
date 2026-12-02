import Foundation

/// 习惯类型（V1.0 内置四种，V1.1 开放自定义）
public enum HabitKind: String, Codable, CaseIterable, Sendable {
    case water      // 喝水
    case breathing  // 呼吸
    case sunlight   // 晒太阳
    case mood       // 记录感受

    public var label: String {
        switch self {
        case .water: return "喝水"
        case .breathing: return "呼吸"
        case .sunlight: return "晒太阳"
        case .mood: return "心情"
        }
    }

    public var defaultTarget: Double {
        switch self {
        case .water: return 8      // 杯
        case .breathing: return 3  // 次/天
        case .sunlight: return 20  // 分钟
        case .mood: return 1       // 次
        }
    }

    public var emoji: String {
        switch self {
        case .water: return "💧"
        case .breathing: return "🌬️"
        case .sunlight: return "☀️"
        case .mood: return "😊"
        }
    }
}

/// 一次习惯打卡（手表快记 / 手机打卡共用）
public struct HabitLog: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let kind: HabitKind
    public let date: Date
    /// 增量：水 1 杯 / 呼吸 1 次 / 晒太阳分钟数 / 情绪 1
    public let amount: Double
    /// 乐观锁：outbox 幂等合并用（同一 id 取 revision 大者）
    public let revision: Int
    /// 打卡来源
    public enum Source: String, Codable, Sendable {
        case watch, phone, widget
    }
    public let source: Source

    public init(id: UUID = UUID(), kind: HabitKind, date: Date = Date(), amount: Double, revision: Int = 1, source: Source) {
        self.id = id
        self.kind = kind
        self.date = date
        self.amount = amount
        self.revision = revision
        self.source = source
    }
}

/// 单日习惯进度
public struct HabitProgress: Identifiable, Codable, Equatable, Sendable {
    public let kind: HabitKind
    public var current: Double
    public var target: Double

    public init(kind: HabitKind, current: Double = 0, target: Double? = nil) {
        self.kind = kind
        self.current = current
        self.target = target ?? kind.defaultTarget
    }

    public var id: String { kind.rawValue }
    public var isComplete: Bool { current >= target }
    public var ratio: Double { target > 0 ? min(current / target, 1) : 0 }
}

public enum HabitsEngine {
    /// 把当日打卡列表汇总成进度
    public static func progress(for kind: HabitKind, logs: [HabitLog], target: Double? = nil, calendar: Calendar = .current) -> HabitProgress {
        let start = calendar.startOfDay(for: Date())
        let todayLogs = logs.filter {
            $0.kind == kind && $0.date >= start && $0.date < calendar.date(byAdding: .day, value: 1, to: start)!
        }
        let amount = todayLogs.reduce(0) { $0 + $1.amount }
        return HabitProgress(kind: kind, current: amount, target: target)
    }

    /// 连续完成天数（截至昨天或今天，只要今天未完成不打断昨日 streak 计算）
    public static func streak(for kind: HabitKind, logs: [HabitLog], target: Double? = nil, calendar: Calendar = .current, today: Date = Date()) -> Int {
        let t = target ?? kind.defaultTarget
        // 按天聚合
        var byDay: [Date: Double] = [:]
        for log in logs where log.kind == kind {
            let day = calendar.startOfDay(for: log.date)
            byDay[day, default: 0] += log.amount
        }
        guard !byDay.isEmpty else { return 0 }

        var day = calendar.startOfDay(for: today)
        // 今天还没完成不算断（先跳过今天）
        if (byDay[day] ?? 0) < t {
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = prev
        }
        var streak = 0
        while (byDay[day] ?? 0) >= t {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return streak
    }

    /// 简单徽章规则
    public static func badges(for streak: Int) -> [String] {
        var badges: [String] = []
        if streak >= 3 { badges.append("🌱 三日新芽") }
        if streak >= 7 { badges.append("🌿 一周常青") }
        if streak >= 30 { badges.append("🌳 月度之树") }
        if streak >= 100 { badges.append("🌲 百日森林") }
        return badges
    }
}
