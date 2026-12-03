import 'package:flutter/material.dart' hide Text;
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
      const SizedBox(height: 8),
      const Text(
        'Deleted matches, matchdays and players can be restored for 30 days.',
        style: TextStyle(color: muted, fontSize: 13.5),
      ),
      const SizedBox(height: 12),
      if (items.isEmpty)
        emptyState(
          Icons.delete_outline_rounded,
          'Nothing deleted',
          'The recycle bin is empty.',
        ),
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
                  Row(
                    children: [
                      StatusPill(kind, Tone.neutral),
                      if (kind == 'Match') ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${item['dayName']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: labelStyle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(title, style: titleStyle(16)),
                  const SizedBox(height: 2),
                  Text(
                    'Restore until ${dateLabel(deadline.toIso8601String())} at $time',
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                  if (parentDeleted)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Restore the matchday first.',
                        style: TextStyle(color: amber, fontSize: 13),
                      ),
                    ),
                  const SizedBox(height: 4),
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
                        style: TextButton.styleFrom(foregroundColor: out),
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
