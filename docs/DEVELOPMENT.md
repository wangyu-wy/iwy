# iWy 开发指南（Mac 编译与运行）

> 本仓库在 Windows 上编写源码；所有 Apple 平台编译、运行、测试都在 Mac 上完成。
> 无第三方依赖，全部是本地 Swift Package + 系统框架（SwiftUI / HealthKit / WatchConnectivity / WidgetKit）。

## 1. 环境要求

| 工具 | 版本 | 用途 |
|------|------|------|
| macOS | 14+ | Xcode 15 运行需求 |
| Xcode | 15+（含 iOS 17 / watchOS 10 SDK） | 编译 |
| XcodeGen | 2.38+ | 由 project.yml 生成 .xcodeproj |
| Apple Developer 账号 | 免费 Personal Team 即可真机调试 | 签名 |

安装 XcodeGen：

```bash
brew install xcodegen
```

## 2. 生成工程并编译

```bash
cd iwy
xcodegen generate          # 读取 project.yml → iwy.xcodeproj
open iwy.xcodeproj
```

在 Xcode 中：

1. 选择 `iWy` scheme → iPhone 模拟器（iOS 17+）→ Cmd+R 运行。
2. 选择 `iWyWatch` scheme → Apple Watch 模拟器（watchOS 10+）→ Cmd+R 运行。
   - 也可以在 iPhone 模拟器运行后，用 "Product → Destination" 选 paired Watch。
3. 表盘组件（`iWyWatchWidgets`）随手表 App 一起构建；长按表盘 → 编辑 → 添加 "iWy 恢复分"。
4. 手机小组件（`iWyWidgets`）随主 App 一起构建；长按桌面 → 添加 "iWy 恢复快照"。

命令行编译检查（不打开 IDE）：

```bash
xcodebuild -project iwy.xcodeproj -scheme iWy -destination 'generic/platform=iOS Simulator' build
xcodebuild -project iwy.xcodeproj -scheme iWyWatch -destination 'generic/platform=watchOS Simulator' build
```

## 3. 跑单元测试

```bash
# 算法核心（SwiftPM 包独立测试，不依赖 Xcode 工程）
cd Packages/HealthCore && swift test && cd ../..
cd Packages/SyncKit && swift test && cd ../..

# 或在 Xcode 里 Cmd+U
```

算法一致性已在 Windows 上用 Python 交叉验证：`tools/algorithm-crosscheck/crosscheck.py`
（percentile 插值、恢复分、压力分档、睡眠会话合并、习惯连击，26 项断言全通过）。

## 4. 签名与 Capability（真机/发布）

| Target | 必需 Capability |
|--------|-----------------|
| iWy | HealthKit、App Groups (`group.com.iwy.shared`)、URL Scheme `iwy` |
| iWyWatch | HealthKit（可选，V1 手表不直接读）、App Groups（同上） |
| iWyWidgets | App Groups（同上） |
| iWyWatchWidgets | App Groups（同上） |

XcodeGen 自动生成的 entitlements 需要手动补一次（或把以下片段加进 project.yml 的 target settings）：

- App Groups：`group.com.iwy.shared`（四个 target 都要）
- URL Scheme：`iwy`（主 App；Xcode 的 Info → URL Types 添加，或 INFOPLIST 注入）

Xcode 里：Target → Signing & Capabilities → + Capability → App Groups，勾选/输入 `group.com.iwy.shared`。
真机调试用免费 Personal Team 即可，App Group 对同一 Apple ID 的设备组生效。

## 5. 目录速览

```
App/                  iOS 主 App（4 Tab + Onboarding）
  iOS/Support/        AppModel（状态中枢）、HealthDataService（HealthKit 适配）
WatchApp/             watchOS App（概览 + 快记）
Widgets/              iOS 小组件（恢复快照）
WatchWidgets/         表盘组件（accessory circular/rectangular/inline/corner）
Packages/
  HealthCore/         领域模型 + 算法（基线、恢复分、压力、睡眠、习惯）+ HealthKit 封装
  SyncKit/            WatchConnectivity 封装 + 快记 outbox 幂等合并（id + revision）
  DesignSystem/       色板、分数环、卡片、迷你折线、压力热力图
tools/algorithm-crosscheck/   Python 算法交叉验证（Windows 上跑）
docs/                 PRD 与设计文档
project.yml           XcodeGen 工程定义（改 target 结构后重跑 xcodegen generate）
```

## 6. 数据流（一张图记住）

```
HealthKit ──> HealthDataService（35 天样本）
                │
                ▼
        DailyAggregator ──> Baseline(P25-P75) ──> RecoveryCalculator(0-100)
                │                                    │
                ▼                                    ▼
        StressClassifier(24h 分档)          SnapshotBuilder → IWySnapshot
                                                     │
                                     SharedSnapshotStore(App Group) ⇄ Widgets
                                                     │
                                             SyncSession(WatchConnectivity) ⇄ Watch
                                                                                   │
                                                          手表快记 → QuickLogMessage(id+revision)
                                                                     → OutboxMerger → 手机合并 → 回写 HealthKit
```

## 7. 已知边界（V1.0）

- 恢复分需要 ≥7 天数据（冷启动显示"基线学习中"，出分前显示占位 50 分）。
- 压力时间线按小时判定，只用当日心率/HRV 相对基线；夜间 0-6 点样本少会显示灰色块。
- 手表快记走 WatchConnectivity，无网络也能达（transferUserInfo 离线队列）；重复消息由 id+revision 幂等去重。
- 订阅（iWy Plus）为占位，V1.0 无 StoreKit 代码。
- Windows 侧无法编译 Swift UI 层；SwiftPM 包的纯逻辑已用 swift test 语义对应的 Python 对照全量验证。
