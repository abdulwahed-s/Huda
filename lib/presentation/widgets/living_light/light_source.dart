import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_texts.dart';

import 'light_item.dart';

class LightWords {
  const LightWords(this.l, this.digits, this.language);
  final AppLocalizations l;
  final VideoDigits digits;
  final String language;

  String percent(double progress) =>
      videoPercent(l, digits, progress.clamp(0, .99).toDouble());
}

abstract class LightSource extends ChangeNotifier {
  LightWords? _words;
  bool _gone = false;

  LightWords? get words => _words;

  @mustCallSuper
  void speak(LightWords words) => _words = words;

  void start(GlobalKey<NavigatorState> navigator) {}

  LightItem? describe(LightWords words);

  void seen() {}

  bool _trying = false;

  bool get trying => _trying;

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
