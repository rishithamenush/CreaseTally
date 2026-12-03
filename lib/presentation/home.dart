import 'dart:async';
import 'recycle_bin.dart';
import '../domain/deletion.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../domain/scorebook.dart';
import '../domain/cricket.dart';
import 'ui.dart';
import 'setup.dart';
import 'reports.dart';

class Home extends StatefulWidget {
  final bool memory;
  const Home({super.key, required this.memory});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  Timer? expiryTimer;
  int tab = 0;
  late Future<void> loaded;
  @override
  void initState() {
    super.initState();
    if (!widget.memory) {
      WidgetsBinding.instance.addObserver(this);
      book.addListener(scheduleExpiry);
    }
    if (widget.memory) {
      assignPlayerAvatars(book.players);
    }
    loaded = widget.memory ? Future.value() : book.open();
  }

  void scheduleExpiry() {
    expiryTimer?.cancel();
    if (book.busy) {
      return;
    }
    final deadlines = deletedItems(book.data).map(expiresAt);
    if (deadlines.isEmpty) {
      return;
    }
    final earliest = deadlines.reduce((a, b) => a.isBefore(b) ? a : b);
    expiryTimer = Timer(
      earliest.difference(DateTime.now().toUtc()),
      cleanExpired,
    );
  }

  Future<void> cleanExpired() async {
    try {
      await book.cleanTrash();
    } catch (e) {
      expiryTimer?.cancel();
      if (mounted) {
        expiryTimer = Timer(const Duration(minutes: 1), cleanExpired);
        notice('Could not clean the recycle bin. Retrying shortly.');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      scheduleExpiry();
    }
  }

  @override
  void dispose() {
    expiryTimer?.cancel();
    book.removeListener(scheduleExpiry);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> editClub() async {
    var name = book.data['club'] as String;
    final result = await showScoreSheet<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => ScoreSheet(
          title: const Text('Club name'),
          content: TextFormField(
            initialValue: name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Club name'),
            onChanged: (v) => set(() => name = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: name.trim().isEmpty
                  ? null
                  : () => Navigator.pop(c, name.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await save((b) => b['club'] = result);
    }
  }

  Future<void> backup(bool restore) async {
    try {
      if (!restore) {
        final bytes = Uint8List.fromList(
          utf8.encode(
            jsonEncode({
              'version': deletedItems(book.data).isEmpty ? 1 : 2,
              'created': DateTime.now().toIso8601String(),
              'book': book.data,
            }),
          ),
        );
        final path = await FilePicker.platform.saveFile(
          dialogTitle: 'Save CreaseTally backup',
          fileName: 'creasetally-backup.json',
          bytes: bytes,
        );
        if (path != null) {
          if (!Platform.isAndroid && !Platform.isIOS) {
            await File(path).writeAsBytes(bytes, flush: true);
          }
          notice('Backup saved');
        }
        return;
      }
      final f = await FilePicker.platform.pickFiles(withData: true);
      if (f == null) {
        return;
      }
      final envelope = jsonDecode(utf8.decode(f.files.single.bytes!));
      require(
        [1, 2].contains(envelope['version']),
        'Unsupported backup version',
      );
      final data = envelope['book'] as RowData;
      validateBook(data);
      final count = rows(
        data['days'],
      ).fold<int>(0, (n, d) => n + rows(d['matches']).length);
      if (mounted &&
          await confirm(
            context,
            'Restore this scorebook?',
            '${data['club']} · $count matches\nBackup from ${dateLabel(envelope['created'])}. Restoring replaces the scorebook on this device.',
            'Restore',
          )) {
        if (await save((b) {
          b.clear();
          b.addAll(data);
        })) {
          notice('Scorebook restored');
        }
      }
    } catch (e) {
      notice('Backup could not be completed. $e');
    }
  }

  Widget matchCentre(List<RowData> days, RowData? active) {
    final live = active == null
        ? null
        : rows(active['matches']).indexed
              .where(
                (e) => e.$2['state'] == 'Live' || e.$2['state'] == 'Paused',
              )
              .lastOrNull;
    final allMatches = days.fold<int>(
      0,
      (n, d) => n + rows(d['matches']).length,
    );
    final now = DateTime.now();
    return body([
      const SizedBox(height: 10),
      Text(
        '${const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][now.weekday - 1]}, ${dateLabel(now.toIso8601String())}',
        style: labelStyle.copyWith(fontSize: 13),
      ),
      const SizedBox(height: 2),
      Text(book.data['club'] as String, style: titleStyle(24)),
      if (live != null) ...[
        heading('Live now'),
        matchTile(
          context,
          active!['id'],
          live.$1,
          live.$2,
          caption: '${active['name']} · Game ${live.$1 + 1}',
        ),
      ],
      heading('Matchday'),
      if (active == null)
        emptyState(
          Icons.sports_cricket_outlined,
          'Start a matchday',
          'Pick who is playing today, then score each game ball by ball.',
          cta: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => go(context, const DaySetup()),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Create matchday'),
            ),
          ),
        )
      else
        Surface(
          onTap: () => go(context, DayView(active['id'])),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  dateBadge(active['date']),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          active['name'],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: titleStyle(17),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${plural(rows(active['matches']).length, 'match', 'matches')} · ${plural(ids(active['squad']).length, 'player')}',
                          style: const TextStyle(color: muted, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  const StatusPill('Open', Tone.open),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => go(context, DayView(active['id'])),
                child: const Text('Open matchday'),
              ),
            ],
          ),
        ),
      heading('Club overview'),
      Row(
        children: [
          for (final (i, (n, label)) in [
            (days.length, 'Matchdays'),
            (allMatches, 'Matches'),
            (book.roster.where((p) => !p['archived']).length, 'Players'),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Surface(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$n', style: numStyle(24)),
                    const SizedBox(height: 2),
                    Text(label, style: labelStyle.copyWith(fontSize: 13)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      heading(
        'Recent matchdays',
        trailing: days.length > 3
            ? TextButton(
                onPressed: () => setState(() => tab = 2),
                child: const Text('See all'),
              )
            : null,
      ),
      if (days.isEmpty)
        const Surface(
          child: Text(
            'Your first matchday will appear here.',
            style: TextStyle(color: muted),
          ),
        )
      else
        Group([for (final d in days.take(3)) dayTile(context, d)]),
      if (active != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => go(context, const DaySetup()),
            icon: const Icon(Icons.add_rounded),
            label: const Text('New matchday'),
          ),
        ),
    ]);
  }

  Widget roster() {
    final players = book.roster.toList();
    final career = records(book.days, [for (final p in players) p['id']]);
    return body([
      heading(
        'Club roster',
        trailing: Text(
          plural(players.where((p) => !p['archived']).length, 'player'),
          style: labelStyle.copyWith(fontSize: 13),
        ),
      ),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => editPlayer(context),
          icon: const Icon(Icons.person_add_alt, size: 19),
          label: const Text('Add player'),
        ),
      ),
      const SizedBox(height: 12),
      if (players.isEmpty)
        emptyState(
          Icons.groups_outlined,
          'No players yet',
          'Add your teammates once, then select them for each matchday.',
        )
      else
        Group([
          for (final p in players)
            row(
              book.name(p['id']),
              p['archived']
                  ? 'Archived'
                  : '${plural(career[p['id']]!.matches, 'match', 'matches')} · ${plural(career[p['id']]!.runs, 'run')} · ${plural(career[p['id']]!.wickets, 'wkt')}',
              Icons.person_outline,
              () => go(context, Profile(p['id'])),
              leading: PlayerAvatar(
                key: ValueKey(p['id']),
                slot: p['avatarSlot'] ?? 0,
                photo: p['photo'],
                size: 40,
              ),
              trailing: deleteButton(
                context,
                'player',
                'Remove ${book.name(p['id'])} from the roster? Existing scorecards keep this player’s name and figures.',
                (b) => deleteRosterPlayer(b, p['id']),
              ),
            ),
        ]),
    ]);
  }

  Widget history(List<RowData> days) => body([
    heading('Matchday history'),
    if (days.isEmpty)
      emptyState(
        Icons.history_rounded,
        'Nothing here yet',
        'Saved matchdays and their scorecards appear here.',
      )
    else
      Group([for (final d in days) dayTile(context, d, allowDelete: true)]),
  ]);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: loaded,
    builder: (c, s) {
      if (s.hasError) {
        return page('Open scorebook', [
          const SizedBox(height: 12),
          emptyState(
            Icons.error_outline_rounded,
            'Could not open the scorebook',
            '${s.error}',
            cta: action(
              'Retry',
              Icons.refresh_rounded,
              () => setState(() => loaded = book.open()),
            ),
          ),
        ]);
      }
      if (s.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return watch(() {
        final days = book.days.reversed.toList(),
            active = days.where((d) => !d['closed']).firstOrNull;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/art/creasetally-logo.png',
                    width: 30,
                    height: 30,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('CreaseTally'),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Scorebook settings',
                onSelected: (v) {
                  if (v == 'bin') {
                    go(context, const RecycleBin());
                  } else if (v == 'club') {
                    editClub();
                  } else {
                    backup(v == 'restore');
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'bin', child: Text('Recently deleted')),
                  PopupMenuItem(value: 'club', child: Text('Edit club name')),
                  PopupMenuItem(value: 'backup', child: Text('Export backup')),
                  PopupMenuItem(
                    value: 'restore',
                    child: Text('Restore backup'),
                  ),
                ],
              ),
            ],
          ),
          body: switch (tab) {
            0 => matchCentre(days, active),
            1 => roster(),
            _ => history(days),
          },
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: line)),
            ),
            child: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.sports_cricket_outlined),
                  selectedIcon: Icon(Icons.sports_cricket),
                  label: 'Match centre',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: 'Roster',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_rounded),
                  label: 'History',
                ),
              ],
            ),
          ),
        );
      });
    },
  );
}

