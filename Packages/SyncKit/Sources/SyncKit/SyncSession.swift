import Foundation
import HealthCore

#if canImport(WatchConnectivity)
import WatchConnectivity

/// WatchConnectivity 会话封装（iOS/watchOS）。
///  - iPhone 端：下发快照（applicationContext）+ 接收快记消息
///  - Watch 端：发送快记（sendMessageData 优先，不可达时 transferUserInfo）+ 接收快照
/// Swift 6 并发：单例固定在主线程使用（WCSession 回调经 DispatchQueue.main 分发）。
@MainActor
public final class SyncSession: NSObject, WCSessionDelegate {
    public static let shared = SyncSession()

    // 回调（主线程）
    public var onSnapshot: ((IWySnapshot) -> Void)?
    public var onQuickLogs: (([QuickLogMessage]) -> Void)?

    private let snapshotKey = "iwy.snapshot"
    private let quickLogKey = "iwy.quicklog"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    /// public：AppModel / WatchModel 各自持有独立实例（同一进程多实例是设计意图）
    public override init() {
        super.init()
    }

    /// 激活（App 启动时调用一次）
    public func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    // MARK: iPhone → Watch：下发快照

    public func sendSnapshot(_ snapshot: IWySnapshot) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated,
              let data = try? encoder.encode(snapshot),
              let dict = try? JSONSerialization.jsonObject(with: data) else { return }
        try? session.updateApplicationContext([snapshotKey: dict])
    }

    // MARK: Watch → Phone：发送快记

    public func sendQuickLog(_ message: QuickLogMessage) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard let data = try? encoder.encode([message]) else { return }

        if session.activationState == .activated, session.isReachable {
            session.sendMessageData(data, replyHandler: nil, errorHandler: nil)
        } else {
            // 离线队列：transferUserInfo 保证最终送达
            session.transferUserInfo([quickLogKey: data])
        }
    }

    // MARK: WCSessionDelegate

    nonisolated public func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error {
            #if DEBUG
            print("[SyncKit] activation error: \(error.localizedDescription)")
            #endif
        }
    }

    #if os(iOS)
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        // 多表切换：重新激活以接收新表的消息
        session.activate()
    }
    #endif
    // MARK: 接收
    // WCSessionDelegate 的回调方法在任意线程被调用，因此标记 nonisolated：
    // 它们只做解析，再经 DispatchQueue.main 跳回主线程回调（见下方 handle* 方法）。

    nonisolated public func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        handleQuickLogData(messageData)
    }

    nonisolated public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let dict = applicationContext[snapshotKey] as? [String: Any] else { return }
        handleSnapshotDict(dict)
    }

    nonisolated public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        if let data = userInfo[quickLogKey] as? Data {
            handleQuickLogData(data)
        }
        if let dict = userInfo[snapshotKey] as? [String: Any] {
            handleSnapshotDict(dict)
        }
    }

    // MARK: 解析
    // nonisolated 解析 + 主线程派发：onQuickLogs/onSnapshot 保证在主线程触发。

    nonisolated private func handleQuickLogData(_ data: Data) {
        guard let messages = try? decoder.decode([QuickLogMessage].self, from: data) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onQuickLogs?(messages)
        }
    }

    nonisolated private func handleSnapshotDict(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let snapshot = try? decoder.decode(IWySnapshot.self, from: data) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onSnapshot?(snapshot)
            SharedSnapshotStore.save(snapshot)
        }
    }
}

#else

/// 非 Apple 平台占位（仅 macOS/Linux 编译路径；真实实现见上方 canImport(WatchConnectivity) 分支）
@MainActor
public final class SyncSession {
    public static let shared = SyncSession()
    public var onSnapshot: ((IWySnapshot) -> Void)?
    public var onQuickLogs: (([QuickLogMessage]) -> Void)?
    public func activate() {}
    public func sendSnapshot(_ snapshot: IWySnapshot) {}
    public func sendQuickLog(_ message: QuickLogMessage) {}
}

#endif
