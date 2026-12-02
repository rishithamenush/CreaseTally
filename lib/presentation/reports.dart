import '../domain/unnamed_opposition.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:share_plus/share_plus.dart';
import '../domain/cricket.dart';
import 'ui.dart';
import '../domain/scorebook.dart';
import 'setup.dart';

Widget table(
  List<String> columns,
  List<List<String>> cells, {
  void Function(int)? select,
}) => SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: DataTable(
    showCheckboxColumn: false,
    columnSpacing: 18,
    horizontalMargin: 8,
    headingRowColor: const WidgetStatePropertyAll(Color(0xffebf1e6)),
    columns: [for (final c in columns) DataColumn(label: Text(c))],
    rows: [
      for (final (i, row) in cells.indexed)
        DataRow(
          onSelectChanged: select == null ? null : (_) => select(i),
          cells: [for (final value in row) DataCell(Text(value))],
        ),
    ],
  ),
);
String status(Bat bat, bool ended) =>
    !bat.entered ? 'Did not bat' : bat.out ?? (ended ? 'Not out' : 'Batting');
List<Widget> inningsWidgets(BuildContext c, Card card, {required bool ended}) {
  final bats = card.batting.entries.toList(),
      bowls = card.bowling.entries.toList();
  return [
    kicker('Batting'),
    table(
      ['Player', 'Runs', 'Balls', '4s', '6s', 'SR', 'Status'],
      [
        for (final b in bats)
          [
            book.name(b.key),
            '${b.value.runs}',
            '${b.value.balls}',
            '${b.value.fours}',
            '${b.value.sixes}',
            rate(100 * b.value.runs, b.value.balls),
            status(b.value, ended),
          ],
      ],
      select: isUnnamedOpponent(bats.first.key)
          ? null
          : (i) => go(c, Profile(bats[i].key)),
    ),
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        card.extras.entries.map((x) => '${x.key} ${x.value}').join(' · '),
      ),
    ),
    kicker('Bowling'),
    table(
      ['Player', 'Overs', 'M', 'Runs', 'W', 'Econ'],
      [
        for (final b in bowls)
          [
            book.name(b.key),
            b.value.deliveries == 0 ? 'Did not bowl' : overs(b.value.balls),
            '${b.value.maidens}',
            '${b.value.runs}',
            '${b.value.wickets}',
            rate(6 * b.value.runs, b.value.balls),
          ],
      ],
      select: isUnnamedOpponent(bowls.first.key)
          ? null
          : (i) => go(c, Profile(bowls[i].key)),
    ),
  ];
}

