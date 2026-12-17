import 'package:flutter/foundation.dart';

/// What the engine can do. UI uses this to hide affordances that would be
/// no-ops — a live radio stream, for example, reports `canSeek: false`.
@immutable
class EngineCapabilities {
  const EngineCapabilities({
    this.canSeek = true,
    this.canSetRate = true,
    this.canSetVolume = true,
    this.canSetPitch = false,
    this.canShuffle = true,
    this.canRepeat = true,
    this.hasVideo = false,
    this.canScreenshot = false,
  });

  final bool canSeek;
  final bool canSetRate;
  final bool canSetVolume;
  final bool canSetPitch;
  final bool canShuffle;
  final bool canRepeat;

  /// True when the engine can render video into a widget.
  final bool hasVideo;

  final bool canScreenshot;

  EngineCapabilities copyWith({
    bool? canSeek,
    bool? canSetRate,
    bool? canSetVolume,
    bool? canSetPitch,
    bool? canShuffle,
    bool? canRepeat,
    bool? hasVideo,
    bool? canScreenshot,
  }) {
    return EngineCapabilities(
      canSeek: canSeek ?? this.canSeek,
      canSetRate: canSetRate ?? this.canSetRate,
      canSetVolume: canSetVolume ?? this.canSetVolume,
      canSetPitch: canSetPitch ?? this.canSetPitch,
      canShuffle: canShuffle ?? this.canShuffle,
      canRepeat: canRepeat ?? this.canRepeat,
      hasVideo: hasVideo ?? this.hasVideo,
      canScreenshot: canScreenshot ?? this.canScreenshot,
    );
  }
}
