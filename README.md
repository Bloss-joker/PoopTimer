# 带薪拉屎计时器 (PoopTimer)

iOS 17+ · SwiftUI · SwiftData

里程碑式开发,当前进度:**里程碑 0-4(工程骨架 + 计时核心 + 工作时段/有效时长 + 结果卡片/历史 + 统计/收益)**。

## 在 Mac 上运行

1. 用 Xcode 打开 `PoopTimer.xcodeproj`
2. 顶部选择任意 iPhone 模拟器,按 ⌘R 运行

真机运行:选中 Target → Signing & Capabilities → 勾选 Automatically manage signing 并选择你的 Team;Bundle Identifier 目前是占位符 `com.example.PoopTimer`,建议改成你自己的(如 `com.你的名字.pooptimer`)。

## 里程碑 3-4 验证清单

先确认已有工作时段和几条历史记录,然后:

**结果卡片(里程碑 3)**
- [ ] 首次停止:弹出结果卡片,显示实际/带薪时长、收益、"首拉"
- [ ] 第二次停止:卡片显示"比上次多/少 X 分钟"或"与上次持平"
- [ ] 点"关闭"卡片消失,回到计时页
- [ ] 下班自动停止时同样弹出卡片

**统计页(里程碑 3-4)**
- [ ] "全部记录"列表按时间倒序显示,每行有日期、起止时间、带薪/实际时长
- [ ] 周视图:总带薪时长、总次数、平均、最长与记录一致
- [ ] 月视图:范围正确(1 号到月末)
- [ ] 柱状图每日数值与当天记录吻合
- [ ] 设置月薪(如 20000)后,总收益 = 总带薪时长 × 时薪;月薪留空收益为 0

**设置页(bug 修复)**
- [ ] 点击已有时段 → 修改时间并保存,计算按新时段生效
- [ ] 删除时段(左滑删除,或编辑页「删除该时段」),计算立即更新

里程碑 1-2 的验证项应全部仍然通过。

## 已知边界(后续里程碑修复)

- 自动停止(运动检测)里程碑 6 上线
- 下班自动停止仅 App 在前台时生效;后台被挂起的场景由"重开补算"兜底
- 记录不可修改/删除,数据修正里程碑 7 上线
- App 图标暂为默认空白图标

## 目录结构

```
PoopTimer/
├── PoopTimerApp.swift          # App 入口:创建数据库、注入 TimerService
├── Models/
│   ├── PoopRecord.swift        # 拉屎记录(SwiftData)
│   └── WorkSchedule.swift      # 工作时段(SwiftData,分钟数存储)
├── Services/
│   ├── TimerService.swift      # 计时状态机:开始/停止/下班自动停止/持久化/恢复补算
│   ├── StatisticsService.swift # 周/月范围与聚合统计(纯函数)
│   └── EarningsService.swift   # 收益计算:时薪 = 月薪 ÷ 21.75 ÷ 每日工作小时数
├── Views/
│   ├── RootTabView.swift       # 三个 Tab
│   ├── TimerView.swift         # 计时主页(开拉/结束/带薪提示)
│   ├── StatisticsView.swift    # 周/月统计 + 柱状图 + 全部记录
│   ├── SettingsView.swift      # 工作时段增删 + 月薪设置
│   └── Components/
│       └── ResultCardView.swift # 停止后的结果卡片
└── Utilities/
    ├── AppStorageKeys.swift    # UserDefaults 键名统一管理
    └── WorkTimeCalculator.swift # 有效带薪时长计算(纯函数)
```
