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
              void open(int i) {
                if (i != tab) {
                  HapticFeedback.selectionClick();
                  setState(() => tab = i);
                }
              }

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
                    // One line of context per tab, never what the page
                    // header right below already says.
                    kicker: switch (tab) {
                      0 => greeting(DateTime.now()),
                      1 => plural(
                        book.roster.where((p) => !p['archived']).length,
                        'player',
                      ),
                      2 => plural(days.length, 'matchday'),
                      _ => '${tr('Version')} $appVersion',
                    },
                    actions: [
                      AnimatedSwitcher(
                        duration: medium,
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: CurvedAnimation(
                            parent: a,
                            curve: Curves.easeOutBack,
                          ),
                          child: FadeTransition(opacity: a, child: child),
                        ),
                        child: tab == 0 && live != null
                            ? Padding(
                                key: ValueKey(live.$2['state']),
                                padding: const EdgeInsets.only(
                                  left: 8,
                                  right: 8,
                                ),
                                child: _LiveShortcut(live.$1, live.$2),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  body: AnimatedSwitcher(
                    duration: reduceMotion(c) ? Duration.zero : medium,
                    switchInCurve: emphasis,
                    transitionBuilder: fadeThrough,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.topCenter,
                      children: [...previous, ?current],
                    ),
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

/// Greeting for the match centre, by the time of day.
String greeting(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 17
    ? 'Good afternoon'
    : 'Good evening';

/// Top bar for the main tabs, in the large-title style of current phone
/// apps: a brand tile, a small line of context and a big page title. Once the
/// page scrolls, it tucks itself in: the title shrinks, the context line
/// folds away and a light surface with a hairline lifts it off the content.
/// The change animates once at the threshold, not on every scrolled pixel.
class BrandBar extends StatefulWidget implements PreferredSizeWidget {
  const BrandBar({
    required this.title,
    required this.kicker,
    this.actions = const [],
    super.key,
  });
  final String title, kicker;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  State<BrandBar> createState() => _BrandBarState();
}

class _BrandBarState extends State<BrandBar> {
  ScrollNotificationObserverState? _observer;
  bool _scrolled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_onScroll);
    _observer = ScrollNotificationObserver.maybeOf(context);
    _observer?.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(BrandBar old) {
    super.didUpdateWidget(old);
    // A new tab starts at the top of its page.
    if (old.title != widget.title) {
      _scrolled = false;
    }
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) {
      return;
    }
    final scrolled = n.metrics.pixels > 12;
    if (scrolled != _scrolled) {
      setState(() => _scrolled = scrolled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = reduceMotion(context) ? Duration.zero : medium;
    final folded = _scrolled;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: AnimatedContainer(
        duration: duration,
        curve: emphasis,
        decoration: BoxDecoration(
          color: folded ? surface : canvas,
          border: Border(bottom: BorderSide(color: folded ? line : canvas)),
          boxShadow: [
            BoxShadow(
              color: ink.withValues(alpha: folded ? .06 : 0),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: widget.preferredSize.height,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              child: Row(
                children: [
                  AnimatedScale(
                    scale: folded ? .86 : 1,
                    duration: duration,
                    curve: emphasis,
                    child: const _BrandTile(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRect(
                          child: AnimatedAlign(
                            duration: duration,
                            curve: emphasis,
                            alignment: Alignment.topLeft,
                            heightFactor: folded ? 0 : 1,
                            child: AnimatedOpacity(
                              duration: duration,
                              opacity: folded ? 0 : 1,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 1),
                                child: Text(
                                  widget.kicker,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: duration,
                          switchInCurve: emphasis,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween(
                                begin: const Offset(0, .35),
                                end: Offset.zero,
                              ).animate(a),
                              child: child,
                            ),
                          ),
                          child: AnimatedDefaultTextStyle(
                            key: ValueKey(widget.title),
                            duration: duration,
                            curve: emphasis,
                            style: titleStyle(
                              folded ? 19 : 24,
                            ).copyWith(letterSpacing: folded ? -.2 : -.5),
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...widget.actions,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The colour mark on a soft tinted tile with a fine edge.
class _BrandTile extends StatelessWidget {
  const _BrandTile();
  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, brandTint],
      ),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: line),
      boxShadow: [
        BoxShadow(
          color: brand.withValues(alpha: .10),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: SvgPicture.asset(
      'assets/art/creasetally-mark-color.svg',
      excludeFromSemantics: true,
    ),
  );
}

/// Pill in the top bar that jumps back into a live or paused match. It slides
/// in when a match goes live and the dot breathes while play is on.
class _LiveShortcut extends StatelessWidget {
  const _LiveShortcut(this.day, this.match);
  final RowData day, match;
  @override
  Widget build(BuildContext context) {
    final paused = match['state'] == 'Paused';
    return Tooltip(
      message: tr(paused ? 'Open paused match' : 'Go to scorer'),
      child: Material(
        color: paused ? amberTint : live,
        borderRadius: BorderRadius.circular(20),
        elevation: paused ? 0 : 2,
        shadowColor: live.withValues(alpha: .4),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => go(context, Scorer(day['id'], match['id'])),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (paused)
                  const Icon(Icons.pause_rounded, size: 16, color: amber)
                else
                  const LiveDot(size: 8),
                const SizedBox(width: 5),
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
