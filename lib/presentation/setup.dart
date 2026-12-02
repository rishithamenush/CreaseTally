import '../domain/deletion.dart';
import '../domain/unnamed_opposition.dart';
import 'package:flutter/material.dart';
import '../domain/scorebook.dart';
import '../domain/cricket.dart';
import 'ui.dart';
import '../domain/match_summary.dart';
import 'scorer.dart';
import 'reports.dart';
import 'player_photo.dart';

Future<String?> editPlayer(BuildContext context, {RowData? existing}) async {
  String name = existing?['name'] ?? '',
      nick = existing?['nickname'] ?? '',
      error = '';
  String? photo = existing?['photo'];
  String photoError = '';
  bool loadingPhoto = false;
  final avatarSlot =
      existing?['avatarSlot'] as int? ?? nextAvatarSlot(book.players);

  Future<void> selectPhoto(BuildContext sheet, StateSetter update) async {
    FocusScope.of(sheet).unfocus();
    update(() {
      loadingPhoto = true;
      photoError = '';
    });
    String? chosen;
    String failure = '';
    try {
      chosen = await pickPlayerPhoto();
    } on FormatException catch (e) {
      failure = e.message;
    } catch (_) {
      failure = 'Could not open this photo. Try another image.';
    }
    if (sheet.mounted) {
      update(() {
        photo = chosen ?? photo;
        photoError = failure;
        loadingPhoto = false;
      });
    }
  }

  final ok = await showScoreSheet<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => ScoreSheet(
        icon: Icons.person_add_alt,
        title: Text(existing == null ? 'Add player' : 'Edit player'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  PlayerAvatar(slot: avatarSlot, photo: photo, size: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        TextButton.icon(
                          icon: loadingPhoto
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_photo_alternate_outlined),
                          label: Text(
                            loadingPhoto
                                ? 'Preparing portrait…'
                                : photo == null
                                ? 'Add photo'
                                : 'Change photo',
                          ),
                          onPressed: loadingPhoto
                              ? null
                              : () => selectPhoto(c, set),
                        ),
                        if (photo != null)
                          IconButton(
                            tooltip: 'Remove photo',
                            icon: const Icon(Icons.no_photography_outlined),
                            onPressed: loadingPhoto
                                ? null
                                : () => set(() {
                                    photo = null;
                                    photoError = '';
                                  }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (photoError.isNotEmpty)
                Text(
                  photoError,
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: name,
                autofocus: existing == null,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Player name'),
                onChanged: (s) => name = s,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: nick,
                decoration: const InputDecoration(
                  labelText: 'Nickname (optional)',
                ),
                onChanged: (s) => nick = s,
              ),
              if (error.isNotEmpty)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: loadingPhoto
                ? null
                : () {
                    if (name.trim().isEmpty ||
                        book.roster.any(
                          (p) =>
                              p['id'] != existing?['id'] &&
                              p['name'].toLowerCase() ==
                                  name.trim().toLowerCase() &&
                              p['nickname'].toLowerCase() ==
                                  nick.trim().toLowerCase(),
                        )) {
                      set(
                        () => error =
                            'Enter a name. Use a nickname to distinguish players with the same name.',
                      );
                      return;
                    }
                    Navigator.pop(c, true);
                  },
            child: const Text('Save player'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) {
    return null;
  }
  final id = existing?['id'] as String? ?? uid();
  final saved = await save((b) {
    if (existing == null) {
      rows(b['players']).add({
        'id': id,
        'name': name.trim(),
        'nickname': nick.trim(),
        'archived': false,
        'avatarSlot': avatarSlot,
        'photo': ?photo,
      });
    } else {
      final player = rows(b['players']).firstWhere((p) => p['id'] == id);
      require(player['deleted'] != true, 'Player is no longer on the roster.');
      player.addAll({'name': name.trim(), 'nickname': nick.trim()});
      if (photo != existing['photo']) {
        if (photo == null) {
          player.remove('photo');
        } else {
          player['photo'] = photo;
        }
      }
    }
  });
  return saved ? id : null;
}

class DaySetup extends StatefulWidget {
  final String? id;
  const DaySetup({super.key, this.id});
  @override
  State<DaySetup> createState() => _DaySetupState();
}

class _DaySetupState extends State<DaySetup> {
  late String title;
  late DateTime date;
  final selected = <String>{}, locked = <String>{};
  @override
  void initState() {
    super.initState();
    date = DateTime.now();
    title = 'Matchday · ${dateLabel(date.toIso8601String())}';
    if (widget.id != null) {
      final d = dayIn(book.data, widget.id!);
      title = d['name'];
      date = DateTime.parse(d['date']);
      selected.addAll(ids(d['squad']));
      for (final m in rows(d['matches'])) {
        for (final s in m['sides']) {
          locked.addAll(ids(s).where((id) => !isUnnamedOpponent(id)));
        }
      }
    }
  }

  @override
  Widget build(BuildContext c) => watch(
    () => page(widget.id == null ? 'Create matchday' : 'Edit matchday', [
      heading('Session details'),
      TextFormField(
        initialValue: title,
        decoration: const InputDecoration(labelText: 'Matchday name'),
        onChanged: (s) => title = s,
      ),
      const SizedBox(height: 10),
      tile(
        dateLabel(date.toIso8601String()),
        'Matchday date',
        Icons.calendar_month,
        () async {
          final v = await showDatePicker(
            context: c,
            initialDate: date,
            firstDate: DateTime(1900),
            lastDate: DateTime(2200),
          );
          if (v != null) {
            setState(() => date = v);
          }
        },
      ),
      heading('Today’s squad'),
      Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: () async {
              final id = await editPlayer(c);
              if (id != null && mounted) {
                setState(() => selected.add(id));
              }
            },
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Add player'),
          ),
          if (book.days.any((d) => d['id'] != widget.id))
            TextButton(
              onPressed: () => setState(() {
                selected.clear();
                selected.addAll(locked);
                selected.addAll(
                  ids(
                    book.days.lastWhere((d) => d['id'] != widget.id)['squad'],
                  ).where(
                    (id) =>
                        book.roster.any((p) => p['id'] == id && !p['archived']),
                  ),
                );
              }),
              child: const Text('Select last squad'),
            ),
        ],
      ),
      for (final p in book.players.where(
        (p) => !p['archived'] || selected.contains(p['id']),
      ))
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(book.name(p['id'])),
          value: selected.contains(p['id']),
          onChanged: locked.contains(p['id'])
              ? null
              : (v) => setState(
                  () => v == true
                      ? selected.add(p['id'])
                      : selected.remove(p['id']),
                ),
        ),
      const SizedBox(height: 12),
      action(
        'Save matchday · ${selected.length} players',
        Icons.check,
        () async {
          if (title.trim().isEmpty || selected.isEmpty) {
            notice('Name the matchday and select at least one player.');
            return;
          }
          final id = widget.id ?? uid();
          final ok = await save((b) {
            final fields = {
              'name': title.trim(),
              'date': DateTime(
                date.year,
                date.month,
                date.day,
              ).toIso8601String(),
              'zone': date.timeZoneName,
              'squad': selected.toList(),
            };
            if (widget.id == null) {
              rows(b['days']).add({
                'id': id,
                'closed': false,
                'matches': <RowData>[],
                ...fields,
              });
            } else {
              dayIn(b, id).addAll(fields);
            }
          });
          if (c.mounted && ok) {
            if (widget.id == null) {
              Navigator.pushReplacement(
                c,
                MaterialPageRoute(builder: (_) => DayView(id)),
              );
            } else {
              Navigator.pop(c);
            }
          }
        },
      ),
    ]),
  );
}

