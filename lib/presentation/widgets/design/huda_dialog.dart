import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_theme.dart';

class HudaSurfaceScope extends StatelessWidget {
  const HudaSurfaceScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: HudaTheme.insideSurface(Theme.of(context)), child: child);
}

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
