import 'design.dart';
export 'design.dart';
import 'package:flutter/material.dart';
import '../composition.dart';
export '../composition.dart' show book;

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
    await showScoreSheet<bool>(
      context: context,
      builder: (c) => ScoreSheet(
        icon: action.toLowerCase().contains('delete')
            ? Icons.delete_outline_rounded
            : Icons.fact_check_outlined,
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
  child: Text(text, style: displayStyle(22)),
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
    border: Border.all(color: line),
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
  Widget? leading,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: line),
    ),
    child: ListTile(
      onTap: tap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      leading:
          leading ??
          CircleAvatar(
            backgroundColor: const Color(0xffdff3eb),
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
