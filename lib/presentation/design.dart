import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'club_portrait.dart';
import '../l10n/text.dart';
import 'motion.dart';

export '../l10n/language.dart';
export '../l10n/text.dart';
export 'motion.dart';

// ── Colour ──────────────────────────────────────────────────────────────────
// Neutral canvas, white surfaces and one brand green, like the scoring apps
// people already use. Colour is reserved for meaning: live, boundaries,
// wickets and extras.
const ink = Color(0xff101828),
    ink2 = Color(0xff344054),
    muted = Color(0xff667085),
    faint = Color(0xff98A2B3),
    line = Color(0xffE4E7EC),
    canvas = Color(0xffF2F4F7),
    surface = Colors.white,
    brand = Color(0xff0E6B5C),
    brandTint = Color(0xffE4F1EE),
    board = Color(0xff102C31),
    boardLine = Color(0xff23464C),
    boardText = Color(0xffA9BFC2),
    lime = Color(0xffCAEE83),
    live = Color(0xffE5383B),
    four = Color(0xff2F6FE4),
    six = Color(0xff7A4DE0),
    out = Color(0xffD92D20),
    outTint = Color(0xffFEE4E2),
    amber = Color(0xffB54708),
    amberTint = Color(0xffFEF0C7),
    // Soft backdrop baked into cut-out player photos.
    portraitBackdrop = Color(
      0xffDEF4EA,
    );

// ── Type ────────────────────────────────────────────────────────────────────
const _family = 'Score Sans';

/// Sinhala and Tamil come from the phone's own fonts. Naming the usual Noto
/// families first keeps the choice predictable where they are installed.
const scriptFallback = ['Noto Sans Sinhala', 'Noto Sans Tamil'];
const _tabular = [FontFeature.tabularFigures()];

TextStyle titleStyle(double size, {Color color = ink}) => TextStyle(
  fontFamily: _family,
  fontFamilyFallback: scriptFallback,
  fontSize: size,
  height: 1.2,
  letterSpacing: size >= 24 ? -.4 : -.1,
  color: color,
  fontWeight: FontWeight.w700,
);

/// Scores, figures and other numbers that sit in columns.
TextStyle numStyle(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w700,
}) => TextStyle(
  fontFamily: _family,
  fontFamilyFallback: scriptFallback,
  fontSize: size,
  height: 1.1,
  color: color,
  fontWeight: weight,
  fontFeatures: _tabular,
);

const labelStyle = TextStyle(
  fontFamily: _family,
  fontFamilyFallback: scriptFallback,
  fontSize: 12,
  fontWeight: FontWeight.w500,
  color: muted,
  fontFeatures: _tabular,
);

ThemeData appTheme() {
  final radius = BorderRadius.circular(10);
  final scheme = ColorScheme.fromSeed(
    seedColor: brand,
    primary: brand,
    onPrimary: Colors.white,
    primaryContainer: brandTint,
    onPrimaryContainer: brand,
    secondaryContainer: brandTint,
    onSecondaryContainer: brand,
    surface: surface,
    onSurface: ink,
    onSurfaceVariant: muted,
    outline: line,
    outlineVariant: line,
    error: out,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: _family,
    fontFamilyFallback: scriptFallback,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    dividerColor: line,
    splashFactory: InkRipple.splashFactory,
    // Android's current fade-forward page motion; iOS keeps its own slide.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 15, color: ink, height: 1.35),
      bodyMedium: TextStyle(fontSize: 14, color: ink2, height: 1.35),
      bodySmall: TextStyle(fontSize: 12, color: muted),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: surface,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: .5,
      shadowColor: line,
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: TextStyle(
        fontFamily: _family,
        fontFamilyFallback: scriptFallback,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      elevation: 0,
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: brandTint,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: _family,
          fontFamilyFallback: scriptFallback,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? brand : muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? brand : muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(
          fontFamily: _family,
          fontFamilyFallback: scriptFallback,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 44),
        foregroundColor: ink,
        side: const BorderSide(color: line),
        textStyle: const TextStyle(
          fontFamily: _family,
          fontFamilyFallback: scriptFallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: brand,
        textStyle: const TextStyle(
          fontFamily: _family,
          fontFamilyFallback: scriptFallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: ink2),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: brandTint,
      disabledColor: canvas,
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      labelStyle: const TextStyle(
        fontFamily: _family,
        fontFamilyFallback: scriptFallback,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: ink,
      ),
      checkmarkColor: brand,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: canvas,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: const TextStyle(color: muted),
      floatingLabelStyle: const TextStyle(color: brand),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: brand, width: 1.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? brand : const Color(0xffD0D5DD),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: const BorderSide(color: Color(0xffD0D5DD), width: 1.5),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: muted,
      titleTextStyle: TextStyle(
        fontFamily: _family,
        fontFamilyFallback: scriptFallback,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: _family,
        fontFamilyFallback: scriptFallback,
        fontSize: 13,
        color: muted,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: radius),
      textStyle: const TextStyle(
        fontFamily: _family,
        fontFamilyFallback: scriptFallback,
        fontSize: 15,
        color: ink,
      ),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      tilePadding: EdgeInsets.symmetric(horizontal: 16),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: brand),
  );
}

// ── Surfaces ────────────────────────────────────────────────────────────────
final panelShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(12),
  side: const BorderSide(color: line),
);

