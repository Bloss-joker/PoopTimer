# 带薪拉屎计时器 (PoopTimer)

iOS 17+ · SwiftUI · SwiftData

里程碑式开发,当前进度:**里程碑 0-2(工程骨架 + 计时核心 + 工作时段与有效带薪时长)**。

## 在 Mac 上运行

1. 用 Xcode 打开 `PoopTimer.xcodeproj`
2. 顶部选择任意 iPhone 模拟器,按 ⌘R 运行

真机运行:选中 Target → Signing & Capabilities → 勾选 Automatically manage signing 并选择你的 Team;Bundle Identifier 目前是占位符 `com.example.PoopTimer`,建议改成你自己的(如 `com.你的名字.pooptimer`)。

## 里程碑 2 验证清单

先在设置页添加两个时段:`08:00-11:30`、`13:00-17:00`,然后逐条验证:

- [ ] 时段内开拉 → 结束:显示「上次:实际 X 分钟 · 带薪 X 分钟」,两数相等
- [ ] 11:25 开拉,13:10 结束:实际 105 分钟,带薪 15 分钟(午休 11:30-13:00 不计入)
- [ ] 16:59 开拉,等到 17:00:自动停止,带薪 1 分钟(下班自动停止)
- [ ] 16:50 开拉 → 杀 App → 17:30 重开:自动补算,实际 40 分钟、带薪 10 分钟
- [ ] 周末或下班后开拉:显示橙色提示「不计入带薪时长」,停止后带薪 0 分钟
- [ ] 删除一个时段后立即开拉:计算按新时段生效

里程碑 1 的验证项(开拉/结束/杀 App 恢复)应全部仍然通过。

## 已知边界(后续里程碑修复)

- 「上次:X 分钟」仅本次运行期间显示,重开 App 后消失(里程碑 3 做历史列表)
- 自动停止(运动检测)里程碑 6 上线
- 下班自动停止仅 App 在前台时生效;后台被挂起的场景由"重开补算"兜底
- App 图标暂为默认空白图标

## 目录结构

```
PoopTimer/
├── PoopTimerApp.swift          # App 入口:创建数据库、注入 TimerService
├── Models/
│   ├── PoopRecord.swift        # 拉屎记录(SwiftData)
│   └── WorkSchedule.swift      # 工作时段(SwiftData,分钟数存储)
├── Services/
│   └── TimerService.swift      # 计时状态机:开始/停止/下班自动停止/持久化/恢复补算
├── Views/
│   ├── RootTabView.swift       # 三个 Tab
│   ├── TimerView.swift         # 计时主页(开拉/结束/带薪提示)
│   ├── StatisticsView.swift    # 占位(里程碑 3-4)
│   └── SettingsView.swift      # 工作时段增删(里程碑 2)
└── Utilities/
    ├── AppStorageKeys.swift    # UserDefaults 键名统一管理
    └── WorkTimeCalculator.swift # 有效带薪时长计算(纯函数,可单测)
```
