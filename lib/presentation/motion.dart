import 'package:flutter/material.dart' hide Text;
import '../l10n/text.dart';

// Small, purposeful motion. Every effect here runs once (or only while it is
// on screen), is short, and turns off when the phone asks for reduced motion,
// so it costs almost nothing in battery.

/// True when the system asks apps to keep animation to a minimum.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Endless effects (the live pulse) run only while this is true. Tests turn
/// it off so they can wait for the screen to settle.
bool ambientMotion = true;

const quick = Duration(milliseconds: 180);
const medium = Duration(milliseconds: 260);
const emphasis = Curves.easeOutCubic;

/// Fades and lifts [child] into place the first time it is built. Items
/// further down a list ([index]) start a little later, so a page settles in
/// from the top instead of appearing all at once.
class Entrance extends StatelessWidget {
  const Entrance({required this.child, this.index = 0, super.key});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) {
      return child;
    }
    final delay = index.clamp(0, 6) * 45;
    final total = 280 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: emphasis),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Gives a tappable card a soft press-in, the way modern apps acknowledge a
/// touch before the page changes.
class Pressable extends StatefulWidget {
  const Pressable({required this.child, super.key});
  final Widget child;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (v != _down) {
      setState(() => _down = v);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !reduceMotion(context) ? .97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// Counts a whole number up to [value] when first shown and glides between
/// values afterwards. Anything that is not a plain number is shown as is.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {required this.style, super.key});
  final String value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(value);
    if (n == null || n == 0 || reduceMotion(context)) {
      return Text(value, style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: n.toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutQuart,
      builder: (_, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// A live indicator: a solid dot with a ring that slowly breathes out. The
/// ticker pauses on its own whenever the page is covered.
class LiveDot extends StatefulWidget {
  const LiveDot({this.color = Colors.white, this.size = 8, super.key});
  final Color color;
  final double size;
  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!ambientMotion || reduceMotion(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size * 2,
    child: AnimatedBuilder(
      animation: _pulse,
      builder: (_, _) {
        final t = Curves.easeOut.transform(_pulse.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: widget.size * (1 + t),
              height: widget.size * (1 + t),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: .45 * (1 - t)),
              ),
            ),
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Material's "fade through": the outgoing page fades away while the new one
/// fades in and grows slightly into place. Used between the main tabs.
Widget fadeThrough(Widget child, Animation<double> a) {
  final curved = CurvedAnimation(parent: a, curve: emphasis);
  return FadeTransition(
    opacity: curved,
    child: ScaleTransition(
      scale: Tween(begin: .985, end: 1.0).animate(curved),
      child: child,
    ),
  );
}
