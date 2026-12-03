import 'dart:math' as math;

import 'package:flutter/material.dart' hide Card, Text;
import 'package:flutter_svg/flutter_svg.dart';
import '../domain/cricket.dart';
import '../domain/match_summary.dart';
import '../domain/unnamed_opposition.dart';
import 'ui.dart';

/// Social post sizes, in output pixels.
enum PosterFormat {
  portrait('Portrait 4:5', Size(1080, 1350)),
  square('Square 1:1', Size(1080, 1080));

  const PosterFormat(this.label, this.size);
  final String label;
  final Size size;
}

class Performer {
  Performer(this.id, this.figure, this.detail, this.score);
  final String id, figure, detail;
  final num score;
}

List<Performer> topBatters(List<Card> cards) {
  final list = <Performer>[];
  for (final c in cards) {
    for (final e in c.batting.entries) {
      final b = e.value;
      if (!b.entered ||
          isUnnamedOpponent(e.key) ||
          b.balls == 0 && b.runs == 0) {
        continue;
      }
      list.add(
        Performer(
          e.key,
          '${b.runs}${b.out == null ? '*' : ''}',
          '${b.balls} balls${b.fours > 0 ? ' · ${b.fours}×4' : ''}${b.sixes > 0 ? ' · ${b.sixes}×6' : ''}',
          b.runs * 1000 - b.balls,
        ),
      );
    }
  }
  return list..sort((a, b) => b.score.compareTo(a.score));
}

List<Performer> topBowlers(List<Card> cards) {
  final list = <Performer>[];
  for (final c in cards) {
    for (final e in c.bowling.entries) {
      final b = e.value;
      if (b.deliveries == 0 || isUnnamedOpponent(e.key)) {
        continue;
      }
      list.add(
        Performer(
          e.key,
          '${b.wickets}/${b.runs}',
          '${overs(b.balls)} overs · Econ ${rate(6 * b.runs, b.balls)}',
          b.wickets * 1000 - b.runs,
        ),
      );
    }
  }
  return list..sort((a, b) => b.score.compareTo(a.score));
}

const _cream = Color(0xffF5F2DF), _coral = Color(0xffFF805E);

/// Team name for public posts. Matches created before the club name became
/// the default still carry the placeholder "Our team".
String posterTeamName(MatchSummary s, int i) {
  final name = s.name(i).trim();
  return s.role(i) == 'Our team' && name.toLowerCase() == 'our team'
      ? book.data['club'] as String
      : name;
}

/// Result line with the placeholder team name replaced.
String posterStatus(MatchSummary s) {
  var text = s.status;
  for (final i in [0, 1]) {
    final name = s.name(i).trim();
    final shown = posterTeamName(s, i);
    if (name != shown && text.startsWith(name)) {
      text = shown + text.substring(name.length);
    }
  }
  return text;
}

/// Match summary graphic sized for a Facebook feed post. Every measure is in
/// output pixels, so wrap it in a [FittedBox] to preview.
class MatchPoster extends StatelessWidget {
  const MatchPoster({
    required this.match,
    required this.day,
    required this.format,
    super.key,
  });
  final RowData match, day;
  final PosterFormat format;

