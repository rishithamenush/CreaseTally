import 'cricket.dart';

/// Batting order and club identity are independent. Older custom team names
/// carry no role information until the scorer identifies their side.
int? ourTeamIndex(RowData match) {
  final stored = match['ourSide'];
  if (stored == 0 || stored == 1) {
    return stored as int;
  }
  final names = ids(match['names']).map((s) => s.trim().toLowerCase()).toList();
  final ours = names.indexOf('our team'),
      opposition = names.indexOf('opposition');
  if (ours >= 0) {
    return ours;
  }
  return opposition < 0 ? null : 1 - opposition;
}

class MatchSummary {
  MatchSummary(this.match) : innings = cards(match);
  final RowData match;
  final List<Card> innings;
  bool get decided => innings.length == 2 && innings.last.finished;
  bool get live => match['state'] == 'Live';
  String get status {
    if (match['state'] == 'Abandoned' || match['state'] == 'Paused') {
      return resultText(match, innings);
    }
    if (decided) {
      return resultText(match, innings);
    }
    if (innings.isEmpty) {
      return 'Ready to start';
    }
    return innings.last.finished ? 'Innings break' : 'In progress';
  }

  String get actionLabel {
    if (match['state'] == 'Paused') {
      return 'Open paused match';
    }
    if (!live) {
      return 'View result';
    }
    if (decided) {
      return 'Review result';
    }
    if (innings.isEmpty) {
      return 'Start scoring';
    }
    return innings.last.finished ? 'Start chase' : 'Add score';
  }

  String role(int i) {
    final ours = ourTeamIndex(match);
    return ours == null
        ? 'Side ${i + 1}'
        : ours == i
        ? 'Our team'
        : 'Opposition';
  }

  String name(int i) => ids(match['names'])[i];
  String scoreLine(int i) => i < innings.length
      ? '${innings[i].score} (${overs(innings[i].balls)} ov)'
      : 'Yet to bat';
}
