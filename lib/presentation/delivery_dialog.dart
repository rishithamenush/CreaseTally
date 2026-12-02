import '../domain/unnamed_opposition.dart';
import 'package:flutter/material.dart' hide Card;
import '../domain/cricket.dart';
import 'ui.dart';

Future<RowData?> ballDialog(
  BuildContext c,
  Card before, {
  String initial = 'Bat',
  bool wicketFirst = false,
  RowData? existing,
}) async {
  var kind = existing?['kind'] as String? ?? initial,
      source = existing?['source'] as String? ?? 'Bat';
  String runs = (existing?['runs'] ?? 0).toString();
  bool boundary = existing?['boundary'] == true,
      contact = existing?['contact'] == true,
      survivor = existing?['survivorFacing'] ?? true;
  String? wicket = existing?['wicket'] ?? (wicketFirst ? 'Bowled' : null),
      fielder = existing?['fielder'];
  String out = existing?['dismissed'] ?? before.facing;
  return showScoreSheet<RowData>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final n = int.tryParse(runs),
            penalty = ['Wide', 'No-ball'].contains(kind) ? 1 : 0;
        final allowed = dismissals(kind);
        final valid =
            n != null &&
            n >= 0 &&
            (wicket == null || wicket == 'Run out' || n == 0) &&
            (!boundary ||
                n == 4 ||
                n == 6 &&
                    (kind == 'Bat' || kind == 'No-ball' && source == 'Bat'));
        return ScoreSheet(
          icon: Icons.sports_cricket,
          title: Text(
            existing == null ? 'Record delivery' : 'Correct delivery',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                pick(
                  'Delivery',
                  kind,
                  kinds,
                  (s) => set(() {
                    kind = s;
                    if (!dismissals(kind).contains(wicket)) {
                      wicket = null;
                    }
                    boundary = false;
                  }),
                ),
                if (kind == 'No-ball')
                  pick('Additional runs from', source, [
                    'Bat',
                    'Bye',
                    'Leg-bye',
                  ], (s) => set(() => source = s)),
                TextFormField(
                  initialValue: runs,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: penalty == 1
                        ? 'Additional runs (penalty +1)'
                        : 'Runs completed or awarded',
                  ),
                  onChanged: (s) => set(() {
                    runs = s;
                    if (s != "4" && s != "6") {
                      boundary = false;
                    }
                  }),
                ),
                if ((n == 4 || n == 6) && wicket == null)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Boundary'),
                    value: boundary,
                    onChanged: (v) => set(() => boundary = v!),
                  ),
                if (kind == 'No-ball' && n == 0)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Striker hit the ball'),
                    value: contact,
                    onChanged: (v) => set(() => contact = v!),
                  ),
                const SizedBox(height: 12),
                pick(
                  'Dismissal',
                  wicket ?? 'None',
                  ['None', ...allowed],
                  (s) => set(() {
                    wicket = s == 'None' ? null : s;
                    out = before.facing;
                    boundary = false;
                    fielder = null;
                  }),
                ),
                if (wicket == 'Run out') ...[
                  pick(
                    'Dismissed batter',
                    out,
                    [before.facing, before.other],
                    (s) => set(() => out = s),
                    display: book.name,
                  ),
                  pick(
                    'Survivor’s end before over change',
                    survivor ? 'Facing' : 'Other end',
                    ['Facing', 'Other end'],
                    (s) => set(() => survivor = s == 'Facing'),
                  ),
                ],
                if (!isUnnamedOpponent(before.bowling.keys.first) &&
                    ['Caught', 'Stumped', 'Run out'].contains(wicket))
                  pick(
                    'Fielder',
                    fielder ?? 'Unspecified',
                    ['Unspecified', ...before.bowling.keys],
                    (s) => set(() => fielder = s == 'Unspecified' ? null : s),
                    display: (s) => s == 'Unspecified' ? s : book.name(s),
                  ),
                if (valid)
                  Builder(
                    builder: (_) {
                      final nextFacing = wicket == 'Run out'
                          ? (survivor
                                ? (out == before.facing
                                      ? before.other
                                      : before.facing)
                                : '')
                          : wicket != null
                          ? ''
                          : !boundary && n.isOdd
                          ? before.other
                          : before.facing;
                      final nextOther = wicket == 'Run out'
                          ? (survivor
                                ? ''
                                : (out == before.facing
                                      ? before.other
                                      : before.facing))
                          : wicket != null
                          ? before.other
                          : nextFacing == before.facing
                          ? before.other
                          : before.facing;
                      final legal = penalty == 0,
                          newBalls = before.balls + (legal ? 1 : 0),
                          next = legal && newBalls % 6 == 0
                              ? nextOther
                              : nextFacing;
                      final total = before.total + n + penalty,
                          w = before.wickets + (wicket == null ? 0 : 1);
                      final end =
                          newBalls >= before.limit * 6 ||
                          w >= before.batting.length - 1 ||
                          before.target != null && total >= before.target!;
                      final nextBatter =
                          !end &&
                              next.isEmpty &&
                              isUnnamedOpponent(before.facing)
                          ? before.batting.keys.firstWhere(
                              (id) => !before.batting[id]!.entered,
                            )
                          : next;
                      return Text(
                        '$total/$w · ${overs(newBalls)} overs\n${end ? 'Innings complete' : 'Next facing: ${book.name(nextBatter)}'}',
                        style: const TextStyle(
                          color: green,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  )
                else
                  const Text('Check the runs and dismissal combination.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: !valid
                  ? null
                  : () => Navigator.pop(
                      ctx,
                      delivery(
                        runs: n,
                        kind: kind,
                        source: source,
                        boundary: boundary,
                        contact: contact,
                        wicket: wicket,
                        dismissed: wicket == null ? null : out,
                        survivorFacing: survivor,
                        fielder: fielder,
                      ),
                    ),
              child: const Text('Save delivery'),
            ),
          ],
        );
      },
    ),
  );
}

