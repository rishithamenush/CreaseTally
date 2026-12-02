import 'package:flutter/material.dart';
import '../domain/match_summary.dart';
import 'ui.dart';

class MatchScoreboard extends StatelessWidget {
  final MatchSummary summary;
  const MatchScoreboard(this.summary, {super.key});
  @override
  Widget build(BuildContext context) {
    final cards = summary.innings;
    final chase = cards.length == 2 ? cards.last : null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: green,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          kicker(
            summary.decided || summary.match['state'] == 'Abandoned'
                ? 'Match result'
                : 'Match score',
            color: lime,
          ),
          for (final i in [0, 1])
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      summary.name(i).toLowerCase() ==
                              summary.role(i).toLowerCase()
                          ? summary.role(i)
                          : '${summary.role(i)} · ${summary.name(i)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    summary.scoreLine(i),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          if (chase != null && summary.live && !chase.finished ||
              summary.decided ||
              !summary.live) ...[
            const Divider(color: Colors.white24),
            Text(
              summary.decided || !summary.live
                  ? summary.status
                  : 'Need ${chase!.target! - chase.total} from ${chase.limit * 6 - chase.balls} balls · Target ${chase.target}',
              style: const TextStyle(color: lime, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
    );
  }
}
