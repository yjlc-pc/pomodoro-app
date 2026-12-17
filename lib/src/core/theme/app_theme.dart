import 'package:flutter/material.dart';

/// Material Design 3 theme for the Pomodoro app.
///
/// Relies entirely on Flutter's built-in M3 implementation:
/// [ColorScheme.fromSeed] generates the full role-based color system,
/// and `useMaterial3: true` activates the correct component defaults
/// (NavigationBar, NavigationRail, FAB, Card, etc.) with proper
/// typography, shapes, and elevation — no manual overrides needed.
abstract final class AppTheme {
  /// A tomato-red seed that matches the Pomodoro brand.
  static const Color _seed = Color(0xFFC62828);

  /// Curated tonal palettes so primary/secondary/tertiary stand apart.
  static const Color _secondarySeed = Color(0xFF006A6A);
  static const Color _tertiarySeed = Color(0xFF7D5260);

  /// The bundled UI typeface, declared in `pubspec.yaml` under `fonts:`.
  ///
  /// The app is almost entirely Chinese copy plus a live `MM:SS` countdown,
  /// and every platform answers "what is the default sans?" differently: Noto
  /// Sans CJK on Android and Linux, PingFang on Apple, Segoe UI on Windows.
  /// Leaving the family implicit meant the same screen weighed differently and
  /// wrapped differently per OS, and the reference screenshots had to
  /// substitute unrelated fonts to stay stable. Shipping the face pins the
  /// typography — in the app, in widget tests and in the screenshots.
  ///
  /// Only the three weights the M3 scale uses are bundled (400/500/700);
  /// the build tree-shakes the SC subset down to the glyphs in use.
  static const String fontFamily = 'HarmonyOS Sans SC';

  /// The 15-role Material 3 type scale exactly as Flutter's built-in M3
  /// typography defines it (display 57/45/36, headline 32/28/24,
  /// title 22/16/14, body 16/14/12, label 14/12/11, per the M3 type scale
  /// tokens). Geometry lives in [Typography.englishLike]; color-only platform
  /// themes are merged in at `Theme.of` time. Exposed so callers can reference
  /// spec values without hand-rolling sizes or weights.
  ///
  /// This is the untouched token scale and is what `test/theme_test.dart`
  /// asserts against. The theme actually installed by [light] / [dark] layers
  /// one extra typographic feature on top — see [_tabularDigits].
  static TextTheme get typeScale => Typography.material2021().englishLike;

  /// Equal-width digits, applied to every role in the theme.
  ///
  /// The app is full of numbers that change while you look at them: the
  /// countdown ticks every second, the stats page re-renders totals, the
  /// session dots count up. With proportional figures those glyphs have
  /// differing advance widths, so the text visibly jitters sideways on each
  /// change — most obviously on `MM:SS`, where the colon makes every digit
  /// shift. `tabularFigures` fixes the advance width so only the glyphs
  /// change, never the layout.
  ///
  /// This is a font *feature*, not a size or weight override, so the M3 type
  /// scale itself is untouched.
  static const List<FontFeature> _tabularDigits = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// The four-character OpenType tag that enables tabular figures.
  static const String _tabularTag = 'tnum';

  /// Applies [_tabularDigits] to every role of [base].
  ///
  /// `TextTheme.apply` has no `fontFeatures` parameter, so the roles are mapped
  /// by hand. Any features a role already carries are preserved; an existing
  /// `tnum` is replaced rather than duplicated.
  static TextTheme _withTabularDigits(TextTheme base) => TextTheme(
    displayLarge: _digits(base.displayLarge),
    displayMedium: _digits(base.displayMedium),
    displaySmall: _digits(base.displaySmall),
    headlineLarge: _digits(base.headlineLarge),
    headlineMedium: _digits(base.headlineMedium),
    headlineSmall: _digits(base.headlineSmall),
    titleLarge: _digits(base.titleLarge),
    titleMedium: _digits(base.titleMedium),
    titleSmall: _digits(base.titleSmall),
    bodyLarge: _digits(base.bodyLarge),
    bodyMedium: _digits(base.bodyMedium),
    bodySmall: _digits(base.bodySmall),
    labelLarge: _digits(base.labelLarge),
    labelMedium: _digits(base.labelMedium),
    labelSmall: _digits(base.labelSmall),
  );

  static TextStyle? _digits(TextStyle? style) {
    if (style == null) return null;
    final existing = style.fontFeatures ?? const <FontFeature>[];
    return style.copyWith(
      fontFeatures: <FontFeature>[
        ...existing.where((f) => f.feature != _tabularTag),
        ..._tabularDigits,
      ],
    );
  }

