import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_texts.dart';

import 'light_item.dart';

/// The reader's words and digits, for a [LightSource] to speak with.
class LightWords {
  const LightWords(this.l, this.digits, this.language);
  final AppLocalizations l;
  final VideoDigits digits;
  final String language;

  String percent(double progress) =>
      videoPercent(l, digits, progress.clamp(0, .99).toDouble());
}

/// One place where work goes on after its page is left. To show something
/// new in the light, write one of these and add it in `app.dart`.
abstract class LightSource extends ChangeNotifier {
  LightWords? _words;
  bool _gone = false;

  LightWords? get words => _words;

  /// The language or the digits changed.
  @mustCallSuper
  void speak(LightWords words) => _words = words;

  /// The app's navigator is up: [navigator] gives pages to open on.
  void start(GlobalKey<NavigatorState> navigator) {}

  /// What goes on now, or null.
  LightItem? describe(LightWords words);

  /// The garden opened, so what it says has been seen.
  void seen() {}

  bool _trying = false;

  /// Between a tap on Try again and the first news of the new try.
  bool get trying => _trying;

  /// Waters the flower first, then does [work].
  void tryAgain(FutureOr<void> Function() work) {
    if (_trying) return;
    _trying = true;
    changed();
    Timer(const Duration(milliseconds: 1300), () async {
      try {
        if (!_gone) await work();
      } catch (e) {
        debugPrint('Light, trying again: $e');
      } finally {
        _trying = false;
        changed();
      }
    });
  }

  @protected
  void changed() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
