import '../domain/unnamed_opposition.dart';
import 'package:flutter/material.dart' hide Card, Text;
import 'package:share_plus/share_plus.dart';
import '../domain/cricket.dart';
import 'ui.dart';
import '../domain/scorebook.dart';
import 'setup.dart';
import '../domain/match_summary.dart';

class StatRow {
  const StatRow(this.name, this.values, {this.sub, this.lead, this.onTap});
  final String name;
  final String? sub, lead;
  final List<String> values;
  final VoidCallback? onTap;
}

/// Scorecard table: player on the left, right-aligned figures in columns.
/// Scrolls sideways only when the columns do not fit.
class StatTable extends StatelessWidget {
  const StatTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.strong = 0,
    this.nameWidth = 150,
    super.key,
  });
  final String title;
  final List<String> columns;
  final List<StatRow> rows;
  final int strong;
  final double nameWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final widths = [
        for (final (i, col) in columns.indexed)
          ([
                        col.length,
                        for (final r in rows) r.values[i].length,
                      ].reduce((a, b) => a > b ? a : b) *
                      7.6 +
                  12)
              .clamp(30.0, 110.0),
      ];
      final lead = rows.any((r) => r.lead != null);
      final fixed =
          widths.fold<double>(0, (a, b) => a + b) + 28 + (lead ? 26 : 0);
      final need = nameWidth + fixed;
      // Squeeze the name column before falling back to sideways scrolling.
      final fits = box.maxWidth >= fixed + 110;

      Widget name(Widget child) => fits
          ? Expanded(child: child)
          : SizedBox(width: nameWidth, child: child);

      final header = Container(
        color: canvas,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            if (lead) const SizedBox(width: 26),
            name(
              Text(
                title,
                style: labelStyle.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            for (final (i, col) in columns.indexed)
              SizedBox(
                width: widths[i],
                child: Text(
                  col,
                  textAlign: TextAlign.right,
                  style: labelStyle.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
      );

      final table = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          for (final (n, r) in rows.indexed) ...[
            if (n > 0) const Divider(indent: 14),
            InkWell(
              onTap: r.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    if (lead)
                      SizedBox(
                        width: 26,
                        child: Text(
                          r.lead ?? '',
                          style: numStyle(13, color: muted),
                        ),
                      ),
                    name(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: r.onTap == null ? ink : brand,
                            ),
                          ),
                          if (r.sub != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                r.sub!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    for (final (i, v) in r.values.indexed)
                      SizedBox(
                        width: widths[i],
                        child: Text(
                          v,
                          textAlign: TextAlign.right,
                          style: numStyle(
                            14,
                            color: i == strong ? ink : ink2,
                            weight: i == strong
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
      return fits
          ? table
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: need, child: table),
            );
    },
  );
}

String status(Bat bat, bool ended) =>
    !bat.entered ? 'Did not bat' : bat.out ?? (ended ? 'Not out' : 'Batting');

const _extraShort = {
  'Wide': 'wd',
  'No-ball': 'nb',
  'Bye': 'b',
  'Leg-bye': 'lb',
  'Penalty': 'p',
};

List<Widget> inningsWidgets(
  BuildContext c,
  Card card, {
  required bool ended,
  required bool byOver,
}) {
  final bats = card.batting.entries.where((b) => b.value.entered).toList(),
      benched = card.batting.entries.where((b) => !b.value.entered).toList(),
      bowls = card.bowling.entries
          .where((b) => b.value.deliveries > 0)
          .toList();
  final named = bats.isNotEmpty && !isUnnamedOpponent(bats.first.key);
  final extras = card.extras.values.fold<int>(0, (a, b) => a + b);
  Widget summaryLine(String label, String value, {String? detail}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        if (detail != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: muted),
            ),
          ),
        ] else
          const Spacer(),
        Text(value, style: numStyle(14)),
      ],
    ),
  );

  return [
    Surface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatTable(
            title: 'Batter',
            columns: const ['R', 'B', '4s', '6s', 'SR'],
            rows: [
              for (final b in bats)
                StatRow(
                  book.name(b.key),
                  [
                    '${b.value.runs}',
                    '${b.value.balls}',
                    '${b.value.fours}',
                    '${b.value.sixes}',
                    rate(100 * b.value.runs, b.value.balls),
                  ],
                  sub: status(b.value, ended),
                  onTap: named ? () => go(c, Profile(b.key)) : null,
                ),
            ],
          ),
          const Divider(),
          summaryLine(
            'Extras',
            '$extras',
            detail:
                '(${card.extras.entries.where((x) => x.key != 'Penalty' || x.value > 0).map((x) => '${_extraShort[x.key]} ${x.value}').join(', ')})',
          ),
          const Divider(),
          summaryLine(
            'Total',
            '${card.score}  (${overs(card.balls)} ov)',
            detail: card.balls == 0
                ? null
                : 'RR ${rate(6 * card.total, card.balls)}',
          ),
          if (benched.isNotEmpty) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: ended ? 'Did not bat  ' : 'Yet to bat  ',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                    TextSpan(
                      text: benched.map((b) => book.name(b.key)).join(', '),
                    ),
                  ],
                ),
                style: const TextStyle(fontSize: 13, color: ink2, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    ),
    Surface(
      padding: EdgeInsets.zero,
      child: bowls.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(14),
              child: Text('No deliveries yet.', style: TextStyle(color: muted)),
            )
          : byOver
          ? StatTable(
              title: 'Bowling by over',
              columns: const ['O', 'M', 'R', 'W', 'Econ'],
              strong: 3,
              rows: [
                for (final over in card.bowlingOvers)
                  StatRow(
                    overBowlerName(over),
                    [
                      overs(over.balls),
                      '${over.maidens}',
                      '${over.runs}',
                      '${over.wickets}',
                      rate(6 * over.runs, over.balls),
                    ],
                    sub: isUnnamedOpponent(over.bowler)
                        ? null
                        : 'Over ${over.number}',
                    onTap: isUnnamedOpponent(bowls.first.key)
                        ? null
                        : () => go(c, Profile(over.bowler)),
                  ),
              ],
            )
          : StatTable(
              title: 'Bowler',
              columns: const ['O', 'M', 'R', 'W', 'Econ'],
              strong: 3,
              rows: [
                for (final b in bowls)
                  StatRow(
                    book.name(b.key),
                    [
                      overs(b.value.balls),
                      '${b.value.maidens}',
                      '${b.value.runs}',
                      '${b.value.wickets}',
                      rate(6 * b.value.runs, b.value.balls),
                    ],
                    onTap: isUnnamedOpponent(bowls.first.key)
                        ? null
                        : () => go(c, Profile(b.key)),
                  ),
              ],
            ),
    ),
  ];
}

