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
          title: Text(cancel ? 'Cancel this match?' : 'Pause play'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                choices(
                  'Reason',
                  reason,
                  options,
                  (value) => set(() => reason = value),
                ),
                if (reason == 'Other')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      initialValue: detail,
                      decoration: const InputDecoration(
                        labelText: 'Reason for stopping',
                      ),
                      onChanged: (v) => set(() => detail = v),
                    ),
                  ),
                Text(
                  cancel
                      ? 'This ends the match with no result. Player figures stay in the scorecard and match history. Recorded play counts toward matchday totals. Career totals use confirmed matches.'
                      : 'The score, batting ends and bowler are saved so play can resume here.',
                  style: const TextStyle(color: muted, fontSize: 14),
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
              style: cancel
                  ? FilledButton.styleFrom(backgroundColor: out)
                  : null,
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
          title: Text(side == 0 ? 'Opening players' : 'Start the chase'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isUnnamedOpponent(bat.first) &&
                    isUnnamedOpponent(bowl.first))
                  const Text('Opposition batters are numbered automatically.'),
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

  Future<void> identifyTeam(BuildContext c, MatchSummary summary) async {
    final side = await showScoreSheet<int>(
      context: c,
      builder: (ctx) => ScoreSheet(
        actions: const [],
        title: const Text('Which is our team?'),
        content: Group([
          for (final i in [0, 1])
            row(
              summary.name(i),
              '',
              Icons.shield_outlined,
              () => Navigator.pop(ctx, i),
            ),
        ]),
      ),
    );
    if (side != null) {
      await update((m) => m['ourSide'] = side);
    }
  }

  Future<void> extra(BuildContext c, Card card, String label) async {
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
    final open = (live || m['state'] == 'Paused') && !summary.decided;
    final menu = <(String, String)>[
      if (canEnter) ('ruling', 'Umpire ruling'),
      if (ourTeamIndex(m) == null) ('team', 'Identify our team'),
      if (live && open) ('pause', 'Pause play'),
      if (open) ('cancel', 'Cancel match'),
    ];
    final list = <Widget>[
      const SizedBox(height: 4),
      MatchScoreboard(summary),
      const SizedBox(height: 10),
      if (m['state'] == 'Paused')
        Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Play is paused. The score, ends and bowler are saved.',
                style: TextStyle(color: ink2),
              ),
              const SizedBox(height: 12),
              action(
                'Resume scoring',
                Icons.play_arrow_rounded,
                () => update(resumePlay),
              ),
            ],
          ),
        ),
      if (m['state'] == 'Abandoned')
        const Surface(
          child: Text(
            'Recorded play counts toward matchday totals. Career totals use confirmed matches.',
            style: TextStyle(color: muted),
          ),
        ),
      if (card == null && live)
        Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Ready to start', style: titleStyle(16)),
              const SizedBox(height: 4),
              Text(
                '${summary.name(0)} bat first. Pick the openers and the first bowler.',
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 14),
              action(
                'Choose opening players',
                Icons.sports_cricket,
                () => openInnings(c, 0),
              ),
            ],
          ),
        ),
      if (card != null && live && !card.finished) ...[
        _Crease(card),
        _ThisOver(card),
        if (card.facing.isEmpty || card.other.isEmpty)
          _PickPlayer(
            title: 'Select next batter',
            ids: card.batting.keys
                .where((id) => !card.batting[id]!.entered)
                .toList(),
            detail: (_) => 'Yet to bat',
            onPick: (id) =>
                append({'id': uid(), 'type': 'batter', 'player': id}),
          ),
        if (card.bowler.isEmpty)
          _PickPlayer(
            title: 'Select next bowler',
            ids: card.eligibleNextBowlers.toList(),
            detail: (id) {
              final b = card.bowling[id]!;
              return b.deliveries == 0
                  ? 'Yet to bowl'
                  : '${overs(b.balls)} ov · ${b.wickets}/${b.runs}';
            },
            onPick: (id) =>
                append({'id': uid(), 'type': 'bowler', 'player': id}),
          ),
      ],
      if (card != null && live && card.finished)
        Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                side == 0 ? 'Innings break' : 'Innings complete',
                style: titleStyle(16),
              ),
              const SizedBox(height: 4),
              Text(
                side == 0
                    ? '${summary.name(1)} need ${card.total + 1} to win from ${card.limit} overs.'
                    : '${summary.status}. Confirm to add this match to player and day totals.',
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 14),
              if (side == 0)
                action(
                  'Start chase · Target ${card.total + 1}',
                  Icons.arrow_forward_rounded,
                  () => openInnings(c, 1),
                )
              else
                action(
                  'Confirm result',
                  Icons.check_rounded,
                  () => update((m) => m['state'] = 'Confirmed'),
                ),
            ],
          ),
        ),
      if (live && card != null && card.history.isNotEmpty && !canEnter)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => undo(c, card),
            icon: const Icon(Icons.undo_rounded, size: 19),
            label: const Text('Undo last delivery'),
          ),
        ),
      if (cs.isNotEmpty) heading('Scorecard'),
      for (final (i, innings) in cs.indexed) ...[
        _InningsHeader(
          name: '${m['names'][i]}',
          card: innings,
          label: i == 0 ? '1st innings' : '2nd innings',
        ),
        ...inningsWidgets(
          c,
          innings,
          byOver:
              ourTeamIndex(m) == i ||
              isUnnamedOpponent(innings.bowling.keys.first),
          ended: innings.finished || m['state'] == 'Abandoned',
        ),
        Surface(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            title: Text(
              'Ball by ball · ${innings.history.length}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            childrenPadding: const EdgeInsets.only(bottom: 6),
            children: [
              for (final e in innings.history.reversed)
                ListTile(
                  dense: true,
                  leading: SizedBox(
                    width: 74,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 34,
                          child: Text(e.number, style: numStyle(13)),
                        ),
                        BallDot(e.chip, size: 30),
                      ],
                    ),
                  ),
                  title: Text(
                    '${book.name(e.bowler)} to ${book.name(e.striker)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${e.total}/${e.wickets} · Bowler +${e.charge}${e.credit ? ' · Wicket credited' : ''}${e.event['fielder'] == null ? '' : ' · Fielder: ${book.name(e.event['fielder'])}'}',
                  ),
                  trailing: m['state'] == 'Abandoned' || m['state'] == 'Paused'
                      ? null
                      : IconButton(
                          tooltip: 'Correct delivery',
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () => correct(c, i, e),
                        ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${m['names'][0]} v ${m['names'][1]}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              live ? 'Match scorer' : 'Match scorecard',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: muted,
              ),
            ),
          ],
        ),
        actions: [
          if (cs.isNotEmpty)
            IconButton(
              tooltip: 'Share scorecard',
              onPressed: () => Share.share(scoreText(m, cs)),
              icon: const Icon(Icons.ios_share_rounded, size: 21),
            ),
          if (menu.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Match options',
              onSelected: (v) => switch (v) {
                'ruling' => extra(c, card!, 'Umpire ruling'),
                'team' => identifyTeam(c, summary),
                _ => stoppage(c, cancel: v == 'cancel'),
              },
              itemBuilder: (_) => [
                for (final (value, label) in menu)
                  PopupMenuItem(value: value, child: Text(label)),
              ],
            ),
        ],
      ),
      body: SafeArea(
        bottom: !canEnter,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              key: ValueKey(
                '${cs.length}/${card?.finished}/${card?.bowler.isEmpty}/${card?.facing.isEmpty}/${card?.other.isEmpty}/$live',
              ),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: list,
            ),
          ),
        ),
      ),
      bottomNavigationBar: canEnter
          ? bottomBar(
              _Keypad(
                onRuns: (n) =>
                    append(delivery(runs: n, boundary: n == 4 || n == 6)),
                onExtra: (label) => extra(c, card, label),
                onUndo: card.history.isEmpty ? null : () => undo(c, card),
              ),
            )
          : null,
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

