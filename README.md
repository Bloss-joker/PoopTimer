# 带薪拉屎计时器 (PoopTimer)

iOS 17+ · SwiftUI · SwiftData

里程碑式开发,当前进度:**里程碑 0-6(工程骨架 + 计时核心 + 工作时段/有效时长 + 结果卡片/历史 + 统计/收益 + 本地通知 + 运动检测自动停止)**。

## 在 Mac 上运行

1. 用 Xcode 打开 `PoopTimer.xcodeproj`
2. 顶部选择任意 iPhone 模拟器,按 ⌘R 运行

真机运行:选中 Target → Signing & Capabilities → 勾选 Automatically manage signing 并选择你的 Team;Bundle Identifier 目前是占位符 `com.example.PoopTimer`,建议改成你自己的(如 `com.你的名字.pooptimer`)。

## 里程碑 5-6 验证清单

**通知(模拟器可测)**

- [ ] 首次启动弹出通知权限请求(拒绝后可在设置页重新请求)
- [ ] 把工作时段设为包含下一个整点(如 08:00-23:59),等到整点收到「是否开拉?」
- [ ] 长按通知 → 点「开拉」:开始计时,当天剩余整点提醒被取消
- [ ] 点「忽略」:不影响后续整点提醒
- [ ] 计时开始后 3 分钟收到「还在拉吗?」(**当前测试值 3 分钟,正式上线改为 20 分钟**,改 `NotificationService.timeoutInterval`)
- [ ] 点「在拉」:重置提醒,再等 3 分钟又来一条;点「不拉了」:停止计时
- [ ] 当天已拉过 → 不再收到整点提醒;周六/周日不提醒
- [ ] 设置页可查看通知权限状态,拒绝后可跳系统设置开启

**运动检测(必须真机,模拟器无运动数据)**

- [ ] 首次计时触发「运动与健身」权限弹窗,允许
- [ ] 计时中起身行走约 3 秒 → 自动停止并弹出结果卡片
- [ ] 锁屏(不杀 App)→ 解锁时若在步行 → 立即停止(补算);若已坐下 → 需手动/超时兜底
- [ ] 计时中杀 App 重开 → 恢复计时并检测运动状态

里程碑 1-4 的验证项应全部仍然通过。

## 已知边界(后续里程碑修复)

- 下班自动停止仅 App 在前台时生效;后台被挂起的场景由"重开补算"兜底
- 记录不可修改/删除,数据修正里程碑 7 上线
- App 图标暂为默认空白图标
- 法定节假日不识别(仅周六周日)

## 目录结构

```
PoopTimer/
├── PoopTimerApp.swift          # App 入口:创建数据库、装配并注入服务
├── Models/
│   ├── PoopRecord.swift        # 拉屎记录(SwiftData)
│   └── WorkSchedule.swift      # 工作时段(SwiftData,分钟数存储)
├── Services/
│   ├── TimerService.swift      # 计时状态机:开始/停止/下班自动停止/持久化/恢复补算
│   ├── NotificationService.swift # 整点提醒、超时提醒的调度与操作处理
│   ├── MotionService.swift     # 运动检测:起身行走 3 秒自动停止、回前台补算
│   ├── StatisticsService.swift # 周/月范围与聚合统计(纯函数)
│   └── EarningsService.swift   # 收益计算:时薪 = 月薪 ÷ 21.75 ÷ 每日工作小时数
├── Views/
│   ├── RootTabView.swift       # 三个 Tab + scenePhase 处理
│   ├── TimerView.swift         # 计时主页(开拉/结束/带薪提示)
│   ├── StatisticsView.swift    # 周/月统计 + 柱状图 + 全部记录
│   ├── SettingsView.swift      # 工作时段增删改 + 通知权限 + 月薪
│   └── Components/
│       └── ResultCardView.swift # 停止后的结果卡片
└── Utilities/
    ├── AppStorageKeys.swift    # UserDefaults 键名统一管理
    └── WorkTimeCalculator.swift # 有效带薪时长计算(纯函数)
```
