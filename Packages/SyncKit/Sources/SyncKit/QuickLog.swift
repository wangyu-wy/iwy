import Foundation
import HealthCore

/// 跨设备传输的快记消息（手表 → 手机）。设计原则：
///  - id 全局唯一（生成端 UUID）
///  - revision 乐观锁：同 id 后到且 revision 更大者覆盖，否则忽略
public struct QuickLogMessage: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let kindRaw: String
    public let date: Date
    public let amount: Double
    public let revision: Int
    public let sourceRaw: String

    public init(id: UUID, kindRaw: String, date: Date, amount: Double, revision: Int, sourceRaw: String) {
        self.id = id
        self.kindRaw = kindRaw
        self.date = date
        self.amount = amount
        self.revision = revision
        self.sourceRaw = sourceRaw
    }

    public init(habitLog: HabitLog) {
        self.id = habitLog.id
        self.kindRaw = habitLog.kind.rawValue
        self.date = habitLog.date
        self.amount = habitLog.amount
        self.revision = habitLog.revision
        self.sourceRaw = habitLog.source.rawValue
    }

    public var habitLog: HabitLog? {
        guard let kind = HabitKind(rawValue: kindRaw),
              let source = HabitLog.Source(rawValue: sourceRaw) else { return nil }
        return HabitLog(id: id, kind: kind, date: date, amount: amount, revision: revision, source: source)
    }

    public static func message(kind: HabitKind, date: Date = Date(), amount: Double, source: HabitLog.Source, revision: Int = 1) -> QuickLogMessage {
        QuickLogMessage(
            id: UUID(),
            kindRaw: kind.rawValue,
            date: date,
            amount: amount,
            revision: revision,
            sourceRaw: source.rawValue
        )
    }
}

/// outbox 幂等合并器（watchYou 验证过的 id+revision 模式）
public enum OutboxMerger {
    public struct MergeResult: Equatable, Sendable {
        public let added: Int
        public let updated: Int
        public let ignored: Int
        public var changed: Bool { added > 0 || updated > 0 }
    }

    /// 把 incoming 合并进 existing（不修改传入数组，返回新序列）。
    /// 规则：
    ///  - 新 id → added
    ///  - 同 id 且 incoming.revision > existing.revision → updated
    ///  - 同 id 且 revision 相同但内容不同（补传修正）→ updated
    ///  - 其余（旧 revision、完全相同）→ ignored
    public static func merge(
        incoming: [QuickLogMessage],
        into existing: [HabitLog]
    ) -> (logs: [HabitLog], result: MergeResult) {
        var byID: [UUID: HabitLog] = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        var added = 0, updated = 0, ignored = 0

        for message in incoming {
            guard let log = message.habitLog else {
                ignored += 1
                continue
            }
            if let current = byID[log.id] {
                if log.revision > current.revision {
                    byID[log.id] = log
                    updated += 1
                } else if log.revision == current.revision && log != current {
                    byID[log.id] = log
                    updated += 1
                } else {
                    ignored += 1
                }
            } else {
                byID[log.id] = log
                added += 1
            }
        }

        return (byID.values.sorted { $0.date < $1.date },
                MergeResult(added: added, updated: updated, ignored: ignored))
    }
}
