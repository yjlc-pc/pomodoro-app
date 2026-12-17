import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';

List<TextStyle?> _allStyles(TextTheme theme) => [
  theme.displayLarge,
  theme.displayMedium,
  theme.displaySmall,
  theme.headlineLarge,
  theme.headlineMedium,
  theme.headlineSmall,
  theme.titleLarge,
  theme.titleMedium,
  theme.titleSmall,
  theme.bodyLarge,
  theme.bodyMedium,
  theme.bodySmall,
  theme.labelLarge,
  theme.labelMedium,
  theme.labelSmall,
];

bool _hasTabularFigures(TextStyle? style) =>
    style?.fontFeatures?.any((f) => f.feature == 'tnum') ?? false;

void main() {
  test('declares the 15 M3 roles with exact spec values', () {
    final ts = AppTheme.typeScale;

    // display — Regular, tightest tracking on the largest role.
    expect(ts.displayLarge?.fontSize, 57);
    expect(ts.displayLarge?.fontWeight, FontWeight.w400);
    expect(ts.displayLarge?.letterSpacing, -0.25);
    expect(ts.displayMedium?.fontSize, 45);
    expect(ts.displayMedium?.fontWeight, FontWeight.w400);
    expect(ts.displayMedium?.letterSpacing, 0);
    expect(ts.displaySmall?.fontSize, 36);
    expect(ts.displaySmall?.fontWeight, FontWeight.w400);
    expect(ts.displaySmall?.letterSpacing, 0);

    expect(ts.headlineLarge?.fontSize, 32);
    expect(ts.headlineLarge?.fontWeight, FontWeight.w400);
    expect(ts.headlineMedium?.fontSize, 28);
    expect(ts.headlineMedium?.fontWeight, FontWeight.w400);
    expect(ts.headlineSmall?.fontSize, 24);
    expect(ts.headlineSmall?.fontWeight, FontWeight.w400);

    // title — per M3 tokens only titleMedium/Small are Medium; titleLarge stays
    // Regular (w400), matching Flutter's englishLike2021.
    expect(ts.titleLarge?.fontSize, 22);
    expect(ts.titleLarge?.fontWeight, FontWeight.w400);
    expect(ts.titleMedium?.fontSize, 16);
    expect(ts.titleMedium?.fontWeight, FontWeight.w500);
    expect(ts.titleMedium?.letterSpacing, 0.15);
    expect(ts.titleSmall?.fontSize, 14);
    expect(ts.titleSmall?.fontWeight, FontWeight.w500);
    expect(ts.titleSmall?.letterSpacing, 0.1);

    expect(ts.bodyLarge?.fontSize, 16);
    expect(ts.bodyLarge?.fontWeight, FontWeight.w400);
    expect(ts.bodyMedium?.fontSize, 14);
    expect(ts.bodyMedium?.fontWeight, FontWeight.w400);
    expect(ts.bodySmall?.fontSize, 12);
    expect(ts.bodySmall?.fontWeight, FontWeight.w400);

    expect(ts.labelLarge?.fontSize, 14);
    expect(ts.labelLarge?.fontWeight, FontWeight.w500);
    expect(ts.labelMedium?.fontSize, 12);
    expect(ts.labelMedium?.fontWeight, FontWeight.w500);
    expect(ts.labelSmall?.fontSize, 11);
    expect(ts.labelSmall?.fontWeight, FontWeight.w500);
    expect(
      ts.labelSmall!.fontSize,
      greaterThanOrEqualTo(10),
      reason: 'nothing below 10sp stays legible',
    );
  });

  test('both brightnesses enable M3 and keep the bundled typeface', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      expect(theme.useMaterial3, isTrue);
      expect(AppTheme.fontFamily, 'HarmonyOS Sans SC');

      // ThemeData has no fontFamily getter (it is folded into the default text
      // theme), and this app sets the face on its own textTheme instead, so every
      // role must carry it — no
      // widget sets fontFamily itself, which is what keeps the app from looking
      // stitched together.
      for (final style in _allStyles(theme.textTheme)) {
        expect(style?.fontFamily, AppTheme.fontFamily);
      }
    }
    expect(AppTheme.light().brightness, Brightness.light);
    expect(AppTheme.dark().brightness, Brightness.dark);
  });

  test('tabular figures are applied to themes but never to the token scale', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      for (final style in _allStyles(theme.textTheme)) {
        expect(_hasTabularFigures(style), isTrue, reason: 'a role lost tnum');
      }
    }
    // The spec-value assertions above read typeScale directly, so it has to stay
    // free of theme-level decoration.
    for (final style in _allStyles(AppTheme.typeScale)) {
      expect(_hasTabularFigures(style), isFalse);
    }

    // Decorating must not move the size or weight tokens.
    expect(
      AppTheme.light().textTheme.displayLarge?.fontSize,
      AppTheme.typeScale.displayLarge?.fontSize,
    );
    expect(
      AppTheme.light().textTheme.labelLarge?.fontWeight,
      AppTheme.typeScale.labelLarge?.fontWeight,
    );
  });
}
