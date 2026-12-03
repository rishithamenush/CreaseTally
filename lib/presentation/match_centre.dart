import 'dart:math' as math;

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_svg/flutter_svg.dart';
import '../domain/cricket.dart';
import '../domain/match_summary.dart';
import 'home.dart' show dateBadge, dayTile;
import 'match_scoreboard.dart';
import 'reports.dart';
import 'scorer.dart';
import 'setup.dart';
import 'share_match.dart';
import 'ui.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Dark club panel with mown stripes and the faint logo mark, shared by the
/// Match centre and Roster headers so both open on the same identity.
class PitchPanel extends StatelessWidget {
  const PitchPanel({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 18),
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: CustomPaint(
        painter: const _Stripes(),
        child: Stack(
          children: [
            Positioned(
              right: -46,
              bottom: -54,
              child: Transform.rotate(
                angle: -.12,
                child: SvgPicture.asset(
                  'assets/art/creasetally-mark.svg',
                  width: 230,
                  height: 230,
                  excludeFromSemantics: true,
                  colorFilter: ColorFilter.mode(
                    Colors.white.withValues(alpha: .06),
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    ),
  );
}

class _Stripes extends CustomPainter {
  const _Stripes();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff16393F), board, Color(0xff0B2226)],
          stops: [0, .55, 1],
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 9);
    final stripe = Paint()..color = Colors.white.withValues(alpha: .025);
    final span = size.longestSide * 1.5;
    for (var x = -span; x < span; x += 72) {
      canvas.drawRect(Rect.fromLTWH(x, -span, 36, span * 2), stripe);
    }
    canvas.restore();
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = lime.withValues(alpha: .12);
    canvas.drawCircle(Offset(-20, size.height + 30), 120, ring);
    canvas.drawCircle(Offset(-20, size.height + 30), 170, ring);
  }

  @override
  bool shouldRepaint(_Stripes old) => false;
}

/// Lime call to action for the dark panels.
Widget limeButton(String label, IconData icon, VoidCallback onPressed) =>
    SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: lime,
          foregroundColor: board,
          minimumSize: const Size(48, 50),
          textStyle: titleStyle(15),
        ),
        icon: Icon(icon, size: 20),
        label: Text(label),
      ),
    );

/// Number over a small caption, for the stat strips on the dark panels.
Widget boardStat(String value, String label) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(value, style: numStyle(24, color: Colors.white)),
    const SizedBox(height: 2),
    Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: boardText,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      ),
    ),
  ],
);

Widget boardStats(List<(String, String)> stats) => IntrinsicHeight(
  child: Row(
    children: [
      for (final (i, (v, l)) in stats.indexed) ...[
        if (i > 0)
          const VerticalDivider(
            color: boardLine,
            width: 24,
            thickness: 1,
            indent: 4,
            endIndent: 4,
          ),
        Expanded(child: boardStat(v, l)),
      ],
    ],
  ),
);

/// First screen of the app: the club, what is live, what to do next and who
/// is leading the season.
class MatchCentre extends StatelessWidget {
  const MatchCentre({
    required this.days,
    required this.active,
    required this.openTab,
    super.key,
  });

  /// Matchdays, newest first.
  final List<RowData> days;
  final RowData? active;
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    final day = active;
    final live = day == null
        ? null
        : rows(day['matches']).indexed
              .where(
                (e) => e.$2['state'] == 'Live' || e.$2['state'] == 'Paused',
              )
              .lastOrNull;
    final matches = [for (final d in days) ...rows(d['matches'])];
    final scored = matches.any(
      (m) => cards(m).any((c) => c.history.isNotEmpty),
    );
    final results = [
      for (final d in days)
        for (final (i, m) in rows(d['matches']).indexed.toList().reversed)
          if (m['state'] == 'Confirmed') (d, i, m),
    ].take(3).toList();
    final others = days.where((d) => d != day).take(3).toList();