/// Calendar-leaf date used to lead matchday rows.
Widget dateBadge(String iso) {
  final d = DateTime.parse(iso);
  return Container(
    width: 44,
    height: 46,
    decoration: BoxDecoration(
      color: canvas,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          const [
            'JAN',
            'FEB',
            'MAR',
            'APR',
            'MAY',
            'JUN',
            'JUL',
            'AUG',
            'SEP',
            'OCT',
            'NOV',
            'DEC',
          ][d.month - 1],
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: out,
            letterSpacing: .4,
          ),
        ),
        Text('${d.day}', style: numStyle(18)),
      ],
    ),
  );
}

Widget dayTile(BuildContext c, RowData d, {bool allowDelete = false}) => row(
  d['name'],
  '${plural(rows(d['matches']).length, 'match', 'matches')} · ${d['closed'] ? 'Closed' : 'Open'}',
  Icons.calendar_today_outlined,
  () => go(c, DayView(d['id'])),
  leading: dateBadge(d['date']),
  trailing: allowDelete
      ? deleteButton(
          c,
          'matchday',
          'Move ${d['name']} and its ${rows(d['matches']).length} matches to Recently deleted? Their figures will be removed from all totals.',
          (b) => deleteMatchday(b, d['id']),
        )
      : null,
);