class DayView extends StatelessWidget {
  final String id;
  const DayView(this.id, {super.key});
  @override
  Widget build(BuildContext c) => watch(() {
    final d = dayIn(book.data, id), ms = rows(d['matches']);
    return page('Matchday', [
      identityBanner(
        label: dateLabel(d['date']),
        title: d['name'],
        symbol: const Icon(Icons.calendar_month, color: mint, size: 34),
        subtitle:
            '${ids(d['squad']).length} players · ${ms.length} matches · ${d['closed'] ? 'Closed' : 'Open'}',
      ),
      const SizedBox(height: 16),
      if (!d['closed'])
        action('New match this day', Icons.add, () async {
          if (book.roster
                  .where((p) => ids(d['squad']).contains(p['id']))
                  .length <
              2) {
            notice('Select at least two players for your team.');
            go(c, DaySetup(id: id));
          } else {
            go(c, MatchSetup(id));
          }
        }),
      heading('Matches'),
      if (ms.isEmpty)
        panel(
          const Text(
            'Create the first match to choose sides and opening players.',
          ),
        ),
      for (final (i, m) in ms.indexed)
        matchTile(c, id, i, m, allowDelete: true),
      heading('Matchday report'),
      tile(
        'Day totals & leaders',
        'Batting, bowling and all match results',
        Icons.leaderboard_outlined,
        () => go(c, Report(id)),
      ),
      if (!d['closed']) ...[
        tile(
          'Manage squad',
          'Add late arrivals or update attendance',
          Icons.group_outlined,
          () => go(c, DaySetup(id: id)),
        ),
        TextButton(
          onPressed: () async {
            if (ms.any((m) => m['state'] == 'Live' || m['state'] == 'Paused')) {
              notice(
                'Finish or cancel live and paused matches before closing the day.',
              );
              return;
            }
            if (await confirm(
              c,
              'Close matchday?',
              'All match results and player totals will stay available in History.',
              'Close matchday',
            )) {
              await save((b) => dayIn(b, id)['closed'] = true);
            }
          },
          child: const Text('Close matchday'),
        ),
      ],
    ]);
  });
}

