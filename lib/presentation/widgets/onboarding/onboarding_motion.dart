import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

void settleOnboardingValue(AnimationController controller, double target) {
  controller.animateWith(
    SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 196, damping: 28),
      controller.value,
      target,
      controller.velocity,
      snapToEnd: true,
      tolerance: const Tolerance(distance: .001, velocity: .02),
    ),
  );
}
