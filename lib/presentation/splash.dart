import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'match_centre.dart';
import 'ui.dart';

/// Shown while the scorebook opens. The logo sits exactly where the native
/// launch screen draws it (same colour, size and centre), so start-up reads
/// as one continuous screen; only the name below fades in, once.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: board,
    ),
    child: Material(
      color: board,
      child: CustomPaint(
        painter: const PitchPainter(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Center(child: SplashLogo()),
            // The name sits just under the centred logo.
            LayoutBuilder(
              builder: (_, box) => Padding(
                padding: EdgeInsets.only(
                  top: box.maxHeight / 2 + 52 + 26,
                  left: 24,
                  right: 24,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, child) => Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 8 * (1 - t)),
                        child: child,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'Crease'),
                              TextSpan(
                                text: 'Tally',
                                style: titleStyle(30, color: lime),
                              ),
                            ],
                          ),
                          style: titleStyle(30, color: Colors.white),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Ball-by-ball scorebook for club cricket',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: boardText, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 48 + MediaQuery.paddingOf(context).bottom,
              child: Center(
                child: SizedBox(
                  width: 120,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      color: lime,
                      backgroundColor: Colors.white.withValues(alpha: .1),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The cream-framed monogram, 104 logical pixels: the same tile the native
/// launch screens draw.
class SplashLogo extends StatelessWidget {
  const SplashLogo({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 104,
    height: 104,
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: const Color(0xffF5F2DF),
      borderRadius: BorderRadius.circular(28),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: SvgPicture.asset(
        'assets/art/creasetally-logo.svg',
        excludeFromSemantics: true,
      ),
    ),
  );
}