/// Batters at the crease and the current bowler, laid out like a live
/// scorecard: name on the left, figures in fixed columns on the right.
class _Crease extends StatelessWidget {
  const _Crease(this.card);
  final Card card;

  @override
  Widget build(BuildContext context) {
    Widget header(String first, List<String> cols) => Container(
      color: canvas,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              first,
              style: labelStyle.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          for (final (i, col) in cols.indexed)
            SizedBox(
              width: i == cols.length - 1 ? 52 : 32,
              child: Text(
                col,
                textAlign: TextAlign.right,
                style: labelStyle.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );

    Widget line({
      required Key key,
      required Widget avatar,
      required String name,
      required bool strong,
      required List<String> values,
      Widget? marker,
    }) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                      color: ink,
                    ),
                  ),
                ),
                if (marker != null) ...[const SizedBox(width: 6), marker],
              ],
            ),
          ),
          for (final (i, v) in values.indexed)
            SizedBox(
              width: i == values.length - 1 ? 52 : 32,
              child: Text(
                v,
                textAlign: TextAlign.right,
                style: numStyle(
                  i == 0 ? 15 : 14,
                  color: i == 0 ? ink : ink2,
                  weight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );

    Widget avatar(String id) {
      final p = book.players.where((p) => p['id'] == id).firstOrNull;
      return p == null
          ? InitialsAvatar(id.isEmpty ? '' : book.name(id), size: 30)
          : PlayerAvatar(
              slot: p['avatarSlot'] ?? 0,
              photo: p['photo'],
              size: 30,
            );
    }

    final unnamedAttack = isUnnamedOpponent(card.bowler);
    final bowl = card.bowler.isEmpty || unnamedAttack
        ? null
        : card.bowling[card.bowler]!;
    final over = card.bowlingOvers.lastOrNull;
    final anon =
        unnamedAttack && over != null && over.number == card.balls ~/ 6 + 1
        ? over
        : null;

    return Surface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header('Batter', ['R', 'B', '4s', '6s', 'SR']),
          for (final (role, id) in [
            ('facing', card.facing),
            ('other', card.other),
          ])
            if (id.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                child: Text(
                  role == 'facing'
                      ? 'Awaiting batter on strike'
                      : 'Awaiting batter',
                  style: const TextStyle(color: faint),
                ),
              )
            else
              line(
                key: ValueKey('$role:$id'),
                avatar: avatar(id),
                name: book.name(id),
                strong: role == 'facing',
                marker: role == 'facing'
                    ? const Icon(Icons.sports_cricket, size: 15, color: brand)
                    : null,
                values: [
                  '${card.batting[id]!.runs}',
                  '${card.batting[id]!.balls}',
                  '${card.batting[id]!.fours}',
                  '${card.batting[id]!.sixes}',
                  rate(
                    100 * card.batting[id]!.runs,
                    card.batting[id]!.balls,
                  ).replaceAll('—', '0.00'),
                ],
              ),
          header('Bowler', ['O', 'M', 'R', 'W', 'Econ']),
          if (card.bowler.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Text(
                'Select the next bowler',
                style: TextStyle(color: faint),
              ),
            )
          else
            line(
              key: const ValueKey('bowler'),
              avatar: unnamedAttack
                  ? InitialsAvatar('Bowler ${card.balls ~/ 6 + 1}', size: 30)
                  : avatar(card.bowler),
              name: unnamedAttack
                  ? 'Bowler ${card.balls ~/ 6 + 1}'
                  : book.name(card.bowler),
              strong: true,
              values: bowl != null
                  ? [
                      overs(bowl.balls),
                      '${bowl.maidens}',
                      '${bowl.runs}',
                      '${bowl.wickets}',
                      rate(6 * bowl.runs, bowl.balls),
                    ]
                  : [
                      overs(anon?.balls ?? 0),
                      '${anon?.maidens ?? 0}',
                      '${anon?.runs ?? 0}',
                      '${anon?.wickets ?? 0}',
                      rate(6 * (anon?.runs ?? 0), anon?.balls ?? 0),
                    ],
            ),
        ],
      ),
    );
  }
}

