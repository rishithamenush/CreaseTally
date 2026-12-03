import 'package:flutter/material.dart' hide Card, Text;
import '../domain/cricket.dart';
import '../domain/match_summary.dart';
import 'ui.dart';

(String, Tone) matchState(RowData m) => switch (m['state']) {
  'Live' => ('LIVE', Tone.live),
  'Paused' => ('Paused', Tone.paused),
  'Abandoned' => ('No result', Tone.neutral),
  _ => ('Result', Tone.done),
};

/// Broadcast-style score panel at the top of the scorer.
class MatchScoreboard extends StatelessWidget {
  final MatchSummary summary;
  const MatchScoreboard(this.summary, {super.key});

  @override
  Widget build(BuildContext context) {
    final cards = summary.innings;
    final m = summary.match;
    final finished = !summary.live && m['state'] != 'Paused';
    final (state, tone) = matchState(m);
    final current = cards.isEmpty ? 0 : cards.length - 1;
    final chase = cards.length == 2 ? cards.last : null;
    final chasing =
        chase != null && summary.live && !chase.finished && !summary.decided;
    final status = chasing
        ? 'Need ${chase.target! - chase.total} from ${chase.limit * 6 - chase.balls} balls'
        : summary.status;

    Widget teamRow(int i, {required bool big}) {
      final card = i < cards.length ? cards[i] : null;
      final dim =
          finished && summary.winner != null && summary.winner != i ||
          !finished && i != current;
      final color = dim ? boardText : Colors.white;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                summary.name(i),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: big ? 16 : 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (card == null)
              Text('Yet to bat', style: numStyle(14, color: boardText))
            else ...[
              Text(card.score, style: numStyle(big ? 22 : 18, color: color)),
              const SizedBox(width: 6),
              Text(
                '(${overs(card.balls)})',
                style: numStyle(13, color: boardText, weight: FontWeight.w500),
              ),
            ],
          ],
        ),
      );
    }

    final focus = cards.isEmpty || finished ? null : cards[current];
    final rr = summary.runRate(current);
    final stats = <(String, String)>[
      if (rr != null) ('CRR', rr.toStringAsFixed(2)),
      if (focus?.target != null) ('Target', '${focus!.target}'),
      if (chasing && chase.limit * 6 > chase.balls)
        (
          'RRR',
          ((chase.target! - chase.total) * 6 / (chase.limit * 6 - chase.balls))
              .toStringAsFixed(2),
        ),
      if (focus != null && focus.target == null) ('Overs', '${focus.limit}'),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: board,
        borderRadius: BorderRadius.circular(14),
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
                  '${m['overs']} overs a side',
                  style: const TextStyle(color: boardText, fontSize: 12.5),
                ),
              ),
              if (focus != null)
                Text(
                  cards.length == 1 ? '1st innings' : '2nd innings',
                  style: const TextStyle(color: boardText, fontSize: 12.5),
                ),
            ],
          ),
          if (focus == null) ...[
            const SizedBox(height: 6),
            teamRow(0, big: true),
            teamRow(1, big: true),
          ] else ...[
            const SizedBox(height: 12),
            Text(
              summary.name(current),
              style: const TextStyle(
                color: boardText,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(focus.score, style: numStyle(40, color: Colors.white)),
                const SizedBox(width: 8),
                Text(
                  '(${overs(focus.balls)} ov)',
                  style: numStyle(
                    16,
                    color: boardText,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            if (stats.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 18,
                children: [
                  for (final (k, v) in stats)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$k ',
                            style: const TextStyle(color: boardText),
                          ),
                          TextSpan(
                            text: v,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      style: numStyle(13, weight: FontWeight.w500),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            const Divider(color: boardLine),
            const SizedBox(height: 2),
            teamRow(1 - current, big: false),
          ],
          const SizedBox(height: 10),
          Text(
            status,
            style: TextStyle(
              color: chasing || summary.decided ? lime : Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact match result card used in lists.
class MatchCard extends StatelessWidget {
  const MatchCard({
    required this.match,
    required this.index,
    required this.onTap,
    this.trailing,
    this.caption,
    this.note,
    super.key,
  });
  final RowData match;
  final int index;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? caption, note;

  @override
  Widget build(BuildContext context) {
    final summary = MatchSummary(match);
    final cards = summary.innings;
    final (state, tone) = matchState(match);
    final batting = summary.live && cards.isNotEmpty && !cards.last.finished
        ? cards.length - 1
        : null;
    final statusColor = switch (match['state']) {
      'Live' => brand,
      'Paused' => amber,
      'Abandoned' => muted,
      _ => four,
    };
    return Surface(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  caption ?? 'Game ${index + 1} · ${match['overs']} overs',
                  style: labelStyle,
                ),
              ),
              StatusPill(state, tone),
              if (trailing != null) trailing! else const SizedBox(width: 8),
            ],
          ),
          const SizedBox(height: 6),
          for (final i in [0, 1])
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            summary.name(i),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: summary.winner == i || batting == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color:
                                  summary.winner != null && summary.winner != i
                                  ? muted
                                  : ink,
                            ),
                          ),
                        ),
                        if (batting == i) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.sports_cricket,
                            size: 14,
                            color: brand,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (i < cards.length) ...[
                    Text(
                      cards[i].score,
                      style: numStyle(
                        15,
                        color: summary.winner != null && summary.winner != i
                            ? muted
                            : ink,
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 42,
                      child: Text(
                        '(${overs(cards[i].balls)})',
                        style: numStyle(
                          13,
                          color: muted,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ] else
                    const Text(
                      'Yet to bat',
                      style: TextStyle(color: faint, fontSize: 13),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              summary.status,
              style: TextStyle(
                color: statusColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Text(
                note!,
                style: const TextStyle(color: ink2, fontSize: 13),
              ),
            ),
          const SizedBox(height: 8),
          const Divider(),
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Text(
                  summary.actionLabel,
                  style: const TextStyle(
                    color: brand,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.chevron_right_rounded, color: brand),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
