import 'package:flutter/material.dart' hide Card, Text;
import '../domain/cricket.dart';
import '../domain/deletion.dart';
import 'match_centre.dart';
import 'reports.dart';
import 'setup.dart';
import 'ui.dart';

enum _Sort {
  runs('Runs', 'RUNS', 'run'),
  wickets('Wickets', 'WKTS', 'wkt'),
  matches('Matches', 'MATCHES', 'match'),
  name('Name', 'RUNS', 'run');

  const _Sort(this.label, this.unit, this.one);
  final String label, unit, one;
  String count(int n) =>
      plural(n, one, this == _Sort.matches ? 'matches' : null);

  int value(Record r) => switch (this) {
    _Sort.name || _Sort.runs => r.runs,
    _Sort.wickets => r.wickets,
    _Sort.matches => r.matches,
  };
}

/// Club roster as a searchable leaderboard. Sorting by a stat ranks players
/// and shows that stat on the right of each row.
class RosterPage extends StatefulWidget {
  const RosterPage({super.key});
  @override
  State<RosterPage> createState() => _RosterPageState();
}

class _RosterPageState extends State<RosterPage> {
  final search = TextEditingController();
  var sort = _Sort.runs;
  var showArchived = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> remove(RowData p) async {
    if (await confirm(
      context,
      'Delete player?',
      'Remove ${book.name(p['id'])} from the roster? Existing scorecards keep this player’s name and figures. You can restore it for 30 days.',
      'Delete',
    )) {
      if (await save((b) => deleteRosterPlayer(b, p['id']))) {
        notice('Moved to Recently deleted');
      }
    }
  }

  // Listens to the scorebook and the language itself: Home builds this page
  // as a const widget, so changes elsewhere would not otherwise rebuild it.
  @override
  Widget build(BuildContext context) => watch(() => _build(context));

