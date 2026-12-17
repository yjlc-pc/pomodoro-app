import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// Material 3 Expressive spring tokens.
///
/// These mirror the values published in the Material Design 3 token database
/// (the same values shipped as `Springs` in `package:material_ui`), so a
/// player built on this package moves exactly like a first-party M3E surface:
///
/// * **standard** — eases into place with minimal bounce; for utilitarian UIs.
/// * **expressive** — overshoots and bounces; for hero moments.
///
/// Each scheme provides *spatial* springs (position, size, rotation, corner
/// radius — things that may overshoot) and *effects* springs (color, opacity —
/// things that must not overshoot), in three speeds.
///
/// Material's token named `damping` is a damping **ratio** (ζ), not
/// [SpringDescription.damping]. Every constant here is equivalent to
/// `SpringDescription.withDampingRatio(mass: 1, stiffness: s, ratio: ζ)`,
/// i.e. `damping = ζ * 2 * sqrt(s)`.
abstract final class M3ESprings {
  // ---------------------------------------------------------------- standard
  // (stiffness 700, 1400, 300 for spatial; 1600, 3800, 800 for effects; ζ = 0.9
  // for spatial, 1.0 for effects)

  /// Standard default spatial spring (stiffness 700, ζ 0.9).
  static const SpringDescription standardDefaultSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 700.0,
    damping: 47.62352359916263,
  );

  /// Standard fast spatial spring (stiffness 1400, ζ 0.9).
  static const SpringDescription standardFastSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 1400.0,
    damping: 67.34983296193096,
  );

  /// Standard slow spatial spring (stiffness 300, ζ 0.9).
  static const SpringDescription standardSlowSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 300.0,
    damping: 31.176914536239796,
  );

  /// Standard default effects spring (stiffness 1600, ζ 1.0).
  static const SpringDescription standardDefaultEffects = SpringDescription(
    mass: 1.0,
    stiffness: 1600.0,
    damping: 80.0,
  );

  /// Standard fast effects spring (stiffness 3800, ζ 1.0).
  static const SpringDescription standardFastEffects = SpringDescription(
    mass: 1.0,
    stiffness: 3800.0,
    damping: 123.28828005937953,
  );

  /// Standard slow effects spring (stiffness 800, ζ 1.0).
  static const SpringDescription standardSlowEffects = SpringDescription(
    mass: 1.0,
    stiffness: 800.0,
    damping: 56.568542494923804,
  );

  // -------------------------------------------------------------- expressive
  // The expressive scheme is softer and slower than standard, so movement
  // settles visibly instead of snapping.

  /// Expressive default spatial spring (stiffness 380, ζ 0.8).
  static const SpringDescription expressiveDefaultSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 31.189741903388683,
  );

  /// Expressive fast spatial spring (stiffness 800, ζ 0.6).
  static const SpringDescription expressiveFastSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 800.0,
    damping: 33.94112549695428,
  );

  /// Expressive slow spatial spring (stiffness 200, ζ 0.8).
  static const SpringDescription expressiveSlowSpatial = SpringDescription(
    mass: 1.0,
    stiffness: 200.0,
    damping: 22.627416997969522,
  );

  /// Expressive default effects spring (stiffness 1600, ζ 1.0).
  static const SpringDescription expressiveDefaultEffects = SpringDescription(
    mass: 1.0,
    stiffness: 1600.0,
    damping: 80.0,
  );

  /// Expressive fast effects spring (stiffness 3800, ζ 1.0).
  static const SpringDescription expressiveFastEffects = SpringDescription(
    mass: 1.0,
    stiffness: 3800.0,
    damping: 123.28828005937953,
  );

  /// Expressive slow effects spring (stiffness 800, ζ 1.0).
  static const SpringDescription expressiveSlowEffects = SpringDescription(
    mass: 1.0,
    stiffness: 800.0,
    damping: 56.568542494923804,
  );

  /// Builds a spring from a Material stiffness and damping-ratio pair, matching
  /// the token database definition exactly.
  static SpringDescription fromTokens({
    required double stiffness,
    required double dampingRatio,
    double mass = 1.0,
  }) {
    return SpringDescription(
      mass: mass,
      stiffness: stiffness,
      damping: dampingRatio * 2.0 * math.sqrt(stiffness) * math.sqrt(mass),
    );
  }

  /// Recovers ζ from a [SpringDescription].
  ///
  /// `SpringDescription` stores damping directly, but the M3 spec talks in
  /// damping ratios, so expose the conversion for tests and for hosts that want
  /// to derive their own springs from a spec ratio.
  static double dampingRatioOf(SpringDescription spring) {
    if (spring.stiffness <= 0 || spring.mass <= 0) return 0;
    return spring.damping / (2 * math.sqrt(spring.stiffness * spring.mass));
  }
}

/// Drives [AnimationController] with a physical spring instead of a curve.
///
/// `AnimationController.animateWith` requires the caller to hand-build a
/// [SpringSimulation]; this helper derives the simulation from the controller's
/// current value and velocity so it can be used as a drop-in replacement for
/// `animateTo`.
extension M3ESpringAnimator on AnimationController {
  /// Springs toward [target] starting from the controller's current value.
  ///
  /// Set [scale] below 1.0 to soften a spring, or above 1.0 to sharpen it.
  /// Pass [velocity] to keep the momentum of a drag (in units per second).
  TickerFuture animateWithSpring(
    SpringDescription spring, {
    double target = 1.0,
    double velocity = 0.0,
    double scale = 1.0,
    Tolerance tolerance = const Tolerance(distance: 0.001, velocity: 0.001),
  }) {
    final effective = scale == 1.0
        ? spring
        : SpringDescription(
            mass: spring.mass,
            stiffness: spring.stiffness * scale,
            damping: spring.damping * math.sqrt(scale),
          );
    return animateWith(
      SpringSimulation(
        effective,
        value,
        target.clamp(lowerBound, upperBound).toDouble(),
        velocity,
        tolerance: tolerance,
      ),
    );
  }
}
