import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

// Shorthand shared by the occasion's small drawings.
const tau = math.pi * 2;
Color mix(Color a, Color b, double k) => Color.lerp(a, b, k)!;
Color dim(Color a, double opacity) => a.withValues(alpha: opacity.clamp(0, 1));
double part(double t, double start, double end) =>
    Curves.easeInOut.transform(((t - start) / (end - start)).clamp(0.0, 1.0));
