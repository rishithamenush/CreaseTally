import 'unnamed_opposition.dart';

// The scorecard is a projection of the opening selections and delivery log.
typedef RowData = Map<String, dynamic>;
List<RowData> rows(dynamic list) => (list as List).cast<RowData>();
List<String> ids(dynamic list) => (list as List).cast<String>();
String overs(int balls) => '${balls ~/ 6}.${balls % 6}';
String rate(int n, int d) => d == 0 ? '—' : (n / d).toStringAsFixed(2);
String uid() => '${DateTime.now().microsecondsSinceEpoch}-${_counter++}';
int _counter = 0;

class Bat {
  int runs = 0, balls = 0, fours = 0, sixes = 0;
  bool entered = false;
  String? out;
}

class Bowl {
  int balls = 0,
      runs = 0,
      wickets = 0,
      maidens = 0,
      wides = 0,
      wideRuns = 0,
      noBalls = 0,
      penalties = 0,
      deliveries = 0;
}

const kinds = ['Bat', 'Wide', 'No-ball', 'Bye', 'Leg-bye'];
List<String> dismissals(String kind) => switch (kind) {
  'No-ball' => ['Run out'],
  'Wide' => ['Stumped', 'Hit wicket', 'Run out'],
  'Bye' || 'Leg-bye' => ['Run out'],
  _ => ['Bowled', 'Caught', 'LBW', 'Stumped', 'Hit wicket', 'Run out'],
};
RowData delivery({
  int runs = 0,
  String kind = 'Bat',
  String source = 'Bat',
  bool boundary = false,
  bool contact = false,
  String? wicket,
  String? dismissed,
  bool survivorFacing = true,
  String? fielder,
}) => {
  'id': uid(),
  'kind': kind,
  'runs': runs,
  'source': source,
  'boundary': boundary,
  'contact': contact,
  'wicket': wicket,
  'dismissed': dismissed,
  'survivorFacing': survivorFacing,
  'fielder': fielder,
};

class BowlingOver {
  BowlingOver(this.number, this.bowler);
  final int number;
  final String bowler;
  int balls = 0, runs = 0, wickets = 0;
  int get maidens => balls == 6 && runs == 0 ? 1 : 0;
}

class Entry {
  final RowData event;
  final String striker, bowler, number, chip;
  final int total, wickets, charge, over;
  final bool credit;
  Entry(
    this.event,
    this.striker,
    this.bowler,
    this.number,
    this.chip,
    this.total,
    this.wickets,
    this.charge,
    this.over,
    this.credit,
  );
}

class Card {
  final Map<String, Bat> batting;
  final Map<String, Bowl> bowling;
  final Map<String, int> extras = {
    'Wide': 0,
    'No-ball': 0,
    'Bye': 0,
    'Leg-bye': 0,
    'Penalty': 0,
  };
  final List<Entry> history = [];
  final List<BowlingOver> bowlingOvers = [];
  Iterable<String> get eligibleNextBowlers =>
      bowling.keys.where((id) => id != previousBowler);
  final int limit;
  final int? target;
  int total = 0, balls = 0, wickets = 0, overCharge = 0;
  String facing, other, bowler, previousBowler = '';
  bool get finished =>
      (target != null && total >= target!) ||
      balls >= limit * 6 ||
      wickets >= batting.length - 1;
  String get score => '$total/$wickets';
  Card(
    List<String> bat,
    List<String> bowl,
    this.limit,
    this.target,
    this.facing,
    this.other,
    this.bowler,
  ) : batting = {for (final id in bat) id: Bat()},
      bowling = {for (final id in bowl) id: Bowl()} {
    require(
      facing != other &&
          batting.containsKey(facing) &&
          batting.containsKey(other) &&
          bowling.containsKey(bowler),
      'Invalid opening players',
    );
    batting[facing]!.entered = batting[other]!.entered = true;
  }
  void swap() {
    final tmp = facing;
    facing = other;
    other = tmp;
  }