String overBowlerName(BowlingOver over) => isUnnamedOpponent(over.bowler)
    ? 'Bowler ${over.number}'
    : book.name(over.bowler);

String scoreText(RowData m, List<Card> cs) => [
  'CreaseTally · ${ids(m['names']).join(' vs ')}',
  if (m['state'] == 'Paused' || m['state'] == 'Abandoned')
    tr(resultText(m, cs))
  else
    '${tr(m['state'] as String)} · ${tr(resultText(m, cs))}',
  for (final (i, c) in cs.indexed) ...[
    '\n${m['names'][i]}  ${c.score} (${tr('${overs(c.balls)} overs')})',
    for (final b in c.batting.entries)
      '${book.name(b.key)}  ${b.value.runs} (${b.value.balls}) · ${tr(status(b.value, c.finished || m['state'] == 'Abandoned'))}',
    c.extras.entries.map((x) => '${x.key} ${x.value}').join(', '),
    if (ourTeamIndex(m) == i || isUnnamedOpponent(c.bowling.keys.first)) ...[
      tr('Bowling by over'),
      for (final over in c.bowlingOvers)
        '${tr('Over ${over.number}')} · ${tr(overBowlerName(over))}  ${over.wickets}/${over.runs} (${overs(over.balls)})',
    ] else ...[
      tr('Bowling'),
      for (final b in c.bowling.entries.where((e) => e.value.deliveries > 0))
        '${book.name(b.key)}  ${b.value.wickets}/${b.value.runs} (${overs(b.value.balls)})',
    ],
  ],
].join('\n');
List<String> batRow(Record r) => [
  '${r.matches}',
  '${r.innings}',
  '${r.runs}',
  '${r.balls}',
  '${r.fours}',
  '${r.sixes}',
  '${r.outs}',
  '${r.innings - r.outs}',
  r.high,
  rate(r.runs, r.outs),
  rate(100 * r.runs, r.balls),
];
const batHeaders = [
  'M',
  'Inns',
  'Runs',
  'Balls',
  '4s',
  '6s',
  'Outs',
  'NO',
  'High',
  'Avg',
  'SR',
];
List<String> bowlRow(Record r) => [
  '${r.bowled}',
  overs(r.legal),
  '${r.maidens}',
  '${r.conceded}',
  '${r.wickets}',
  '${r.wides}',
  '${r.wideRuns}',
  '${r.noBalls}',
  '${r.penalties}',
  rate(6 * r.conceded, r.legal),
  r.figures,
];
const bowlHeaders = [
  'Games bowled',
  'Overs',
  'Maidens',
  'Runs',
  'W',
  'Wd balls',
  'Wd runs',
  'Nb balls',
  'Nb runs',
  'Econ',
  'Best',
];
const _bowlShort = [
  'M',
  'O',
  'Mdn',
  'R',
  'W',
  'Wd',
  'Wd R',
  'Nb',
  'Nb R',
  'Econ',
  'Best',
];

