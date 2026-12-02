import XCTest
@testable import SyncKit
import HealthCore

final class OutboxMergeTests: XCTestCase {

    func testMergeNewAndDuplicate() {
        let log1 = HabitLog(kind: .water, date: Date(), amount: 1, revision: 1, source: .watch)
        let msg1 = QuickLogMessage(habitLog: log1)

        // 第一次合并：新增
        let (logs1, result1) = OutboxMerger.merge(incoming: [msg1], into: [])
        XCTAssertEqual(result1.added, 1)
        XCTAssertEqual(logs1.count, 1)

        // 重复投递（相同内容）→ 忽略
        let (logs2, result2) = OutboxMerger.merge(incoming: [msg1], into: logs1)
        XCTAssertFalse(result2.changed)
        XCTAssertEqual(result2.ignored, 1)
        XCTAssertEqual(logs2.count, 1)
    }

    func testRevisionWins() {
        let id = UUID()
        let date = Date()
        let old = QuickLogMessage(id: id, kindRaw: "water", date: date, amount: 1, revision: 1, sourceRaw: "watch")
        let new = QuickLogMessage(id: id, kindRaw: "water", date: date, amount: 2, revision: 2, sourceRaw: "watch")

        let (logs, result) = OutboxMerger.merge(incoming: [old, new], into: [])
        XCTAssertEqual(result.added, 1)
        XCTAssertEqual(result.updated, 1)
        XCTAssertEqual(logs.first { $0.id == id }?.amount, 2)

        // 旧消息后到 → 忽略
        let (logs2, result2) = OutboxMerger.merge(incoming: [old], into: logs)
        XCTAssertFalse(result2.changed)
        XCTAssertEqual(logs2.first { $0.id == id }?.amount, 2)
    }

    func testInvalidMessageIgnored() {
        let bad = QuickLogMessage(id: UUID(), kindRaw: "unknown", date: Date(), amount: 1, revision: 1, sourceRaw: "watch")
        let (logs, result) = OutboxMerger.merge(incoming: [bad], into: [])
        XCTAssertEqual(result.ignored, 1)
        XCTAssertTrue(logs.isEmpty)
    }

    func testQuickLogMessageRoundtrip() throws {
        let log = HabitLog(kind: .breathing, date: Date(), amount: 1, revision: 3, source: .widget)
        let message = QuickLogMessage(habitLog: log)
        let data = try JSONEncoder().encode(message)
        let decoded = try JSONDecoder().decode(QuickLogMessage.self, from: data)
        XCTAssertEqual(decoded, message)
        XCTAssertEqual(decoded.habitLog, log)
    }
}
