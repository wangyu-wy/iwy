import Foundation

/// 跨设备下发的轻量快照：iPhone → Apple Watch / 桌面小组件 / 表盘组件共用。
/// 保持小体积：只带"抬腕 1 秒能读完"的信息。
public struct IWySnapshot: Codable, Equatable, Sendable {
    public var generatedAt: Date
    public var recoveryScore: Int
    public var recoveryBandRaw: String
    public var stressRaw: String
    public var heartRate: Double?
    public var latestHRV: Double?
    public var sleepHours: Double?
    public var waterCups: Double
    public var waterTarget: Double

    public init(
        generatedAt: Date = Date(),
        recoveryScore: Int,
        recoveryBandRaw: String,
        stressRaw: String,
        heartRate: Double? = nil,
        latestHRV: Double? = nil,
        sleepHours: Double? = nil,
        waterCups: Double = 0,
        waterTarget: Double = 8
    ) {
        self.generatedAt = generatedAt
        self.recoveryScore = recoveryScore
        self.recoveryBandRaw = recoveryBandRaw
        self.stressRaw = stressRaw
        self.heartRate = heartRate
        self.latestHRV = latestHRV
        self.sleepHours = sleepHours
        self.waterCups = waterCups
        self.waterTarget = waterTarget
    }

    public var recoveryBand: RecoveryBand {
        RecoveryBand(rawValue: recoveryBandRaw) ?? .yellow
    }

    public var stress: StressLevel {
        StressLevel(rawValue: stressRaw) ?? .moderate
    }

    /// 表盘组件/手表端样例
    public static let sample = IWySnapshot(
        recoveryScore: 72,
        recoveryBandRaw: RecoveryBand.green.rawValue,
        stressRaw: StressLevel.calm.rawValue,
        heartRate: 62,
        latestHRV: 48,
        sleepHours: 7.5,
        waterCups: 3,
        waterTarget: 8
    )
}

/// 共享快照存取：通过 App Group UserDefaults 让主 App、小组件、表盘组件读到同一份数据。
public enum SharedSnapshotStore {
    public static let suiteName = "group.com.iwy.shared"
    private static let key = "iwy.snapshot.latest"

    public static func save(_ snapshot: IWySnapshot) {
        guard let defaults = UserDefaults(suiteName: suiteName) else { return }
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: key)
        }
    }

    public static func load() -> IWySnapshot? {
        guard let defaults = UserDefaults(suiteName: suiteName),
              let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(IWySnapshot.self, from: data)
    }
}
