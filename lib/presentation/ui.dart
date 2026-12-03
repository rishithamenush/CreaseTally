import 'design.dart';
export 'design.dart';
import 'package:flutter/material.dart' hide Text;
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
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style:
                action.toLowerCase().contains('delete') ||
                    action.toLowerCase().contains('no result')
                ? FilledButton.styleFrom(backgroundColor: out)
                : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
void go(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute<void>(builder: (_) => page));

String dateLabel(String iso) => formatDate(DateTime.parse(iso));

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

/// Section title with an optional action on the right.
Widget heading(String text, {Widget? trailing}) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
  child: Row(
    children: [
      Expanded(flex: 3, child: Text(text, style: titleStyle(17))),
      // Longer languages could push a trailing button off a narrow screen.
      if (trailing != null)
        Flexible(
          flex: 2,
          child: Align(alignment: Alignment.centerRight, child: trailing),
        ),
    ],
  ),
);

/// Small grey caption above a block of content.
Widget kicker(String s, {Color color = muted}) => Padding(
  padding: const EdgeInsets.only(bottom: 6),
  child: Text(
    s,
    style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600),
  ),
);

Widget panel(Widget child) => Surface(child: child);

/// Full-width primary button.
Widget action(String s, IconData i, VoidCallback? f) => SizedBox(
  width: double.infinity,
  child: FilledButton.icon(
    onPressed: f,
    icon: Icon(i, size: 20),
    label: Text(s),
  ),
);

/// Icon in a soft rounded square, used to lead list rows.
Widget iconBadge(IconData icon, {Color color = brand, Color bg = brandTint}) =>
    Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 21, color: color),
    );

/// A single tappable list row. Use inside [Group] or on its own.
Widget row(
  String title,
  String sub,
  IconData icon,
  VoidCallback tap, {
  Widget? trailing,
  Widget? leading,
}) => ListTile(
  onTap: tap,
  minVerticalPadding: 12,
  contentPadding: const EdgeInsets.only(left: 16, right: 8),
  leading: leading ?? iconBadge(icon),
  title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
  subtitle: sub.isEmpty ? null : Text(sub),
  trailing:
      trailing ??
      const Padding(
        padding: EdgeInsets.only(right: 4),
        child: Icon(Icons.chevron_right_rounded, color: faint),
      ),
);

/// A row presented as its own card.
Widget tile(
  String title,
  String sub,
  IconData icon,
  VoidCallback tap, {
  Widget? trailing,
  Widget? leading,
}) => Surface(
  padding: EdgeInsets.zero,
  child: row(title, sub, icon, tap, trailing: trailing, leading: leading),
);

Widget page(
  String title,
  List<Widget> children, {
  List<Widget>? actions,
  Key? scrollKey,
  Widget? barTitle,
  Widget? bottom,
}) => Scaffold(
  appBar: AppBar(title: barTitle ?? Text(title), actions: actions),
  body: body(children, key: scrollKey),
  bottomNavigationBar: bottom == null ? null : bottomBar(bottom),
);

/// Pinned action area above the system navigation.
Widget bottomBar(Widget child) => Container(
  decoration: const BoxDecoration(
    color: surface,
    border: Border(top: BorderSide(color: line)),
  ),
  child: SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 728),
          child: child,
        ),
      ),
    ),
  ),
);

Widget body(List<Widget> children, {Key? key}) => SafeArea(
  child: Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        key: key,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          for (final (i, c) in children.indexed) Entrance(index: i, child: c),
        ],
      ),
    ),
  ),
);
final _bookAndLanguage = Listenable.merge([book, language]);

/// Rebuilds when the scorebook changes or the language is switched.
Widget watch(Widget Function() build) => _Watch(build);

/// While another page covers this one (the scorer over the match centre, for
/// example) changes are not built; the page catches up once, when it is
/// shown again. Scoring a ball then rebuilds only the visible page.
class _Watch extends StatefulWidget {
  const _Watch(this.builder);
  final Widget Function() builder;
  @override
  State<_Watch> createState() => _WatchState();
}

class _WatchState extends State<_Watch> {
  bool _current = true;
  @override
  void initState() {
    super.initState();
    _bookAndLanguage.addListener(_changed);
  }

  @override
  void dispose() {
    _bookAndLanguage.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_current) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reading the route status makes this rebuild when the page on top
    // closes, which picks up anything that changed meanwhile.
    _current = ModalRoute.of(context)?.isCurrent ?? true;
    return AbsorbPointer(absorbing: book.busy, child: widget.builder());
  }
}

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
    borderRadius: BorderRadius.circular(10),
    dropdownColor: surface,
    decoration: InputDecoration(labelText: tr(label)),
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

/// Labelled set of choice chips for short option lists.
Widget choices(
  String label,
  String value,
  List<String> options,
  ValueChanged<String> changed, {
  String Function(String)? display,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: labelStyle.copyWith(fontSize: 13)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(display?.call(o) ?? o),
              selected: o == value,
              showCheckmark: false,
              labelStyle: TextStyle(
                fontWeight: o == value ? FontWeight.w700 : FontWeight.w500,
                color: o == value ? brand : ink,
              ),
              side: BorderSide(color: o == value ? brand : line),
              onSelected: (_) => changed(o),
            ),
        ],
      ),
    ],
  ),
);

Widget deleteButton(
  BuildContext c,
  String kind,
  String detail,
  void Function(Map<String, dynamic>) remove,
) => IconButton(
  tooltip: tr('Delete $kind'),
  visualDensity: VisualDensity.compact,
  icon: const Icon(Icons.delete_outline_rounded, size: 21, color: muted),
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

/// Empty-state message with an optional call to action.
Widget emptyState(IconData icon, String title, String text, {Widget? cta}) =>
    Surface(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: Column(
        children: [
          Icon(icon, size: 30, color: faint),
          const SizedBox(height: 10),
          Text(title, style: titleStyle(16), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, height: 1.4),
          ),
          if (cta != null) ...[const SizedBox(height: 16), cta],
        ],
      ),
    );
