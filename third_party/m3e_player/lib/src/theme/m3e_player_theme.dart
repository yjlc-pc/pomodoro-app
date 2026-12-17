import 'package:flutter/material.dart';

import '../foundation/m3e_shapes.dart';
import '../foundation/m3e_springs.dart';

/// How strongly the player leans into Material 3 Expressive motion.
enum M3EMotionStyle {
  /// Curves only — no springs. Safest for long lists and low-end devices.
  standard,

  /// Spatial movement uses springs, effects use curves. The M3E default.
  expressive,

  /// Every transition springs, including color fades, with visible overshoot.
  /// Use for showcase surfaces, not for dense toolbars.
  playful,
}

/// Player-specific tokens that are not part of [ColorScheme] or
/// [TextTheme], exposed as a [ThemeExtension] so a host can theme the player
/// without touching its own `ThemeData`.
///
/// Every field has a computed default derived from the ambient
/// [ColorScheme], so **you do not have to supply one** — the player looks
/// correct under a plain `ThemeData()` as well as under a hand-tuned host
/// theme. Supply this only to override specifics:
///
/// ```dart
/// MaterialApp(
///   theme: ThemeData(
///     extensions: const [M3EPlayerTheme(showArtworkBlur: false)],
///   ),
/// )
/// ```
@immutable
class M3EPlayerTheme extends ThemeExtension<M3EPlayerTheme> {
  const M3EPlayerTheme({
    this.motionStyle = M3EMotionStyle.expressive,
    this.compactRadius = M3EShapes.large,
    this.surfaceRadius = M3EShapes.extraLarge,
    this.progressTrackHeight = 4.0,
    this.progressThumbRadius = 7.0,
    this.showArtworkBlur = true,
    this.artworkBlurSigma = 28.0,
    this.artworkDim = 0.45,
    this.miniPlayerHeight = 72.0,
    this.controlsGap = 12.0,
  });

  /// How the player animates. See [M3EMotionStyle].
  final M3EMotionStyle motionStyle;

  /// Corner radius for compact chrome (mini player, chips).
  final double compactRadius;

  /// Corner radius for large surfaces (player page artwork, sheet).
  final double surfaceRadius;

  /// Resting height of the seek bar track.
  final double progressTrackHeight;

  /// Radius of the seek thumb.
  final double progressThumbRadius;

  /// Whether to blur the artwork into the background.
  final bool showArtworkBlur;

  /// Blur strength for the artwork backdrop.
  final double artworkBlurSigma;

  /// Scrim opacity over the blurred artwork (`0`–`1`).
  final double artworkDim;

  /// Height of the compact mini player bar.
  final double miniPlayerHeight;

  /// Spacing between transport controls.
  final double controlsGap;

  /// Spatial spring for this motion style — movement, size, radius.
  SpringDescription get spatialSpring => switch (motionStyle) {
    M3EMotionStyle.standard => M3ESprings.standardDefaultSpatial,
    M3EMotionStyle.expressive => M3ESprings.expressiveDefaultSpatial,
    M3EMotionStyle.playful => M3ESprings.expressiveFastSpatial,
  };

  /// Effects spring for this motion style — color and opacity.
  SpringDescription get effectsSpring => switch (motionStyle) {
    M3EMotionStyle.standard => M3ESprings.standardDefaultEffects,
    M3EMotionStyle.expressive => M3ESprings.expressiveDefaultEffects,
    M3EMotionStyle.playful => M3ESprings.expressiveDefaultEffects,
  };

  /// Fast spatial spring, for small chrome like the play/pause icon morph.
  SpringDescription get fastSpatialSpring => switch (motionStyle) {
    M3EMotionStyle.standard => M3ESprings.standardFastSpatial,
    M3EMotionStyle.expressive => M3ESprings.expressiveFastSpatial,
    M3EMotionStyle.playful => M3ESprings.expressiveFastEffects,
  };

