import '../domain/match_interruption.dart';
import '../domain/unnamed_opposition.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:share_plus/share_plus.dart';
import '../domain/scorebook.dart';
import '../domain/cricket.dart';
import 'ui.dart';
import '../application/match_scoring.dart';
import 'delivery_dialog.dart';
import 'match_scoreboard.dart';
import '../domain/match_summary.dart';
import 'reports.dart';

class Scorer extends StatelessWidget {
  final String day, id;
  const Scorer(this.day, this.id, {super.key});
  RowData get match => matchIn(book.data, day, id);
  Future<bool> update(void Function(RowData) edit) =>
      save((b) => edit(matchIn(b, day, id)));
  Future<void> append(RowData event, {int? expected}) async {
    if (book.busy) {
      return;
    }
    final revision = expected ?? book.revision;
    try {
      await MatchScoring(book, day, id).append(event, revision);
    } catch (e) {
      messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Delivery could not be saved. $e'),
            action: book.revision == revision
                ? SnackBarAction(
                    label: 'Retry',
                    onPressed: () => append(event, expected: revision),
                  )
                : null,
          ),
        );
    }
  }

  Future<void> undo(BuildContext c, Card card) async {
    final last = card.history.last;
    if (await confirm(
      c,
      'Undo last delivery?',
      '${last.number} · ${book.name(last.bowler)} to ${book.name(last.striker)} · ${last.chip}\nThe ends, figures and any following player selections will be restored.',
      'Undo delivery',
    )) {
      await update((m) {
        final log = rows(rows(m['innings']).last['events']);
        final n = log.indexWhere((e) => e['id'] == last.event['id']);
        require(n >= 0, 'Delivery has changed');
        rows(m['revisions']).add({
          'time': DateTime.now().toIso8601String(),
          'reason': 'Undo',
          'removed': log.sublist(n),
        });
        log.removeRange(n, log.length);
      });
    }
  }

  Future<void> stoppage(BuildContext c, {required bool cancel}) async {
    const options = ['Rain', 'Bad light', 'Unsafe ground', 'Other'];
    final previous = match['stopReason'] as String? ?? 'Rain';
    String reason = options.contains(previous) ? previous : 'Other',
        detail = options.contains(previous) ? '' : previous;
    final answer = await showScoreSheet<String>(
      context: c,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => ScoreSheet(
          icon: Icons.cloud_outlined,
          title: Text(cancel ? 'Cancel this match?' : 'Pause play'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                pick(
                  'Reason',
                  reason,
                  options,
                  (value) => set(() => reason = value),
                ),
                if (reason == 'Other')
                  TextFormField(
                    initialValue: detail,
                    decoration: const InputDecoration(
                      labelText: 'Reason for stopping',
                    ),
                    onChanged: (v) => set(() => detail = v),
                  ),
                Text(
                  cancel
                      ? 'This ends the match with no result. Player figures stay in the scorecard and match history. Recorded play counts toward matchday totals. Career totals use confirmed matches.'
                      : 'The score, batting ends and bowler are saved so play can resume here.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Go back'),
            ),
            FilledButton(
              onPressed: reason == 'Other' && detail.trim().isEmpty
                  ? null
                  : () => Navigator.pop(
                      ctx,
                      reason == 'Other' ? detail.trim() : reason,
                    ),
              child: Text(cancel ? 'End with no result' : 'Pause match'),
            ),
          ],
        ),
      ),
    );
    if (answer != null) {
      await update((m) => stopPlay(m, answer, cancel: cancel));
    }
  }

  Future<void> openInnings(BuildContext c, int side) async {
    final bat = ids(match['sides'][side]), bowl = bowlingLineup(match, side);
    var facing = bat.first, other = bat[1], bowler = bowl.first;
    final yes = await showScoreSheet<bool>(
      context: c,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => ScoreSheet(
          icon: Icons.sports_cricket_outlined,
          title: Text(side == 0 ? 'Opening players' : 'Start the chase'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isUnnamedOpponent(bat.first))
                  pick(
                    'Facing',
                    facing,
                    bat,
                    (s) => set(() {
                      if (s == other) {
                        other = facing;
                      }
                      facing = s;
                    }),
                    display: book.name,
                  ),
                if (!isUnnamedOpponent(bat.first))
                  pick(
                    'Other end',
                    other,
                    bat.where((v) => v != facing).toList(),
                    (s) => set(() => other = s),
                    display: book.name,
                  ),
                if (!isUnnamedOpponent(bowl.first))
                  pick(
                    'Opening bowler',
                    bowler,
                    bowl,
                    (s) => set(() => bowler = s),
                    display: book.name,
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Start scoring'),
            ),
          ],
        ),
      ),
    );
    if (yes == true) {
      await update(
        (m) => rows(m['innings']).add({
          'facing': facing,
          'other': other,
          'bowler': bowler,
          'events': <RowData>[],
        }),
      );
    }
  }

  @override
  Widget build(BuildContext c) => watch(() {
    final m = match,
        summary = MatchSummary(m),
        cs = summary.innings,
        card = cs.lastOrNull,
        side = cs.isEmpty ? 0 : cs.length - 1;
    final live = m['state'] == 'Live',
        canEnter =
            live &&
            card != null &&
            !card.finished &&
            card.facing.isNotEmpty &&
            card.other.isNotEmpty &&
            card.bowler.isNotEmpty;
    return page(
      live ? 'Match scorer' : 'Match scorecard',
      [
        kicker('${m['overs']}-over match · ${m['state']}'),
        MatchScoreboard(summary),
        if (m['state'] == 'Paused')
          action('Resume scoring', Icons.play_arrow, () => update(resumePlay)),
        if (m['state'] == 'Abandoned')
          panel(
            const Text(
              'Recorded play counts toward matchday totals. Career totals use confirmed matches.',
            ),
          ),
        if (ourTeamIndex(m) == null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () async {
                final side = await showScoreSheet<int>(
                  context: c,
                  builder: (ctx) => ScoreSheet(
                    icon: Icons.groups_outlined,
                    actions: const [],
                    title: const Text('Which is our team?'),
                    content: Column(
                      children: [
                        for (final i in [0, 1])
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, i),
                            child: Text(summary.name(i)),
                          ),
                      ],
                    ),
                  ),
                );
                if (side != null) {
                  await update((m) => m['ourSide'] = side);
                }
              },
              child: const Text('Identify our team'),
            ),
          ),
        if (card == null && live)
          action(
            'Choose opening players',
            Icons.sports_cricket,
            () => openInnings(c, 0),
          ),
        if (card != null) ...[
          if (live && !card.finished) ...[
            if (canEnter) ...[
              heading('Add score'),
              LayoutBuilder(
                builder: (_, constraints) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final n in [0, 1, 2, 3, 4, 6])
                      SizedBox(
                        width: (constraints.maxWidth - 16) / 3,
                        child: FilledButton(
                          onPressed: () => append(
                            delivery(runs: n, boundary: n == 4 || n == 6),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: n >= 4 ? mint : paleMint,
                            foregroundColor: ink,
                            side: BorderSide(
                              color: n >= 4 ? Colors.transparent : line,
                            ),
                            minimumSize: const Size(48, 54),
                          ),
                          child: Text(
                            n == 0 ? '0 · Dot' : '$n',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final label in [
                    'Wide',
                    'No-ball',
                    'Extras',
                    'Wicket',
                    'More',
                    'Umpire ruling',
                  ])
                    OutlinedButton(
                      style: label == "Wicket"
                          ? OutlinedButton.styleFrom(
                              backgroundColor: coral,
                              foregroundColor: ink,
                              side: BorderSide.none,
                            )
                          : null,
                      onPressed: () async {
                        final event = label == 'Umpire ruling'
                            ? await rulingDialog(c, card)
                            : await ballDialog(
                                c,
                                card,
                                initial: label == 'Extras'
                                    ? 'Bye'
                                    : kinds.contains(label)
                                    ? label
                                    : 'Bat',
                                wicketFirst: label == 'Wicket',
                              );
                        if (event != null) {
                          await append(event);
                        }
                      },
                      child: Text(label),
                    ),
                ],
              ),
            ],
            heading('At the crease'),
            panel(
              Column(
                children: [
                  for (final (role, id) in [
                    ('Facing', card.facing),
                    ('Other end', card.other),
                  ])
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: id.isNotEmpty && role == 'Facing'
                            ? paleMint
                            : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 74,
                            child: Wrap(
                              spacing: 3,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (role == 'Facing' && id.isNotEmpty)
                                  const Icon(
                                    Icons.sports_cricket,
                                    size: 16,
                                    color: green,
                                  ),
                                Text(
                                  role,
                                  style: TextStyle(
                                    color: role == 'Facing' ? ink : muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (id.isNotEmpty) ...[
                            JerseyAvatar(id, book.name(id), size: 32),
                            const SizedBox(width: 8),
                          ],
                          Expanded(child: Text(book.name(id))),
                          if (id.isNotEmpty)
                            Text(
                              '${card.batting[id]!.runs} (${card.batting[id]!.balls})',
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (card.bowler.isNotEmpty)
              panel(
                Row(
                  children: [
                    const Icon(Icons.sports_baseball_outlined, color: green),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isUnnamedOpponent(card.bowler)
                            ? 'Bowler ${card.balls ~/ 6 + 1} · Over ${card.balls ~/ 6 + 1}'
                            : 'Bowler · ${book.name(card.bowler)}',
                      ),
                    ),
                    Text(
                      isUnnamedOpponent(card.bowler)
                          ? anonymousOverFigures(card)
                          : '${card.bowling[card.bowler]!.wickets}/${card.bowling[card.bowler]!.runs}  (${overs(card.bowling[card.bowler]!.balls)})',
                    ),
                  ],
                ),
              ),
            if (card.facing.isEmpty || card.other.isEmpty) ...[
              heading('Incoming batter'),
              Wrap(
                spacing: 8,
                children: [
                  for (final id in card.batting.keys.where(
                    (id) => !card.batting[id]!.entered,
                  ))
                    ActionChip(
                      label: Text(book.name(id)),
                      onPressed: () =>
                          append({'id': uid(), 'type': 'batter', 'player': id}),
                    ),
                ],
              ),
            ],
            if (card.bowler.isEmpty) ...[
              heading('Choose next bowler'),
              Wrap(
                spacing: 8,
                children: [
                  for (final id in card.eligibleNextBowlers)
                    ActionChip(
                      label: Text(book.name(id)),
                      onPressed: () =>
                          append({'id': uid(), 'type': 'bowler', 'player': id}),
                    ),
                ],
              ),
            ],
            heading(card.bowler.isEmpty ? 'Completed over' : 'This over'),
            ballChips(
              card.history.where(
                (e) =>
                    e.over ==
                    (card.bowler.isEmpty
                        ? card.balls ~/ 6 - 1
                        : card.balls ~/ 6),
              ),
            ),
          ],
          if (live && card.finished) ...[
            if (side == 0) heading('Innings break'),
            if (side == 0)
              action(
                'Start chase · Target ${card.total + 1}',
                Icons.arrow_forward,
                () => openInnings(c, 1),
              )
            else
              action(
                'Confirm result',
                Icons.check,
                () => update((m) => m['state'] = 'Confirmed'),
              ),
          ],
          if (live && card.history.isNotEmpty)
            TextButton.icon(
              onPressed: () => undo(c, card),
              icon: const Icon(Icons.undo),
              label: const Text('Undo last delivery'),
            ),
        ],
        for (final (i, innings) in cs.indexed) ...[
          heading('${m['names'][i]} · ${innings.score}'),
          ...inningsWidgets(
            c,
            innings,
            byOver:
                ourTeamIndex(m) == i ||
                isUnnamedOpponent(innings.bowling.keys.first),
            ended: innings.finished || m['state'] == 'Abandoned',
          ),
          ExpansionTile(
            title: Text('Delivery history · ${innings.history.length}'),
            children: [
              for (final e in innings.history)
                ListTile(
                  title: Text(
                    '${e.number}   ${book.name(e.bowler)} → ${book.name(e.striker)}',
                  ),
                  subtitle: Text(
                    '${e.chip} · ${e.total}/${e.wickets} · Bowler +${e.charge}${e.credit ? ' · Wicket credited' : ''}${e.event['fielder'] == null ? '' : ' · Fielder: ${book.name(e.event['fielder'])}'}',
                  ),
                  trailing: m['state'] == 'Abandoned' || m['state'] == 'Paused'
                      ? null
                      : IconButton(
                          tooltip: 'Correct delivery',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => correct(c, i, e),
                        ),
                ),
            ],
          ),
        ],
        if (cs.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => Share.share(scoreText(m, cs)),
            icon: const Icon(Icons.ios_share),
            label: const Text('Share scorecard'),
          ),
      ],
      actions: [
        if ((live || m['state'] == 'Paused') && !summary.decided)
          PopupMenuButton<String>(
            tooltip: 'Match options',
            onSelected: (v) => stoppage(c, cancel: v == 'cancel'),
            itemBuilder: (_) => [
              if (live)
                const PopupMenuItem(value: 'pause', child: Text('Pause play')),
              const PopupMenuItem(value: 'cancel', child: Text('Cancel match')),
            ],
          ),
      ],
      barTitle: canEnter
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${m['names'][side]}  ${card.score} · ${overs(card.balls)} ov',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: paleMint,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sports_cricket, size: 14, color: green),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Facing · ${book.name(card.facing)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Score Sans',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : null,
      scrollKey: ValueKey(
        '${cs.length}/${card?.finished}/${card?.bowler.isEmpty}/${card?.facing.isEmpty}/${card?.other.isEmpty}/$live',
      ),
    );
  });
  Future<void> correct(BuildContext c, int side, Entry entry) async {
    final source = clone(match),
        innings = rows(source['innings']),
        log = rows(innings[side]['events']);
    final index = log.indexWhere((e) => e['id'] == entry.event['id']);
    final snapshot = clone(source);
    rows(snapshot['innings']).removeRange(side + 1, innings.length);
    final beforeLog = rows(rows(snapshot['innings'])[side]['events']);
    beforeLog.removeRange(index, beforeLog.length);
    final before = cards(snapshot).last;
    final changed = entry.event['type'] == 'ruling'
        ? await rulingDialog(c, before, existing: entry.event)
        : await ballDialog(c, before, existing: entry.event);
    if (changed == null || !c.mounted) {
      return;
    }
    final original = cards(match);
    log[index] = {...changed, 'id': entry.event['id']};
    source['state'] = 'Live';
    final details = <String>[];
    try {
      final after = cards(source);
      require(
        after.length < 2 || after.first.finished,
        'The first innings must finish before the chase can continue',
      );
      for (final (i, card) in after.indexed) {
        for (final (j, ball) in card.history.indexed) {
          final old = original[i].history[j];
          if (old.striker != ball.striker) {
            details.add(
              '${ball.number} ${book.name(old.striker)} → ${book.name(ball.striker)}',
            );
          }
        }
        details.add(
          '${source['names'][i]} · ${card.score} (${overs(card.balls)})',
        );
      }
    } catch (e) {
      if (!await confirm(
        c,
        'Re-score from this delivery?',
        'Later entries depend on the previous outcome. $e\nKeep this correction and re-enter the rest of the innings${side == 0 && innings.length == 2 ? ' and chase' : ''}? The previous log is retained in revision history.',
        'Review change',
      )) {
        return;
      }
      log.removeRange(index + 1, log.length);
      innings.removeRange(side + 1, innings.length);
      details.add('Later deliveries will need to be re-entered.');
    }
    if (!c.mounted ||
        !await confirm(
          c,
          'Apply correction?',
          "${details.join('\n')}\nReview and confirm the result again after scoring.",
          'Apply correction',
        )) {
      return;
    }
    await save((b) {
      dayIn(b, day)['closed'] = false;
      final m = matchIn(b, day, id);
      rows(m['revisions']).add({
        'time': DateTime.now().toIso8601String(),
        'reason': 'Corrected delivery',
        'id': entry.event['id'],
        'previous': m['innings'],
      });
      m['innings'] = innings;
      m['state'] = 'Live';
    });
  }
}

Widget ballChips(Iterable<Entry> entries) => entries.isEmpty
    ? const Text('Waiting for the first delivery.')
    : Wrap(
        spacing: 6,
        runSpacing: 5,
        children: [
          for (final e in entries)
            Chip(
              backgroundColor: e.credit
                  ? const Color(0xffffe2cc)
                  : const Color(0xffdff3eb),
              label: Text(e.chip == '0' ? 'Dot' : e.chip),
            ),
        ],
      );

String anonymousOverFigures(Card card) {
  final over = card.bowlingOvers.lastOrNull;
  if (over == null || over.number != card.balls ~/ 6 + 1) {
    return '0/0 (0.0)';
  }
  return '${over.wickets}/${over.runs} (${overs(over.balls)})';
}