Widget matchTile(
  BuildContext c,
  String d,
  int index,
  RowData m, {
  bool allowDelete = false,
}) {
  final summary = MatchSummary(m);
  void open() => go(c, Scorer(d, m['id']));
  return panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: open,
                child: Text(
                  'Game ${index + 1} · ${ids(m['names']).join(' vs ')}',
                  style: displayStyle(18),
                ),
              ),
            ),
            if (allowDelete)
              deleteButton(
                c,
                'match',
                'Delete game ${index + 1}, ${ids(m['names']).join(' vs ')}? Its deliveries and figures will be removed from all totals.',
                (b) => deleteMatch(b, d, m['id']),
              ),
          ],
        ),
        for (final i in [0, 1])
          Text('${summary.name(i)} · ${summary.scoreLine(i)}'),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            summary.status,
            style: const TextStyle(color: green, fontWeight: FontWeight.w600),
          ),
        ),
        action(
          summary.actionLabel,
          summary.live ? Icons.sports_cricket : Icons.scoreboard_outlined,
          open,
        ),
      ],
    ),
  );
}

class MatchSetup extends StatefulWidget {
  final String day;
  const MatchSetup(this.day, {super.key});
  @override
  State<MatchSetup> createState() => _MatchSetupState();
}

class _MatchSetupState extends State<MatchSetup> {
  final names = ['Our team', 'Opposition'];
  final teams = [<String>{}, <String>{}];
  int first = 0;
  Iterable<String> get available => ids(
    dayIn(book.data, widget.day)['squad'],
  ).where((id) => book.roster.any((p) => p['id'] == id));
  String limit = '7';
  bool unnamed = true;
  String oppositionSize = '';
  @override
  void initState() {
    super.initState();
    final d = dayIn(book.data, widget.day);
    final m = rows(d['matches']).lastOrNull;
    if (m == null) {
      teams[0].addAll(available);
    }
    if (m != null) {
      unnamed = m['unnamedOpposition'] == true;
      final ourIndex = ourTeamIndex(m) ?? 0;
      first = ourIndex;
      for (final i in [0, 1]) {
        final previous = i == 0 ? ourIndex : 1 - ourIndex;
        names[i] = m['names'][previous];
        if (i == 1 && unnamed) {
          oppositionSize = ids(m['sides'][previous]).length.toString();
        } else {
          teams[i].addAll(ids(m['sides'][previous]).where(available.contains));
        }
      }
      limit = m['overs'].toString();
    }
  }