  Widget _build(BuildContext context) {
    final all = book.roster.toList();
    final career = records(book.days, [for (final p in all) p['id']]);
    final active = all.where((p) => !p['archived']).toList();
    final archived = all.where((p) => p['archived'] == true).toList();
    final q = search.text.trim().toLowerCase();
    bool matches(RowData p) =>
        q.isEmpty ||
        book.name(p['id']).toLowerCase().contains(q) ||
        '${p['nickname'] ?? ''}'.toLowerCase().contains(q);
    int compare(RowData a, RowData b) {
      if (sort != _Sort.name) {
        final byStat = sort
            .value(career[b['id']]!)
            .compareTo(sort.value(career[a['id']]!));
        if (byStat != 0) {
          return byStat;
        }
      }
      return book
          .name(a['id'])
          .toLowerCase()
          .compareTo(book.name(b['id']).toLowerCase());
    }

    final shown = active.where(matches).toList()..sort(compare);
    final shownArchived = archived.where(matches).toList()..sort(compare);
    String? leader(int Function(Record r) value) {
      final ranked = active.where((p) => value(career[p['id']]!) > 0).toList()
        ..sort(
          (a, b) => value(career[b['id']]!).compareTo(value(career[a['id']]!)),
        );
      return ranked.firstOrNull?['id'];
    }

    final topBat = leader((r) => r.runs), topBall = leader((r) => r.wickets);
    final runs = active.fold<int>(0, (n, p) => n + career[p['id']]!.runs);
    final wickets = active.fold<int>(0, (n, p) => n + career[p['id']]!.wickets);

    final peak = active.fold<int>(
      0,
      (n, p) =>
          n > sort.value(career[p['id']]!) ? n : sort.value(career[p['id']]!),
    );
    final podium = (active.toList()..sort(compare))
        .where((p) => sort.value(career[p['id']]!) > 0)
        .take(3)
        .toList();

    Widget playerRow(RowData p, int? rank) => _PlayerRow(
      player: p,
      record: career[p['id']]!,
      peak: peak,
      rank: rank,
      sort: sort,
      topBat: p['id'] == topBat,
      topBall: p['id'] == topBall,
      onDelete: () => remove(p),
    );

    return body([
      const SizedBox(height: 6),
      PitchPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sort == _Sort.name || podium.length < 3
                            ? 'SQUAD'
                            : 'LEADERBOARD · ${sort.label.toUpperCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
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
                        style: titleStyle(22, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  tooltip: tr('Add player'),
                  onPressed: () => editPlayer(context),
                  style: IconButton.styleFrom(
                    backgroundColor: lime,
                    foregroundColor: board,
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
              ],
            ),
            if (podium.length == 3) ...[
              const SizedBox(height: 22),
              _Podium([
                for (final p in podium)
                  (p, sort.count(sort.value(career[p['id']]!))),
              ]),
            ],
            const SizedBox(height: 18),
            boardStats([
              ('${active.length}', active.length == 1 ? 'Player' : 'Players'),
              ('$runs', 'Club runs'),
              ('$wickets', 'Club wickets'),
            ]),
          ],
        ),
      ),
      if (all.isEmpty) ...[
        const SizedBox(height: 4),
        emptyState(
          Icons.groups_outlined,
          'No players yet',
          'Add your teammates once, then select them for each matchday.',
          cta: action(
            'Add your first player',
            Icons.person_add_alt_1_rounded,
            () => editPlayer(context),
          ),
        ),
      ] else ...[
        if (all.length > 5) ...[
          const SizedBox(height: 6),
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tr('Search players'),
              prefixIcon: const Icon(Icons.search_rounded, color: muted),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Clear search'),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => setState(search.clear),
                    ),
              filled: true,
              fillColor: surface,
            ),
          ),
        ],
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text('Sort by', style: labelStyle.copyWith(fontSize: 13)),
              const SizedBox(width: 10),
              for (final s in _Sort.values) ...[
                ChoiceChip(
                  label: Text(s.label),
                  selected: s == sort,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontWeight: s == sort ? FontWeight.w700 : FontWeight.w500,
                    color: s == sort ? brand : ink,
                  ),
                  side: BorderSide(color: s == sort ? brand : line),
                  onSelected: (_) => setState(() => sort = s),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Surface(
            child: Text(
              q.isEmpty
                  ? 'Every player is archived.'
                  : 'No players match “${search.text.trim()}”.',
              style: const TextStyle(color: muted),
            ),
          )
        else
          Group([
            for (final (i, p) in shown.indexed)
              playerRow(p, sort == _Sort.name ? null : i + 1),
          ]),
        if (shownArchived.isNotEmpty) ...[
          heading(
            'Archived',
            trailing: TextButton(
              onPressed: () => setState(() => showArchived = !showArchived),
              child: Text(
                showArchived ? 'Hide' : 'Show ${shownArchived.length}',
              ),
            ),
          ),
          if (showArchived)
            Opacity(
              opacity: .7,
              child: Group([for (final p in shownArchived) playerRow(p, null)]),
            ),
        ],
      ],
    ]);
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.record,
    required this.peak,
    required this.rank,
    required this.sort,
    required this.topBat,
    required this.topBall,
    required this.onDelete,
  });
  final RowData player;
  final Record record;
  final int peak;
  final int? rank;
  final _Sort sort;
  final bool topBat, topBall;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = player, r = record, id = p['id'] as String;
    final archived = p['archived'] == true;
    final nickname = '${p['nickname'] ?? ''}'.trim();
    final detail = archived
        ? 'Archived'
        : r.matches == 0
        ? 'No matches yet'
        : [
            plural(r.matches, 'match', 'matches'),
            if (r.innings > 0) 'HS ${r.high}',
            if (r.bowled > 0) 'Best ${r.figures}',
          ].join(' · ');
    final badge = topBat
        ? (const BatIcon(color: board, size: 12), 'Top run scorer')
        : topBall
        ? (
            const Icon(Icons.sports_baseball, color: board, size: 12),
            'Top wicket taker',
          )
        : null;
    return InkWell(
      onTap: () => go(context, Profile(id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 2, 12),
        child: Row(
          children: [
            if (rank != null)
              SizedBox(
                width: 24,
                child: Text(
                  '$rank',
                  style: numStyle(14, color: rank! <= 3 ? ink : faint),
                ),
              ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                PlayerAvatar(
                  key: ValueKey(id),
                  slot: p['avatarSlot'] ?? 0,
                  photo: p['photo'],
                  size: 46,
                ),
                if (badge != null)
                  Positioned(
                    right: -3,
                    bottom: -3,
                    child: Tooltip(
                      message: badge.$2,
                      child: Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: lime,
                          shape: BoxShape.circle,
                          border: Border.all(color: surface, width: 2),
                        ),
                        child: badge.$1,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.name(id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  if (nickname.isNotEmpty && nickname != book.name(id))
                    Text(
                      '“$nickname”',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: muted),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: muted),
                  ),
                  if (!archived) ...[
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: peak == 0 ? 0 : sort.value(r) / peak,
                        minHeight: 4,
                        color: rank != null && rank! <= 3
                            ? medal(rank!)
                            : brand,
                        backgroundColor: canvas,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${sort.value(r)}',
                  style: numStyle(20, color: archived ? muted : ink),
                ),
                const SizedBox(height: 2),
                Text(
                  sort.unit,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .5,
                    color: faint,
                  ),
                ),
              ],
            ),
            PopupMenuButton<String>(
              tooltip: tr('Player options'),
              icon: const Icon(Icons.more_vert_rounded, color: faint),
              onSelected: (v) => switch (v) {
                'profile' => go(context, Profile(id)),
                'edit' => editPlayer(context, existing: p),
                _ => onDelete(),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'profile', child: Text('View profile')),
                PopupMenuItem(value: 'edit', child: Text('Edit player')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete player', style: TextStyle(color: out)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Top three on steps, the leader in the middle.
class _Podium extends StatelessWidget {
  const _Podium(this.top);
  final List<(RowData, String)> top;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final rank in [2, 1, 3])
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => go(context, Profile(top[rank - 1].$1['id'])),
            child: Column(
              children: [
                MedalAvatar(top[rank - 1].$1, rank, size: rank == 1 ? 64 : 50),
                const SizedBox(height: 14),
                Text(
                  shortName(book.name(top[rank - 1].$1['id'])),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  top[rank - 1].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: numStyle(
                    13,
                    color: rank == 1 ? lime : boardText,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: switch (rank) {
                    1 => 54.0,
                    2 => 38.0,
                    _ => 26.0,
                  },
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.topCenter,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(8),
                    ),
                    border: Border(
                      top: BorderSide(color: medal(rank), width: 3),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: .13),
                        Colors.white.withValues(alpha: .02),
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '$rank',
                    style: numStyle(
                      rank == 1 ? 20 : 16,
                      color: Colors.white.withValues(alpha: .55),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}
