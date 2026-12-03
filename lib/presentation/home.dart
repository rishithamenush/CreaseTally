import 'dart:async';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../domain/deletion.dart';
import '../domain/scorebook.dart';
import '../domain/cricket.dart';
import 'ui.dart';
import 'setup.dart';
import 'match_centre.dart';
import 'roster_page.dart';
import 'scorer.dart';
import 'settings_page.dart';
import 'splash.dart';

class Home extends StatefulWidget {
  final bool memory;
  const Home({super.key, required this.memory});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Timer? expiryTimer;
  int tab = 0;
  late Future<void> loaded;
  @override
  void initState() {
    super.initState();
    if (!widget.memory) {
      WidgetsBinding.instance.addObserver(this);
      book.addListener(scheduleExpiry);
    }
    if (widget.memory) {
      assignPlayerAvatars(book.players);
    }
    loaded = widget.memory ? Future.value() : book.open();
  }

  void scheduleExpiry() {
    expiryTimer?.cancel();
    if (book.busy) {
      return;
    }
    final deadlines = deletedItems(book.data).map(expiresAt);
    if (deadlines.isEmpty) {
      return;
    }
    final earliest = deadlines.reduce((a, b) => a.isBefore(b) ? a : b);
    expiryTimer = Timer(
      earliest.difference(DateTime.now().toUtc()),
      cleanExpired,
    );
  }

  Future<void> cleanExpired() async {
    try {
      await book.cleanTrash();
    } catch (e) {
      expiryTimer?.cancel();
      if (mounted) {
        expiryTimer = Timer(const Duration(minutes: 1), cleanExpired);
        notice('Could not clean the recycle bin. Retrying shortly.');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      scheduleExpiry();
    }
  }

  @override
  void dispose() {
    expiryTimer?.cancel();
    book.removeListener(scheduleExpiry);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Matchday currently live or paused, for the top bar's live shortcut.
  (RowData, RowData)? liveMatch(List<RowData> days) {
    for (final d in days.where((d) => !d['closed'])) {
      for (final m in rows(d['matches']).reversed) {
        if (m['state'] == 'Live' || m['state'] == 'Paused') {
          return (d, m);
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: loaded,
    builder: (c, s) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: s.hasError
          ? page('Open scorebook', [
              const SizedBox(height: 12),
              emptyState(
                Icons.error_outline_rounded,
                'Could not open the scorebook',
                '${s.error}',
                cta: action(
                  'Retry',
                  Icons.refresh_rounded,
                  () => setState(() => loaded = book.open()),
                ),
              ),
            ])
          : s.connectionState != ConnectionState.done
          ? const SplashView()
          : watch(() {
              final days = book.days.reversed.toList(),
                  active = days.where((d) => !d['closed']).firstOrNull,
                  live = liveMatch(days);
              void open(int i) => setState(() => tab = i);
              return PopScope(
                canPop: tab == 0,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) {
                    open(0);
                  }
                },
                child: Scaffold(
                  appBar: BrandBar(
                    title: _tabs[tab].$1,
                    actions: [
                      if (tab == 0 && live != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _LiveShortcut(live.$1, live.$2),
                        ),
                    ],
                  ),
                  body: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: KeyedSubtree(
                      key: ValueKey(tab),
                      child: switch (tab) {
                        0 => MatchCentre(
                          days: days,
                          active: active,
                          openTab: open,
                        ),
                        1 => const RosterPage(),
                        2 => HistoryPage(days),
                        _ => const SettingsPage(),
                      },
                    ),
                  ),
                  bottomNavigationBar: DecoratedBox(
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: line)),
                    ),
                    child: NavigationBar(
                      selectedIndex: tab,
                      onDestinationSelected: open,
                      destinations: [
                        for (final (label, icon, selected) in _tabs)
                          NavigationDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(selected),
                            label: tr(label),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
    ),
  );
}

const _tabs = [
  ('Match centre', Icons.sports_cricket_outlined, Icons.sports_cricket),
  ('Roster', Icons.groups_outlined, Icons.groups),
  ('History', Icons.history_rounded, Icons.history_rounded),
  ('Settings', Icons.settings_outlined, Icons.settings),
];

/// Top bar for the main tabs: the full-colour mark, a small two-tone
/// wordmark and the page name. No boxed logo, no overflow menu.
class BrandBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandBar({required this.title, this.actions = const [], super.key});
  final String title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 64,
    titleSpacing: 16,
    backgroundColor: canvas,
    systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
    ),
    title: Row(
      children: [
        SvgPicture.asset(
          'assets/art/creasetally-mark-color.svg',
          width: 34,
          height: 34,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                const TextSpan(
                  children: [
                    TextSpan(
                      text: 'CREASE',
                      style: TextStyle(color: ink2),
                    ),
                    TextSpan(
                      text: 'TALLY',
                      style: TextStyle(color: brand),
                    ),
                  ],
                ),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: titleStyle(20),
              ),
            ],
          ),
        ),
      ],
    ),
    actions: actions,
  );
}

