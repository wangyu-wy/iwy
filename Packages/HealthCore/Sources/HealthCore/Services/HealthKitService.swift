import Foundation

#if canImport(HealthKit)
import HealthKit

/// HealthKit 读取服务（iOS 端）。手表端不直接调用 HealthKit 复杂查询。
public actor HealthKitService {
    public static let shared = HealthKitService()

    public init() {}

    private let store = HKHealthStore()
    private var observerActive = false

    // MARK: 类型定义

    public static var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = []
        if let t = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .restingHeartRate) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .respiratoryRate) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .heartRate) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .stepCount) { types.insert(t) }
        if let t = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(t) }
        return types
    }

    public static var writeTypes: Set<HKSampleType> {
        var types: Set<HKSampleType> = []
        if let t = HKObjectType.quantityType(forIdentifier: .dietaryWater) { types.insert(t) }
        if let t = HKObjectType.categoryType(forIdentifier: .mindfulSession) { types.insert(t) }
        return types
    }

    // MARK: 权限

    /// 请求 HealthKit 授权（读取 + 写入）。失败抛错。
    public func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthKitError.unavailable
        }
        try await store.requestAuthorization(toShare: Self.writeTypes, read: Self.readTypes)
    }

    /// 检查授权状态（用于设置页展示）：任一读取类型已授权即视为已授权
    public func authorizationStatus() async -> Bool {
        let identifiers: [HKQuantityTypeIdentifier] = [
            .heartRateVariabilitySDNN, .restingHeartRate, .heartRate
        ]
        // authorizationStatus 是同步 API，但可能耗时，放到协作线程
        return await Task.detached { [store] in
            identifiers.contains {
                guard let type = HKObjectType.quantityType(forIdentifier: $0) else { return false }
                return store.authorizationStatus(for: type) == .sharingAuthorized
            }
        }.value
    }

    // MARK: 数值样本读取

    /// 读取某类型最近样本
    public func fetchQuantitySamples(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        start: Date,
        end: Date,
        limit: Int = 2000
    ) async throws -> [(date: Date, value: Double)] {
        guard let type = HKObjectType.quantityType(forIdentifier: identifier) else {
            throw HealthKitError.invalidType
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let results = (samples as? [HKQuantitySample])?.map { (date: $0.startDate, value: $0.quantity.doubleValue(for: unit)) } ?? []
                continuation.resume(returning: results)
            }
            store.execute(query)
        }
    }

    public func fetchHRV(start: Date, end: Date) async throws -> [HRVSample] {
        let raw = try await fetchQuantitySamples(identifier: .heartRateVariabilitySDNN, unit: HKUnit.secondUnit(with: .milli), start: start, end: end)
        return raw.map { HRVSample(value: $0.value, date: $0.date) }
    }

    public func fetchRestingHR(start: Date, end: Date) async throws -> [RestingHRSample] {
        let raw = try await fetchQuantitySamples(identifier: .restingHeartRate, unit: .count().unitDivided(by: .minute()), start: start, end: end)
        return raw.map { RestingHRSample(value: $0.value, date: $0.date) }
    }

    public func fetchRespiratory(start: Date, end: Date) async throws -> [RespiratorySample] {
        let raw = try await fetchQuantitySamples(identifier: .respiratoryRate, unit: .count().unitDivided(by: .minute()), start: start, end: end)
        return raw.map { RespiratorySample(value: $0.value, date: $0.date) }
    }

    public func fetchHeartRate(start: Date, end: Date, limit: Int = 5000) async throws -> [HeartRateSample] {
        let raw = try await fetchQuantitySamples(identifier: .heartRate, unit: .count().unitDivided(by: .minute()), start: start, end: end, limit: limit)
        return raw.map { HeartRateSample(value: $0.value, date: $0.date) }
    }

    /// 最近一次即时心率
    public func latestHeartRate(within minutes: Int = 30) async throws -> Double? {
        let now = Date()
        let start = Calendar.current.date(byAdding: .minute, value: -minutes, to: now)!
        let samples = try await fetchHeartRate(start: start, end: now, limit: 10)
        return samples.first?.value
    }

    // MARK: 睡眠

    public func fetchSleepIntervals(start: Date, end: Date) async throws -> [SleepInterval] {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw HealthKitError.invalidType
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 2000, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let results = (samples as? [HKCategorySample])?.compactMap { sample -> SleepInterval? in
                    let stage: SleepStage
                    switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
                    case .inBed: stage = .inBed
                    case .awake: stage = .awake
                    case .asleepCore: stage = .core
                    case .asleepDeep: stage = .deep
                    case .asleepREM: stage = .rem
                    default: stage = .unspecified
                    }
                    return SleepInterval(start: sample.startDate, end: sample.endDate, stage: stage)
                } ?? []
                continuation.resume(returning: results)
            }
            store.execute(query)
        }
    }

    // MARK: 写入（习惯打卡）

    /// 写入饮水（毫升）
    public func saveWaterMilliliters(_ ml: Double, at date: Date) async throws {
        guard let type = HKObjectType.quantityType(forIdentifier: .dietaryWater) else {
            throw HealthKitError.invalidType
        }
        let quantity = HKQuantity(unit: .literUnit(with: .milli), doubleValue: ml)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: date, end: date)
        try await store.save(sample)
    }

    /// 写入正念/呼吸（分钟）
    public func saveMindfulSession(minutes: Double, at date: Date) async throws {
        guard let type = HKObjectType.categoryType(forIdentifier: .mindfulSession) else {
            throw HealthKitError.invalidType
        }
        let end = date.addingTimeInterval(minutes * 60)
        let sample = HKCategorySample(type: type, value: HKCategoryValue.notApplicable.rawValue, start: date, end: end)
        try await store.save(sample)
    }

    // MARK: 后台观察

    /// 开启后台增量观察：新样本到达时发 Notification（名字 iwy.health.didUpdate）
    public func enableBackgroundDelivery() throws {
        guard !observerActive else { return }
        let types = Self.readTypes.compactMap { $0 as? HKSampleType }
        for type in types {
            let query = HKObserverQuery(sampleType: type, predicate: nil) { [weak self] _, completion, error in
                completion()
                if error == nil {
                    DispatchQueue.main.async {
                        NotificationCenter.default.post(name: .iwyHealthDidUpdate, object: nil)
                    }
                    _ = self
                }
            }
            store.execute(query)
            store.enableBackgroundDelivery(for: type, frequency: .immediate) { _, _ in }
        }
        observerActive = true
    }
}

public enum HealthKitError: LocalizedError {
    case unavailable
    case invalidType

    public var errorDescription: String? {
        switch self {
        case .unavailable: return "此设备不支持 HealthKit"
        case .invalidType: return "健康数据类型不可用"
        }
    }
}

public extension Notification.Name {
    static let iwyHealthDidUpdate = Notification.Name("iwy.health.didUpdate")
}

#else

/// 非 Apple 平台的占位（保证 SwiftPM 跨平台可编译）
public actor HealthKitService {
    public static let shared = HealthKitService()

    public init() {}

    public func requestAuthorization() async throws {
        throw HealthKitError.unavailable
    }
}

public enum HealthKitError: LocalizedError {
    case unavailable
    public var errorDescription: String? { "HealthKit 仅在 Apple 平台可用" }
}

#endif