  @override
  M3EPlayerTheme copyWith({
    M3EMotionStyle? motionStyle,
    double? compactRadius,
    double? surfaceRadius,
    double? progressTrackHeight,
    double? progressThumbRadius,
    bool? showArtworkBlur,
    double? artworkBlurSigma,
    double? artworkDim,
    double? miniPlayerHeight,
    double? controlsGap,
  }) {
    return M3EPlayerTheme(
      motionStyle: motionStyle ?? this.motionStyle,
      compactRadius: compactRadius ?? this.compactRadius,
      surfaceRadius: surfaceRadius ?? this.surfaceRadius,
      progressTrackHeight: progressTrackHeight ?? this.progressTrackHeight,
      progressThumbRadius: progressThumbRadius ?? this.progressThumbRadius,
      showArtworkBlur: showArtworkBlur ?? this.showArtworkBlur,
      artworkBlurSigma: artworkBlurSigma ?? this.artworkBlurSigma,
      artworkDim: artworkDim ?? this.artworkDim,
      miniPlayerHeight: miniPlayerHeight ?? this.miniPlayerHeight,
      controlsGap: controlsGap ?? this.controlsGap,
    );
  }

  @override
  M3EPlayerTheme lerp(covariant M3EPlayerTheme? other, double t) {
    if (other == null) return this;
    return M3EPlayerTheme(
      // Discrete fields snap at the midpoint rather than interpolating.
      motionStyle: t < 0.5 ? motionStyle : other.motionStyle,
      compactRadius: lerpDouble(compactRadius, other.compactRadius, t),
      surfaceRadius: lerpDouble(surfaceRadius, other.surfaceRadius, t),
      progressTrackHeight: lerpDouble(
        progressTrackHeight,
        other.progressTrackHeight,
        t,
      ),
      progressThumbRadius: lerpDouble(
        progressThumbRadius,
        other.progressThumbRadius,
        t,
      ),
      showArtworkBlur: t < 0.5 ? showArtworkBlur : other.showArtworkBlur,
      artworkBlurSigma: lerpDouble(artworkBlurSigma, other.artworkBlurSigma, t),
      artworkDim: lerpDouble(artworkDim, other.artworkDim, t),
      miniPlayerHeight: lerpDouble(miniPlayerHeight, other.miniPlayerHeight, t),
      controlsGap: lerpDouble(controlsGap, other.controlsGap, t),
    );
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;

  /// Reads the player theme from [context], falling back to defaults so the
  /// widgets work inside any host app without setup.
  static M3EPlayerTheme of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<M3EPlayerTheme>() ?? const M3EPlayerTheme();
  }
}

/// Builds an M3 Expressive-flavoured [ThemeData] for the standalone demo app.
///
/// This is **not required** to embed the player — the player adopts whatever
/// theme the host passes down. It exists so the standalone app looks like a
/// contemporary M3E surface out of the box.
///
/// On Flutter 3.44 this uses [DynamicSchemeVariant.expressive] for the colour
/// scheme. Component-level expressive features that landed in later SDKs
/// (ButtonGroup, FloatingToolbar, `Slider.year2023: false`) are approximated
/// with theme tokens rather than guessed at.
ThemeData buildM3EExpressiveTheme({
  ColorScheme? colorScheme,
  Brightness brightness = Brightness.light,
  Color seed = const Color(0xFF6750A4),
  M3EMotionStyle motionStyle = M3EMotionStyle.expressive,
}) {
  final scheme =
      colorScheme ??
      ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.expressive,
      );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true);

  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: InkSparkle.splashFactory,
    cardTheme: base.cardTheme.copyWith(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(M3EShapes.large),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: const StadiumBorder()),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: const CircleBorder()),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      trackHeight: 4,
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
    ),
    listTileTheme: base.listTileTheme.copyWith(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(M3EShapes.medium),
      ),
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(M3EShapes.small),
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[
      M3EPlayerTheme(motionStyle: motionStyle),
    ],
  );
}