    return body([
      const SizedBox(height: 6),
      _Hero(days: days, matches: matches, active: day, live: live),
      if (!scored)
        _GetStarted(days: days, active: day, openTab: openTab)
      else
        _QuickActions(
          active: day,
          latest: results.firstOrNull,
          openTab: openTab,
        ),
      if (day != null) ...[heading('Current matchday'), _MatchdayCard(day)],
      if (scored) ...[heading('Season so far'), _SeasonCard(days)],
      ..._leaders(context),
      if (results.isNotEmpty) ...[
        heading('Latest results'),
        for (final (d, i, m) in results)
          MatchCard(
            match: m,
            index: i,
            caption: '${d['name']} · Game ${i + 1}',
            onTap: () => go(context, Scorer(d['id'], m['id'])),
            trailing: IconButton(
              tooltip: 'Share result',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.ios_share_rounded, size: 20, color: brand),
              onPressed: () => go(context, ShareMatch(d['id'], m['id'])),
            ),
          ),
      ],
      if (others.isNotEmpty) ...[
        heading(
          day == null ? 'Recent matchdays' : 'Earlier matchdays',
          trailing: days.length > 3
              ? TextButton(
                  onPressed: () => openTab(2),
                  child: const Text('See all'),
                )
              : null,
        ),
        Group([for (final d in others) dayTile(context, d)]),
      ],
      if (day != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => go(context, const DaySetup()),
            icon: const Icon(Icons.add_rounded),
            label: const Text('New matchday'),
          ),
        ),
    ]);
  }

  List<Widget> _leaders(BuildContext context) {
    final players = book.roster.toList();
    final stats = records(book.days, [for (final p in players) p['id']]);
    List<String> top(int Function(Record r) value) =>
        (stats.entries.where((e) => value(e.value) > 0).toList()
              ..sort((a, b) => value(b.value).compareTo(value(a.value))))
            .take(3)
            .map((e) => e.key)
            .toList();

    final boards = [
      (
        'Most runs',
        const BatIcon(color: brand, size: 15),
        brandTint,
        top((r) => r.runs),
        (Record r) => r.runs,
        (Record r) =>
            'HS ${r.high} · ${plural(r.innings, 'innings', 'innings')}',
      ),
      (
        'Most wickets',
        const Icon(Icons.sports_baseball, color: four, size: 15),
        const Color(0xffEAF1FD),
        top((r) => r.wickets),
        (Record r) => r.wickets,
        (Record r) => 'Best ${r.figures} · ${overs(r.legal)} ov',
      ),
      (
        'Most sixes',
        const Icon(Icons.bolt_rounded, color: six, size: 16),
        const Color(0xffF1ECFC),
        top((r) => r.sixes),
        (Record r) => r.sixes,
        (Record r) => plural(r.fours, 'four'),
      ),
    ].where((b) => b.$4.isNotEmpty).toList();
    if (boards.isEmpty) {
      return [];
    }
    return [
      heading(
        'Club leaders',
        trailing: TextButton(
          onPressed: () => openTab(1),
          child: const Text('All players'),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (title, icon, tint, ids, value, detail))
                  in boards.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                SizedBox(
                  width: 236,
                  child: _Leaderboard(
                    title: title,
                    icon: icon,
                    tint: tint,
                    ids: ids,
                    value: (id) => value(stats[id]!),
                    detail: (id) => detail(stats[id]!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
    ];
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.days,
    required this.matches,
    required this.active,
    required this.live,
  });
  final List<RowData> days;
  final List<RowData> matches;
  final RowData? active;
  final (int, RowData)? live;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final players = book.roster.where((p) => !p['archived']).length;
    final day = active, game = live;
    return PitchPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xffF5F2DF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/art/creasetally-logo.png',
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_weekdays[now.weekday - 1]}, ${dateLabel(now.toIso8601String())}'
                          .toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: boardText,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      book.data['club'] as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle(22, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (day != null && game != null) ...[
            _LiveInset(day, game.$1, game.$2),
            const SizedBox(height: 14),
            limeButton(
              game.$2['state'] == 'Paused' ? 'Resume match' : 'Go to scorer',
              Icons.play_arrow_rounded,
              () => go(context, Scorer(day['id'], game.$2['id'])),
            ),
          ] else if (days.isEmpty && players == 0) ...[
            const Text(
              'Score your club cricket ball by ball, keep every player’s figures and share each result.',
              style: TextStyle(color: boardText, fontSize: 14, height: 1.45),
            ),
            const SizedBox(height: 18),
            limeButton(
              'Create matchday',
              Icons.add_rounded,
              () => go(context, const DaySetup()),
            ),
          ] else ...[
            boardStats([
              ('${days.length}', days.length == 1 ? 'Matchday' : 'Matchdays'),
              ('${matches.length}', matches.length == 1 ? 'Match' : 'Matches'),
              ('$players', players == 1 ? 'Player' : 'Players'),
            ]),
            const SizedBox(height: 18),
            if (day == null)
              limeButton(
                'Create matchday',
                Icons.add_rounded,
                () => go(context, const DaySetup()),
              )
            else
              limeButton(
                'Start a new match',
                Icons.sports_cricket_rounded,
                () => go(context, MatchSetup(day['id'])),
              ),
          ],
        ],
      ),
    );
  }
}

