import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_theme.dart';

/// The inside of an engraved dialog or sheet. Its corner already shows the
/// day's engraving with its rings, so lit buttons in here show the pattern
/// alone: the rings appear once per view (owner, 2026-12-07).
class HudaSurfaceScope extends StatelessWidget {
  const HudaSurfaceScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: HudaTheme.insideSurface(Theme.of(context)), child: child);
}

/// [showDialog] for Huda's dialogs: the dialog theme engraves the corner,
/// and [HudaSurfaceScope] keeps its lit button from repeating the rings.
Future<T?> showHudaDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierColor: barrierColor,
  routeSettings: routeSettings,
  anchorPoint: anchorPoint,
  builder: (context) => HudaSurfaceScope(child: Builder(builder: builder)),
);