/// Red pill in the top bar that jumps back into a live match.
class _LiveShortcut extends StatelessWidget {
  const _LiveShortcut(this.day, this.match);
  final RowData day, match;
  @override
  Widget build(BuildContext context) {
    final paused = match['state'] == 'Paused';
    return Material(
      color: paused ? amberTint : live,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => go(context, Scorer(day['id'], match['id'])),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                paused ? Icons.pause_rounded : Icons.circle,
                size: paused ? 16 : 8,
                color: paused ? amber : Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                paused ? 'Paused' : 'LIVE',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .4,
                  color: paused ? amber : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every matchday, grouped by month, newest first.
class HistoryPage extends StatelessWidget {
  const HistoryPage(this.days, {super.key});

  /// Newest first.
  final List<RowData> days;

  @override
  Widget build(BuildContext context) {
    final matches = [for (final d in days) ...rows(d['matches'])];
    final results = matches.where((m) => m['state'] == 'Confirmed').length;
    final months = <String, List<RowData>>{};
    for (final d in days) {
      final date = DateTime.parse(d['date']);
      months.putIfAbsent(monthYear(date), () => []).add(d);
    }
    return body([
      const SizedBox(height: 6),
      PitchPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'ARCHIVE',
              style: TextStyle(
                color: boardText,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: .6,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Matchday history',
              style: titleStyle(22, color: Colors.white),
            ),
            const SizedBox(height: 18),
            boardStats([
              ('${days.length}', days.length == 1 ? 'Matchday' : 'Matchdays'),
              ('${matches.length}', matches.length == 1 ? 'Match' : 'Matches'),
              ('$results', results == 1 ? 'Result' : 'Results'),
            ]),
          ],
        ),
      ),
      if (days.isEmpty)
        emptyState(
          Icons.history_rounded,
          'Nothing here yet',
          'Saved matchdays and their scorecards appear here.',
        )
      else
        for (final MapEntry(key: month, value: list) in months.entries) ...[
          heading(
            month,
            trailing: Text(
              plural(list.length, 'matchday'),
              style: labelStyle.copyWith(fontSize: 13),
            ),
          ),
          Group([for (final d in list) dayTile(context, d, allowDelete: true)]),
        ],
    ]);
  }
}

/// Calendar-leaf date used to lead matchday rows.
Widget dateBadge(String iso) {
  final d = DateTime.parse(iso);
  return Container(
    constraints: const BoxConstraints(minWidth: 44, minHeight: 46),
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    decoration: BoxDecoration(
      color: canvas,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          monthShort(d.month).toUpperCase(),
          maxLines: 1,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: out,
            letterSpacing: .4,
          ),
        ),
        Text('${d.day}', style: numStyle(18)),
      ],
    ),
  );
}

Widget dayTile(BuildContext c, RowData d, {bool allowDelete = false}) => row(
  d['name'],
  '${plural(rows(d['matches']).length, 'match', 'matches')} · ${d['closed'] ? 'Closed' : 'Open'}',
  Icons.calendar_today_outlined,
  () => go(c, DayView(d['id'])),
  leading: dateBadge(d['date']),
  trailing: allowDelete
      ? deleteButton(
          c,
          'matchday',
          'Move ${d['name']} and its ${rows(d['matches']).length} matches to Recently deleted? Their figures will be removed from all totals.',
          (b) => deleteMatchday(b, d['id']),
        )
      : null,
);
