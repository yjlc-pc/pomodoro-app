import 'package:flutter/material.dart';

import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import 'background_settings.dart';
import 'music_settings.dart';
import 'settings_tiles.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Read the ambient theme before wrapping it: the wrist variant derives from
    // the base theme rather than from its own output.
    final baseTheme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWrist = useWristLayout(constraints.maxWidth);
        final theme = isWrist ? AppTheme.wrist(baseTheme) : baseTheme;
        return Theme(
          data: theme,
          child: Scaffold(
            appBar: isWrist
                ? AppBar(
                    title: const Text('设置'),
                    // A 40dp bar already gives the dense look; AppBar has no
                    // `dense` flag in current Flutter, so the compact geometry
                    // is expressed through toolbarHeight/titleSpacing/spacing.
                    toolbarHeight: 40,
                    titleSpacing: 0,
                    titleTextStyle: theme.textTheme.titleSmall,
                    iconTheme: const IconThemeData(size: 18),
                    actionsIconTheme: const IconThemeData(size: 18),
                  )
                : AppBar(title: const Text('设置')),
            body: SafeArea(
              // The inner LayoutBuilder stays so `wide` keeps seeing the
              // body's own constraints (unchanged on phone/tablet).
              child: LayoutBuilder(
                builder: (context, inner) {
                  // Compact margin 16, medium and up margin 24 in a 720dp column.
                  final wide =
                      !kCompactMode && inner.maxWidth >= kCompactBreakpoint;
                  final side = wide ? 24.0 : 16.0;
                  final body = ListView(
                    padding: isWrist
                        ? const EdgeInsets.fromLTRB(6, 0, 6, 16)
                        : EdgeInsets.fromLTRB(side, 8, side, 32),
                    children: _buildSections(context, compact: isWrist),
                  );
                  if (!wide) return body;
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: body,
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildSections(BuildContext context, {bool compact = false}) {
    return [
      SettingsSectionHeader('时长', compact: compact),
      DurationSetting(
        title: '专注时长',
        subtitle: '每个专注周期的长度',
        valueKey: 'focus',
        min: 1,
        max: 120,
        unit: ' 分钟',
        compact: compact,
      ),
      DurationSetting(
        title: '短休息',
        subtitle: '专注之间的休息',
        valueKey: 'shortBreak',
        min: 1,
        max: 60,
        unit: ' 分钟',
        compact: compact,
      ),
      DurationSetting(
        title: '长休息',
        subtitle: '完成一轮后的休息',
        valueKey: 'longBreak',
        min: 5,
        max: 90,
        unit: ' 分钟',
        compact: compact,
      ),
      const Divider(),
      SettingsSectionHeader('节奏', compact: compact),
      DurationSetting(
        title: '长休息间隔',
        subtitle: '每多少个专注后进入长休息',
        valueKey: 'sessions',
        min: 2,
        max: 8,
        unit: '',
        compact: compact,
      ),
      SwitchSetting(
        title: '自动开始休息',
        subtitle: '专注结束后自动开始休息',
        valueKey: 'autoBreaks',
        compact: compact,
      ),
      SwitchSetting(
        title: '自动开始专注',
        subtitle: '休息结束后自动开始下一个专注',
        valueKey: 'autoFocus',
        compact: compact,
      ),
      const Divider(),
      SettingsSectionHeader('其他', compact: compact),
      SwitchSetting(
        title: '提示音',
        subtitle: '阶段切换时播放提示音',
        valueKey: 'sound',
        compact: compact,
      ),
      const Divider(),
      SettingsSectionHeader('外观', compact: compact),
      BackgroundSettings(compact: compact),
      const Divider(),
      SettingsSectionHeader('音乐', compact: compact),
      MusicSettings(compact: compact),
    ];
  }
}
