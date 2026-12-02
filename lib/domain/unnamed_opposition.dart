const _prefix = 'opponent:';

bool isUnnamedOpponent(String id) => id.startsWith(_prefix);

List<String> opponentBatters(String matchId, int count) => [
  for (var n = 1; n <= count; n++) '$_prefix$matchId:$n',
];

String oppositionAttack(String matchId) => '$_prefix$matchId:bowling';

String opponentLabel(String id) => id.endsWith(':bowling')
    ? 'Opposition bowling'
    : 'Batter ${id.split(':').last}';
