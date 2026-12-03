import 'package:flutter/material.dart' hide Card, Text;
import '../domain/cricket.dart';
import '../domain/unnamed_opposition.dart';
import 'ui.dart';

/// One over of an innings, with the team score before it started.
class OverGroup {
  OverGroup(this.number, this.balls, this.startTotal, this.startWickets);
  final int number;
  final List<Entry> balls;
  final int startTotal, startWickets;
  int get runs => balls.last.total - startTotal;
  int get wickets => balls.last.wickets - startWickets;
  String get bowler => balls.first.bowler;
}

List<OverGroup> overGroups(Card card) {
  final groups = <OverGroup>[];
  var total = 0, wickets = 0;
  for (final e in card.history) {
    if (groups.isEmpty || groups.last.number != e.over) {
      if (groups.isNotEmpty) {
        total = groups.last.balls.last.total;
        wickets = groups.last.balls.last.wickets;
      }
      groups.add(OverGroup(e.over, [], total, wickets));
    }
    groups.last.balls.add(e);
  }
  return groups;
}

String bowlerName(String id, int over) =>
    isUnnamedOpponent(id) ? 'Bowler ${over + 1}' : book.name(id);

String _runs(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';

/// Plain-language outcome of a delivery and the colour it reads in.
(String, Color) describe(Entry e) {
  final ev = e.event;
  if (ev['type'] == 'ruling') {
    return ('Umpire ruling', amber);
  }
  final kind = ev['kind'] as String,
      n = ev['runs'] as int,
      source = ev['source'] as String,
      wicket = ev['wicket'] as String?;
  final base = switch (kind) {
    'Wide' => n == 0 ? 'Wide' : 'Wide + ${_runs(n, 'run', 'runs')}',
    'No-ball' =>
      n == 0
          ? 'No-ball'
          : 'No-ball + ${_runs(n, source == 'Bat' ? 'run' : source.toLowerCase(), source == 'Bat' ? 'runs' : '${source.toLowerCase()}s')}',
    'Bye' => _runs(n, 'bye', 'byes'),
    'Leg-bye' => _runs(n, 'leg-bye', 'leg-byes'),
    _ =>
      ev['boundary'] == true && n == 4
          ? 'FOUR'
          : ev['boundary'] == true && n == 6
          ? 'SIX'
          : n == 0
          ? 'No run'
          : _runs(n, 'run', 'runs'),
  };
  if (wicket != null) {
    return ('OUT · $wicket${n > 0 ? ' ($base)' : ''}', out);
  }
  return (
    base,
    base == 'FOUR'
        ? four
        : base == 'SIX'
        ? six
        : kind == 'Bat'
        ? ink
        : amber,
  );
}

/// Over-by-over delivery log, newest over first. Each over shows its balls
/// at a glance and opens to the individual deliveries.
class BallByBall extends StatelessWidget {
  const BallByBall({required this.card, this.onEdit, super.key});
  final Card card;
  final ValueChanged<Entry>? onEdit;

  @override
  Widget build(BuildContext context) {
    final groups = overGroups(card).reversed.toList();
    return Surface(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
        title: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Ball by ball',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            StatusPill(
              '${plural(groups.length, 'over')} · ${plural(card.history.length, 'ball')}',
              Tone.neutral,
            ),
          ],
        ),
        childrenPadding: EdgeInsets.zero,
        children: [
          if (groups.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text('No deliveries yet.', style: TextStyle(color: muted)),
            ),
          for (final (i, g) in groups.indexed) ...[
            const Divider(),
            _Over(g, initiallyExpanded: i == 0, onEdit: onEdit),
          ],
        ],
      ),
    );
  }
}

class _Over extends StatelessWidget {
  const _Over(this.group, {required this.initiallyExpanded, this.onEdit});
  final OverGroup group;
  final bool initiallyExpanded;
  final ValueChanged<Entry>? onEdit;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final batters = {
      for (final e in g.balls) e.striker,
    }.map(book.name).join(', ');
    final end = g.balls.last;
    return ExpansionTile(
      key: PageStorageKey('over-${g.number}'),
      initiallyExpanded: initiallyExpanded,
      tilePadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
      childrenPadding: const EdgeInsets.only(bottom: 6),
      backgroundColor: const Color(0xffFAFBFC),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: board,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Over ${g.number + 1}',
                  style: numStyle(12, color: Colors.white),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  bowlerName(g.bowler, g.number),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${end.total}/${end.wickets}',
                style: numStyle(13, color: ink2, weight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${plural(g.runs, 'run')}${g.wickets > 0 ? ' · ${plural(g.wickets, 'wkt')}' : ''}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: g.wickets > 0 ? out : ink,
                  ),
                ),
                TextSpan(text: '  to $batters'),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final e in g.balls) BallDot(e.chip, size: 28)],
          ),
        ],
      ),
      children: [
        for (final e in g.balls.reversed) _Delivery(e, onEdit: onEdit),
      ],
    );
  }
}

class _Delivery extends StatelessWidget {
  const _Delivery(this.entry, {this.onEdit});
  final Entry entry;
  final ValueChanged<Entry>? onEdit;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final (outcome, color) = describe(e);
    final wicket = color == out;
    final ev = e.event;
    final details = [
      '${bowlerName(e.bowler, e.over)} to ${book.name(e.striker)}',
      if (ev['type'] == 'ruling') ev['reason'] as String,
      if (ev['dismissed'] != null && ev['dismissed'] != e.striker)
        '${book.name(ev['dismissed'])} out',
      if (ev['fielder'] != null) 'Fielder ${book.name(ev['fielder'])}',
    ];
    return Container(
      color: wicket ? outTint.withValues(alpha: .55) : null,
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              e.number,
              style: numStyle(12.5, color: muted, weight: FontWeight.w600),
            ),
          ),
          BallDot(e.chip, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  outcome,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: outcome == 'FOUR' || outcome == 'SIX'
                        ? .4
                        : 0,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  details.join(' · '),
                  style: const TextStyle(fontSize: 12.5, color: muted),
                ),
              ],
            ),
          ),
          Text(
            '${e.total}/${e.wickets}',
            style: numStyle(13, color: ink2, weight: FontWeight.w600),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: tr('Correct delivery'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.edit_outlined, size: 18, color: muted),
              onPressed: () => onEdit!(e),
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}
