import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Card, Text;
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import '../domain/cricket.dart';
import '../domain/match_summary.dart';
import '../domain/scorebook.dart';
import 'match_poster.dart';
import 'reports.dart';
import 'ui.dart';

/// Renders the poster inside [boundary] to PNG bytes at its full size.
Future<Uint8List> capturePoster(GlobalKey boundary) async {
  // Let a pending rebuild (for example a format switch) paint first.
  if (WidgetsBinding.instance.hasScheduledFrame) {
    await WidgetsBinding.instance.endOfFrame;
  }
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await render.toImage();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

String posterFileName(RowData m) {
  final s = MatchSummary(m);
  final teams =
      [
            for (final i in [0, 1]) posterTeamName(s, i),
          ]
          .map((n) => n.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'))
          .join('-v-')
          .replaceAll(RegExp(r'-+'), '-');
  return 'creasetally-$teams.png';
}

/// Preview the match graphic, then save it or hand it to Facebook and other
/// apps through the system share sheet.
class ShareMatch extends StatefulWidget {
  const ShareMatch(this.day, this.id, {super.key});
  final String day, id;
  @override
  State<ShareMatch> createState() => _ShareMatchState();
}

class _ShareMatchState extends State<ShareMatch> {
  final boundary = GlobalKey(debugLabel: 'poster');
  PosterFormat format = PosterFormat.portrait;
  bool working = false;

  RowData get match => matchIn(book.data, widget.day, widget.id);

  Future<void> run(Future<void> Function(Uint8List png) task) async {
    if (working) {
      return;
    }
    setState(() => working = true);
    try {
      await task(await capturePoster(boundary));
    } catch (e) {
      notice('Could not create the image. $e');
    } finally {
      if (mounted) {
        setState(() => working = false);
      }
    }
  }

  Future<void> saveImage(Uint8List png) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: tr('Save match image'),
      fileName: posterFileName(match),
      type: FileType.custom,
      allowedExtensions: ['png'],
      bytes: png,
    );
    if (path == null) {
      return;
    }
    if (!kIsWeb && !Platform.isAndroid && !Platform.isIOS) {
      await File(path).writeAsBytes(png, flush: true);
    }
    notice('Image saved');
  }

  Future<void> shareImage(Uint8List png, Rect? origin) async {
    final m = match;
    await Share.shareXFiles(
      [XFile.fromData(png, mimeType: 'image/png', name: posterFileName(m))],
      text: shareCaption(m),
      fileNameOverrides: [posterFileName(m)],
      sharePositionOrigin: origin,
    );
  }

  @override
  Widget build(BuildContext c) => watch(() {
    final m = match, d = dayIn(book.data, widget.day);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Share match'),
        actions: [
          IconButton(
            tooltip: tr('Share scorecard as text'),
            icon: const Icon(Icons.notes_rounded),
            onPressed: () => Share.share(scoreText(m, cards(m))),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            SegmentedButton<PosterFormat>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                backgroundColor: surface,
                selectedBackgroundColor: brandTint,
                selectedForegroundColor: brand,
                side: const BorderSide(color: line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              segments: [
                for (final f in PosterFormat.values)
                  ButtonSegment(
                    value: f,
                    label: Text(f.label),
                    icon: Icon(
                      f == PosterFormat.portrait
                          ? Icons.crop_portrait_rounded
                          : Icons.crop_square_rounded,
                      size: 18,
                    ),
                  ),
              ],
              selected: {format},
              onSelectionChanged: (s) => setState(() => format = s.single),
            ),
            const SizedBox(height: 6),
            Text(
              '${format.size.width.toInt()} × ${format.size.height.toInt()} px · best size for a Facebook feed post',
              textAlign: TextAlign.center,
              style: labelStyle,
            ),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: AspectRatio(
                  aspectRatio: format.size.aspectRatio,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: ink.withValues(alpha: .12),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: FittedBox(
                        child: RepaintBoundary(
                          key: boundary,
                          child: MatchPoster(match: m, day: d, format: format),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottomBar(
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: working ? null : () => run(saveImage),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.download_rounded, size: 20),
                label: const Text('Save image'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 1,
              child: Builder(
                builder: (b) => FilledButton.icon(
                  onPressed: working
                      ? null
                      : () {
                          final box = b.findRenderObject() as RenderBox?;
                          final origin = box == null
                              ? null
                              : box.localToGlobal(Offset.zero) & box.size;
                          run((png) => shareImage(png, origin));
                        },
                  icon: working
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.ios_share_rounded, size: 20),
                  label: const Text('Share image'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  });
}

/// Post text that goes with the image.
String shareCaption(RowData m) {
  final cs = cards(m);
  final s = MatchSummary(m);
  final names = [
    for (final i in [0, 1]) posterTeamName(s, i),
  ];
  return [
    '${names.join(' v ')} · ${tr('${m['overs']}-over match')}',
    for (final (i, c) in cs.indexed)
      '${names[i]} ${c.score} (${tr('${overs(c.balls)} ov')})',
    tr(s.decided || m['state'] != 'Live' ? posterStatus(s) : resultText(m, cs)),
    '#cricket #CreaseTally',
  ].join('\n');
}