Future<RowData?> rulingDialog(
  BuildContext c,
  Card before, {
  RowData? existing,
}) {
  final values = {
    for (final k in ['batRuns', 'extra', 'charged'])
      k: (existing?[k] ?? 0).toString(),
  };
  String reason = existing?['reason'] ?? '',
      out = existing?['dismissed'] ?? 'None';
  bool legal = existing?['legal'] ?? false,
      faced = existing?['faced'] ?? false,
      cross = existing?['cross'] ?? false,
      credit = existing?['credit'] ?? false;
  return showScoreSheet<RowData>(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final numbers = values.map(
          (k, v) => MapEntry(k, int.tryParse(v) ?? -1),
        );
        final valid =
            reason.trim().isNotEmpty &&
            numbers.values.every((v) => v >= 0) &&
            numbers['charged']! <= numbers['batRuns']! + numbers['extra']!;
        return ScoreSheet(
          icon: Icons.gavel_outlined,
          title: const Text('Umpire ruling'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: reason,
                  decoration: const InputDecoration(
                    labelText: 'Reason for the ruling',
                  ),
                  onChanged: (s) => set(() => reason = s),
                ),
                for (final f in {
                  'batRuns': 'Runs to striker',
                  'extra': 'Penalty extras',
                  'charged': 'Runs charged to bowler',
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextFormField(
                      initialValue: values[f.key],
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: f.value),
                      onChanged: (s) => set(() => values[f.key] = s),
                    ),
                  ),
                CheckboxListTile(
                  title: const Text('Count legal ball'),
                  value: legal,
                  onChanged: (v) => set(() => legal = v!),
                ),
                CheckboxListTile(
                  title: const Text('Count ball faced'),
                  value: faced,
                  onChanged: (v) => set(() => faced = v!),
                ),
                pick(
                  'Dismissed player',
                  out,
                  ['None', before.facing, before.other],
                  (s) => set(() => out = s),
                  display: (s) => s == 'None' ? s : book.name(s),
                ),
                if (out != 'None')
                  CheckboxListTile(
                    title: const Text('Credit bowler with wicket'),
                    value: credit,
                    onChanged: (v) => set(() => credit = v!),
                  ),
                CheckboxListTile(
                  title: const Text('Swap batting ends before over change'),
                  value: cross,
                  onChanged: (v) => set(() => cross = v!),
                ),
                if (valid)
                  Text(
                    'Resulting score ${before.total + numbers['batRuns']! + numbers['extra']!}/${before.wickets + (out == 'None' ? 0 : 1)} · ${overs(before.balls + (legal ? 1 : 0))} overs',
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.pop(ctx, {
                      'id': uid(),
                      'type': 'ruling',
                      'reason': reason.trim(),
                      ...numbers,
                      'legal': legal,
                      'faced': faced,
                      'cross': cross,
                      'dismissed': out == 'None' ? null : out,
                      'credit': credit,
                    })
                  : null,
              child: const Text('Apply ruling'),
            ),
          ],
        );
      },
    ),
  );
}