  void apply(RowData e) {
    require(!finished, 'Innings has ended');
    if (e['type'] == 'bowler') {
      final id = e['player'] as String;
      require(
        bowler.isEmpty && eligibleNextBowlers.contains(id),
        'Choose a different bowler',
      );
      bowler = id;
      return;
    }
    if (e['type'] == 'batter') {
      final id = e['player'] as String;
      require(
        (facing.isEmpty || other.isEmpty) && batting[id]?.entered == false,
        'Choose an available batter',
      );
      batting[id]!.entered = true;
      if (facing.isEmpty) {
        facing = id;
      } else {
        other = id;
      }
      return;
    }
    require(
      facing.isNotEmpty && other.isNotEmpty && bowler.isNotEmpty,
      'Select the next player first',
    );
    if (e['type'] == 'ruling') {
      final batRuns = e['batRuns'] as int,
          extra = e['extra'] as int,
          charged = e['charged'] as int;
      final legal = e['legal'] as bool,
          faced = e['faced'] as bool,
          cross = e['cross'] as bool;
      final reason = e['reason'] as String, out = e['dismissed'] as String?;
      require(
        reason.trim().isNotEmpty &&
            batRuns >= 0 &&
            extra >= 0 &&
            charged >= 0 &&
            charged <= batRuns + extra,
        'Invalid umpire ruling',
      );
      require(
        out == null || out == facing || out == other,
        'Invalid dismissed player',
      );
      final striker = facing,
          current = bowler,
          over = balls ~/ 6,
          number = '$over.${balls % 6 + 1}';
      final bat = batting[facing]!, bowl = bowling[bowler]!;
      bat.runs += batRuns;
      if (faced) {
        bat.balls++;
      }
      total += batRuns + extra;
      extras['Penalty'] = extras['Penalty']! + extra;
      bowl.deliveries++;
      bowl.runs += charged;
      overCharge += charged;
      final credit = out != null && e['credit'] == true;
      if (out != null) {
        wickets++;
        batting[out]!.out = reason;
        if (credit) {
          bowl.wickets++;
        }
        if (out == facing) {
          facing = '';
        } else {
          other = '';
        }
      }
      if (cross) {
        swap();
      }
      if (legal) {
        balls++;
        bowl.balls++;
      }
      history.add(
        Entry(
          e,
          striker,
          current,
          number,
          'Ruling · $reason',
          total,
          wickets,
          charged,
          over,
          credit,
        ),
      );
      finishBall(legal, bowl);
      return;
    }
    final kind = e['kind'] as String,
        n = e['runs'] as int,
        source = e['source'] as String;
    final wide = kind == 'Wide',
        nb = kind == 'No-ball',
        boundary = e['boundary'] == true;
    final batRuns = kind == 'Bat' || (nb && source == 'Bat') ? n : 0;
    final legal = !wide && !nb, penalty = legal ? 0 : 1;
    final wicket = e['wicket'] as String?, out = e['dismissed'] as String?;
    require(
      kinds.contains(kind) &&
          n >= 0 &&
          (!nb || ['Bat', 'Bye', 'Leg-bye'].contains(source)),
      'Invalid delivery',
    );
    require(
      e['fielder'] == null || bowling.containsKey(e['fielder']),
      'Invalid fielder',
    );
    require(!boundary || n == 4 || (batRuns == 6), 'Invalid boundary');
    require(
      wicket == null ||
          (dismissals(kind).contains(wicket) &&
              (out == facing || (wicket == 'Run out' && out == other)) &&
              !boundary &&
              (wicket == 'Run out' || n == 0)),
      'Invalid dismissal',
    );
    final striker = facing,
        currentBowler = bowler,
        over = balls ~/ 6,
        number = '$over.${balls % 6 + 1}';
    final bat = batting[facing]!, bowl = bowling[bowler]!;
    bat.runs += batRuns;
    if (legal || (nb && (batRuns > 0 || e['contact'] == true))) {
      bat.balls++;
    }
    if (boundary && batRuns == 4) {
      bat.fours++;
    }
    if (boundary && batRuns == 6) {
      bat.sixes++;
    }
    total += penalty + n;
    if (wide) {
      extras['Wide'] = extras['Wide']! + 1 + n;
      bowl.wides++;
      bowl.wideRuns += 1 + n;
    }
    if (nb) {
      extras['No-ball'] = extras['No-ball']! + 1;
      bowl.noBalls++;
      bowl.penalties++;
    }
    final extraKind = nb ? source : kind;
    if (extraKind == 'Bye' || extraKind == 'Leg-bye') {
      extras[extraKind] = extras[extraKind]! + n;
    }
    final charge = batRuns + penalty + (wide ? n : 0);
    bowl.deliveries++;
    bowl.runs += charge;
    overCharge += charge;
    if (legal) {
      balls++;
      bowl.balls++;
    }
    if (!boundary && n.isOdd) {
      swap();
    }
    if (wicket != null) {
      wickets++;
      batting[out]!.out = wicket;
      if (wicket != 'Run out') {
        bowl.wickets++;
      }
      if (wicket == 'Run out') {
        final survivor = out == facing ? other : facing;
        facing = e['survivorFacing'] == true ? survivor : '';
        other = facing.isEmpty ? survivor : '';
      } else {
        facing = '';
      }
    }
    final symbol = switch (kind) {
      'Wide' => 'Wd',
      'No-ball' => 'Nb',
      'Bye' => 'B',
      'Leg-bye' => 'Lb',
      _ => '',
    };
    final chip = [
      if (symbol.isNotEmpty) symbol,
      if (n > 0 || symbol.isEmpty && wicket == null) n.toString(),
      if (wicket != null) 'W',
    ].join('+');
    history.add(
      Entry(
        e,
        striker,
        currentBowler,
        number,
        chip,
        total,
        wickets,
        charge,
        over,
        wicket != null && wicket != 'Run out',
      ),
    );
    finishBall(legal, bowl);
  }

