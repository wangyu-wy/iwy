import Foundation

/// 快照构建（纯函数）
public enum SnapshotBuilder {
    public static func build(
        recovery: RecoveryScore,
        stress: StressLevel,
        heartRate: Double?,
        latestHRV: Double?,
        lastSleep: SleepNightSummary?,
        water: HabitProgress,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> IWySnapshot {
        IWySnapshot(
            generatedAt: now,
            recoveryScore: recovery.score,
            recoveryBandRaw: recovery.band.rawValue,
            stressRaw: stress.rawValue,
            heartRate: heartRate,
            latestHRV: latestHRV,
            sleepHours: lastSleep?.totalHours,
            waterCups: water.current,
            waterTarget: water.target
        )
    }
}
