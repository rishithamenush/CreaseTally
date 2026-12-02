import 'cricket.dart';

void stopPlay(RowData match, String reason, {required bool cancel}) {
  require(
    match['state'] == 'Live' || cancel && match['state'] == 'Paused',
    'Match is already closed or paused',
  );
  final innings = cards(match);
  require(
    innings.length < 2 || !innings.last.finished,
    'The result is ready to confirm',
  );
  require(reason.trim().isNotEmpty, 'Enter a reason for the stoppage');
  match['state'] = cancel ? 'Abandoned' : 'Paused';
  match['stopReason'] = reason.trim();
  rows(match['revisions']).add({
    'time': DateTime.now().toUtc().toIso8601String(),
    'action': match['state'],
    'reason': reason.trim(),
  });
}

void resumePlay(RowData match) {
  require(match['state'] == 'Paused', 'Only a paused match can resume');
  match['state'] = 'Live';
  match.remove('stopReason');
  rows(match['revisions']).add({
    'time': DateTime.now().toUtc().toIso8601String(),
    'action': 'Resumed',
  });
}