  void finishBall(bool legal, Bowl bowl) {
    final entry = history.last;
    if (bowlingOvers.length == entry.over) {
      bowlingOvers.add(BowlingOver(entry.over + 1, entry.bowler));
    }
    final over = bowlingOvers.last;
    over.runs += entry.charge;
    if (legal) {
      over.balls++;
    }
    if (entry.credit) {
      over.wickets++;
    }

    if (legal && balls % 6 == 0) {
      if (overCharge == 0) {
        bowl.maidens++;
      }
      overCharge = 0;
      swap();
      previousBowler = bowler;
      if (!isUnnamedOpponent(bowler)) {
        bowler = '';
      }
    }
    if (!finished &&
        (facing.isEmpty || other.isEmpty) &&
        isUnnamedOpponent(batting.keys.first)) {
      final next = batting.keys.firstWhere((id) => !batting[id]!.entered);
      batting[next]!.entered = true;
      if (facing.isEmpty) {
        facing = next;
      } else {
        other = next;
      }
    }
  }
}

void require(bool test, String message) {
  if (!test) {
    throw FormatException(message);
  }
}

List<String> bowlingLineup(RowData match, int battingSide) =>
    match['unnamedOpposition'] == true && battingSide == match['ourSide']
    ? [oppositionAttack(match['id'])]
    : ids(match['sides'][1 - battingSide]);

// Scorecards of saved matches, kept with the match map itself. Saved data is
// never edited in place (every change works on a copy), so a saved match's
// cards stay valid for as long as the map lives, and drawing a screen no
// longer replays every delivery of the season.
final _sealed = Expando<bool>('sealed');
final _cards = Expando<List<Card>>('cards');

/// Marks the matches of a saved scorebook so their [cards] are kept.
void sealMatches(RowData book) {
  for (final d in rows(book['days'])) {
    for (final m in rows(d['matches'])) {
      _sealed[m] = true;
    }
  }
}

