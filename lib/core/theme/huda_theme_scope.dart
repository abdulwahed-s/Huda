import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';

class HudaNight extends StatelessWidget {
  const HudaNight({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final night = context.tokens.night();
    final tokens = night.extension<HudaTokens>()!;
    return Theme(
      data: night,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: tokens.bandGradient),
        child: Theme(
          data: night.copyWith(scaffoldBackgroundColor: Colors.transparent),
          child: child,
        ),
      ),
    );
  }
}
