import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_texts.dart';

import 'garden_flowers.dart';
import 'garden_mesh.dart';
import 'garden_scene.dart';
import 'garden_words.dart';
import 'light_flight.dart';
import 'light_item.dart';
import 'light_routes.dart';
import 'light_source.dart';

/// The living light: flowers and a glow along the foot of every page while
/// something is still going on (a video being made, a download, something
/// playing). A tap slides the garden up over the page like a sheet: it says
/// how far it is and holds the real controls.
///
/// It never opens by itself, never covers a sheet, a dialog or the
/// keyboard, and on a reading page it is only a slim band.
class LivingLight extends StatefulWidget {
  const LivingLight({
    super.key,
    required this.navigatorKey,
    required this.sources,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;

  /// Made once; the light disposes of them.
  final List<LightSource> Function(BuildContext context) sources;
  final Widget child;

  /// How much of the foot of the page takes the tap; more when red.
  static const double hold = 58, holdRed = 104;

  /// Room a page keeps at its end, above [hold], so nothing stays under the
  /// flowers.
  static const double air = 24;

  @override
  State<LivingLight> createState() => LivingLightState();
}

class LivingLightState extends State<LivingLight> {
  late final List<LightSource> _sources = widget.sources(context);
  final scene = GardenScene();
  final _hold = FocusNode(debugLabel: 'living light');
  final _inside = FocusScopeNode(debugLabel: 'living light, open');
  final _layers = <_Layer>[];

  List<LightItem> _items = const [];

  /// What the light shows now.
  List<LightItem> get items => _items;

  Map<Object, LightKind> _covers = const {};
  GardenRoute? _route;
  LightKind? _asking;
  FocusNode? _before;
  bool _hidden = true, _reading = false, _roomKept = false, _focused = false;
  bool _alive = true;
  Timer? _later;

  /// A sheet, a dialog, the keyboard or the welcome is in the way.
  bool _covering = false;
  int? _told;

  Timer? _pause;
  int? _callback;
  Duration? _last;

  LightRoutes get _routes => LightRoutes.observer;

  @override
  void initState() {
    super.initState();
    for (final s in _sources) {
      s.addListener(_soon);
    }
    _routes.overlayOnTop.addListener(_covered);
    _routes.page.addListener(_pageChanged);
    LightCover.shown.addListener(_soon);
    _reading = _routes.reading;
    if (GardenSheet.ready == null) {
      GardenSheet.load()
          .then((_) {
            _soon();
            return GardenScene.warmUp();
          })
          .catchError((Object e) {
            debugPrint('Living light: $e');
          });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final s in _sources) {
        s.start(widget.navigatorKey);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Everything the garden is drawn from.
    MediaQuery.of(context);
    Theme.of(context);
    final words = _words();
    if (words != null) {
      for (final s in _sources) {
        s.speak(words);
      }
    }
    _soon();
  }

  @override
  void dispose() {
    _alive = false;
    _later?.cancel();
    _stopClock();
    for (final s in _sources) {
      s
        ..removeListener(_soon)
        ..dispose();
    }
    _routes.overlayOnTop.removeListener(_covered);
    _routes.page.removeListener(_pageChanged);
    LightCover.shown.removeListener(_soon);
    for (final l in _layers) {
      l.words.dispose();
    }
    scene.dispose();
    _hold.dispose();
    _inside.dispose();
    super.dispose();
  }

  LightWords? _words() {
    final l = AppLocalizations.of(context);
    if (l == null) return null;
    return LightWords(
      l,
      VideoDigits.of(context),
      Localizations.localeOf(context).languageCode,
    );
  }

  // -------------------------------------------------------- what goes on

  void _pageChanged() {
    final reading = _routes.reading;
    // Room for the band is made only as the reader opens. Later the text
    // stays where it is, whatever begins or ends.
    _roomKept = reading && _items.isNotEmpty;
    _reading = reading;
    _covered();
  }

  /// The navigator tells this in the middle of its own work, when nothing
  /// may be pushed or removed yet.
  void _covered() => scheduleMicrotask(_soon);

  /// Sources speak at any time, also while the tree is being built.
  void _soon() {
    if (_later != null || !_alive) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      _refresh();
      return;
    }
    // Not with a new frame: the video being made waits for every frame the
    // app asks for, and its own progress would then keep asking.
    _later = Timer(Duration.zero, () {
      _later = null;
      if (_alive) _refresh();
    });
  }

  void _refresh() {
    if (!mounted) return;
    final words = _words();
    if (words == null) return;
    // The garden is a route too: the bar on the page below still counts.
    if (_route == null) _covers = LightCover.shown.value;
    final items = [for (final s in _sources) ?s.describe(words)]
      ..sort((a, b) => a.kind.index - b.kind.index);
    items.removeWhere((i) => _covers.containsValue(i.kind));
    final media = MediaQuery.of(context), page = _routes.page.value;
    _covering =
        _routes.overlayOnTop.value ||
        media.viewInsets.bottom > 0 ||
        page == AppRoute.onboarding;
    if (_covering && (_route != null || _pointer != null)) {
      _pointer = null;
      scene
        ..letGo()
        ..release();
      close();
    }
    // Under a sheet the garden still sinks to the end: the page is cut off
    // along its edge until then.
    final hidden =
        items.isEmpty && scene.asleep || _covering && scene.lift <= .5;
    if (!items.any((i) => i.kind == _asking && i.asksBeforeStop)) {
      _asking = null;
    }
    final size = media.size, wide = size.width >= 700;
    final calm = media.disableAnimations;
    final colors = _paletteOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    scene.place(
      size: size,
      wide: wide,
      quiet: _reading,
      rtl: rtl,
      calm: calm,
      round: _corner(media),
      colors: colors,
    );
    // A video tells its progress on every frame it makes; most of those
    // change nothing that is shown.
    final told = Object.hashAll([
      size,
      media.padding,
      media.textScaler,
      rtl,
      colors,
      words.digits.system,
      words.language,
      FoldInfo.of(context).isTabletop,
      Theme.of(context).textTheme.bodyLarge,
      _asking,
      for (final i in items) ...[
        i.kind,
        i.id,
        i.state,
        i.trying,
        i.percent,
        i.headline,
        i.line,
        i.under,
        i.stopTitle,
        i.stopBody,
        i.keep,
        i.actions.length,
        i.readyLabel,
        i.onToggle == null,
      ],
    ]);
    if (items.isNotEmpty && told != _told) {
      _lay(items, media, words, colors, rtl);
      _told = told;
    }
    scene.sync(items);
    _arrive(items, size, calm);
    if (items.isEmpty && _route != null) close();
    // While closed, only a screen reader is told each percent: a rebuild
    // is a frame, and frames hold up the video being made.
    final telling = scene.isOpen || SemanticsBinding.instance.semanticsEnabled;
    List<Object?> shape(List<LightItem> of) => [
      for (final i in of) ...[
        i.kind,
        i.id,
        i.state,
        i.trying,
        if (telling) i.spoken,
      ],
    ];
    final changed =
        hidden != _hidden || !listEquals(shape(items), shape(_items));
    _items = items;
    _hidden = hidden;
    if (changed || _layers.length > 1 || _flights.any((f) => !f.shown)) {
      setState(() {});
    }
    if (!hidden) _startClock();
  }

  // ------------------------------------------------------------ arriving

  final _flights = <_Flight>[];

  /// What has been seen to go into the flowers, until it is over.
  final _landed = <(LightKind, String)>{};
  Offset? _tapped;
  final _sinceTap = Stopwatch();

  /// What just began to live down here is seen to drop into the flowers.
  void _arrive(List<LightItem> items, Size size, bool calm) {
    List<LightCargo> cargo(LightItem i) =>
        i.cargo ?? [(id: i.id, picture: null)];
    _landed.removeWhere(
      (k) =>
          !_covers.containsValue(k.$1) &&
          !items.any(
            (i) => i.kind == k.$1 && cargo(i).any((c) => c.id == k.$2),
          ),
    );
    for (final i in items) {
      final kind = i.kind;
      final goes =
          i.state == LightState.working ||
          i.state == LightState.waiting ||
          i.state == LightState.paused;
      // A coin over the ayat would be in the way; a video's sheet lies over
      // them already.
      final still =
          !goes ||
          calm ||
          scene.isOpen ||
          _reading && kind != LightKind.video ||
          GardenSheet.ready == null;
      for (final c in cargo(i)) {
        if (_landed.contains((kind, c.id))) continue;
        if (still) {
          _landed.add((kind, c.id));
          if (c.id == i.id) scene.land(kind);
          continue;
        }
        if (c.id == i.id) scene.holdBack(kind);
        if (_covering) continue;
        _landed.add((kind, c.id));
        _flights.add(_flight(kind, size, c.picture?.call()));
      }
    }
    _wasCovered = _covers.values.toSet();
  }

  Set<LightKind> _wasCovered = const {};

  _Flight _flight(LightKind kind, Size size, ui.Image? picture) {
    final video = kind == LightKind.video;
    final fresh = _tapped != null && _sinceTap.elapsedMilliseconds < 2500;
    final tone =
        scene.colors!.tones[switch (kind) {
          LightKind.video => FlowerColor.main,
          LightKind.download => FlowerColor.far,
          LightKind.recitation => FlowerColor.gold,
        }]!;
    return _Flight(
      kind: kind,
      width: video
          ? math.min(size.width * .46, size.width >= 700 ? 210 : 190)
          : 52,
      from: video
          ? Offset(size.width / 2, size.height * .48)
          : fresh && !_wasCovered.contains(kind)
          ? _tapped!
          : Offset(size.width / 2, size.height - 150),
      picture: picture,
      tone: rgbColor(tone.mid),
    );
  }

  double _corner(MediaQueryData media) {
    final r = media.displayCornerRadii?.bottomLeft.x;
    return r != null && r > 0 ? r : 2;
  }

  GardenPalette _paletteOf(BuildContext context) {
    final theme = Theme.of(context), page = theme.scaffoldBackgroundColor;
    final dark = theme.brightness == Brightness.dark;
    final tone = HSLColor.fromColor(context.tokens.chrome);
    final old = scene.colors;
    final to = (page.r, page.g, page.b);
    if (old != null &&
        old.dark == dark &&
        old.page == to &&
        old.hue == tone.hue) {
      return old;
    }
    return GardenPalette(
      hue: tone.hue,
      saturation: tone.saturation,
      dark: dark,
      page: to,
    );
  }

  void _lay(
    List<LightItem> items,
    MediaQueryData media,
    LightWords words,
    GardenPalette colors,
    bool rtl,
  ) {
    final size = media.size, l = words.l, fold = FoldInfo.of(context);
    var tallest = math.max(
      math.min(380.0, size.height * .92),
      size.height * (size.height < 560 ? .92 : .80),
    );
    // Half open on a table: the garden is the lower half.
    if (fold.isTabletop) {
      tallest = math.min(tallest, size.height - fold.bounds.bottom);
    }
    final laid = GardenWords.lay(
      items: items,
      asking: _asking,
      size: size,
      safe: media.padding,
      tallest: tallest,
      textScale: media.textScaler.scale(16) / 16,
      direction: rtl ? TextDirection.rtl : TextDirection.ltr,
      colors: colors,
      font: words.digits.system.style(
        Theme.of(context).textTheme.bodyLarge ?? const TextStyle(),
      ),
      percent: words.percent,
      number: (p) => words.digits.n((p * 100 + 1e-6).floor().clamp(0, 99)),
      say: (open: l.lightOpen, retry: l.tryAgain, stop: l.stop),
    );
    final now = _layers.isEmpty ? null : _layers.last;
    if (now != null && now.words.key == laid.key) {
      now.words.dispose();
      now.words = laid;
      if (scene.lift > 0) scene.stir(.2);
    } else {
      for (final old in _layers) {
        old.goal = 0;
      }
      _layers.add(_Layer(laid));
    }
    scene.setWords(laid.openTo, laid.block);
  }

  // --------------------------------------------------------------- clock

  /// Every frame while something moves, 30 a second at rest, none when all
  /// is still. A ticker would redraw the whole page at the screen's rate.
  void _startClock() {
    if (_callback != null || _pause != null || !_alive) return;
    if (!TickerMode.valuesOf(context).enabled) return;
    // The video being made comes first: it stands still from the moment a
    // frame is asked for until it is drawn. So the closed light asks for
    // few, each just before the screen is ready to take it.
    final yields =
        !scene.isOpen &&
        scene.lift <= .5 &&
        _pointer == null &&
        _items.any(
          (i) => i.kind == LightKind.video && i.state == LightState.working,
        );
    if ((scene.resting || yields) && _last != null) {
      final hz = View.of(context).display.refreshRate;
      final tick = 1000 / (hz >= 30 ? hz : 60);
      final every = scene.resting ? 120 : 50;
      final wait = yields ? (every / tick).round() * tick - 3 : 24.0;
      _pause = Timer(Duration(microseconds: (wait * 1000).round()), () {
        _pause = null;
        _ask();
      });
    } else {
      _ask();
    }
  }

  /// At once, also when the light was taking its time.
  void _wake() {
    _pause?.cancel();
    _pause = null;
    if (_callback == null && _alive) _ask();
  }

  void _ask() =>
      _callback = SchedulerBinding.instance.scheduleFrameCallback(_onFrame);

  void _stopClock() {
    _pause?.cancel();
    _pause = null;
    if (_callback != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(_callback!);
    }
    _callback = null;
    _last = null;
  }

  void _onFrame(Duration now) {
    _callback = null;
    if (!mounted) return;
    final dt = _last == null
        ? 1 / 60
        : (now - _last!).inMicroseconds / Duration.microsecondsPerSecond;
    _last = now;
    var fading = false;
    for (final l in [..._layers]) {
      l.alpha = clamp01(l.alpha + (l.goal > 0 ? dt / .30 : -dt / .20));
      if (l.goal == 0 && l.alpha <= 0) {
        _layers.remove(l);
        l.words.dispose();
      } else {
        fading = fading || l.alpha != l.goal;
      }
    }
    if (fading && scene.lift > 0) scene.stir(.1);
    scene.tick(dt);
    if (_covering && !_hidden && scene.lift <= .5) _soon();
    if (_items.isEmpty && scene.asleep) {
      _last = null;
      if (!_hidden) setState(() => _hidden = true);
      return;
    }
    if (_hidden || scene.still) {
      _last = null;
      return;
    }
    _startClock();
  }

  // ------------------------------------------------------ open and close

  void open() {
    if (_items.isEmpty || scene.isOpen) return;
    HudaHaptics.selection(context);
    _before = FocusManager.instance.primaryFocus;
    scene.open();
    final navigator = widget.navigatorKey.currentState;
    if (navigator != null && _route == null) {
      final route = _route = GardenRoute(() {
        _route = null;
        _shut();
      });
      unawaited(navigator.push(route));
    }
    for (final s in _sources) {
      s.seen();
    }
    setState(() {});
    _wake();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scene.isOpen) return;
      _inside.requestFocus();
    });
  }

  void close() {
    final route = _route;
    _route = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
    _shut();
  }

  void _shut() {
    scene.close();
    _asking = null;
    final back = _before;
    _before = null;
    if (_inside.hasFocus && back?.context != null) back!.requestFocus();
    if (!mounted) return;
    _startClock();
    _soon();
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      setState(() {});
    }
  }

  void _press(GardenButtonSpot b) {
    // The words may be older than what goes on now.
    final item = _items.firstWhere(
      (i) => i.kind == b.item.kind,
      orElse: () => b.item,
    );
    HudaHaptics.selection(context);
    switch (b.button) {
      case GardenButton.open:
        close();
        item.onOpen?.call();
      case GardenButton.ready:
        close();
        item.onReady?.call();
      case GardenButton.retry:
        item.onRetry?.call();
      case GardenButton.stop:
        if (item.asksBeforeStop) {
          _asking = item.kind;
          _refresh();
          setState(() {});
        } else {
          item.onStop?.call();
        }
      case GardenButton.reallyStop:
        _asking = null;
        item.onStop?.call();
        _refresh();
      case GardenButton.keep:
        _asking = null;
        _refresh();
        setState(() {});
    }
  }

  /// Tab goes round inside the page and would never reach the light: it
  /// comes after the page's last stop, and before its first.
  bool _step(bool forward) {
    final now = FocusManager.instance.primaryFocus, at = now?.context;
    if (now == null || at == null) return false;
    bool usual() => forward ? now.nextFocus() : now.previousFocus();
    if (_inside.hasFocus || _hidden || _items.isEmpty) return usual();
    final policy =
        FocusTraversalGroup.maybeOf(at) ?? ReadingOrderTraversalPolicy();
    if (now == _hold) {
      final page = _left;
      if (page == null || page.context == null) return usual();
      final to = forward
          ? policy.findFirstFocus(page, ignoreCurrentFocus: true)
          : policy.findLastFocus(page, ignoreCurrentFocus: true);
      if (to == null || to == page) return usual();
      to.requestFocus();
      return true;
    }
    final page = now.nearestScope;
    if (page == null || page == now && page.traversalDescendants.isNotEmpty) {
      return usual();
    }
    final end = forward
        ? policy.findLastFocus(page, ignoreCurrentFocus: true)
        : policy.findFirstFocus(page, ignoreCurrentFocus: true);
    if (end != now && page != now) return usual();
    _left = page;
    _hold.requestFocus();
    return true;
  }

  FocusScopeNode? _left;

  // ---------------------------------------------------------- the finger

  int? _pointer;
  bool _garden = false, _moved = false, _sinking = false;
  Offset _from = Offset.zero, _at = Offset.zero;
  Duration _when = Duration.zero;
  double _held = 0;

  Offset _velocity(Offset at, Duration when) {
    final dt = math.max(.008, (when - _when).inMicroseconds / 1e6);
    final v = (at - _at) / dt;
    _at = at;
    _when = when;
    return v;
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null || e.buttons & ~kPrimaryButton != 0) return;
    _pointer = e.pointer;
    _from = _at = e.localPosition;
    _when = e.timeStamp;
    _moved = false;
    _held = scene.lift;
    _sinking = !scene.isOpen && scene.lift > 24;
    _garden =
        scene.isOpen && scene.lift > 60 && _from.dy > scene.edge(_from.dx) + 10;
    scene.stir();
    _wake();
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final at = e.localPosition;
    if ((at - _from).distance > 6) _moved = true;
    if (_garden) {
      scene.feel(at, _velocity(at, e.timeStamp), down: true);
    } else if (_moved) {
      scene.drag(_held + _from.dy - at.dy, at.dx);
    }
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    final cancelled = e is PointerCancelEvent;
    if (_garden) {
      scene.letGo();
      if (_moved || cancelled) return;
      final job = scene.tap(_from);
      if (job == null) return;
      final item = job.item;
      final act = item.onToggle ?? item.onRetry;
      if (act != null) {
        HudaHaptics.selection(context);
        act();
      }
      return;
    }
    if (_moved && !scene.calm) {
      final opened = scene.release();
      if (opened) {
        // Already up: settle there, and hold the page.
        scene.isOpen ? null : open();
      } else {
        close();
      }
    } else if (!cancelled && !_sinking) {
      scene.isOpen ? close() : open();
    }
  }

  void _hover(PointerHoverEvent e) {
    if (!scene.isOpen) return;
    scene.feel(
      e.localPosition,
      _velocity(e.localPosition, e.timeStamp),
      down: false,
    );
    _startClock();
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context), size = media.size;
    final shown = !_hidden && !_covering && _items.isNotEmpty;
    final below = media.padding.bottom;
    final room = !shown
        ? 0.0
        : _reading
        ? (_roomKept ? math.max(GardenScene.strip, below) : 0.0)
        : math.max(LivingLight.hold, below + 24);
    var inner = media;
    if (room > 0) {
      // A reading page ends above the band. Any other goes on under the
      // flowers, down to the very edge, and only its end keeps clear.
      final end = _reading ? 0.0 : room + LivingLight.air;
      inner = media.copyWith(
        size: _reading ? Size(size.width, size.height - room) : size,
        padding: media.padding.copyWith(bottom: end),
        viewPadding: media.viewPadding.copyWith(bottom: end),
      );
    }
    final page = _Under(
      scene: scene,
      child: RepaintBoundary(
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Padding(
            padding: EdgeInsets.only(bottom: _reading ? room : 0),
            child: MediaQuery(data: inner, child: widget.child),
          ),
        ),
      ),
    );
    final visible = !_hidden;
    return Actions(
      actions: {
        NextFocusIntent: _Next(() => _step(true)),
        PreviousFocusIntent: _Previous(() => _step(false)),
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (visible)
            RepaintBoundary(
              child: CustomPaint(painter: _BehindPainter(scene, _layers)),
            )
          else
            const SizedBox.shrink(),
          Listener(
            onPointerDown: (e) {
              _tapped = e.localPosition;
              _sinceTap
                ..reset()
                ..start();
            },
            child: page,
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: context.tokens.motion.of(
                context,
                context.tokens.motion.short,
              ),
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FrontPainter(scene, context.tokens.gilt),
                ),
              ),
            ),
          ),
          for (final f in _flights)
            Positioned.fill(key: ValueKey(f), child: _fly(f)),
          if (shown || scene.isOpen) ..._controls(context, size),
        ],
      ),
    );
  }

  Widget _fly(_Flight f) {
    f.shown = true;
    return LightFlight(
      kind: f.kind,
      from: f.from,
      to: () => Offset(
        scene.groundOf(f.kind) ?? MediaQuery.sizeOf(context).width * .24,
        MediaQuery.sizeOf(context).height - (_reading ? 10 : 18),
      ),
      width: f.width,
      gold: context.tokens.gilt,
      tone: f.tone,
      ink: const Color(0xFF3B2205),
      picture: f.picture,
      onLand: () {
        scene.land(f.kind);
        HudaHaptics.light(context);
        _wake();
      },
      onDone: () => setState(() => _flights.remove(f)),
    );
  }

  List<Widget> _controls(BuildContext context, Size size) {
    final l = AppLocalizations.of(context)!;
    final up = scene.isOpen;
    final urgent = _items.any(
      (i) => i.state == LightState.failed || i.state == LightState.done,
    );
    final red = _items.any((i) => i.state == LightState.failed && !i.trying);
    final hold = _reading
        ? 48.0
        : red
        ? LivingLight.holdRed
        : math.max(LivingLight.hold, MediaQuery.paddingOf(context).bottom + 24);
    final touch = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      onPointerHover: _hover,
      child: const MouseRegion(
        cursor: SystemMouseCursors.click,
        child: SizedBox.expand(),
      ),
    );
    return [
      // What is under the sinking garden can't be seen, so not tapped.
      AnimatedBuilder(
        animation: scene.lifted,
        builder: (context, _) => Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: scene.isOpen || scene.lift <= hold ? 0 : scene.lift,
          child: const AbsorbPointer(),
        ),
      ),
      AnimatedBuilder(
        animation: scene.lifted,
        builder: (context, child) {
          // Sinking, it takes no more of the page than when closed.
          final all = scene.isOpen;
          return Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: all ? size.height : hold,
            child: child!,
          );
        },
        // Its own node, so screen readers never read the page as the light.
        child: Semantics(
          container: true,
          button: true,
          liveRegion: urgent,
          excludeSemantics: true,
          label: up
              ? null
              : [for (final i in _items) i.spoken, l.lightShow].join('. '),
          onTap: up ? null : () => open(),
          child: ExcludeSemantics(
            child: FocusableActionDetector(
              key: const ValueKey('living_light'),
              focusNode: _hold,
              enabled: !up,
              onShowFocusHighlight: (on) => setState(() => _focused = on),
              actions: {
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) => open(),
                ),
              },
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: _focused && !up
                    ? BoxDecoration(
                        border: Border.all(
                          color: context.tokens.gilt,
                          width: 3,
                        ),
                      )
                    : const BoxDecoration(),
                child: touch,
              ),
            ),
          ),
        ),
      ),
      if (_layers.isNotEmpty) _open(context, l, size),
    ];
  }

  /// The words for screen readers, and the real buttons.
  Widget _open(BuildContext context, AppLocalizations l, Size size) {
    final words = _layers.last.words, colors = scene.colors!;
    final up = scene.isOpen;
    final ink = rgbColor(GardenWords.inkOf(colors)),
        paper = rgbColor(colors.page);
    final motion = context.tokens.motion;
    final move = motion.of(context, motion.medium);
    return Positioned.fill(
      child: ExcludeSemantics(
        excluding: !up,
        child: ExcludeFocus(
          excluding: !up,
          child: CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
            child: FocusScope(
              node: _inside,
              child: AnimatedBuilder(
                animation: scene.lifted,
                builder: (context, child) {
                  final q = scene.wordsIn;
                  if (q <= .01) return const SizedBox.shrink();
                  return Transform.translate(
                    offset: Offset(0, size.height - scene.lift),
                    child: IgnorePointer(
                      ignoring: !up || q < .5,
                      child: Opacity(opacity: q, child: child),
                    ),
                  );
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final c in words.cells)
                      Positioned.fromRect(
                        key: ValueKey(('told', c.item.kind)),
                        rect: c.rect,
                        child: IgnorePointer(
                          child: Semantics(
                            container: true,
                            liveRegion: c.item.state == LightState.failed,
                            label: c.item.kind == _asking
                                ? '${c.item.stopTitle} ${c.item.stopBody}'
                                : c.item.spoken,
                          ),
                        ),
                      ),
                    for (final b in words.buttons)
                      AnimatedPositioned.fromRect(
                        key: ValueKey((b.item.kind, b.button)),
                        rect: b.rect,
                        duration: move,
                        curve: motion.standard,
                        child: _GardenButton(
                          spot: b,
                          ink: ink,
                          paper: paper,
                          onTap: () => _press(b),
                        ),
                      ),
                    for (final i in _items)
                      if (i.onToggle != null)
                        _Heart(
                          key: ValueKey(('heart', i.kind)),
                          scene: scene,
                          height: size.height,
                          playing: i.state != LightState.paused,
                          label: i.state == LightState.paused
                              ? l.play
                              : l.pause,
                          onTap: () {
                            HudaHaptics.selection(context);
                            i.onToggle!();
                          },
                        ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: scene.openTo - size.height,
                      height: math.max(0, size.height - scene.openTo),
                      child: IgnorePointer(
                        child: Semantics(
                          container: true,
                          button: true,
                          label: l.close,
                          onTap: up ? close : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One thing falling into the flowers.
class _Flight {
  _Flight({
    required this.kind,
    required this.from,
    required this.width,
    required this.tone,
    this.picture,
  });
  final LightKind kind;
  final Offset from;
  final double width;
  final Color tone;
  final ui.Image? picture;
  bool shown = false;
}

class _Layer {
  _Layer(this.words);
  GardenWords words;
  double alpha = 0, goal = 1;
}

/// The page under the garden: it stays as it is, and is only not painted
/// where the garden covers it.
class _Under extends SingleChildRenderObjectWidget {
  const _Under({required this.scene, required super.child});
  final GardenScene scene;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderUnder(scene);

  @override
  void updateRenderObject(BuildContext context, _RenderUnder render) =>
      render.scene = scene;
}

class _RenderUnder extends RenderProxyBox {
  _RenderUnder(this._scene);

  GardenScene _scene;
  set scene(GardenScene value) {
    if (identical(value, _scene)) return;
    if (attached) {
      _scene.lifted.removeListener(markNeedsPaint);
      value.lifted.addListener(markNeedsPaint);
    }
    _scene = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scene.lifted.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _scene.lifted.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scene.lift <= .3) return super.paint(context, offset);
    context.pushClipPath(true, offset, Offset.zero & size, _scene.pageShape, (
      context,
      offset,
    ) {
      super.paint(context, offset);
    });
  }
}

/// The open garden's air, and its words over it.
class _BehindPainter extends CustomPainter {
  _BehindPainter(this.scene, this.layers) : super(repaint: scene.frame);
  final GardenScene scene;
  final List<_Layer> layers;

  @override
  void paint(Canvas canvas, Size size) {
    if (scene.lift <= .5) return;
    scene.paintAir(canvas);
    final q = scene.wordsIn;
    if (q <= .01) return;
    canvas
      ..save()
      ..translate(0, size.height - scene.lift);
    for (final l in layers) {
      final a = l.alpha * q;
      if (a <= .01) continue;
      if (a < .99) {
        canvas.saveLayer(
          Rect.fromLTWH(0, 0, size.width, l.words.block.height + 80),
          Paint()..color = Color.fromRGBO(0, 0, 0, a),
        );
      } else {
        canvas.save();
      }
      l.words.paint(canvas);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BehindPainter old) => true;
}

class _FrontPainter extends CustomPainter {
  _FrontPainter(this.scene, this.gold) : super(repaint: scene.frame);
  final GardenScene scene;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = GardenSheet.ready;
    if (sheet == null) return;
    // A reading page has no garden behind it: the band is its own ground.
    if (scene.quiet && scene.lift <= .5) scene.paintAir(canvas);
    scene
      ..paintEdge(canvas, gold)
      ..paintFront(canvas, sheet);
  }

  @override
  bool shouldRepaint(_FrontPainter old) => true;
}

class _GardenButton extends StatelessWidget {
  const _GardenButton({
    required this.spot,
    required this.ink,
    required this.paper,
    required this.onTap,
  });
  final GardenButtonSpot spot;
  final Color ink, paper;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strong = spot.strong;
    return Material(
      color: strong ? ink : paper.withValues(alpha: .86),
      shape: StadiumBorder(
        side: strong
            ? BorderSide.none
            : BorderSide(color: ink.withValues(alpha: .52), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        focusColor: context.tokens.gilt.withValues(alpha: .45),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              spot.label,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: spot.style.copyWith(color: strong ? paper : ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Play and pause live in the heart of the recitation's flower, and sway
/// with it.
class _Heart extends StatelessWidget {
  const _Heart({
    super.key,
    required this.scene,
    required this.height,
    required this.playing,
    required this.label,
    required this.onTap,
  });
  final GardenScene scene;
  final double height;
  final bool playing;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: scene.frame,
      builder: (context, child) {
        final at = scene.heart ?? Offset.zero;
        return Positioned(
          left: at.dx - 32,
          top: at.dy - 32 - (height - scene.lift),
          width: 64,
          height: 64,
          child: Opacity(
            opacity: ui.clampDouble(scene.heartIn, 0, 1),
            child: child,
          ),
        );
      },
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            focusColor: context.tokens.gilt.withValues(alpha: .45),
            onTap: onTap,
            child: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 38,
              color: const Color(0xFF3B2205),
            ),
          ),
        ),
      ),
    );
  }
}

class _Next extends NextFocusAction {
  _Next(this.step);
  final bool Function() step;
  @override
  bool invoke(NextFocusIntent intent) => step();
}

class _Previous extends PreviousFocusAction {
  _Previous(this.step);
  final bool Function() step;
  @override
  bool invoke(PreviousFocusIntent intent) => step();
}
