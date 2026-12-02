# iWy — 读懂身体压力，养成好习惯

iPhone 为主控端、Apple Watch 为感知端的「压力恢复 + 习惯养成」健康 App。
对标 StressWatch / Grow，参考开源实现 [Pulsr](https://github.com/0xCodez/pulsr) 与 [watchYou](https://github.com/Yurken/watchYou) 的架构。

- 产品文档：[docs/PRD-v0.1.md](docs/PRD-v0.1.md)
- Mac 编译指南：[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)
- 算法交叉验证：[tools/algorithm-crosscheck/crosscheck.py](tools/algorithm-crosscheck/crosscheck.py)

## 结构

```
project.yml              # XcodeGen 工程定义（在 Mac 上 xcodegen 生成 .xcodeproj）
App/                     # iOS 主 App（今日 / 趋势 / 手表 / 我的 四 Tab）
WatchApp/                # watchOS App（概览 / 压力 / 快记）
Widgets/                 # iOS 桌面小组件
WatchWidgets/            # watchOS 表盘组件（圆形/角标/矩形）
Packages/HealthCore/     # 模型 + 基线/恢复分/压力/洞察/习惯算法（纯 Swift 可单测）
Packages/SyncKit/        # WatchConnectivity 封装 + QuickLog outbox 幂等合并
Packages/DesignSystem/   # 主题色 / 分数环 / 卡片组件
tools/                   # 算法 Python 交叉验证
```

## 核心原则

1. **手机是脑，手表是手**：计算与配置全在 iPhone，手表只展示摘要 + 3 秒快记。
2. **和过去的自己比**：一切分数基于个人 30 天基线（P25–P75），冷启动 7 天出分。
3. **可解释**：每个分数都能展开"为什么"。
4. **本地优先**：无账号、无上传；HealthKit 数据不出设备。
