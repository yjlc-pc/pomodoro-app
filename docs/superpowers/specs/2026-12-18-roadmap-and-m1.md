# 项目方向与 0.1.0 卫生版 — 设计

2026-12-18 · grilling 共同理解

## 定位

- **可发布的开源桌面番茄钟应用**，同时保持作者本人日常使用的质量。
- 核心价值：**任务驱动专注** —— 待办 → 一键开专注 → 时长归因到待办，
  计时只是手段；不自动勾选完成，避免误标。
- 保留计时、待办、统计/历史、背景音乐四大模块。

## 平台与形态

- 正式目标：**Linux 桌面 + Android，全功能对齐**。
- Android 决策：
  - 后台计时：持久化目标时间戳的状态机 + 原生前台服务常驻通知（Dart Timer 不负责后台计时）。
  - 计时中展示：常驻通知代替浮动胶囊；不做悬浮窗权限。
  - 音乐源：SAF 目录授权，保持「一个文件夹就是一个歌单」。
  - 音乐集成：媒体通知 + 后台播放（MediaSession / 音频会话）。

## 开源化

- 分发渠道：源码 + GitHub Release（tar.gz / RPM），Flatpak 等以后再说。
- **公开版移除私有外部联动**；个人分支保留该联动，自用仍走 repack.sh，
  公开主线升级时手动 rebase。
- 语言与文档：引入 i18n 框架（ARB / gen-l10n），首版不要求全量覆盖；
  界面默认中文，首批导航/计时操作/确认弹窗已迁移中英。
- 发布门禁：GitHub Actions 跑 `flutter analyze --no-fatal-infos` + `flutter test`；
  推送 `v*` tag 构建 Linux release 并上传产物。

## 路线图

| 里程碑 | 内容 | 完成标准 |
|---|---|---|
| **M1 · 0.1.0 卫生版** | 删私有联动；内嵌 `third_party/m3e_player*`；i18n 脚手架；README/构建文档；CI + tag 自动出 Linux 产物；二进制改名 `pomodoro_app` | 外部用户能按 README 构建安装，CI 绿，Release 可下载 |
| **M2 · 0.2 专注归因**（机动，可后置） | 待办累计专注次数/时长（自然完成才计入）、卡片展示；不自动完成 | 选待办 → 专注 → 在待办上能看到投入 |
| **M3 · Android 全功能对齐**（当前开工；手机↔电脑联动暂缓） | 核心三页 + 设置/音乐、前台服务通知、SAF 音乐库、媒体通知、后台播放 | Android 上锁屏计时准点、音乐可后台播、功能与 Linux 对齐 |

## M1 实施要点

- 公开 `main` 分支删除私有联动模块及 `main.dart` 中的定时同步接线。
- `../../player/packages/*` 路径依赖复制到 `third_party/`，使仓库可从全新 clone 构建。
- pubspec 版本 0.1.0+3；RPM spec 同步 0.1.0。
- 打包脚本抽出 `scripts/package-linux.sh`（CI 与 repack.sh 共用），不绑定本机路径。
- CI 使用稳定版 Flutter；Linux 构建依赖安装 `clang cmake ninja-build pkg-config libgtk-3-dev rpm-build`。

## 2026-12-18 追加

- 手机↔电脑的基本联动（共享目录快照同步 / WebDAV）经评估暂缓，先完成 Android 全功能对齐。
- 已完成待办的宽屏行为：卡片内边距收紧、隐藏描述、整体 Opacity 0.5、done 网格间距 8，并在完成 30 天后从宽屏 done 网格折叠（`TodoItem.completedAt`，旧数据回退 `createdAt`）；数据与窄屏列表不变。

## M3 · Android 全功能对齐实现要点

- **依赖**：`audio_service: ^0.18.19`、`media_kit_libs_android_audio: ^1.3.8`。
- **原生（Kotlin）**：
  - `TimerService`：`specialUse` 前台服务，常驻通知（`setUsesChronometer` / `setChronometerCountDown`）显示倒计时，动作「暂停 / 继续 / 跳过」经 `PendingIntent` 回到服务并转发 Dart（`dev.pomodoro/events` → `onTimerAction`）。
  - `MainActivity` 继承 `AudioServiceActivity`；`dev.pomodoro/native` 处理方法：`updateTimer`、`stopTimer`、`notifyPhaseComplete`、`requestNotificationPermission`、`pickMusicFolder`（SAF `ACTION_OPEN_DOCUMENT_TREE`，递归复制音频到 `filesDir/music/<目录名>/`）。
  - 权限：`POST_NOTIFICATIONS`、`FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_SPECIAL_USE`、`FOREGROUND_SERVICE_MEDIA_PLAYBACK`、`WAKE_LOCK`；声明 `TimerService`、audio_service 的 `AudioService` 与 `MediaButtonReceiver`。
- **Dart**：
  - `PomodoroTimer.toSnapshot()/restoreSnapshot()`：运行中记录 `endAtEpochMs`，恢复时按墙钟重算，过期则补完成一次并触发统计/提示；暂停记录剩余毫秒。
  - `TimerNotificationBridge`：启动时恢复快照，随计时器状态变化持久化并同步通知；阶段切换发提醒；非 Android 只持久化不调原生。
  - `AndroidNative`：SAF 目录选择与通知权限请求。
  - `MusicAudioHandler`：把 `MusicController.player` 桥接到 `audio_service` 的 `mediaItem` / `playbackState` / 控制回调。
- **不申请悬浮窗权限**；Android 用系统通知替代全局浮动胶囊。