  @override
  Widget build(BuildContext c) => watch(
    () => page('Match setup', [
      heading('Format'),
      TextFormField(
        initialValue: limit,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Overs per innings'),
        onChanged: (s) => limit = s,
      ),
      for (final i in [0, 1]) ...[
        heading(
          i == 1 && unnamed
              ? 'Opposition'
              : '${i == 0 ? 'Our team' : 'Opposition'} · ${teams[i].length} players',
        ),
        TextFormField(
          initialValue: names[i],
          decoration: const InputDecoration(labelText: 'Team name'),
          onChanged: (s) => setState(() => names[i] = s),
        ),
        const SizedBox(height: 8),
        if (i == 1)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Opposition names unknown'),
            subtitle: const Text('Track our players and the opposition total.'),
            value: unnamed,
            onChanged: (v) => setState(() {
              unnamed = v;
              if (!v) {
                teams[1].removeAll(teams[0]);
              }
            }),
          ),
        if (i == 1 && unnamed)
          TextFormField(
            initialValue: oppositionSize,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Opposition player count',
              hintText: 'Same as our team (${teams[0].length})',
              helperText: 'Used for all-out and the winning margin.',
            ),
            onChanged: (s) => oppositionSize = s,
          )
        else
          Wrap(
            spacing: 6,
            children: [
              for (final id in available)
                FilterChip(
                  label: Text(book.name(id)),
                  selected: teams[i].contains(id),
                  onSelected: !(unnamed && i == 0) && teams[1 - i].contains(id)
                      ? null
                      : (v) => setState(
                          () => v ? teams[i].add(id) : teams[i].remove(id),
                        ),
                ),
            ],
          ),
      ],
      heading('Batting first'),
      pick(
        'Side',
        first.toString(),
        ['0', '1'],
        (s) => setState(() => first = int.parse(s)),
        display: (s) => names[int.parse(s)],
      ),
      action('Create match', Icons.arrow_forward, () async {
        final n = int.tryParse(limit);
        final count = oppositionSize.trim().isEmpty
            ? teams[0].length
            : int.tryParse(oppositionSize.trim());
        if (unnamed && (count == null || count < 2 || count > 99)) {
          notice('Enter 2–99 opposition players.');
          return;
        }
        if (n == null ||
            n < 1 ||
            n > 100 ||
            teams[0].length < 2 ||
            !unnamed &&
                (teams[1].length < 2 ||
                    teams[0].intersection(teams[1]).isNotEmpty) ||
            names.any((s) => s.trim().isEmpty) ||
            names[0].trim().toLowerCase() == names[1].trim().toLowerCase()) {
          notice(
            'Use distinct team names, at least two players per side and 1–100 overs.',
          );
          return;
        }
        final id = uid();
        final sides = [
          teams[0].toList(),
          unnamed ? opponentBatters(id, count!) : teams[1].toList(),
        ];
        final ok = await save(
          (b) => rows(dayIn(b, widget.day)['matches']).add({
            'id': id,
            'ourSide': first,
            'names': [names[first].trim(), names[1 - first].trim()],
            'unnamedOpposition': unnamed,
            'sides': [sides[first], sides[1 - first]],
            'overs': n,
            'state': 'Live',
            'innings': <RowData>[],
            'revisions': <RowData>[],
          }),
        );
        if (c.mounted && ok) {
          Navigator.pushReplacement(
            c,
            MaterialPageRoute(builder: (_) => Scorer(widget.day, id)),
          );
        }
      }),
    ]),
  );
}