/// Live match inside the hero: both scores, this over and what is needed.
class _LiveInset extends StatelessWidget {
  const _LiveInset(this.day, this.index, this.match);
  final RowData day, match;
  final int index;

  @override
  Widget build(BuildContext context) {
    final summary = MatchSummary(match);
    final cs = summary.innings;
    final (state, tone) = matchState(match);
    final current = cs.isEmpty ? null : cs.last;
    final batting = current == null || current.finished ? null : cs.length - 1;
    final chase = cs.length == 2 && !cs.last.finished ? cs.last : null;
    final rr = cs.isEmpty ? null : summary.runRate(cs.length - 1);
    final status = match['state'] == 'Paused'
        ? 'Play paused'
        : chase != null
        ? '${summary.name(1)} need ${chase.target! - chase.total} from ${chase.limit * 6 - chase.balls} balls'
        : cs.isEmpty
        ? 'Waiting for the first ball'
        : cs.first.finished
        ? '${summary.name(1)} need ${cs.first.total + 1} to win'
        : 'Run rate ${rr?.toStringAsFixed(2) ?? '0.00'} · ${match['overs']} overs a side';
    final over = current == null || current.history.isEmpty
        ? const <Entry>[]
        : current.history
              .where((e) => e.over == current.history.last.over)
              .toList();

    Widget team(int i) {
      final card = i < cs.length ? cs[i] : null;
      final dim = batting != null && batting != i;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      summary.name(i),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: dim ? boardText : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (batting == i) ...[
                    const SizedBox(width: 8),
                    const BatIcon(color: lime, size: 16),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: card == null
                    ? Text(
                        'Yet to bat',
                        style: numStyle(13.5, color: boardText),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            card.score,
                            style: numStyle(
                              batting == i ? 26 : 20,
                              color: dim ? boardText : Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '(${overs(card.balls)})',
                            style: numStyle(
                              13,
                              color: boardText,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: boardLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StatusPill(state, tone, onDark: true),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${day['name']} · Game ${index + 1}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: boardText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          team(0),
          team(1),
          if (over.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'This over',
                  style: TextStyle(color: boardText, fontSize: 12),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [for (final e in over) BallDot(e.chip, size: 24)],
                  ),
                ),
              ],
            ),
          ],
          const Divider(color: boardLine, height: 20),
          Text(
            status,
            style: TextStyle(
              color: match['state'] == 'Paused' ? Colors.white : lime,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// New-user checklist, shown until the first ball is scored.
class _GetStarted extends StatelessWidget {
  const _GetStarted({
    required this.days,
    required this.active,
    required this.openTab,
  });
  final List<RowData> days;
  final RowData? active;
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    final players = book.roster.where((p) => !p['archived']).length;
    final day = active;
    void openDay() => day == null
        ? go(context, const DaySetup())
        : go(context, DayView(day['id']));
    final steps = [
      (
        players >= 2,
        'Add your players',
        players == 0
            ? 'Add teammates once and pick them every week'
            : '${plural(players, 'player')} on the roster',
        () => openTab(1),
      ),
      (
        days.isNotEmpty,
        'Create a matchday',
        'Choose who is playing today',
        openDay,
      ),
      (
        false,
        'Score ball by ball',
        'Runs, extras and wickets in a tap or two',
        openDay,
      ),
      (
        false,
        'Share the result',
        'Post a match poster to your club page',
        openDay,
      ),
    ];
    final done = steps.where((s) => s.$1).length;
    return Surface(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Get started', style: titleStyle(17))),
              Text('$done of ${steps.length}', style: labelStyle),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: done / steps.length,
              minHeight: 6,
              color: brand,
              backgroundColor: canvas,
            ),
          ),
          const SizedBox(height: 6),
          for (final (i, (complete, title, sub, tap)) in steps.indexed)
            InkWell(
              onTap: tap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: complete ? brand : surface,
                        border: complete
                            ? null
                            : Border.all(color: line, width: 1.5),
                      ),
                      child: complete
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: Colors.white,
                            )
                          : Text('${i + 1}', style: numStyle(13, color: ink2)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: complete ? muted : ink,
                              decoration: complete
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: faint,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            sub,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: faint),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The open matchday with each game's state at a glance.
class _MatchdayCard extends StatelessWidget {
  const _MatchdayCard(this.day);
  final RowData day;

  @override
  Widget build(BuildContext context) {
    final games = rows(day['matches']);
    return Surface(
      onTap: () => go(context, DayView(day['id'])),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              dateBadge(day['date']),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      day['name'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle(17),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${plural(games.length, 'match', 'matches')} · ${plural(ids(day['squad']).length, 'player')}',
                      style: const TextStyle(color: muted, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
              const StatusPill('Open', Tone.open),
            ],
          ),
          if (games.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xffF8F9FB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: line),
              ),
              child: Column(
                children: [
                  for (final (i, m) in games.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    _GameLine(i, m),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => go(context, DayView(day['id'])),
            child: const Text('Open matchday'),
          ),
        ],
      ),
    );
  }
}

class _GameLine extends StatelessWidget {
  const _GameLine(this.index, this.match);
  final int index;
  final RowData match;

  @override
  Widget build(BuildContext context) {
    final summary = MatchSummary(match);
    final (state, tone) = matchState(match);
    final names = ids(match['names']);
    final finished = match['state'] == 'Confirmed';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: board,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'G${index + 1}',
              style: numStyle(11.5, color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  names.join(' v '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                Text(
                  finished || match['state'] == 'Abandoned'
                      ? summary.status
                      : [
                          for (final (i, c) in summary.innings.indexed)
                            '${names[i]} ${c.score}',
                        ].join(' · ').ifEmpty(summary.status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: finished ? brand : muted,
                    fontWeight: finished ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (!finished) ...[const SizedBox(width: 8), StatusPill(state, tone)],
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

const gold = Color(0xffF2C94C),
    silver = Color(0xffC9D1D9),
    bronze = Color(0xffD08C5B);
Color medal(int rank) => switch (rank) {
  1 => gold,
  2 => silver,
  _ => bronze,
};

/// "Dinesh Silva" → "D. Silva", for tight spots such as the podium.
String shortName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.length < 2 ? name : '${parts.first[0]}. ${parts.last}';
}

/// Avatar in a medal-coloured ring with its rank underneath.
class MedalAvatar extends StatelessWidget {
  const MedalAvatar(this.player, this.rank, {this.size = 52, super.key});
  final RowData player;
  final int rank;
  final double size;
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.bottomCenter,
    children: [
      Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: medal(rank)),
        child: PlayerAvatar(
          key: ValueKey('medal:${player['id']}'),
          slot: player['avatarSlot'] ?? 0,
          photo: player['photo'],
          size: size,
        ),
      ),
      Positioned(
        bottom: -7,
        child: Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: medal(rank),
            shape: BoxShape.circle,
            border: Border.all(color: surface, width: 2),
          ),
          child: Text('$rank', style: numStyle(10.5, color: board)),
        ),
      ),
    ],
  );
}

RowData _player(String id) => book.players.firstWhere((p) => p['id'] == id);

/// Shortcuts to the things people do most after the first match.
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.active,
    required this.latest,
    required this.openTab,
  });
  final RowData? active;
  final (RowData, int, RowData)? latest;
  final ValueChanged<int> openTab;