List<Card> cards(RowData m) {
  if (_sealed[m] != true) {
    return _replay(m);
  }
  return _cards[m] ??= _replay(m);
}

List<Card> _replay(RowData m) {
  final result = <Card>[];
  for (final i in rows(m['innings'])) {
    final side = result.length;
    final c = Card(
      ids(m['sides'][side]),
      bowlingLineup(m, side),
      m['overs'],
      side == 0 ? null : result.first.total + 1,
      i['facing'],
      i['other'],
      i['bowler'],
    );
    for (final e in rows(i['events'])) {
      c.apply(e);
    }
    result.add(c);
  }
  return result;
}

String resultText(RowData m, List<Card> c) {
  if (m['state'] == 'Abandoned' || m['state'] == 'Paused') {
    final reason = m['stopReason'];
    if (reason == null) {
      return m['state'];
    }
    final state = m['state'] == 'Paused' ? 'Paused' : 'No result';
    return '$state · $reason';
  }
  if (c.length < 2 || !c.last.finished) {
    return 'In progress';
  }
  final a = c.first, b = c.last;
  if (b.total > a.total) {
    final w = b.batting.length - 1 - b.wickets;
    return '${m['names'][1]} won by $w wicket${w == 1 ? '' : 's'}';
  }
  final r = a.total - b.total;
  return r == 0
      ? 'Match tied'
      : '${m['names'][0]} won by $r run${r == 1 ? '' : 's'}';
}

class Record {
  int matches = 0,
      innings = 0,
      runs = 0,
      balls = 0,
      fours = 0,
      sixes = 0,
      outs = 0,
      bowled = 0,
      legal = 0,
      conceded = 0,
      wickets = 0,
      maidens = 0,
      wides = 0,
      wideRuns = 0,
      noBalls = 0,
      penalties = 0,
      best = -1,
      bestW = -1,
      bestR = 0;
  final bestStatuses = <String>[];
  void add(Bat? b, Bowl? p) {
    matches++;
    if (b != null && b.entered) {
      innings++;
      runs += b.runs;
      balls += b.balls;
      fours += b.fours;
      sixes += b.sixes;
      if (b.out != null) {
        outs++;
      }
      if (b.runs >= best) {
        if (b.runs > best) {
          bestStatuses.clear();
        }
        best = b.runs;
        bestStatuses.add('${b.runs}${b.out == null ? '*' : ''}');
      }
    }
    if (p != null && p.deliveries > 0) {
      bowled++;
      legal += p.balls;
      conceded += p.runs;
      wickets += p.wickets;
      maidens += p.maidens;
      wides += p.wides;
      wideRuns += p.wideRuns;
      noBalls += p.noBalls;
      penalties += p.penalties;
      if (p.wickets > bestW || (p.wickets == bestW && p.runs < bestR)) {
        bestW = p.wickets;
        bestR = p.runs;
      }
    }
  }

  String get high =>
      bestStatuses.isEmpty ? '—' : bestStatuses.toSet().join(' / ');
  String get figures => bestW < 0 ? '—' : '$bestW/$bestR';
}

Map<String, Record> records(
  List<RowData> days,
  Iterable<String> players, {
  bool matchday = false,
}) {
  final stats = {for (final id in players) id: Record()};
  for (final d in days) {
    for (final m in rows(
      d['matches'],
    ).where((m) => matchday || m['state'] == 'Confirmed')) {
      final c = cards(m);
      if (c.every((innings) => innings.history.isEmpty)) {
        continue;
      }
      for (final side in [0, 1]) {
        final bat = side < c.length && c[side].history.isNotEmpty
            ? c[side]
            : null;
        final bowl = 1 - side < c.length ? c[1 - side] : null;
        for (final id in ids(m['sides'][side])) {
          stats[id]?.add(bat?.batting[id], bowl?.bowling[id]);
        }
      }
    }
  }
  return stats;
}
