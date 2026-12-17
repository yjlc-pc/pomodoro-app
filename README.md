# Pomodoro (番茄钟)

> A Material Design 3 Pomodoro timer built with Flutter, focused on
> **task-driven focus**: pick a todo, start a session on it, and see the time
> you actually put into each task. Linux desktop and Android are both supported
> with aligned feature sets (see [Roadmap](#roadmap)).

一个使用 **Flutter** 构建、严格遵循 **Material Design 3 (M3)** 规范的番茄钟应用。
主目标平台为 Linux 桌面，同时提供 Android 构建（详见路线图）。

## 功能

### 计时

- 专注 / 短休息 / 长休息三阶段循环，每 N 个专注后进入长休息（默认 4 个）
- **消耗式进度环**：从满环随时间排空，与环心倒计时同向；阶段重置时先排空、停顿一拍再回满
- 进度环按阶段三段分色：专注 `primary`、短休息 `tertiary`、长休息 `secondary`
- 开始 / 暂停 / 重置 / 跳过控制，会话进度圆点，桌面快捷键 Space / R / S
- 自动开始休息 / 自动开始专注选项
- **任务驱动计时**：待办行可直接「专注这条」，专注时在计时页与待办卡片显示关联任务
- **阶段切换提示音**：由 SoLoud 振荡器实时合成，无需音频资源文件；移动端附带触感反馈

### 待办

- 行内新增输入框；窄屏单列/宽屏卡片网格
- **子任务**：每个待办可拆分为若干子项，行内展开就地勾选，显示进度
- **优先级**：高 / 普通 / 低三档，以左侧色条 + 文字标签双重呈现（颜色非唯一通道）
- **详细描述**：详情面板内常驻多行输入，即时写穿
- **勾选动效**：圆形扩散填满 + 路径描出勾线；完成后可折叠归档
- 滑动删除（父行展开子任务时禁用，避免嵌套手势冲突）
- 宽/窄屏布局与 160dp 紧凑布局（见「紧凑 / 手表构建」）

### 统计与历史

- 持久化每次自然完成的专注，按日预聚合
- 连续天数 streak（今天未完成不会中断连续记录）
- 每日柱状图 + 周 / 月汇总与上一周期对比
- 每日 / 每周 / 每月滚动明细，十年历史分页
- 空数据时显示占位提示，而非空坐标系或全零卡片

### 其他

- **背景音乐**：播放你自己的音乐文件夹（一个文件夹就是一个歌单），支持进度 / 上一首 / 下一首 / 队列与音量
- **四页导航**：计时 / 待办 / 统计 / 历史；窄屏底部 NavigationBar，宽屏左侧 NavigationRail
- 计时运行时叠加全局浮动胶囊（剩余时间与迷你进度环），点击跳回计时页（桌面 / 手机；Android 由系统常驻通知替代）
- **Android 原生能力**：
  - 计时前台服务常驻通知，带系统倒计时与「暂停 / 继续 / 跳过」动作，阶段切换发高优先级提醒；计时快照持久化，进程被回收后可恢复
  - 设置页通过 SAF 选择音乐目录并导入应用私有存储
  - 媒体通知、锁屏 / 耳机控制与后台音乐播放（`audio_service`）
- 响应式布局与浅色 / 深色主题自动跟随系统
- **i18n 脚手架**：ARB + `flutter gen-l10n`，首批文案（导航、计时操作、确认弹窗）已迁移中/英；其余文案仍为中文，随后续迭代补齐（`lib/l10n/`）

## 技术栈与依赖

- Flutter 3.50+ / Dart 3.14+（`environment.sdk: ^3.12.2`）
- 状态管理：`provider`
- 持久化：`shared_preferences`
- 图表：`fl_chart`
- 提示音：`flutter_soloud`（振荡器实时合成）
- 桌面窗口：`window_manager`、`screen_retriever`
- 文件选择：`file_selector`（桌面）/ SAF 原生通道（Android）
- 播放器：内嵌 `third_party/m3e_player*`（Material 3 Expressive 播放器与 media_kit 适配层）
- Android 后台：`audio_service`（媒体通知 / 后台播放）、原生 Kotlin 前台服务（计时通知）与 `media_kit_libs_android_audio`
- Linux 背景音乐依赖系统 **libmpv**（`media_kit` 运行时通过 FFI 加载，不随包分发）。
  缺少它时只有音乐功能报错，番茄钟本身不受影响。

## 构建与运行

### 依赖（Linux）

```bash
# 构建 Flutter Linux 桌面应用
sudo dnf install clang cmake ninja-build pkg-config gtk3-devel   # Fedora
# 或 Debian/Ubuntu:
# sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev

# 运行时：背景音乐需要 libmpv
sudo dnf install mpv-libs        # Fedora
# sudo apt install libmpv2       # Debian/Ubuntu（包名视发行版而定）
```

### 从源码构建

```bash
flutter pub get
flutter run                    # 连接设备 / 桌面窗口
flutter test                   # 运行测试
flutter analyze --no-fatal-infos   # 静态分析（存在 Flutter 3.50 弃用提示）
flutter build linux --release  # 产物：build/linux/x64/release/bundle/pomodoro_app
```

> 若系统 `$HOME` 为只读挂载导致 Flutter 遥测写入报错，可执行
> `flutter config --no-analytics` 或设置 `export HOME=<可写目录>`。

### 打包（Linux 发行包）

```bash
flutter build linux --release
./scripts/package-linux.sh build/linux/x64/release/bundle 0.1.0 dist
# 可选同时构建 RPM（需要 rpmbuild）：
MAKE_RPM=1 ./scripts/package-linux.sh build/linux/x64/release/bundle 0.1.0 dist
```

产物：

- `dist/pomodoro_app-<version>-linux-x64.tar.gz`：解压后直接运行 `./pomodoro_app`
- `dist/pomodoro_app-<version>-1.*.x86_64.rpm`（`MAKE_RPM=1` 时）：安装到 `/opt/pomodoro_app`

本机自用可以直接 `./repack.sh`（编译 + 打包 + 安装 RPM）或 `./repack.sh --pack`（不安装）。

### Android

Android 与 Linux 功能对齐（不申请悬浮窗权限，用原生前台服务通知替代浮动胶囊）：

```bash
flutter build apk --release
```

- 计时：`TimerService` 常驻通知 + 系统倒计时，通知内暂停 / 继续 / 跳过，阶段切换高优先级提醒；计时状态以时间戳快照持久化，进程重启后恢复
- 音乐：设置页用 SAF 选择目录，音频复制到应用私有存储后复用同一套扫描 / 播放逻辑；`audio_service` 提供媒体通知与后台播放
- 权限：`POST_NOTIFICATIONS`（Android 13+ 首次启动请求）、`FOREGROUND_SERVICE_SPECIAL_USE`、`FOREGROUND_SERVICE_MEDIA_PLAYBACK`
- 构建注记：`media_kit_libs_android_audio` 的 Gradle 脚本会从 GitHub Releases 直接下载 4 个 libmpv jar 并校验 MD5。网络不通时，可先把 `default-{arm64-v8a,armeabi-v7a,x86_64,x86}.jar` 通过镜像（如 `gh-proxy.com`）下到 `build/media_kit_libs_android_audio/v1.1.8/`，Gradle 检测到文件存在且 MD5 正确后就不会再联网。

### 紧凑 / 手表构建

给 160dp 手表构建时，用编译期开关强制紧凑布局：

```bash
flutter build apk --release --target-platform android-arm \
  --dart-define=COMPACT=true
```

`COMPACT=true` 时 `kCompactMode` 为编译期常量，`useWristLayout()` 在所有宽度返回
true：36dp 左侧图标栏、无 AppBar、104dp 计时环、44dp 控制行，字体使用
`AppTheme.wrist`。不传该参数时仍是原来的 600/840 断点布局。

### 参考截图

`test/shots/` 下是用于人工审阅的参考截图，按需重新生成：

```bash
GOLDEN_WRITE=1 flutter test test/golden_shots_test.dart --update-goldens
```

该测试刻意**不含** `matchesGoldenFile` 断言：PNG 光栅化结果随机器而异，
把它做成门禁只会在每次 Flutter 升级时产生大量误报。

> 已知局限：`flutter_tester` 不读系统字体，该测试会显式加载 MaterialIcons 与
> 项目内字体；同时它绘制阴影时**不带模糊**，所有 elevation > 0 的表面会显示为
> 硬边黑框。这套图只可信于布局、间距、颜色与排版。

## 目录结构

```
lib/
  main.dart                          # 极薄入口：调用 src/app/app_services.dart 的 bootstrap()
  l10n/                              # ARB 文案（app_zh.arb 为模板，app_en.arb 英文）
  src/
    app/                             # 服务装配、桌面窗口、主壳、导航、快捷键、阶段播报
    core/                            # 通用能力：主题 / 断点 / 日期格式化 / 提示音 / 基础 widget
    features/
      timer/                         # 计时：domain（状态机/设置/快照）、data（通知桥）、presentation
      todos/                         # 待办：domain（模型/Store/退休策略/分组）、presentation
      stats/                         # 统计：domain（聚合 Store/模型）、presentation（图表/汇总）
      history/                       # 历史：汇总栏 + 日/周/月列表
      settings/                      # 设置：domain（Controller）、presentation（行组件/背景/音乐）
      music/                         # 音乐：domain（曲库/播放控制）、platform（原生/audio_service）、presentation
third_party/                         # 内嵌的 m3e_player* 源码（见 third_party/README.md）
scripts/package-linux.sh             # Linux 发行包打包脚本
scripts/github-api-push.py           # 通过 GitHub REST API 推送当前 HEAD（直连 GitHub TLS 不通时使用）
repack.sh                            # 本机自用：编译 + 打包 + 安装 RPM
```

更详细的依赖方向与扩展约定见 [docs/architecture.md](docs/architecture.md)。

## CI 与发布

- `.github/workflows/ci.yml`：push / pull request 时运行 `analyze-and-test`（analyze + test）、`build-linux`（Linux release + tar.gz/RPM + artifact）与 `build-android`（debug APK + artifact）
- `.github/workflows/release.yml`：推送 `v*` tag 时构建 Linux release 与 Android release APK，并创建 GitHub Release

## Roadmap

当前处于 **M3 Android 全功能对齐** 阶段（手机 ↔ 电脑同步暂缓）。后续路线：

- **0.2 专注归因**：自然完成的专注记录到关联待办（次数 / 时长），待办卡片展示投入；不自动勾选完成
- **i18n 补全**：逐步迁移剩余硬编码文案，再切换为跟随系统语言
- **跨端同步（暂缓）**：共享目录快照 / WebDAV 按 id 合并待办与统计

完整决策记录见 [docs/superpowers/specs/2026-12-18-roadmap-and-m1.md](docs/superpowers/specs/2026-12-18-roadmap-and-m1.md)。

## 许可

[MIT](LICENSE)