  @override
  Widget build(BuildContext context) {
    final day = active, result = latest;
    final actions = [
      day == null
          ? (
              'Matchday',
              Icons.event_available_rounded,
              brand,
              brandTint,
              () => go(context, const DaySetup()),
            )
          : (
              'New match',
              Icons.add_circle_outline_rounded,
              brand,
              brandTint,
              () => go(context, MatchSetup(day['id'])),
            ),
      (
        'Add player',
        Icons.person_add_alt_1_rounded,
        four,
        const Color(0xffEAF1FD),
        () => editPlayer(context),
      ),
      if (result != null)
        (
          'Share result',
          Icons.ios_share_rounded,
          six,
          const Color(0xffF1ECFC),
          () => go(context, ShareMatch(result.$1['id'], result.$3['id'])),
        ),
      (
        'Matchdays',
        Icons.calendar_month_rounded,
        amber,
        amberTint,
        () => openTab(2),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          for (final (i, (label, icon, color, tint, tap))
              in actions.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Surface(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
                onTap: tap,
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: 21),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ink2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Win/loss record, recent form and club runs per matchday.
class _SeasonCard extends StatelessWidget {
  const _SeasonCard(this.days);

  /// Newest first.
  final List<RowData> days;

  @override
  Widget build(BuildContext context) {
    final confirmed = [
      for (final d in days.reversed)
        for (final m in rows(d['matches']))
          if (m['state'] == 'Confirmed' || m['state'] == 'Abandoned') m,
    ];
    final form = <String>[];
    var won = 0, lost = 0, played = 0;
    for (final m in confirmed) {
      final ours = ourTeamIndex(m);
      if (ours == null) {
        continue;
      }
      final s = MatchSummary(m);
      final r = m['state'] == 'Abandoned'
          ? 'NR'
          : s.winner == null
          ? 'T'
          : s.winner == ours
          ? 'W'
          : 'L';
      played++;
      won += r == 'W' ? 1 : 0;
      lost += r == 'L' ? 1 : 0;
      form.add(r);
    }
    final ids = [for (final p in book.roster) p['id'] as String];
    final perDay = [
      for (final d in days.take(8).toList().reversed)
        (
          d['date'] as String,
          records([d], ids).values.fold<int>(0, (n, r) => n + r.runs),
        ),
    ];
    final career = records(book.days, ids).values;
    final stats = played > 0
        ? [
            ('$played', 'Played', ink),
            ('$won', 'Won', brand),
            ('$lost', 'Lost', out),
            ('${(won * 100 / played).round()}%', 'Win rate', ink),
          ]
        : [
            (
              '${confirmed.where((m) => m['state'] == 'Confirmed').length}',
              'Results',
              ink,
            ),
            ('${career.fold<int>(0, (n, r) => n + r.runs)}', 'Runs', brand),
            (
              '${career.fold<int>(0, (n, r) => n + r.wickets)}',
              'Wickets',
              four,
            ),
            ('${career.fold<int>(0, (n, r) => n + r.sixes)}', 'Sixes', six),
          ];
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, (v, l, c)) in stats.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(v, style: numStyle(24, color: c)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: labelStyle.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (form.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Last ${math.min(5, form.length)}',
                  style: labelStyle.copyWith(fontSize: 12.5),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final r in form.reversed.take(5))
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: switch (r) {
                              'W' => brand,
                              'L' => out,
                              _ => canvas,
                            },
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            r,
                            style: numStyle(
                              r == 'NR' ? 10 : 12.5,
                              color: r == 'W' || r == 'L'
                                  ? Colors.white
                                  : muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (perDay.where((d) => d.$2 > 0).length >= 2) ...[
            const SizedBox(height: 18),
            Text(
              'Club runs by matchday',
              style: labelStyle.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 128,
              child: CustomPaint(size: Size.infinite, painter: _Bars(perDay)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Bars extends CustomPainter {
  const _Bars(this.values);
  final List<(String, int)> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) {
      return;
    }
    final peak = values.map((v) => v.$2).reduce(math.max).clamp(1, 1 << 30);
    const labelH = 18.0, valueH = 16.0;
    final slot = size.width / values.length;
    final barW = math.min(34.0, slot * .56);
    final chartH = size.height - labelH - valueH;
    void text(String s, Offset centre, TextStyle style) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: slot);
      tp.paint(canvas, centre - Offset(tp.width / 2, 0));
    }

    canvas.drawLine(
      Offset(0, valueH + chartH),
      Offset(size.width, valueH + chartH),
      Paint()..color = line,
    );
    for (final (i, (date, v)) in values.indexed) {
      final x = slot * i + slot / 2;
      final h = math.max(3.0, chartH * v / peak);
      final last = i == values.length - 1;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(x - barW / 2, valueH + chartH - h, barW, h),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = last ? brand : brand.withValues(alpha: .28),
      );
      text(
        '$v',
        Offset(x, valueH + chartH - h - 15),
        numStyle(11.5, color: last ? brand : ink2),
      );
      final d = DateTime.parse(date);
      text(
        '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}',
        Offset(x, valueH + chartH + 4),
        const TextStyle(fontSize: 11, color: muted, fontFamily: 'Score Sans'),
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.values != values;
}

/// Top three for one stat: the leader large, the next two beneath.
class _Leaderboard extends StatelessWidget {
  const _Leaderboard({
    required this.title,
    required this.icon,
    required this.tint,
    required this.ids,
    required this.value,
    required this.detail,
  });
  final String title;
  final Widget icon;
  final Color tint;
  final List<String> ids;
  final int Function(String id) value;
  final String Function(String id) detail;

  @override
  Widget build(BuildContext context) {
    final first = ids.first;
    return Surface(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: tint,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                icon,
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .5,
                      color: ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: () => go(context, Profile(first)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Row(
                children: [
                  MedalAvatar(_player(first), 1, size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.name(first),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail(first),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('${value(first)}', style: numStyle(28, color: brand)),
                ],
              ),
            ),
          ),
          for (final (i, id) in ids.skip(1).indexed) ...[
            const Divider(height: 1),
            InkWell(
              onTap: () => go(context, Profile(id)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      child: Text(
                        '${i + 2}',
                        style: numStyle(12.5, color: faint),
                      ),
                    ),
                    PlayerAvatar(
                      key: ValueKey('board:$title:$id'),
                      slot: _player(id)['avatarSlot'] ?? 0,
                      photo: _player(id)['photo'],
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        book.name(id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, color: ink2),
                      ),
                    ),
                    Text('${value(id)}', style: numStyle(15, color: ink)),
                  ],
                ),
              ),
            ),
          ],
          const Spacer(),
        ],
      ),
    );
  }
}