  @override
  Widget build(BuildContext context) {
    final summary = MatchSummary(match);
    final cards = summary.innings;
    final square = format == PosterFormat.square;
    final state = match['state'] as String;
    final finished = state == 'Confirmed' || summary.decided;
    final (tag, tagBg, tagFg) = switch (state) {
      'Live' when !summary.decided => ('LIVE SCORE', live, Colors.white),
      'Paused' => ('PLAY PAUSED', amberTint, amber),
      'Abandoned' => ('NO RESULT', boardLine, Colors.white),
      _ => ('FULL TIME', lime, board),
    };
    final chase = cards.length == 2 ? cards.last : null;
    final headline = finished || state != 'Live'
        ? posterStatus(summary)
        : chase != null && !chase.finished
        ? '${posterTeamName(summary, 1)} need ${chase.target! - chase.total} from ${chase.limit * 6 - chase.balls} balls'
        : cards.isNotEmpty && cards.first.finished
        ? '${posterTeamName(summary, 1)} need ${cards.first.total + 1} to win'
        : '${posterTeamName(summary, 0)} batting · ${summary.status}';
    final rows = square ? 2 : 3;
    final batters = topBatters(cards).take(rows).toList(),
        bowlers = topBowlers(cards).take(rows).toList();

    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'Score Sans',
          fontFamilyFallback: scriptFallback,
          color: Colors.white,
          decoration: TextDecoration.none,
        ),
        child: SizedBox.fromSize(
          size: format.size,
          child: CustomPaint(
            painter: const _Pitch(),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Align(
                    alignment: const Alignment(0, .08),
                    child: Transform.rotate(
                      angle: -.12,
                      child: SvgPicture.asset(
                        'assets/art/creasetally-mark.svg',
                        width: format.size.width * .86,
                        height: format.size.width * .86,
                        excludeFromSemantics: true,
                        colorFilter: ColorFilter.mode(
                          Colors.white.withValues(alpha: .055),
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(68, square ? 56 : 72, 68, 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(day: day, tag: tag, tagBg: tagBg, tagFg: tagFg),
                      SizedBox(height: square ? 36 : 56),
                      for (final i in [0, 1]) ...[
                        if (i == 1) SizedBox(height: square ? 14 : 20),
                        _TeamRow(
                          summary: summary,
                          index: i,
                          compact: square,
                          batting:
                              state == 'Live' &&
                              !summary.decided &&
                              cards.isNotEmpty &&
                              cards.length - 1 == i &&
                              !cards.last.finished,
                        ),
                      ],
                      SizedBox(height: square ? 26 : 36),
                      _Headline(headline, finished: finished, compact: square),
                      const Spacer(),
                      if (batters.isNotEmpty || bowlers.isNotEmpty)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _Performers(
                                  'Top batting',
                                  const BatIcon(color: lime, size: 32),
                                  batters,
                                  rows,
                                  compact: square,
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _Performers(
                                  'Top bowling',
                                  const Icon(
                                    Icons.sports_baseball,
                                    color: lime,
                                    size: 30,
                                  ),
                                  bowlers,
                                  rows,
                                  compact: square,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const Spacer(),
                      _Footer(match: match, cards: cards),
                    ],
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

class _Header extends StatelessWidget {
  const _Header({
    required this.day,
    required this.tag,
    required this.tagBg,
    required this.tagFg,
  });
  final RowData day;
  final String tag;
  final Color tagBg, tagFg;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _cream.withValues(alpha: .9),
          borderRadius: BorderRadius.circular(24),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Image.asset(
            'assets/art/creasetally-logo.png',
            width: 88,
            height: 88,
            excludeFromSemantics: true,
          ),
        ),
      ),
      const SizedBox(width: 24),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              book.data['club'] as String,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 40,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${day['name']}  ·  ${dateLabel(day['date'])}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 26, color: boardText),
            ),
          ],
        ),
      ),
      const SizedBox(width: 20),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: tagBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          tag,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: tagFg,
            letterSpacing: 1.5,
          ),
        ),
      ),
    ],
  );
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    required this.summary,
    required this.index,
    required this.compact,
    required this.batting,
  });
  final MatchSummary summary;
  final int index;
  final bool compact, batting;

  @override
  Widget build(BuildContext context) {
    final cards = summary.innings;
    final card = index < cards.length ? cards[index] : null;
    final winner = summary.winner == index;
    final loser = summary.winner != null && !winner;
    final fg = loser ? Colors.white.withValues(alpha: .62) : Colors.white;
    return Container(
      padding: EdgeInsets.fromLTRB(
        36,
        compact ? 22 : 30,
        36,
        compact ? 22 : 30,
      ),
      decoration: BoxDecoration(
        color: winner
            ? Colors.white.withValues(alpha: .1)
            : Colors.white.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: winner ? lime.withValues(alpha: .9) : boardLine,
          width: winner ? 3 : 2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        posterTeamName(summary, index),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 46 : 52,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.6,
                          color: fg,
                        ),
                      ),
                    ),
                    if (winner) ...[
                      const SizedBox(width: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: lime,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'WON',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: board,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ],
                    if (batting) ...[
                      const SizedBox(width: 16),
                      const BatIcon(color: lime, size: 38),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    index == 0 ? '1st innings' : '2nd innings',
                    if (card != null && card.balls > 0)
                      'Run rate ${rate(6 * card.total, card.balls)}',
                  ].join('  ·  '),
                  style: TextStyle(
                    fontSize: 24,
                    color: loser ? boardText.withValues(alpha: .8) : boardText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          if (card == null)
            Text('Yet to bat', style: TextStyle(fontSize: 34, color: fg))
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  card.score,
                  style: numStyle(
                    compact ? 84 : 100,
                    color: fg,
                  ).copyWith(letterSpacing: -2, height: 1),
                ),
                const SizedBox(height: 6),
                Text(
                  '${overs(card.balls)} / ${card.limit} overs',
                  style: numStyle(
                    24,
                    color: boardText,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline(this.text, {required this.finished, required this.compact});
  final String text;
  final bool finished, compact;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 36, vertical: compact ? 22 : 28),
    decoration: BoxDecoration(
      color: finished ? lime : Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      children: [
        Icon(
          finished ? Icons.emoji_events_rounded : Icons.timer_outlined,
          color: board,
          size: compact ? 44 : 52,
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 38 : 44,
              height: 1.15,
              fontWeight: FontWeight.w700,
              color: board,
              letterSpacing: -.4,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Performers extends StatelessWidget {
  const _Performers(
    this.title,
    this.icon,
    this.people,
    this.rows, {
    required this.compact,
  });
  final String title;
  final Widget icon;
  final List<Performer> people;
  final int rows;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(28, compact ? 22 : 28, 28, compact ? 12 : 18),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .045),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: boardLine, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            icon,
            const SizedBox(width: 12),
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w700,
                color: lime,
                letterSpacing: 1.6,
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 10 : 16),
        if (people.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'No figures yet',
              style: TextStyle(
                fontSize: 26,
                color: boardText.withValues(alpha: .8),
              ),
            ),
          ),
        for (final (i, p) in people.indexed) ...[
          if (i > 0) const Divider(color: boardLine, height: 2, thickness: 2),
          Padding(
            padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
            child: Row(
              children: [
                _avatar(p.id, compact ? 62 : 70),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _short(book.name(p.id)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 27,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 20, color: boardText),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  p.figure,
                  style: numStyle(
                    i == 0 ? 46 : 40,
                    color: i == 0 ? lime : Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// "Avishka Jayasuriya" → "A. Jayasuriya" when a name is long.
String _short(String name) {
  final parts = name.split(' ');
  if (name.length <= 15 || parts.length < 2) {
    return name;
  }
  return '${parts.first.characters.first}. ${parts.sublist(1).join(' ')}';
}

Widget _avatar(String id, double size) {
  final p = book.players.where((p) => p['id'] == id).firstOrNull;
  return Container(
    padding: const EdgeInsets.all(3),
    decoration: const BoxDecoration(color: _cream, shape: BoxShape.circle),
    child: p == null
        ? InitialsAvatar(book.name(id), size: size)
        : PlayerAvatar(
            slot: p['avatarSlot'] ?? 0,
            photo: p['photo'],
            size: size,
          ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer({required this.match, required this.cards});
  final RowData match;
  final List<Card> cards;
  @override
  Widget build(BuildContext context) {
    final extras = cards.fold<int>(
      0,
      (n, c) => n + c.extras.values.fold<int>(0, (a, b) => a + b),
    );
    final boundaries = cards.fold<int>(
      0,
      (n, c) =>
          n + c.batting.values.fold<int>(0, (a, b) => a + b.fours + b.sixes),
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            '${match['overs']}-over match  ·  ${plural(boundaries, 'boundary', 'boundaries')}  ·  ${plural(extras, 'extra')}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 22, color: boardText),
          ),
        ),
        const SizedBox(width: 16),
        const Text(
          'Scored with ',
          style: TextStyle(fontSize: 22, color: boardText),
        ),
        const Text(
          'CreaseTally',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _cream,
          ),
        ),
      ],
    );
  }
}

/// Night-sky turf: mown stripes, a fielding circle and a seam-up ball.
class _Pitch extends CustomPainter {
  const _Pitch();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff0C2327), board, Color(0xff123A38)],
          stops: [0, .55, 1],
        ).createShader(rect),
    );

    // Mown stripes.
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-math.pi / 9);
    final stripe = Paint()..color = Colors.white.withValues(alpha: .022);
    final reach = size.longestSide;
    for (var x = -reach; x < reach; x += 180) {
      canvas.drawRect(Rect.fromLTWH(x, -reach, 90, reach * 2), stripe);
    }
    canvas.restore();

    // Fielding circle and inner ring, bottom right.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = lime.withValues(alpha: .09);
    final centre = Offset(size.width * .92, size.height * 1.02);
    canvas.drawCircle(centre, size.width * .62, ring);
    canvas.drawCircle(
      centre,
      size.width * .4,
      ring..color = lime.withValues(alpha: .06),
    );

    // Lime glow behind the header.
    canvas.drawCircle(
      Offset(size.width * .15, -40),
      size.width * .5,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xff1E5A52).withValues(alpha: .55),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * .15, -40),
                radius: size.width * .5,
              ),
            ),
    );

    // Ball, half off the right edge.
    final ball = Offset(size.width - 14, 10);
    const r = 64.0;
    canvas.drawCircle(ball, r, Paint()..color = _coral.withValues(alpha: .92));
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = _cream.withValues(alpha: .85);
    final arc = Rect.fromCircle(
      center: ball.translate(-r * 1.25, 0),
      radius: r,
    );
    canvas.drawArc(arc, -.62, 1.24, false, seam);
    final dash = Paint()
      ..strokeWidth = 3
      ..color = _cream.withValues(alpha: .7);
    for (var a = -.5; a <= .5; a += .14) {
      final p = arc.center + Offset(math.cos(a), math.sin(a)) * r;
      final n = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(p - n * 8, p - n * 16, dash);
    }
  }

  @override
  bool shouldRepaint(_Pitch oldDelegate) => false;
}
