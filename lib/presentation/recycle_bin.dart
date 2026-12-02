import 'package:flutter/material.dart';
import '../domain/cricket.dart';
import '../domain/deletion.dart';
import 'ui.dart';

class RecycleBin extends StatelessWidget {
  const RecycleBin({super.key});
  @override
  Widget build(BuildContext context) => watch(() {
    final now = DateTime.now().toUtc();
    final items =
        deletedItems(
          book.data,
        ).where((e) => now.isBefore(expiresAt(e))).toList()..sort(
          (a, b) => DateTime.parse(
            b['deletedAt'],
          ).compareTo(DateTime.parse(a['deletedAt'])),
        );
    return page('Recently deleted', [
      if (items.isEmpty) panel(const Text('The recycle bin is empty.')),
      for (final item in items)
        Builder(
          builder: (c) {
            final kind = item['kind'] as String, id = item['id'] as String;
            final title = switch (kind) {
              'Match' => ids(item['payload']['names']).join(' vs '),
              'Matchday' => item['payload']['name'] as String,
              _ => book.name(id),
            };
            final parentDeleted =
                kind == 'Match' &&
                !book.days.any((d) => d['id'] == item['parent']);
            final deadline = expiresAt(item).toLocal();
            final time = MaterialLocalizations.of(
              c,
            ).formatTimeOfDay(TimeOfDay.fromDateTime(deadline));
            return panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  kicker(kind == 'Match' ? 'Match · ${item['dayName']}' : kind),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Restore until ${dateLabel(deadline.toIso8601String())} at $time',
                  ),
                  if (parentDeleted) const Text('Restore the matchday first.'),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.restore),
                        onPressed: parentDeleted
                            ? null
                            : () async {
                                if (await save((b) => restoreDeleted(b, id))) {
                                  notice('$title restored');
                                }
                              },
                        label: const Text('Restore'),
                      ),
                      TextButton(
                        onPressed: () async {
                          final detail = kind == 'Matchday'
                              ? 'This permanently removes this matchday, its scorecards and any separately deleted matches from this day.'
                              : kind == 'Player'
                              ? 'This permanently removes the roster recovery entry. Existing scorecards retain their player figures.'
                              : 'This permanently removes the match and its delivery history.';
                          if (await confirm(
                            c,
                            'Permanently delete $title?',
                            detail,
                            'Delete permanently',
                          )) {
                            if (await save((b) => permanentlyDelete(b, id))) {
                              notice('Permanently deleted');
                            }
                          }
                        },
                        child: const Text('Delete permanently'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
    ]);
  });
}