class _ThisOver extends StatelessWidget {
  const _ThisOver(this.card);
  final Card card;
  @override
  Widget build(BuildContext context) {
    final completed = card.bowler.isEmpty;
    final number = completed ? card.balls ~/ 6 - 1 : card.balls ~/ 6;
    final balls = card.history.where((e) => e.over == number).toList();
    final runs = balls.fold<int>(0, (n, e) => n + e.charge);
    return Surface(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  completed ? 'Completed over' : 'This over',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
              Text(
                'Over ${number + 1} · ${plural(runs, 'run')}',
                style: labelStyle,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (balls.isEmpty)
            const Text(
              'Waiting for the first delivery.',
              style: TextStyle(color: faint),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final e in balls) BallDot(e.chip, size: 34)],
            ),
        ],
      ),
    );
  }
}

class _PickPlayer extends StatelessWidget {
  const _PickPlayer({
    required this.title,
    required this.ids,
    required this.detail,
    required this.onPick,
  });
  final String title;
  final List<String> ids;
  final String Function(String) detail;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      heading(title),
      Group([
        for (final id in ids)
          row(
            book.name(id),
            detail(id),
            Icons.person_outline,
            () => onPick(id),
            leading: Builder(
              builder: (_) {
                final p = book.players.where((p) => p['id'] == id).firstOrNull;
                return p == null
                    ? InitialsAvatar(book.name(id))
                    : PlayerAvatar(
                        slot: p['avatarSlot'] ?? 0,
                        photo: p['photo'],
                        size: 36,
                      );
              },
            ),
          ),
      ]),
    ],
  );
}

