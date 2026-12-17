import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/settings_controller.dart';

class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader(this.text, {super.key, this.compact = false});
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Indent 16 inside the list padding so the header aligns with the
      // ListTile titles below it; the compact variant matches the 4dp
      // contentPadding of the dense tiles.
      padding: compact
          ? const EdgeInsets.fromLTRB(4, 8, 4, 2)
          : const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style:
            (compact ? theme.textTheme.labelSmall : theme.textTheme.titleSmall)
                ?.copyWith(color: theme.colorScheme.primary),
      ),
    );
  }
}

class DurationSetting extends StatefulWidget {
  const DurationSetting({
    super.key,
    required this.title,
    required this.subtitle,
    required this.valueKey,
    required this.min,
    required this.max,
    required this.unit,
    this.compact = false,
  });

  final String title;
  final String subtitle;
  final String valueKey;
  final int min;
  final int max;
  final String unit;
  final bool compact;

  @override
  State<DurationSetting> createState() => _DurationSettingState();
}

class _DurationSettingState extends State<DurationSetting> {
  late int _value;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>().settings;
    switch (widget.valueKey) {
      case 'focus':
        _value = settings.focusMinutes;
      case 'shortBreak':
        _value = settings.shortBreakMinutes;
      case 'longBreak':
        _value = settings.longBreakMinutes;
      case 'sessions':
        _value = settings.sessionsBeforeLongBreak;
      default:
        _value = widget.min;
    }
  }

  /// Publishes the slider value to the shared settings, which persists it and
  /// forwards it to the running timer. The page stays open so the user can
  /// keep adjusting.
  void _save() {
    final controller = context.read<SettingsController>();
    final s = controller.settings;
    controller.update(
      s.copyWith(
        focusMinutes: widget.valueKey == 'focus' ? _value : s.focusMinutes,
        shortBreakMinutes: widget.valueKey == 'shortBreak'
            ? _value
            : s.shortBreakMinutes,
        longBreakMinutes: widget.valueKey == 'longBreak'
            ? _value
            : s.longBreakMinutes,
        sessionsBeforeLongBreak: widget.valueKey == 'sessions'
            ? _value
            : s.sessionsBeforeLongBreak,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slider = Slider(
      value: _value.toDouble(),
      min: widget.min.toDouble(),
      max: widget.max.toDouble(),
      divisions: widget.max - widget.min,
      label: '$_value${widget.unit}',
      onChanged: (v) {
        setState(() => _value = v.round());
        _save();
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          dense: widget.compact,
          contentPadding: widget.compact
              ? const EdgeInsets.symmetric(horizontal: 4)
              : null,
          title: Text(widget.title),
          subtitle: widget.compact ? null : Text(widget.subtitle),
          trailing: Text(
            '$_value${widget.unit}',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        if (widget.compact)
          SizedBox(
            height: 28,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 7,
                  pressedElevation: 0,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: slider,
            ),
          )
        else
          slider,
      ],
    );
  }
}

class SwitchSetting extends StatefulWidget {
  const SwitchSetting({
    super.key,
    required this.title,
    required this.subtitle,
    required this.valueKey,
    this.compact = false,
  });

  final String title;
  final String subtitle;
  final String valueKey;
  final bool compact;

  @override
  State<SwitchSetting> createState() => _SwitchSettingState();
}

class _SwitchSettingState extends State<SwitchSetting> {
  late bool _value;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsController>().settings;
    switch (widget.valueKey) {
      case 'autoBreaks':
        _value = settings.autoStartBreaks;
      case 'autoFocus':
        _value = settings.autoStartFocus;
      case 'sound':
        _value = settings.soundEnabled;
      default:
        _value = false;
    }
  }

  /// Publishes the toggle to the shared settings, which persists it. The
  /// timer re-reads its own copy through the controller listener.
  void _save() {
    final controller = context.read<SettingsController>();
    final s = controller.settings;
    controller.update(
      s.copyWith(
        autoStartBreaks: widget.valueKey == 'autoBreaks'
            ? _value
            : s.autoStartBreaks,
        autoStartFocus: widget.valueKey == 'autoFocus'
            ? _value
            : s.autoStartFocus,
        soundEnabled: widget.valueKey == 'sound' ? _value : s.soundEnabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      dense: widget.compact,
      contentPadding: widget.compact
          ? const EdgeInsets.symmetric(horizontal: 4)
          : null,
      title: Text(widget.title),
      subtitle: widget.compact ? null : Text(widget.subtitle),
      value: _value,
      onChanged: (v) {
        setState(() => _value = v);
        _save();
      },
    );
  }
}