/// White rounded container used for every card in the app.
class Surface extends StatelessWidget {
  const Surface({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.margin = const EdgeInsets.only(bottom: 10),
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding, margin;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: surface,
      shape: panelShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
    return Padding(
      padding: margin,
      child: onTap == null ? card : Pressable(child: card),
    );
  }
}

/// A rounded group of rows separated by hairlines, as in a settings list.
class Group extends StatelessWidget {
  const Group(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Surface(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(indent: 16),
          child,
        ],
      ],
    ),
  );
}

enum Tone { live, paused, done, open, neutral }

/// Small status label: LIVE, Paused, Result, Open…
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, this.tone, {this.onDark = false, super.key});
  final String text;
  final Tone tone;
  final bool onDark;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.live => (live, Colors.white),
      Tone.paused => (amberTint, amber),
      Tone.open => (brandTint, brand),
      Tone.done => onDark ? (boardLine, Colors.white) : (canvas, ink2),
      Tone.neutral => (canvas, muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            if (tone == Tone.live)
              const WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: EdgeInsets.only(right: 3),
                  child: LiveDot(size: 6),
                ),
              ),
            TextSpan(text: text),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: _family,
          fontFamilyFallback: scriptFallback,
          color: fg,
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: tone == Tone.live ? .6 : .1,
        ),
      ),
    );
  }
}

