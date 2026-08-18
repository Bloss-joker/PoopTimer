# 带薪拉屎计时器 (PoopTimer)

iOS 17+ · SwiftUI · SwiftData

里程碑式开发,当前进度:**里程碑 0-7 全部完成(v1 功能齐备)**:工程骨架 + 计时核心 + 工作时段/有效时长 + 结果卡片/历史 + 统计/收益 + 本地通知 + 运动检测自动停止 + 数据修正。

## 在 Mac 上运行

1. 用 Xcode 打开 `PoopTimer.xcodeproj`
2. 顶部选择任意 iPhone 模拟器,按 ⌘R 运行

真机运行:选中 Target → Signing & Capabilities → 勾选 Automatically manage signing 并选择你的 Team;Bundle Identifier 目前是占位符 `com.example.PoopTimer`,建议改成你自己的(如 `com.你的名字.pooptimer`)。

## 里程碑 7 验证清单

**误触保护**

- [ ] 开拉后 5 秒内点「结束」:不生成记录(统计页无新记录),主页显示橙色提示「时长不足 5 秒,本次未记录」
- [ ] 5 秒后正常结束:正常生成记录

**60 分钟上限**

- [ ] 计时超过 60 分钟后结束:记录保留在历史中并标记「超时不计入」,结果卡片提示不计入统计与收益
- [ ] 统计总时长/次数/收益/柱状图不包含超时记录;与上次对比也跳过超时记录
- [ ] 把超时记录修正到 60 分钟以内:自动恢复计入统计
- [ ] 60 分钟以内(含恰好 60 分钟):正常计入

**秒级时长显示**

- [ ] 结果卡片:实际/带薪时长显示到秒(如「15 分 32 秒」),收益仍是「X.XX 元」(按分钟计算)
- [ ] 对比文案:首拉显示「今日首拉!打开局面!」,否则显示「比上次长/短 X」;差距不足 1 秒显示「与上次持平」
- [ ] 主页「上次:实际 … · 带薪 …」、统计页概览与记录列表同样显示到秒

**数据修正**

- [ ] 统计页点击任意记录 → 弹出修正页(日期/开始时间只读)
- [ ] 输入新的实际时长(分钟)→ 预览新结束时间与新的带薪时长
- [ ] 保存后:记录更新,统计/柱状图/收益立即刷新
- [ ] 改到跨下班时间:带薪时长按工作时段截断,不会多算
- [ ] 时长输入 0 或负数:保存按钮禁用
- [ ] 记录不能删除(设计如此)

**时段与提醒边界**

- [ ] 添加/修改与已有时段重叠的时段 → 弹「时段与已有时段重叠」,无法保存
- [ ] 相邻时段(如 08:00-12:00 与 12:00-13:00)可正常保存
- [ ] 计时中、当天首拉结束后,不再收到整点提醒(含快速开拉/结束的竞态场景)

里程碑 1-6 的验证项应全部仍然通过。

## 已知边界

- 下班自动停止仅 App 在前台时生效;后台被挂起的场景由"重开补算"兜底
- 超时提醒当前为测试值 3 分钟(`NotificationService.timeoutInterval`),正式上线改回 20 分钟
- 运动检测必须真机测试,模拟器无运动数据
- 回前台补算策略:解锁时若在步行,不立即停止,继续监测持续步行 3 秒才停(防解锁瞬间短暂走动误触发);若已坐下则无法补算,靠超时提醒/手动停止兜底
- 法定节假日不识别(仅周六周日)
- App 图标暂为默认空白图标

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
│   └── EarningsService.swift   # 收益计算(按分钟):时薪 = 月薪 ÷ 21.75 ÷ 每日工作小时数
├── Views/
│   ├── RootTabView.swift       # 三个 Tab + scenePhase 处理
│   ├── TimerView.swift         # 计时主页(开拉/结束/带薪提示)
│   ├── StatisticsView.swift    # 周/月统计 + 柱状图 + 记录列表(点击修正)
│   ├── SettingsView.swift      # 工作时段增删改 + 通知权限 + 月薪
│   └── Components/
│       ├── ResultCardView.swift # 停止后的结果卡片
│       └── RecordEditSheet.swift # 记录修正弹窗(仅改实际时长)
└── Utilities/
    ├── AppStorageKeys.swift    # UserDefaults 键名统一管理
    ├── WorkTimeCalculator.swift # 有效带薪时长计算(纯函数)
    └── DurationFormat.swift    # 时长格式化(精确到秒)
```
