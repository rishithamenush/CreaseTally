import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../composition.dart';
export '../composition.dart' show book;

const ink = Color(0xff17392e),
    green = Color(0xff145642),
    lime = Color(0xffd9ef80),
    paper = Color(0xfff6f7f2),
    muted = Color(0xff596c60);

final messenger = GlobalKey<ScaffoldMessengerState>();
void notice(String text) {
  messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> save(void Function(Map<String, dynamic>) edit) async {
  try {
    await book.change(edit);
    return true;
  } catch (e) {
    notice('Could not save. $e');
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
void go(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute<void>(builder: (_) => page));
String dateLabel(String iso) {
  final d = DateTime.parse(iso);
  return '${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.day}, ${d.year}';
}

Widget heading(String text) => Padding(
  padding: const EdgeInsets.only(top: 22, bottom: 10),
  child: Text(
    text,
    style: const TextStyle(
      fontSize: 21,
      fontWeight: FontWeight.w800,
      letterSpacing: -.7,
      color: ink,
    ),
  ),
);
Widget kicker(String s, {Color color = muted}) => Text(
  s.toUpperCase(),
  style: TextStyle(
    color: color,
    fontSize: 11,
    letterSpacing: 1.6,
    fontWeight: FontWeight.w800,
  ),
);
Widget panel(Widget child) => Container(
  margin: const EdgeInsets.only(bottom: 8),
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: const Color(0xffdce3da)),
  ),
  child: child,
);
Widget action(String s, IconData i, VoidCallback? f) =>
    FilledButton.icon(onPressed: f, icon: Icon(i, size: 19), label: Text(s));
Widget tile(
  String title,
  String sub,
  IconData icon,
  VoidCallback tap, {
  Widget? trailing,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xffdce3da)),
    ),
    child: ListTile(
      onTap: tap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      leading: CircleAvatar(
        backgroundColor: const Color(0xffedf3e6),
        foregroundColor: green,
        child: Icon(icon, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(sub),
      trailing: trailing ?? const Icon(Icons.chevron_right, size: 19),
    ),
  ),
);
Widget page(
  String title,
  List<Widget> children, {
  List<Widget>? actions,
  Key? scrollKey,
  Widget? barTitle,
}) => Scaffold(
  appBar: AppBar(title: barTitle ?? Text(title), actions: actions),
  body: body(children, key: scrollKey),
);
Widget body(List<Widget> children, {Key? key}) => SafeArea(
  child: Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        key: key,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
        children: children,
      ),
    ),
  ),
);
Widget watch(Widget Function() build) => ListenableBuilder(
  listenable: book,
  builder: (_, _) => AbsorbPointer(absorbing: book.busy, child: build()),
);
Widget pick(
  String label,
  String value,
  List<String> options,
  ValueChanged<String> changed, {
  String Function(String)? display,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<String>(
    key: ValueKey('$label:$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final id in options)
        DropdownMenuItem(
          value: id,
          child: Text(display?.call(id) ?? id, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) {
      if (v != null) {
        changed(v);
      }
    },
  ),
);

class PitchArt extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.clipRect(Offset.zero & s);
    canvas.translate(s.width - 56, s.height * .58);
    canvas.rotate(-.42);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xff699c73);
    for (final r in [88.0, 119.0, 151.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 1.52, height: r * 2),
        line,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-15, -46, 30, 92),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xff9bbd77),
    );
    for (final y in [-36.0, 36.0]) {
      canvas.drawLine(
        Offset(-22, y),
        Offset(22, y),
        Paint()
          ..color = lime
          ..strokeWidth = 2,
      );
      for (final x in [-5.0, 0.0, 5.0]) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y - 9),
          Paint()
            ..color = Colors.white
            ..strokeWidth = 2,
        );
      }
    }
    for (final t in [0.4, 1.6, 2.7, 4.5, 5.2]) {
      canvas.drawCircle(
        Offset(50 * math.cos(t), 71 * math.sin(t)),
        3,
        Paint()..color = lime,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PitchArt oldDelegate) => false;
}

Widget deleteButton(
  BuildContext c,
  String kind,
  String detail,
  void Function(Map<String, dynamic>) remove,
) => IconButton(
  tooltip: 'Delete $kind',
  icon: const Icon(Icons.delete_outline),
  onPressed: () async {
    if (await confirm(
      c,
      'Delete $kind?',
      '$detail You can restore it for 30 days.',
      'Delete',
    )) {
      if (await save(remove)) {
        notice('Moved to Recently deleted');
      }
    }
  },
);
