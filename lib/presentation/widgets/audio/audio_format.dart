import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/presentation/widgets/design/huda_countdown_format.dart';

String formatAudioDuration(
  Duration d, [
  DigitSystem digits = DigitSystem.western,
]) => CountdownFormat.mediaText(d, digits: digits);
