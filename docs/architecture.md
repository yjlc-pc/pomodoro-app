# 代码架构

应用按 **feature 优先** 组织，每个 feature 内部再分 `domain` / `data` / `platform` / `presentation`。
界面与交互行为不依赖文件位置；重构目录时以测试与 golden 截图兜底。

## 目录结构

```
lib/
  main.dart                          # 仅调用 bootstrap()
  l10n/                              # ARB 生成的本地化代码
  src/
    app/                             # 应用装配与外壳
      app_services.dart              # 创建服务、连接跨模块副作用、bootstrap()
      app.dart                       # PomodoroApp（Provider + MaterialApp）与 DesktopRoot
      desktop_window.dart            # 桌面无边框窗口配置
      legacy_prefs_migration.dart    # Linux 旧 app-id 配置迁移
      main_shell.dart                # 四页 IndexedStack 外壳、响应式布局、快捷键
      shell_navigation.dart          # 导航目的地单一数据源 + 手表侧栏
      shell_shortcuts.dart           # 桌面 Space / R / S 快捷键分发
      phase_announcer.dart           # 阶段切换 SnackBar 播报
    core/                            # 跨 feature 的通用能力
      audio/chime_player.dart        # SoLoud 提示音
      format/date_formats.dart       # 日期格式化
      layout/breakpoints.dart        # 响应式断点
      theme/app_theme.dart           # M3 主题
      widgets/                       # AnimatedCheck / PageBackdrop / WindowTitleBar
    features/
      timer/
        domain/                      # PomodoroTimer 状态机、设置值对象、阶段、快照
        data/                        # TimerNotificationBridge（快照持久化 + Android 通知）
        presentation/                # TimerScreen 及拆分的 Hero / Controls / Ring / Sidebar 等
      todos/
        domain/                      # TodoItem / TodoStore / 完成项退休策略 / 分组纯函数
        presentation/                # TodoScreen、TodoPanel、List/Card Tile、Sheet、SettleTracker
      stats/
        domain/                      # FocusStatsStore + DailyStat / PeriodSummary 模型
        presentation/                # StatsScreen、图表、汇总、近 7 天派生函数
      history/
        presentation/                # HistoryScreen、汇总栏、周期列表
      settings/
        domain/                      # SettingsController（写穿持久化）
        presentation/                # SettingsScreen、行组件、背景与音乐设置
      music/
        domain/                      # MusicController / MusicLibrary 扫描
        platform/                    # Android 原生通道、audio_service handler
        presentation/                # MusicButton 播放器界面
```

test/
  app/                               # 主壳/整页 widget 测试
  core/                              # 通用组件与主题测试
  features/<feature>/                # 与 lib/src/features 对应的领域/界面测试
  golden_shots_test.dart             # 四页 × 多尺寸 × 明暗参考截图（GOLDEN_WRITE=1 生成）
  shots/                             # 参考截图
  support/                           # 测试辅助（静音音乐引擎等）
```

## 依赖方向

- `presentation` 可以依赖本 feature 的 `domain`、其他 feature 的 `domain`（只读状态）以及 `core`。
- `domain` 不依赖 `presentation`，也不依赖具体 UI。
- `app` 负责把所有 feature 的 Store / Controller 接起来；跨模块副作用（统计写入、提示音、触感、通知）集中在 `AppServices.initialize()`。
- 公共组件放 `core/widgets`；只属于某个 feature 的组件留在该 feature 的 `presentation`。

## 新增功能时放哪里

- 新的领域规则/纯计算：对应 feature 的 `domain/`，并补单元测试。
- 新的独占界面组件：对应 feature 的 `presentation/`，文件名用小写 snake_case，类名去掉私有下划线以便跨文件复用。
- 新的跨页面能力（主题、断点、全局 widget）：`core/`。
- 新的启动接线或全局副作用：`app/app_services.dart`，不要再塞回 `main.dart`。

## 关键约定

- **UI 不变式**：纯重构不改变 widget 树结构、间距与颜色；`flutter test`（含 golden）必须全绿。
- **单一数据源**：设置由 `SettingsController` 写穿，`PomodoroTimer` 通过监听跟随；待办与统计各自为 `ChangeNotifier`。
- **完成项退休**：宽屏卡片与计时侧栏的已完成后条目统一用 `isDoneVisibleInWideLayout`（30 天，`completedAt ?? createdAt`），窄屏不受影响。
- **分组纯函数**：`partitionTodoSections` 处理 pending / settling / done 分组，方便单测和复用。
