import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

enum LightKind { video, download, recitation }

enum LightState { working, waiting, paused, done, failed }

enum LightAction { open, ready, retry, stop }

typedef LightCargo = ({String id, ui.Image? Function()? picture});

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

  final String id;
  final LightState state;

  final double progress;

  final bool trying;

  final String? headline;

  final String line, under;

  final String spoken;

  final VoidCallback? onOpen, onRetry, onStop, onToggle;
  final bool asksBeforeStop;
  final String stopTitle, stopBody, keep;

  final List<LightCargo>? cargo;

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
