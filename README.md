# 带薪拉屎计时器 (PoopTimer)

iOS 17+ · SwiftUI · SwiftData

里程碑式开发,当前进度:**里程碑 0-1(工程骨架 + 计时核心)**。

## 在 Mac 上运行

1. 用 Xcode 打开 `PoopTimer.xcodeproj`
2. 顶部选择任意 iPhone 模拟器,按 ⌘R 运行

真机运行:选中 Target → Signing & Capabilities → 勾选 Automatically manage signing 并选择你的 Team;Bundle Identifier 目前是占位符 `com.example.PoopTimer`,建议改成你自己的(如 `com.你的名字.pooptimer`)。

## 里程碑 1 验证清单

- [ ] 点「开拉」→ 计时开始,秒数实时跳动
- [ ] 点「结束」→ 回到初始界面,显示「上次:X 分钟」
- [ ] 开拉 → 上滑杀掉 App → 重新打开 → 计时仍在进行,已用时间连续
- [ ] 多次开拉/结束,不崩溃

## 已知边界(后续里程碑修复)

- 有效时长暂 = 实际时长,尚未按工作时段截断(里程碑 2)
- 隔天恢复会原样继续计时,不会自动结算(里程碑 2)
- 「上次:X 分钟」仅本次运行期间显示,重开 App 后消失(里程碑 3 做历史列表)
- 自动停止(运动检测)里程碑 6 上线
- App 图标暂为默认空白图标

## 目录结构

```
PoopTimer/
├── PoopTimerApp.swift          # App 入口:创建数据库、注入 TimerService
├── Models/
│   └── PoopRecord.swift        # 拉屎记录(SwiftData)
├── Services/
│   └── TimerService.swift      # 计时状态机:开始/停止/持久化/恢复
├── Views/
│   ├── RootTabView.swift       # 三个 Tab
│   ├── TimerView.swift         # 计时主页(开拉/结束)
│   ├── StatisticsView.swift    # 占位(里程碑 3-4)
│   └── SettingsView.swift      # 占位(里程碑 2)
└── Utilities/
    └── AppStorageKeys.swift    # UserDefaults 键名统一管理
```