class _InningsHeader extends StatelessWidget {
  const _InningsHeader({
    required this.name,
    required this.card,
    required this.label,
  });
  final String name, label;
  final Card card;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: name, style: titleStyle(16)),
                TextSpan(text: '  $label', style: labelStyle),
              ],
            ),
          ),
        ),
        Text(card.score, style: numStyle(17)),
        const SizedBox(width: 6),
        Text(
          '(${overs(card.balls)} ov)',
          style: numStyle(13, color: muted, weight: FontWeight.w500),
        ),
      ],
    ),
  );
}

/// Scoring pad. Run keys sit in the top rows, everything that needs more
/// detail opens a sheet.
class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onRuns,
    required this.onExtra,
    required this.onUndo,
  });
  final ValueChanged<int> onRuns;
  final ValueChanged<String> onExtra;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    Widget key(
      String label,
      VoidCallback? onTap, {
      Color bg = canvas,
      Color fg = ink,
      double size = 22,
      IconData? icon,
      String? caption,
    }) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: canvas,
            disabledForegroundColor: faint,
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) Icon(icon, size: 18),
              Text(
                label,
                maxLines: 1,
                style: size > 18
                    ? numStyle(size, color: onTap == null ? faint : fg)
                    : TextStyle(
                        fontSize: size,
                        fontWeight: FontWeight.w600,
                        color: onTap == null ? faint : fg,
                      ),
              ),
              if (caption != null)
                Text(
                  caption,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: fg.withValues(alpha: .7),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    Widget run(int n) => key(
      '$n',
      () => onRuns(n),
      bg: n == 4
          ? const Color(0xffE6EEFC)
          : n == 6
          ? const Color(0xffEEE8FB)
          : canvas,
      fg: n == 4
          ? four
          : n == 6
          ? six
          : ink,
      caption: switch (n) {
        0 => 'dot',
        4 => 'four',
        6 => 'six',
        _ => null,
      },
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final n in [0, 1, 2, 3]) run(n),
          ],
        ),
        Row(
          children: [
            run(4),
            run(6),
            key(
              'Wide',
              () => onExtra('Wide'),
              bg: amberTint,
              fg: amber,
              size: 15,
            ),
            key(
              'No-ball',
              () => onExtra('No-ball'),
              bg: amberTint,
              fg: amber,
              size: 15,
            ),
          ],
        ),
        Row(
          children: [
            key(
              'Extras',
              () => onExtra('Extras'),
              size: 15,
              caption: 'bye · leg-bye',
            ),
            key(
              'Wicket',
              () => onExtra('Wicket'),
              bg: out,
              fg: Colors.white,
              size: 15,
            ),
            key(
              'More',
              () => onExtra('More'),
              size: 15,
              caption: 'all options',
            ),
            key('Undo', onUndo, size: 15, icon: Icons.undo_rounded),
          ],
        ),
      ],
    );
  }
}

String anonymousOverFigures(Card card) {
  final over = card.bowlingOvers.lastOrNull;
  if (over == null || over.number != card.balls ~/ 6 + 1) {
    return '0/0 (0.0)';
  }
  return '${over.wickets}/${over.runs} (${overs(over.balls)})';
}