/// Figure tiles, three to a row.
Widget statGrid(List<(String, String)> items) => Surface(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: LayoutBuilder(
    builder: (context, box) {
      final perRow = box.maxWidth > 520 ? 4 : 3;
      return Wrap(
        children: [
          for (final (label, value) in items)
            SizedBox(
              width: box.maxWidth / perRow,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: numStyle(20)),
                    const SizedBox(height: 3),
                    Text(label, style: labelStyle),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  ),
);

class Report extends StatelessWidget {
  final String day;
  const Report(this.day, {super.key});
  @override
  Widget build(BuildContext c) => watch(() {
    final d = dayIn(book.data, day),
        ms = rows(d['matches']),
        stats = records([d], ids(d['squad']), matchday: true);
    final ordered = stats.keys.toList()
      ..sort((a, b) => stats[b]!.runs.compareTo(stats[a]!.runs));
    final bowling = stats.keys.where((id) => stats[id]!.bowled > 0).toList()
      ..sort((a, b) => stats[b]!.wickets.compareTo(stats[a]!.wickets));
    final playing = ms.where((m) => m['state'] == 'Live').length;
    (String, String) leaders(
      bool bat,
      int Function(Record) value,
      String Function(Record) display, {
      bool figures = false,
    }) {
      final eligible = ordered
          .where((id) => bat ? stats[id]!.innings > 0 : stats[id]!.bowled > 0)
          .toList();
      if (eligible.isEmpty) {
        return ('No figures yet', '—');
      }
      eligible.sort((a, b) {
        final order = value(stats[b]!).compareTo(value(stats[a]!));
        return order == 0 && figures
            ? stats[a]!.bestR.compareTo(stats[b]!.bestR)
            : order;
      });
      final best = stats[eligible.first]!;
      return (
        eligible
            .where(
              (id) =>
                  value(stats[id]!) == value(best) &&
                  (!figures || stats[id]!.bestR == best.bestR),
            )
            .map(book.name)
            .join(', '),
        display(best),
      );
    }

    final awards = {
      'Most runs': leaders(true, (r) => r.runs, (r) => '${r.runs}'),
      'Highest innings': leaders(true, (r) => r.best, (r) => '${r.best}'),
      'Most wickets': leaders(false, (r) => r.wickets, (r) => '${r.wickets}'),
      'Best bowling': leaders(
        false,
        (r) => r.bestW,
        (r) => r.figures,
        figures: true,
      ),
    };
    final counts = [
      ('Confirmed', ms.where((m) => m['state'] == 'Confirmed').length),
      ('In progress', playing),
      ('Paused', ms.where((m) => m['state'] == 'Paused').length),
      ('No result', ms.where((m) => m['state'] == 'Abandoned').length),
    ];
    final awardList = awards.entries.toList();
    return page(
      'Matchday report',
      [
        const SizedBox(height: 8),
        Text(dateLabel(d['date']), style: labelStyle.copyWith(fontSize: 13)),
        const SizedBox(height: 2),
        Text(d['name'], style: titleStyle(24)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (label, n) in counts)
              if (n > 0 || label == 'Confirmed')
                StatusPill('$n $label', Tone.neutral),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Day totals include all recorded play, including unfinished and no-result games.',
          style: TextStyle(color: muted, fontSize: 13),
        ),
        heading('Day leaders'),
        for (var i = 0; i < awardList.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final a in awardList.skip(i).take(2)) ...[
                  if (a != awardList[i]) const SizedBox(width: 10),
                  Expanded(
                    child: Surface(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.key, style: labelStyle),
                          const SizedBox(height: 6),
                          Text(a.value.$2, style: numStyle(24)),
                          const SizedBox(height: 4),
                          Text(
                            a.value.$1,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        heading('Batting totals'),
        Surface(
          padding: EdgeInsets.zero,
          child: StatTable(
            title: 'Player',
            columns: batHeaders,
            strong: 2,
            nameWidth: 140,
            rows: [
              for (final id in ordered)
                StatRow(
                  book.name(id),
                  batRow(stats[id]!),
                  lead:
                      '${1 + ordered.where((o) => stats[o]!.runs > stats[id]!.runs).length}',
                  onTap: () => go(c, Profile(id, day: day)),
                ),
            ],
          ),
        ),
        heading('Bowling totals'),
        if (bowling.isEmpty)
          const Surface(
            child: Text('No bowling yet.', style: TextStyle(color: muted)),
          )
        else
          Surface(
            padding: EdgeInsets.zero,
            child: StatTable(
              title: 'Player',
              columns: _bowlShort,
              strong: 4,
              nameWidth: 140,
              rows: [
                for (final id in bowling)
                  StatRow(
                    book.name(id),
                    bowlRow(stats[id]!),
                    onTap: () => go(c, Profile(id, day: day)),
                  ),
              ],
            ),
          ),
        heading('Attendance'),
        Group([
          for (final id in ordered)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      book.name(id),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                  Text(
                    stats[id]!.matches == 0
                        ? 'Did not play'
                        : [
                            if (stats[id]!.innings == 0) 'Did not bat',
                            if (stats[id]!.bowled == 0) 'Did not bowl',
                            plural(stats[id]!.matches, 'match', 'matches'),
                          ].join(' · '),
                    style: const TextStyle(fontSize: 13, color: muted),
                  ),
                ],
              ),
            ),
        ]),
        heading('All matches'),
        for (final (i, m) in ms.indexed) matchTile(c, day, i, m),
      ],
      actions: [
        IconButton(
          tooltip: tr('Share day totals'),
          icon: const Icon(Icons.ios_share_rounded, size: 21),
          onPressed: () => Share.share(
            [
              d['name'],
              tr('Day totals include all recorded play.'),
              ...awards.entries.map(
                (a) => '${tr(a.key)}: ${a.value.$1} · ${tr(a.value.$2)}',
              ),
              '\n${tr('Batting')} · ${batHeaders.map(tr).join(' / ')}',
              for (final id in ordered)
                '${book.name(id)} · ${batRow(stats[id]!).join(' / ')}',
              '\n${tr('Bowling')} · ${bowlHeaders.map(tr).join(' / ')}',
              for (final id in bowling)
                '${book.name(id)} · ${bowlRow(stats[id]!).join(' / ')}',
            ].join('\n'),
          ),
        ),
      ],
    );
  });
}

class Profile extends StatefulWidget {
  final String id;
  final String? day;
  const Profile(this.id, {super.key, this.day});
  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  late String day = widget.day ?? 'All';
  DateTimeRange? range;
  @override
  Widget build(BuildContext c) => watch(() {
    final id = widget.id, p = book.players.firstWhere((p) => p['id'] == id);
    final days = book.days.where((d) {
          final date = DateTime.parse(d['date']);
          return (day == 'All' || d['id'] == day) &&
              (range == null ||
                  !date.isBefore(range!.start) &&
                      date.isBefore(range!.end.add(const Duration(days: 1))));
        }).toList(),
        r = records(days, [id], matchday: day != 'All')[id]!;
    final bestDay = days
        .map((d) => records([d], [id], matchday: day != 'All')[id]!.runs)
        .fold<int>(0, (a, b) => a > b ? a : b);
    final bat = batRow(r), bowl = bowlRow(r);
    return page('Player profile', [
      const SizedBox(height: 4),
      Surface(
        child: Row(
          children: [
            PlayerAvatar(
              slot: p['avatarSlot'] ?? 0,
              photo: p['photo'],
              size: 64,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.name(id), style: titleStyle(21)),
                  const SizedBox(height: 3),
                  Text(
                    book.data['club'],
                    style: const TextStyle(color: muted, fontSize: 13.5),
                  ),
                  if (p['archived'] == true || p['deleted'] == true) ...[
                    const SizedBox(height: 6),
                    StatusPill(
                      p['deleted'] == true ? 'Removed' : 'Archived',
                      Tone.neutral,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      if (p['deleted'] != true)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => editPlayer(c, existing: p),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit player'),
          ),
        ),
      Row(
        children: [
          for (final (i, (label, value)) in [
            ('Matches', '${r.matches}'),
            ('Runs', '${r.runs}'),
            ('Wickets', '${r.wickets}'),
            ('Best day', '$bestDay'),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Surface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: numStyle(22)),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, style: labelStyle),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 8),
      Surface(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            pick(
              'Matchday',
              day,
              ['All', ...book.days.map((d) => d['id'] as String)],
              (s) => setState(() => day = s),
              display: (s) => s == 'All'
                  ? 'Career · confirmed matches'
                  : dayIn(book.data, s)['name'],
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final v = await showDateRangePicker(
                      context: c,
                      firstDate: DateTime(1900),
                      lastDate: DateTime(2200),
                      initialDateRange: range,
                    );
                    if (v != null) {
                      setState(() => range = v);
                    }
                  },
                  icon: const Icon(Icons.date_range_outlined, size: 18),
                  label: Text(
                    range == null
                        ? 'Filter dates'
                        : '${dateLabel(range!.start.toIso8601String())} – ${dateLabel(range!.end.toIso8601String())}',
                  ),
                ),
                if (range != null)
                  TextButton(
                    onPressed: () => setState(() => range = null),
                    child: const Text('Clear'),
                  ),
              ],
            ),
          ],
        ),
      ),
      heading('Batting'),
      statGrid([
        ('Innings', bat[1]),
        ('Runs', bat[2]),
        ('Highest', bat[8]),
        ('Average', bat[9]),
        ('Strike rate', bat[10]),
        ('Balls', bat[3]),
        ('Fours', bat[4]),
        ('Sixes', bat[5]),
        ('Not outs', bat[7]),
      ]),
      heading('Bowling'),
      statGrid([
        ('Overs', bowl[1]),
        ('Wickets', bowl[4]),
        ('Best', bowl[10]),
        ('Economy', bowl[9]),
        ('Runs', bowl[3]),
        ('Maidens', bowl[2]),
        ('Wides', bowl[5]),
        ('No-balls', bowl[7]),
        ('Games bowled', bowl[0]),
      ]),
      heading('Match history'),
      if (!days.any(
        (d) => rows(
          d['matches'],
        ).any((m) => (m['sides'] as List).any((s) => ids(s).contains(id))),
      ))
        const Surface(
          child: Text(
            'Matches this player takes part in appear here.',
            style: TextStyle(color: muted),
          ),
        ),
      for (final d in days.reversed)
        for (final (i, m) in rows(d['matches']).indexed)
          if ((m['sides'] as List).any((s) => ids(s).contains(id)))
            matchTile(
              c,
              d['id'],
              i,
              m,
              caption: '${d['name']} · Game ${i + 1}',
              note: [
                for (final card in cards(m))
                  if (card.batting[id]?.entered == true)
                    'Batting ${card.batting[id]!.runs} (${card.batting[id]!.balls})'
                  else if ((card.bowling[id]?.deliveries ?? 0) > 0)
                    'Bowling ${card.bowling[id]!.wickets}/${card.bowling[id]!.runs} (${overs(card.bowling[id]!.balls)})',
                if (m['state'] == 'Abandoned')
                  'Recorded play counts toward matchday totals.',
              ].join(' · '),
            ),
      if (p['deleted'] != true) ...[
        heading('Roster details'),
        Group([
          row(
            p['archived'] ? 'Return to roster' : 'Archive player',
            p['archived']
                ? 'Show this player when picking squads'
                : 'Hide from squad selection, keep all records',
            p['archived'] ? Icons.unarchive_outlined : Icons.archive_outlined,
            () async {
              if (await confirm(
                c,
                p['archived'] ? 'Return to roster?' : 'Archive player?',
                'Existing matchdays and career records are preserved.',
                p['archived'] ? 'Return' : 'Archive',
              )) {
                await save(
                  (b) => rows(b['players']).firstWhere(
                    (p) => p['id'] == id,
                  )['archived'] = !p['archived'],
                );
              }
            },
          ),
        ]),
      ],
    ]);
  });
}
