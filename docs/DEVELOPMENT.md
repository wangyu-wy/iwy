# iWy 开发指南（Mac 编译与运行）

> 本仓库在 Windows 上编写源码；所有 Apple 平台编译、运行、测试都在 Mac 上完成。
> **没有 Mac？** 见文末「§8 无 Mac 工作流」：GitHub Actions 云端编译 + TestFlight 真机安装，全程不需要苹果电脑。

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

## 8. 无 Mac 工作流（GitHub Actions 云端编译）

没有苹果电脑时，用免费 GitHub 云端 macOS 机器完成编译验证与真机安装：

### 8.1 云端编译验证（已配置，零操作）

仓库已带 `.github/workflows/ios-build.yml`，push 到 GitHub 后自动：

1. `ubuntu` 机器跑 HealthCore / SyncKit 的 `swift test`（算法单测）。
2. `macos-14` 机器跑 `xcodegen generate` + `xcodebuild` 编译 iOS 与 watchOS 两个 scheme（模拟器构建，`CODE_SIGNING_ALLOWED=NO`，无需任何证书）。

在仓库 Actions 页看结果：绿灯 = 工程可编译，红灯 = 点开日志把报错发回来修。

### 8.2 真机安装到 iPhone / Apple Watch（一次性设置，约 15 分钟）

需要：Apple ID（免费账号即可）、iPhone 数据线（仅首次）。

1. **付费开发者账号（可选但推荐）**：$99/年 Apple Developer Program 才能用 TestFlight 分发。免费 Personal Team 也可以真机安装，但 App 7 天过期需要重装。
2. **注册设备**：
   - 有 Mac 借用一次：Xcode → Devices and Simulators → 勾 Connect via network，之后云端构建可用无线。
   - 完全没有 Mac：用 [appsign.dev](https://appsign.dev) 或 AltStore/Sideloadly 等第三方服务签名安装（免费账号 7 天有效期限制同样存在）。
3. **证书与描述文件（云端生成）**：仓库 Actions 里加一步 `fastlane match` 或用 [Codemagic](https://codemagic.io)（免费 500 分钟/月）托管签名，它可以在无 Mac 的机器上完成「创建证书 → 注册设备 → 生成 ipa → 装到手机」全流程。
4. **TestFlight 分发（推荐路径）**：
   - Apple Developer Program ($99/年) → App Store Connect 创建 App（Bundle ID `com.iwy.app`）。
   - Codemagic/Actions 里 `xcodebuild archive` + `altool --upload-app` 上传构建版本。
   - iPhone 上装 TestFlight App → 安装 iWy → 手表 App 会自动出现在手表 App Store 里。

### 8.3 推荐的无 Mac 组合

| 目标 | 方案 | 成本 |
|------|------|------|
| 验证代码能编译 | 本仓库 Actions（已配置） | 免费 |
| 自己手机上长期用 | Codemagic 托管签名 + TestFlight | $99/年 |
| 上架 App Store | 同上 + App Store Connect 提审 | $99/年 |
| 短期体验（7 天） | AltStore / Sideloadly + 免费 Apple ID | 免费 |

### 8.4 Claude/Agent 协作闭环

在本机（Windows）改代码 → `git push` → Actions 自动编译 → 报错日志贴回对话 → 修复 → 再 push。等效于「有一台只会报编译错误的 Mac」。
