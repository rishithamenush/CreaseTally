import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Card, Text;
import '../domain/cricket.dart';
import '../domain/deletion.dart';
import '../domain/scorebook.dart';
import 'match_centre.dart';
import 'recycle_bin.dart';
import 'ui.dart';

const appVersion = '1.0.0';

Future<void> editClub(BuildContext context) async {
  var name = book.data['club'] as String;
  final result = await showScoreSheet<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => ScoreSheet(
        title: const Text('Club name'),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: tr('Club name')),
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

Future<void> exportBackup() async {
  try {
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
      dialogTitle: tr('Save CreaseTally backup'),
      fileName: 'creasetally-backup.json',
      bytes: bytes,
    );
    if (path != null) {
      if (!kIsWeb && !Platform.isAndroid && !Platform.isIOS) {
        await File(path).writeAsBytes(bytes, flush: true);
      }
      notice('Backup saved');
    }
  } catch (e) {
    notice('Backup could not be completed. $e');
  }
}

Future<void> restoreBackup(BuildContext context) async {
  try {
    final f = await FilePicker.platform.pickFiles(withData: true);
    if (f == null) {
      return;
    }
    final envelope = jsonDecode(utf8.decode(f.files.single.bytes!));
    require([1, 2].contains(envelope['version']), 'Unsupported backup version');
    final data = envelope['book'] as RowData;
    validateBook(data);
    final count = rows(
      data['days'],
    ).fold<int>(0, (n, d) => n + rows(d['matches']).length);
    if (context.mounted &&
        await confirm(
          context,
          'Restore this scorebook?',
          '${data['club']} · ${plural(count, 'match', 'matches')}\n${tr('Backup from {date}.').replaceAll('{date}', dateLabel(envelope['created']))} ${tr('Restoring replaces the scorebook on this device.')}',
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

// Encoding a long season is not free, so measure once per saved revision.
(int, int)? _measured;
int _bookSize() {
  final m = _measured;
  if (m != null && m.$1 == book.revision) {
    return m.$2;
  }
  final size = utf8.encode(jsonEncode(book.data)).length;
  _measured = (book.revision, size);
  return size;
}

String _size(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).toStringAsFixed(bytes < 10 * 1024 ? 1 : 0)} KB'
    : '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';

/// Club identity, language, backups, recovery and app information.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  // Home builds this page as a const widget, so it listens to the scorebook
  // and the language itself.
  @override
  Widget build(BuildContext context) => watch(() => _build(context));

  Widget _build(BuildContext context) {
    final players = book.roster.where((p) => !p['archived']).length;
    final days = book.days;
    final matches = days.fold<int>(0, (n, d) => n + rows(d['matches']).length);
    final deleted = deletedItems(book.data).length;
    final photos = book.roster.where((p) => p['photo'] != null).length;
    final size = _bookSize();

    return body([
      const SizedBox(height: 6),
      PitchPanel(
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xffF5F2DF),
                borderRadius: BorderRadius.circular(15),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/art/creasetally-logo.png',
                  cacheWidth: 144,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CLUB',
                    style: TextStyle(
                      color: boardText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .6,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    book.data['club'] as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle(20, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${plural(players, 'player')} · ${plural(days.length, 'matchday')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: boardText, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: tr('Edit club name'),
              onPressed: () => editClub(context),
              style: IconButton.styleFrom(
                backgroundColor: lime,
                foregroundColor: board,
              ),
              icon: const Icon(Icons.edit_rounded, size: 20),
            ),
          ],
        ),
      ),
      heading('Language'),
      const _LanguagePicker(),
      heading('Scorebook'),
      Group([
        row(
          'Export backup',
          'Save every match, player and photo to a file',
          Icons.upload_file_rounded,
          exportBackup,
          leading: iconBadge(
            Icons.upload_file_rounded,
            color: four,
            bg: const Color(0xffEAF1FD),
          ),
        ),
        row(
          'Restore backup',
          'Replace this scorebook with a backup file',
          Icons.settings_backup_restore_rounded,
          () => restoreBackup(context),
          leading: iconBadge(
            Icons.settings_backup_restore_rounded,
            color: amber,
            bg: amberTint,
          ),
        ),
        row(
          'Recently deleted',
          deleted == 0
              ? 'Deleted items are kept for 30 days'
              : '${plural(deleted, 'item')} · kept for 30 days',
          Icons.delete_outline_rounded,
          () => go(context, const RecycleBin()),
          leading: iconBadge(
            Icons.delete_outline_rounded,
            color: out,
            bg: outTint,
          ),
          trailing: deleted == 0
              ? null
              : Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: out,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$deleted',
                      style: numStyle(12, color: Colors.white),
                    ),
                  ),
                ),
        ),
      ]),
      heading('On this device'),
      Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final (i, (v, l)) in [
                  (_size(size), 'Scorebook'),
                  ('$matches', matches == 1 ? 'Match' : 'Matches'),
                  ('$photos', photos == 1 ? 'Photo' : 'Photos'),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(v, style: numStyle(20)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle.copyWith(fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 18, color: brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Works offline. Your scorebook stays on this device until you export it.',
                    style: labelStyle.copyWith(fontSize: 12.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      heading('About'),
      Group([
        row(
          'CreaseTally',
          '${tr('Version')} $appVersion · ${tr('Ball-by-ball scorebook for club cricket')}',
          Icons.info_outline_rounded,
          () => showAboutDialog(
            context: context,
            applicationName: 'CreaseTally',
            applicationVersion: appVersion,
            applicationIcon: const _AppIcon(),
            applicationLegalese: tr('Made for club cricket.'),
          ),
          leading: const _AppIcon(),
          trailing: const SizedBox(width: 12),
        ),
        row(
          'Open-source licences',
          'Fonts and libraries used in this app',
          Icons.description_outlined,
          () => showLicensePage(
            context: context,
            applicationName: 'CreaseTally',
            applicationVersion: appVersion,
            applicationIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: _AppIcon(),
            ),
          ),
          leading: iconBadge(
            Icons.description_outlined,
            color: ink2,
            bg: canvas,
          ),
        ),
      ]),
      const SizedBox(height: 8),
    ]);
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Image.asset(
      'assets/art/creasetally-logo.png',
      width: 40,
      height: 40,
      cacheWidth: 120,
      excludeFromSemantics: true,
    ),
  );
}

/// Three large choices, each named in its own script.
class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker();

  // Built as a const widget, so it listens to the language itself; otherwise
  // the tick would stay on the language the page first opened with.
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: language, builder: (c, _) => _build(c));

  Widget _build(BuildContext context) => Group([
    for (final l in Language.values)
      Semantics(
        selected: l == language.value,
        button: true,
        child: InkWell(
          onTap: () => language.set(l),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: l == language.value ? brand : canvas,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    switch (l) {
                      Language.en => 'Aa',
                      Language.si => 'අ',
                      Language.ta => 'அ',
                    },
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: l == language.value ? Colors.white : ink2,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.nativeName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      if (l != Language.en)
                        Text(
                          l.englishName,
                          style: const TextStyle(fontSize: 12.5, color: muted),
                        ),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, a) => ScaleTransition(
                    scale: a,
                    child: FadeTransition(opacity: a, child: child),
                  ),
                  child: l == language.value
                      ? const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey('on'),
                          color: brand,
                        )
                      : const Icon(
                          Icons.circle_outlined,
                          key: ValueKey('off'),
                          color: line,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
  ]);
}