String scoreText(RowData m, List<Card> cs) => [
  'CreaseTally · ${ids(m['names']).join(' vs ')}',
  '${m['state']} · ${resultText(m, cs)}',
  for (final (i, c) in cs.indexed) ...[
    '\n${m['names'][i]}  ${c.score} (${overs(c.balls)} overs)',
    for (final b in c.batting.entries)
      '${book.name(b.key)}  ${b.value.runs} (${b.value.balls}) · ${status(b.value, c.finished)}',
    c.extras.entries.map((x) => '${x.key} ${x.value}').join(', '),
    'Bowling',
    for (final b in c.bowling.entries.where((e) => e.value.deliveries > 0))
      '${book.name(b.key)}  ${b.value.wickets}/${b.value.runs} (${overs(b.value.balls)})',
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

class Report extends StatelessWidget {
  final String day;
  const Report(this.day, {super.key});
  @override
  Widget build(BuildContext c) => watch(() {
    final d = dayIn(book.data, day),
        ms = rows(d['matches']),
        stats = records([d], ids(d['squad']));
    final ordered = stats.keys.toList()
      ..sort((a, b) => stats[b]!.runs.compareTo(stats[a]!.runs));
    final bowling = stats.keys.toList()
      ..sort((a, b) => stats[b]!.wickets.compareTo(stats[a]!.wickets));
    final playing = ms.where((m) => m['state'] == 'Live').length;
    String leaders(
      bool bat,
      int Function(Record) value,
      String Function(Record) display, {
      bool figures = false,
    }) {
      final eligible = ordered
          .where((id) => bat ? stats[id]!.innings > 0 : stats[id]!.bowled > 0)
          .toList();
      if (eligible.isEmpty) {
        return '—';
      }
      eligible.sort((a, b) {
        final order = value(stats[b]!).compareTo(value(stats[a]!));
        return order == 0 && figures
            ? stats[a]!.bestR.compareTo(stats[b]!.bestR)
            : order;
      });
      final best = stats[eligible.first]!;
      return '${eligible.where((id) => value(stats[id]!) == value(best) && (!figures || stats[id]!.bestR == best.bestR)).map(book.name).join(', ')} · ${display(best)}';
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
    return page('Matchday report', [
      kicker(dateLabel(d['date'])),
      heading(d['name']),
      Text(
        '${ms.where((m) => m['state'] == 'Confirmed').length} confirmed · $playing in progress',
      ),
      heading('Day leaders'),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final a in awards.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('${a.key}   ${a.value}'),
              ),
          ],
        ),
      ),
      heading('Batting totals'),
      table(
        ['Rank', 'Player', ...batHeaders],
        [
          for (final id in ordered)
            [
              '${1 + ordered.where((o) => stats[o]!.runs > stats[id]!.runs).length}',
              book.name(id),
              ...batRow(stats[id]!),
            ],
        ],
        select: (i) => go(c, Profile(ordered[i], day: day)),
      ),
      heading('Bowling totals'),
      table(
        ['Player', ...bowlHeaders],
        [
          for (final id in bowling) [book.name(id), ...bowlRow(stats[id]!)],
        ],
        select: (i) => go(c, Profile(bowling[i], day: day)),
      ),
      heading('Attendance'),
      for (final id in ordered)
        Text(
          '${book.name(id)} · ${stats[id]!.matches == 0 ? 'Did not play' : [if (stats[id]!.innings == 0) 'Did not bat', if (stats[id]!.bowled == 0) 'Did not bowl', '${stats[id]!.matches} matches'].join(' · ')}',
        ),
      heading('All matches'),
      for (final (i, m) in ms.indexed) matchTile(c, day, i, m),
      OutlinedButton.icon(
        onPressed: () => Share.share(
          [
            d['name'],
            ...awards.entries.map((a) => '${a.key}: ${a.value}'),
            '\nBatting · ${batHeaders.join(' / ')}',
            for (final id in ordered)
              '${book.name(id)} · ${batRow(stats[id]!).join(' / ')}',
            '\nBowling · ${bowlHeaders.join(' / ')}',
            for (final id in bowling)
              '${book.name(id)} · ${bowlRow(stats[id]!).join(' / ')}',
          ].join('\n'),
        ),
        icon: const Icon(Icons.ios_share),
        label: const Text('Share day totals'),
      ),
    ]);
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
        r = records(days, [id])[id]!;
    final bestDay = days
        .map((d) => records([d], [id])[id]!.runs)
        .fold<int>(0, (a, b) => a > b ? a : b);
    return page('Player profile', [
      heading(book.name(id)),
      pick(
        'Matchday',
        day,
        ['All', ...book.days.map((d) => d['id'] as String)],
        (s) => setState(() => day = s),
        display: (s) =>
            s == 'All' ? 'All matchdays' : dayIn(book.data, s)['name'],
      ),
      Wrap(
        children: [
          TextButton.icon(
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
            icon: const Icon(Icons.date_range),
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
      heading('Batting'),
      panel(Text('${r.runs} runs · ${r.matches} matches · Best day $bestDay')),
      table(batHeaders, [batRow(r)]),
      heading('Bowling'),
      table(bowlHeaders, [bowlRow(r)]),
      heading('Match history'),
      for (final d in days.reversed)
        for (final (i, m) in rows(d['matches']).indexed)
          if ((m['sides'] as List).any((s) => ids(s).contains(id))) ...[
            matchTile(c, d['id'], i, m),
            for (final card in cards(m))
              if (card.batting[id]?.entered == true)
                Text(
                  'Batting · ${card.batting[id]!.runs} (${card.batting[id]!.balls})',
                )
              else if ((card.bowling[id]?.deliveries ?? 0) > 0)
                Text(
                  'Bowling · ${card.bowling[id]!.wickets}/${card.bowling[id]!.runs} (${overs(card.bowling[id]!.balls)})',
                ),
            const SizedBox(height: 8),
          ],
      heading('Roster details'),
      OutlinedButton(
        onPressed: () => editPlayer(c, existing: p),
        child: const Text('Edit player'),
      ),
      TextButton(
        onPressed: () async {
          if (await confirm(
            c,
            p['archived'] ? 'Return to roster?' : 'Archive player?',
            'Existing matchdays and career records are preserved.',
            p['archived'] ? 'Return' : 'Archive',
          )) {
            await save(
              (b) => rows(
                b['players'],
              ).firstWhere((p) => p['id'] == id)['archived'] = !p['archived'],
            );
          }
        },
        child: Text(p['archived'] ? 'Return to roster' : 'Archive player'),
      ),
    ]);
  });
}
