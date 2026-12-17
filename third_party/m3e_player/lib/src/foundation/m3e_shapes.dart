import 'package:flutter/painting.dart';

/// Material 3 Expressive shape tokens.
///
/// Expressive surfaces favour generous, sometimes asymmetric corner radii.
/// Corner radius is a *spatial* property in M3E motion, so it can be animated
/// with [M3ESprings] spatial springs (see `m3e_springs.dart`).
abstract final class M3EShapes {
  /// No rounding.
  static const double none = 0;

  /// Small — chips, inputs.
  static const double small = 8;

  /// Medium — cards, menus.
  static const double medium = 12;

  /// Large — sheets, dialogs.
  static const double large = 16;

  /// Extra large — the expressive default for prominent containers.
  static const double extraLarge = 28;

  /// Extra extra large — full-bleed media surfaces.
  static const double extraExtraLarge = 36;

  /// Fully rounded — pills and FABs.
  static const double full = 999;

  /// Uniform rounded corners.
  static BorderRadius all(double radius) => BorderRadius.circular(radius);

  /// The expressive signature: a corner set where one corner is pinched,
  /// giving the surface a "pointed toward the content" feel.
  static BorderRadius expressivePinch(double radius) => BorderRadius.only(
    topLeft: Radius.circular(radius),
    topRight: Radius.circular(radius),
    bottomLeft: Radius.circular(radius),
    // The pinch: a quarter of the radius on the trailing-bottom corner.
    bottomRight: Radius.circular(radius * 0.25),
  );

  /// Linear interpolation between two radii, for spring-driven shape morphs.
  static double lerpRadius(double a, double b, double t) => a + (b - a) * t;
}
