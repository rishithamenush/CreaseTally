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
import 'scorer.dart';
import '../domain/match_summary.dart';
import 'reports.dart';

class Home extends StatefulWidget {
  final bool memory;
  const Home({super.key, required this.memory});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  late Future<void> loaded;
  @override
  void initState() {
    super.initState();
    loaded = widget.memory ? Future.value() : book.open();
  }

  Future<void> editClub() async {
    var name = book.data['club'] as String;
    final result = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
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
              'version': 1,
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
      require(envelope['version'] == 1, 'Unsupported backup version');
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

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: loaded,
    builder: (c, s) {
      if (s.hasError) {
        return page('Open scorebook', [
          Text('Could not open the local scorebook. ${s.error}'),
          action(
            'Retry',
            Icons.refresh,
            () => setState(() => loaded = book.open()),
          ),
        ]);
      }
      if (s.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return watch(() {
        final days = book.days.reversed.toList(),
            active = days.where((d) => !d['closed']).firstOrNull;
        final recentLive = active == null
            ? null
            : rows(active['matches'])
                  .where((m) => m['state'] == 'Live' || m['state'] == 'Paused')
                  .lastOrNull;
        final allMatches = days.fold<int>(
          0,
          (n, d) => n + rows(d['matches']).length,
        );
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.sports_cricket,
                    color: lime,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 9),
                const Text('CreaseTally'),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Scorebook settings',
                onSelected: (v) =>
                    v == 'club' ? editClub() : backup(v == 'restore'),
                itemBuilder: (_) => const [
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
          body: body(switch (tab) {
            0 => [
              const SizedBox(height: 16),
              kicker(dateLabel(DateTime.now().toIso8601String())),
              const Text(
                'Match centre',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.8,
                  fontSize: 40,
                  color: ink,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: CustomPaint(
                  painter: PitchArt(),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        kicker(
                          active == null ? 'Matchday setup' : 'Open matchday',
                          color: lime,
                        ),
                        const SizedBox(height: 12),
                        FractionallySizedBox(
                          widthFactor: .68,
                          child: Text(
                            active?['name'] ?? 'Start a new\nmatchday',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              height: 1.06,
                              letterSpacing: -1.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: lime,
                            foregroundColor: ink,
                          ),
                          onPressed: () => go(
                            context,
                            active == null
                                ? const DaySetup()
                                : DayView(active['id']),
                          ),
                          icon: Icon(
                            active == null ? Icons.add : Icons.arrow_forward,
                          ),
                          label: Text(
                            active == null
                                ? 'Create matchday'
                                : 'Open matchday',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (active != null && recentLive != null) ...[
                heading('Current match'),
                tile(
                  MatchSummary(recentLive).actionLabel,
                  ids(recentLive['names']).join(' vs '),
                  Icons.sports_cricket,
                  () => go(context, Scorer(active['id'], recentLive['id'])),
                ),
              ],
              heading('Club overview'),
              panel(
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final item in [
                      (days.length, 'Matchdays'),
                      (allMatches, 'Matches'),
                      (
                        book.roster.where((p) => !p['archived']).length,
                        'Players',
                      ),
                    ])
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${item.$1}',
                              style: const TextStyle(
                                fontSize: 26,
                                color: ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.$2,
                                style: const TextStyle(color: muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              heading('Recent matchdays'),
              if (days.isEmpty)
                panel(const Text('Your first matchday will appear here.')),
              for (final d in days.take(3)) dayTile(context, d),
              if (active != null)
                TextButton.icon(
                  onPressed: () => go(context, const DaySetup()),
                  icon: const Icon(Icons.add),
                  label: const Text('New matchday'),
                ),
            ],
            1 => [
              heading('Club roster'),
              action(
                'Add player',
                Icons.person_add_alt,
                () => editPlayer(context),
              ),
              const SizedBox(height: 12),
              if (book.roster.isEmpty)
                panel(
                  const Text(
                    'Add your teammates once, then select them for each matchday.',
                  ),
                ),
              for (final p in book.roster)
                tile(
                  book.name(p['id']),
                  p['archived'] ? 'Archived' : 'Player profile',
                  Icons.person_outline,
                  () => go(context, Profile(p['id'])),
                  trailing: deleteButton(
                    context,
                    'player',
                    'Remove ${book.name(p['id'])} from the roster? Existing scorecards keep this player’s name and figures.',
                    (b) => deleteRosterPlayer(b, p['id']),
                  ),
                ),
            ],
            _ => [
              heading('Matchday history'),
              if (days.isEmpty)
                panel(
                  const Text(
                    'Saved matchdays and their scorecards appear here.',
                  ),
                ),
              for (final d in days) dayTile(context, d, allowDelete: true),
            ],
          }),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            backgroundColor: Colors.white,
            indicatorColor: lime,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.sports_cricket_outlined),
                label: 'Match centre',
              ),
              NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                label: 'Roster',
              ),
              NavigationDestination(
                icon: Icon(Icons.history),
                label: 'History',
              ),
            ],
          ),
        );
      });
    },
  );
}

Widget dayTile(BuildContext c, RowData d, {bool allowDelete = false}) => tile(
  d['name'],
  '${dateLabel(d['date'])} · ${rows(d['matches']).length} matches · ${d['closed'] ? 'Closed' : 'Open'}',
  Icons.calendar_today_outlined,
  () => go(c, DayView(d['id'])),
  trailing: allowDelete
      ? deleteButton(
          c,
          'matchday',
          'Permanently delete ${d['name']} and its ${rows(d['matches']).length} matches? Their figures will be removed from all totals.',
          (b) => deleteMatchday(b, d['id']),
        )
      : null,
);
