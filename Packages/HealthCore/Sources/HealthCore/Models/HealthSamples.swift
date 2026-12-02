import Foundation

// MARK: - 健康样本值类型（与 HealthKit 解耦，纯 Foundation，可单测）

/// 心率变异性样本（SDNN，毫秒）
public struct HRVSample: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let value: Double
    public let date: Date

    public init(id: UUID = UUID(), value: Double, date: Date) {
        self.id = id
        self.value = value
        self.date = date
    }
}

/// 静息心率样本（bpm）
public struct RestingHRSample: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let value: Double
    public let date: Date

    public init(id: UUID = UUID(), value: Double, date: Date) {
        self.id = id
        self.value = value
        self.date = date
    }
}

/// 呼吸率样本（次/分钟）
public struct RespiratorySample: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let value: Double
    public let date: Date

    public init(id: UUID = UUID(), value: Double, date: Date) {
        self.id = id
        self.value = value
        self.date = date
    }
}

/// 心率样本（bpm）
public struct HeartRateSample: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let value: Double
    public let date: Date

    public init(id: UUID = UUID(), value: Double, date: Date) {
        self.id = id
        self.value = value
        self.date = date
    }
}

// MARK: - 睡眠

public enum SleepStage: String, Codable, CaseIterable, Sendable {
    case inBed, awake, rem, core, deep, unspecified
}

public struct SleepInterval: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let start: Date
    public let end: Date
    public let stage: SleepStage

    public init(id: UUID = UUID(), start: Date, end: Date, stage: SleepStage) {
        self.id = id
        self.start = start
        self.end = end
        self.stage = stage
    }

    public var durationHours: Double {
        max(0, end.timeIntervalSince(start)) / 3600
    }
}

/// 一晚睡眠的汇总（归属到"醒来那天"的自然日）
public struct SleepNightSummary: Codable, Equatable, Sendable {
    public let nightOf: Date
    public var totalHours: Double
    public var deepHours: Double
    public var remHours: Double
    public var coreHours: Double
    public var awakeHours: Double

    public init(nightOf: Date, totalHours: Double, deepHours: Double, remHours: Double, coreHours: Double, awakeHours: Double) {
        self.nightOf = nightOf
        self.totalHours = totalHours
        self.deepHours = deepHours
        self.remHours = remHours
        self.coreHours = coreHours
        self.awakeHours = awakeHours
    }

    /// 深睡占比（0-1）
    public var deepRatio: Double {
        totalHours > 0 ? deepHours / totalHours : 0
    }
}