/// One delivery in an over, coloured like a broadcast ball tracker.
class BallDot extends StatelessWidget {
  const BallDot(this.chip, {this.size = 32, super.key});
  final String chip;
  final double size;
  @override
  Widget build(BuildContext context) {
    final ruling = chip.startsWith('Ruling');
    final wicket = chip.endsWith('W') && !ruling;
    final extra = ruling || RegExp(r'^(Wd|Nb|B|Lb)').hasMatch(chip);
    final (Color bg, Color fg, Color? border) = wicket
        ? (out, Colors.white, null)
        : chip == '6'
        ? (six, Colors.white, null)
        : chip == '4'
        ? (four, Colors.white, null)
        : extra
        ? (amberTint, amber, null)
        : chip == '0'
        ? (surface, muted, line)
        : (surface, ink, const Color(0xffD0D5DD));
    final label = ruling
        ? 'UR'
        : chip
              .replaceAll('Wd', 'wd')
              .replaceAll('Nb', 'nb')
              .replaceAll('Lb', 'lb')
              .replaceAll('B+', 'b');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: border == null ? null : Border.all(color: border, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            chip == '0' ? '•' : label,
            textScaler: TextScaler.noScaling,
            style: numStyle(
              chip == '0' ? 16 : (label.length > 2 ? 10.5 : 13),
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// A cricket bat on its own, angled like the Material sport icons.
class BatIcon extends StatelessWidget {
  const BatIcon({this.size = 24, this.color = ink, super.key});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _Bat(color)),
  );
}

class _Bat extends CustomPainter {
  const _Bat(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.translate(12, 12);
    canvas.rotate(math.pi / 4);
    canvas.translate(-12, -12);
    final paint = Paint()..color = color;
    // Handle with a slightly wider grip.
    canvas.drawRRect(
      RRect.fromLTRBR(11, 0.5, 13, 8, const Radius.circular(1)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(10.6, 1, 13.4, 5.5, const Radius.circular(1.2)),
      paint,
    );
    // Blade with rounded shoulders and toe.
    final blade = Path()
      ..moveTo(9, 10)
      ..quadraticBezierTo(9, 7.6, 12, 7.6)
      ..quadraticBezierTo(15, 7.6, 15, 10)
      ..lineTo(15, 21.2)
      ..quadraticBezierTo(15, 23.5, 12, 23.5)
      ..quadraticBezierTo(9, 23.5, 9, 21.2)
      ..close();
    canvas.drawPath(blade, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Bat old) => old.color != color;
}

// ── Avatars ─────────────────────────────────────────────────────────────────
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({
    required this.slot,
    this.photo,
    this.size = 48,
    super.key,
  });

  final int slot;
  final String? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = ClubPortrait(slot);
    final image = photo == null
        ? null
        : playerPhoto(
            photo!,
            (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
          );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: image == null
              ? placeholder
              : Image(
                  image: image,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }
}

// Decoded photo bytes, most recently used last. Reusing one MemoryImage per
// photo lets Flutter's image cache recognise it, so a photo is decoded once
// per display size instead of on every rebuild, and only at the size shown.
final _photoBytes = <String, MemoryImage?>{};

/// [photo] (base64) as an image decoded at [width] pixels, or null when the
/// data cannot be read.
ImageProvider? playerPhoto(String photo, int width) {
  MemoryImage? memory;
  if (_photoBytes.containsKey(photo)) {
    memory = _photoBytes.remove(photo);
  } else {
    try {
      memory = MemoryImage(base64Decode(photo));
    } on FormatException {
      memory = null;
    }
  }
  _photoBytes[photo] = memory;
  if (_photoBytes.length > 48) {
    _photoBytes.remove(_photoBytes.keys.first);
  }
  return memory == null
      ? null
      : ResizeImage(memory, width: width, allowUpscaling: false);
}

String initials(String name) {
  final words = name
      .replaceAll(RegExp(r'\(.*\)'), '')
      .trim()
      .split(RegExp(r'\s+'));
  if (words.first.isEmpty) {
    return '';
  }
  if (words.length > 1 && RegExp(r'^\d+$').hasMatch(words.last)) {
    return '${words.first.characters.first}${words.last}'.toUpperCase();
  }
  return [
    words.first.characters.first,
    if (words.length > 1) words.last.characters.first,
  ].join().toUpperCase();
}

/// Neutral initials disc for players without a roster portrait.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {this.size = 36, super.key});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: canvas, shape: BoxShape.circle),
      child: Text(
        initials(name),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: _family,
          fontFamilyFallback: scriptFallback,
          fontSize: size * .36,
          fontWeight: FontWeight.w700,
          color: ink2,
        ),
      ),
    ),
  );
}

// ── Sheets ──────────────────────────────────────────────────────────────────
Future<T?> showScoreSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: surface,
  barrierColor: ink.withValues(alpha: .45),
  constraints: const BoxConstraints(maxWidth: 600),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (c) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
    child: SafeArea(top: false, child: builder(c)),
  ),
);

class ScoreSheet extends StatelessWidget {
  const ScoreSheet({
    required this.title,
    required this.content,
    required this.actions,
    super.key,
  });
  final Widget title, content;
  final List<Widget> actions;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 16),
        DefaultTextStyle(style: titleStyle(19), child: title),
        const SizedBox(height: 14),
        Flexible(
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 15, color: ink2, height: 1.4),
            child: content is SingleChildScrollView
                ? content
                : SingleChildScrollView(child: content),
          ),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (i, a) in actions.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  flex: i == actions.length - 1 ? 3 : 2,
                  child: a is TextButton
                      ? OutlinedButton(
                          onPressed: a.onPressed,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: a.child!,
                        )
                      : a,
                ),
              ],
            ],
          ),
        ],
      ],
    ),
  );
}
