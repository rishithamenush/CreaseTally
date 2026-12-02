import 'dart:async';
import 'package:flutter_svg/flutter_svg.dart';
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
import 'scorer.dart';
import '../domain/match_summary.dart';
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
          icon: Icons.shield_outlined,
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.asset(
                    'assets/art/creasetally-logo.png',
                    width: 36,
                    height: 36,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(width: 9),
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
          body: body(switch (tab) {
            0 => [
              const SizedBox(height: 16),
              kicker(dateLabel(DateTime.now().toIso8601String())),
              Text('Match centre', style: displayStyle(38)),
              const SizedBox(height: 18),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: boardGradient,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FractionallySizedBox(
                          widthFactor: .46,
                          heightFactor: 1,
                          child: SvgPicture.asset(
                            'assets/art/matchday.svg',
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          kicker(
                            active == null ? 'Matchday setup' : 'Open matchday',
                            color: mint,
                          ),
                          const SizedBox(height: 12),
                          FractionallySizedBox(
                            widthFactor: .62,
                            child: Text(
                              active?['name'] ?? 'Start a new\nmatchday',
                              style: displayStyle(30, color: Colors.white),
                            ),
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: mint,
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
                  ],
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
                            Icon(
                              switch (item.$2) {
                                'Matchdays' => Icons.calendar_month_outlined,
                                'Matches' => Icons.sports_cricket_outlined,
                                _ => Icons.groups_outlined,
                              },
                              color: green,
                              size: 20,
                            ),
                            const SizedBox(height: 5),
                            Text('${item.$1}', style: displayStyle(26)),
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
                  leading: PlayerAvatar(
                    key: ValueKey(p['id']),
                    slot: p['avatarSlot'],
                    photo: p['photo'],
                  ),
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
            indicatorColor: mint,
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
          'Move ${d['name']} and its ${rows(d['matches']).length} matches to Recently deleted? Their figures will be removed from all totals.',
          (b) => deleteMatchday(b, d['id']),
        )
      : null,
);