  /// Resolves every role's colour to its M3 colour role.
  ///
  /// `Typography.material2021().englishLike` carries geometry only — every
  /// colour comes back null — so text ends up inheriting whatever
  /// `DefaultTextStyle` happens to be in scope. That is fragile: it made the
  /// largest text in the app (the countdown, `displayLarge`) inherit a colour
  /// that is unreadable on the light surface, and it leaves dark mode resting
  /// on the same accident.
  ///
  /// M3 assigns `onSurface` to the display/headline/title/body roles and
  /// `onSurfaceVariant` to the label roles, so that mapping is applied here
  /// once instead of per widget.
  static TextTheme _withColors(TextTheme base, ColorScheme scheme) => TextTheme(
    displayLarge: _tinted(base.displayLarge, scheme.onSurface),
    displayMedium: _tinted(base.displayMedium, scheme.onSurface),
    displaySmall: _tinted(base.displaySmall, scheme.onSurface),
    headlineLarge: _tinted(base.headlineLarge, scheme.onSurface),
    headlineMedium: _tinted(base.headlineMedium, scheme.onSurface),
    headlineSmall: _tinted(base.headlineSmall, scheme.onSurface),
    titleLarge: _tinted(base.titleLarge, scheme.onSurface),
    titleMedium: _tinted(base.titleMedium, scheme.onSurface),
    titleSmall: _tinted(base.titleSmall, scheme.onSurface),
    bodyLarge: _tinted(base.bodyLarge, scheme.onSurface),
    bodyMedium: _tinted(base.bodyMedium, scheme.onSurface),
    bodySmall: _tinted(base.bodySmall, scheme.onSurface),
    labelLarge: _tinted(base.labelLarge, scheme.onSurfaceVariant),
    labelMedium: _tinted(base.labelMedium, scheme.onSurfaceVariant),
    labelSmall: _tinted(base.labelSmall, scheme.onSurfaceVariant),
  );

  static TextStyle? _tinted(TextStyle? style, Color color) =>
      style?.copyWith(color: color);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  /// Shrinks a theme's type scale for a ~160dp wrist viewport.
  ///
  /// Only `fontSize` is overridden, via [TextStyle.copyWith]: rebuilding the
  /// styles would drop the colour roles resolved by [_withColors] and the
  /// tabular figures applied by [_withTabularDigits]. Colours, weights and
  /// letter spacing stay on the M3 spec, so the hierarchy still reads the same —
  /// everything is just three steps smaller. [typeScale] itself is untouched
  /// because `test/theme_test.dart` asserts the stock M3 sizes there.
  static ThemeData wrist(ThemeData base) => base.copyWith(
    textTheme: _wristSizes(base.textTheme),
    primaryTextTheme: _wristSizes(base.primaryTextTheme),
  );

  static TextTheme _wristSizes(TextTheme base) => TextTheme(
    displayLarge: _sized(base.displayLarge, 34),
    displayMedium: _sized(base.displayMedium, 30),
    displaySmall: _sized(base.displaySmall, 28),
    headlineLarge: _sized(base.headlineLarge, 26),
    headlineMedium: _sized(base.headlineMedium, 24),
    headlineSmall: _sized(base.headlineSmall, 22),
    titleLarge: _sized(base.titleLarge, 16),
    titleMedium: _sized(base.titleMedium, 15),
    titleSmall: _sized(base.titleSmall, 14),
    bodyLarge: _sized(base.bodyLarge, 12),
    bodyMedium: _sized(base.bodyMedium, 12),
    bodySmall: _sized(base.bodySmall, 11),
    labelLarge: _sized(base.labelLarge, 11),
    labelMedium: _sized(base.labelMedium, 10),
    labelSmall: _sized(base.labelSmall, 9),
  );

  static TextStyle? _sized(TextStyle? style, double size) =>
      style?.copyWith(fontSize: size);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      secondary: _secondarySeed,
      tertiary: _tertiarySeed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      // The family is applied to the scale before the colour roles, so every
      // role keeps its M3 geometry, its `tnum` feature and its resolved colour.
      // Setting `fontFamily` on ThemeData alone would not be enough: this theme
      // passes an explicit `textTheme`, and ThemeData only applies `fontFamily`
      // to the *default* text theme it would otherwise build.
      fontFamily: fontFamily,
      textTheme: _withColors(
        _withTabularDigits(typeScale.apply(fontFamily: fontFamily)),
        scheme,
      ),
    );
  }
}
