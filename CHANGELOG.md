# Changelog

## Unreleased — M3 Android parity

- **Android foreground timer notification**: new Kotlin `TimerService` posts an ongoing notification with a native countdown chronometer and 暂停 / 继续 / 跳过 actions; phase transitions post a high-priority 阶段提醒. A `TimerNotificationBridge` keeps Dart and native in sync and persists a timestamped timer snapshot so an in-flight countdown survives process death.
- **Android layout / behavior**: the global floating capsule is replaced by the system notification; no overlay permission is requested.
- **Android music library via SAF**: adding a music folder opens the system folder picker and copies the chosen audio into app-private storage, reusing the existing scanner.
- **Android media notification & background playback**: `audio_service` bridges the embedded `m3e_player` controller to the media notification, lock screen and headset controls; Android builds bundle media_kit's audio-only libmpv via `media_kit_libs_android_audio`.
- **Wide-screen done todos**: finished cards use tighter padding, hide the description, drop to 50% opacity and fold away from the wide done grid after 30 days (stored data and the narrow layout are unchanged); `TodoItem` gained `completedAt`. The timer sidebar's done rows share the same compact retired treatment.
- **Timer sidebar redesign**: pending todos render as soft full-width cards; completed todos collect into quiet tonal tags (check restores, label opens detail, collapsible, last 30 days); quick-add gets pill geometry.
- **Architecture refactor**: code is organized feature-first under `lib/src/features/{timer,todos,stats,history,settings,music}` (`domain` / `data` / `platform` / `presentation`) plus `lib/src/app` bootstrap/shell and `lib/src/core` shared widgets; large screens were split into focused widgets, shared todo retirement/section rules were extracted, and `docs/architecture.md` documents the conventions. UI and behavior are unchanged.
- Roadmap: phone ↔ desktop sync deliberately deferred; focus stays on Android parity.

## 0.1.0 — first public source release

- Public repository is self-contained: local `m3e_player*` packages are vendored under `third_party/`.
- Linux binary renamed `tomato` → `pomodoro_app`; GTK application id `dev.pomodoro.app`.
- i18n scaffolding (`lib/l10n/*.arb`, `flutter gen-l10n`) with zh template + en translations for navigation, timer actions and confirmation dialogs. UI stays Chinese by default until coverage grows.
- Added Linux packaging script (`scripts/package-linux.sh`), GitHub Actions CI and tag-triggered Linux release workflow (tar.gz + RPM).
- README rewritten with English overview, build/install instructions and roadmap.
- Personal/private companion integration is kept out of the public tree.

## 0.0.4

- UX pass over all four pages, reviewed three times from a user's seat.
- Timer: content is vertically centred and the ring sizes itself to the window; 专注/短休/长休 are selectable directly; the ring states when this round ends, alternating with an encouraging line every forty-five seconds; Space / R / S work as shortcuts; one-click start-focus from todo rows and cards.
- Todos: inline add field, start-focus button, real grid on wide layouts, 「专注中」 badge on the active todo.
- Stats: 近 7 天 heading with 「N/7 天」, bar values on hover, today emphasised.
- History: totals bar, one 日/周/月 segment at a time, ten years of history paged ninety days at a time.

## 0.0.3

- Background music replaces built-in white-noise tracks: pick your own music folders and play them through an embedded m3e player sheet; playback goes through the system libmpv.
- Sidecar `.lrc` lyrics files no longer turn playback into an error state.

## 0.0.2

- Todos gain sub-steps, priority and notes, plus a detail sheet.
- Countdown ring consumes and is colour-coded per phase.
- Two-stage tick animation, page fade transitions, phase-change SnackBar with mobile haptics.

## 0.0.1

- Initial RPM release.
