import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'club_portrait.dart';

const ink = Color(0xff122939),
    green = Color(0xff125a59),
    mint = Color(0xff95ebc8),
    lime = Color(0xffcaee83),
    paleMint = Color(0xffdef4ea),
    warmWhite = Color(0xfffffdf7),
    paper = Color(0xfff7f5ee),
    muted = Color(0xff546875),
    coral = Color(0xfff7a380),
    line = Color(0xffdbe3e1);
const boardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff102c31), Color(0xff164a48)],
);
TextStyle displayStyle(double size, {Color color = ink}) => TextStyle(
  fontFamily: 'Score Slab',
  fontSize: size,
  height: 1.12,
  letterSpacing: -.8,
  color: color,
  fontWeight: FontWeight.w800,
  fontVariations: const [FontVariation('wght', 800)],
  fontFeatures: const [FontFeature.tabularFigures()],
);
final panelShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(18),
  side: const BorderSide(color: line),
);

(Color, Color) _playerPalette(String id) {
  const palettes = [
    (Color(0xffbce8d9), Color(0xff155f5a)),
    (Color(0xffffd7c3), Color(0xff944831)),
    (Color(0xffd5ddfb), Color(0xff454c87)),
    (Color(0xfff1e4ad), Color(0xff715a23)),
  ];
  return palettes[id.runes.fold<int>(0, (a, v) => (31 * a + v) & 0x7fffffff) %
      palettes.length];
}

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.first.isEmpty) {
    return '';
  }
  return [
    words.first.characters.first,
    if (words.length > 1) words.last.characters.first,
  ].join().toUpperCase();
}

class PlayerAvatar extends StatefulWidget {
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
  State<PlayerAvatar> createState() => _PlayerAvatarState();
}

class _PlayerAvatarState extends State<PlayerAvatar> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _readPhoto();
  }

  @override
  void didUpdateWidget(PlayerAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo != widget.photo) {
      _readPhoto();
    }
  }

  void _readPhoto() {
    final photo = widget.photo;
    try {
      _bytes = photo == null ? null : base64Decode(photo);
    } on FormatException {
      _bytes = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = ClubPortrait(widget.slot);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: ClipOval(
          child: _bytes == null
              ? placeholder
              : Image.memory(
                  _bytes!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }
}

class JerseyAvatar extends StatelessWidget {
  const JerseyAvatar(this.id, this.name, {this.size = 48, super.key});
  final String id, name;
  final double size;
  @override
  Widget build(BuildContext context) {
    final palette = _playerPalette(id);
    final initials = _initials(name);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: palette.$1,
          borderRadius: BorderRadius.circular(size * .28),
        ),
        child: CustomPaint(
          painter: _Shirt(palette.$2, palette.$1),
          child: Align(
            alignment: const Alignment(0, .28),
            child: Text(
              initials,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: 'Score Sans',
                fontSize: size * .19,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Shirt extends CustomPainter {
  const _Shirt(this.color, this.stripe);
  final Color color, stripe;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 64, size.height / 64);
    final shirt = Path()
      ..moveTo(22, 14)
      ..lineTo(12, 19)
      ..lineTo(6, 30)
      ..lineTo(15, 35)
      ..lineTo(19, 29)
      ..lineTo(19, 51)
      ..quadraticBezierTo(32, 54, 45, 51)
      ..lineTo(45, 29)
      ..lineTo(49, 35)
      ..lineTo(58, 30)
      ..lineTo(52, 19)
      ..lineTo(42, 14)
      ..lineTo(37, 13)
      ..quadraticBezierTo(32, 19, 27, 13)
      ..close();
    c.drawPath(shirt, Paint()..color = color);
    c.clipPath(shirt);
    final stitch = Paint()
      ..color = stripe
      ..strokeWidth = 2;
    c.drawLine(const Offset(23, 14), const Offset(10, 31), stitch);
    c.drawLine(const Offset(41, 14), const Offset(54, 31), stitch);
    c.drawPath(
      Path()
        ..moveTo(25, 13)
        ..quadraticBezierTo(32, 27, 39, 13),
      Paint()
        ..color = stripe
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_Shirt old) => color != old.color || stripe != old.stripe;
}

Future<T?> showScoreSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: paper,
  barrierColor: ink.withValues(alpha: .55),
  constraints: const BoxConstraints(maxWidth: 600),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
    required this.icon,
    super.key,
  });
  final Widget title, content;
  final List<Widget> actions;
  final IconData icon;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: line,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: mint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: ink, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DefaultTextStyle(style: displayStyle(23), child: title),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Flexible(
          child: content is SingleChildScrollView
              ? content
              : SingleChildScrollView(child: content),
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, color: line),
        const SizedBox(height: 8),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          children: actions,
        ),
      ],
    ),
  );
}

Widget identityBanner({
  required String label,
  required String title,
  required Widget symbol,
  String? subtitle,
}) => Container(
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    gradient: boardGradient,
    borderRadius: BorderRadius.circular(20),
  ),
  child: Row(
    children: [
      symbol,
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                color: mint,
                letterSpacing: 1.35,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(title, style: displayStyle(25, color: Colors.white)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle, style: const TextStyle(color: Color(0xffd2e4e2))),
            ],
          ],
        ),
      ),
    ],
  ),
);
