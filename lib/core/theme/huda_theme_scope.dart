import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';

class HudaNight extends StatelessWidget {
  const HudaNight({super.key, required this.child, this.ground = true});

  final Widget child;

  final bool ground;

  @override
  Widget build(BuildContext context) {
    final night = context.tokens.night();
    final tokens = night.extension<HudaTokens>()!;
    final inner = Theme(
      data: night.copyWith(scaffoldBackgroundColor: Colors.transparent),
      child: child,
    );
    if (!ground) return inner;
    return Theme(
      data: night,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: tokens.bandGradient),
        child: inner,
      ),
    );
  }
}
