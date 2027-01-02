import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// What kind of work a flower stands for. At most one of each is shown.
enum LightKind { video, download, recitation }

enum LightState { working, waiting, paused, done, failed }

enum LightAction { open, ready, retry, stop }

/// One piece of work that lives in a flower: its id, and its own picture if
/// it has one ready (the caller disposes of it).
typedef LightCargo = ({String id, ui.Image? Function()? picture});

/// One thing that is still going on, in the reader's own words. The light
/// only shows it; [LightItem.stop] and the others do the real work.
@immutable
class LightItem {
  const LightItem({
    required this.kind,
    required this.id,
    required this.state,
    required this.line,
    this.headline,
    this.under = '',
    this.progress = 0,
    this.trying = false,
    this.onOpen,
    this.onRetry,
    this.onStop,
    this.onToggle,
    this.asksBeforeStop = false,
    this.stopTitle = '',
    this.stopBody = '',
    this.keep = '',
    this.cargo,
    this.ready = 0,
    this.readyLabel = '',
    this.onReady,
    required this.spoken,
  });

  final LightKind kind;

  /// Changes when it is about something else, so the flower grows anew.
  final String id;
  final LightState state;

  /// From 0 to 1.
  final double progress;

  /// Being tried again: neither red nor ready until it is known.
  final bool trying;

  /// The very large word, or null for the percentage.
  final String? headline;

  /// What is happening, and what it is about.
  final String line, under;

  /// All of it in one sentence, for screen readers.
  final String spoken;

  final VoidCallback? onOpen, onRetry, onStop, onToggle;
  final bool asksBeforeStop;
  final String stopTitle, stopBody, keep;

  /// All the work behind this flower, also what waits its turn; only [id]
  /// itself when null.
  final List<LightCargo>? cargo;

  /// Others that are finished and not yet seen: small gold blooms beside
  /// the flower, and a button that opens them.
  final int ready;
  final String readyLabel;
  final VoidCallback? onReady;

  List<LightAction> get actions => [
    if (onOpen != null) LightAction.open,
    if (onReady != null) LightAction.ready,
    if (onRetry != null) LightAction.retry,
    if (onStop != null) LightAction.stop,
  ];

  int get percent => (progress * 100 + 1e-6).floor().clamp(0, 99);
}
