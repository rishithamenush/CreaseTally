import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data' show Uint32List;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as image;

import '../domain/scorebook.dart';
import '../l10n/tr.dart';
import 'design.dart' show portraitBackdrop;

const _maxPhotoBytes = 20 * 1024 * 1024;
const _portraitChannel = MethodChannel('creasetally/portrait');
const _noSubject =
    'Choose a clear photo of one player, with their head and shoulders visible.';

Future<String?> pickPlayerPhoto() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.image,
    dialogTitle: tr('Choose a player photo'),
    allowCompression: false,
  );
  if (result == null) return null;
  final file = result.xFiles.single;
  if (await file.length() > _maxPhotoBytes) {
    throw const FormatException('Choose a photo under 20 MB.');
  }
  return preparePlayerPhoto(await file.readAsBytes());
}

Future<String> preparePlayerPhoto(Uint8List bytes) async {
  final frame = await compute(_decodePortrait, bytes);
  Map<Object?, Object?>? mask;
  if (frame.input != null) {
    try {
      mask = await _portraitChannel.invokeMapMethod('personMask', frame.input);
    } on MissingPluginException {
      // Other platforms can still import cutouts and plain-background portraits.
    } on PlatformException {
      // A device may have insufficient resources to run its model. Try the
      // same conservative plain-background extraction used on desktop.
      mask = null;
    }
  }
  return compute(_finishPortrait, (
    pixels: frame.pixels,
    mask: mask,
    cutout: frame.input == null,
  ));
}

({image.Image pixels, Uint8List? input}) _decodePortrait(Uint8List bytes) {
  if (bytes.length > _maxPhotoBytes) {
    throw const FormatException('Choose a photo under 20 MB.');
  }
  final decoder = image.findDecoderForData(bytes);
  if (decoder is! image.JpegDecoder &&
      decoder is! image.PngDecoder &&
      decoder is! image.WebPDecoder) {
    throw const FormatException('Choose a JPEG, PNG or WebP photo.');
  }
  final info = decoder?.startDecode(bytes);
  if (info == null)
    throw const FormatException('This photo could not be opened.');
  if (info.width * info.height > 32000000) {
    throw const FormatException('Choose a photo under 32 megapixels.');
  }
  final original = decoder!.decodeFrame(0);
  if (original == null)
    throw const FormatException('This photo could not be opened.');
  final oriented = original.exif.imageIfd.hasOrientation
      ? image.bakeOrientation(original)
      : original;
  oriented.exif = image.ExifData();
  final scale = math.min(1.0, 640 / math.max(oriented.width, oriented.height));
  final pixels = image
      .copyResize(
        oriented,
        width: math.max(1, (oriented.width * scale).round()),
        height: math.max(1, (oriented.height * scale).round()),
        interpolation: image.Interpolation.average,
      )
      .convert(format: image.Format.uint8, numChannels: 4);
  final clear = pixels.where((p) => p.a < 24).length;
  final cutout = clear > pixels.width * pixels.height * .04;
  return (
    pixels: pixels,
    input: cutout ? null : image.encodeJpg(pixels, quality: 92),
  );
}

// A connected matte for devices without a native person segmenter. Only accept
// a consistent backdrop around the edges, never guess a person's silhouette.
Uint8List _plainBackdrop(image.Image source) {
  final w = source.width, h = source.height;
  final samples = <image.Pixel>[];
  for (var i = 0; i < 20; i++) {
    samples.add(source.getPixel(i * (w - 1) ~/ 19, 0));
    final y = i * (h - 1) ~/ 38;
    samples.add(source.getPixel(0, y));
    samples.add(source.getPixel(w - 1, y));
  }
  int distance(image.Pixel p, image.Pixel q) => math
      .max((p.r - q.r).abs(), math.max((p.g - q.g).abs(), (p.b - q.b).abs()))
      .toInt();
  var support = 0;
  var backdrop = samples.first;
  for (final sample in samples) {
    final count = samples.where((p) => distance(sample, p) <= 30).length;
    if (count > support) {
      support = count;
      backdrop = sample;
    }
  }
  if (support < samples.length * .64) {
    throw const FormatException(
      'Choose a portrait against a plain wall, or a transparent PNG.',
    );
  }
  // Separate hue from brightness so shadows on a plain wall are removed
  // without punching holes into similarly dark hair or kit.
  final wall = samples.where((p) => distance(p, backdrop) <= 30).toList();
  int median(Iterable<int> values) {
    final sorted = values.toList()..sort();
    return sorted[sorted.length ~/ 2];
  }

  final rg = median(wall.map((p) => (p.r - p.g).toInt()));
  final bg = median(wall.map((p) => (p.b - p.g).toInt()));
  int chroma(image.Pixel p) =>
      math.max((p.r - p.g - rg).abs(), (p.b - p.g - bg).abs()).toInt();
  final spread = wall.map(chroma).toList()..sort();
  final tolerance = (spread[spread.length * 9 ~/ 10] + 4).clamp(6, 16);
  final lights = wall.map((p) => p.g.toInt()).toList()..sort();
  final dim = lights[lights.length ~/ 20] - 10;
  final bright = lights[lights.length * 19 ~/ 20] + 10;
  final alpha = Uint8List(w * h)..fillRange(0, w * h, 255);
  final visited = Uint8List(w * h);
  final queue = Int32List(w * h);
  var head = 0, tail = 0;
  void visit(int x, int y) {
    final index = y * w + x;
    if (visited[index] != 0) return;
    visited[index] = 1;
    final pixel = source.getPixel(x, y);
    if (chroma(pixel) > tolerance || pixel.g < dim || pixel.g > bright) return;
    alpha[index] = 0;
    queue[tail++] = index;
  }

  for (var x = 0; x < w; x++) {
    visit(x, 0);
    visit(x, h - 1);
  }
  for (var y = 0; y < h; y++) {
    visit(0, y);
    visit(w - 1, y);
  }
  while (head < tail) {
    final index = queue[head++], x = index % w, y = index ~/ w;
    if (x > 0) visit(x - 1, y);
    if (x + 1 < w) visit(x + 1, y);
    if (y > 0) visit(x, y - 1);
    if (y + 1 < h) visit(x, y + 1);
  }
  final matte = image.Image.fromBytes(
    width: w,
    height: h,
    bytes: alpha.buffer,
    numChannels: 1,
  );
  return image.gaussianBlur(matte, radius: 1).toUint8List();
}

String _finishPortrait(
  ({image.Image pixels, Map<Object?, Object?>? mask, bool cutout}) frame,
) {
  final pixels = frame.pixels, w = pixels.width, h = pixels.height;
  final native = frame.mask;
  Uint8List? alpha;
  if (native != null) {
    final bytes = native['alpha'], mw = native['width'], mh = native['height'];
    if (bytes is! Uint8List ||
        mw is! int ||
        mh is! int ||
        mw < 1 ||
        mh < 1 ||
        bytes.length != mw * mh) {
      throw const FormatException(_noSubject);
    }
    final matte = image.Image.fromBytes(
      width: mw,
      height: mh,
      bytes: bytes.buffer,
      bytesOffset: bytes.offsetInBytes,
      numChannels: 1,
    );
    alpha = image
        .copyResize(
          matte,
          width: w,
          height: h,
          interpolation: image.Interpolation.linear,
        )
        .toUint8List();
  } else if (!frame.cutout) {
    alpha = _plainBackdrop(pixels);
  }

  final background = portraitBackdrop.toARGB32();
  final red = (background >> 16) & 255,
      green = (background >> 8) & 255,
      blue = background & 255;
  final rowCounts = Uint32List(h),
      lefts = Int32List(h)..fillRange(0, h, w),
      rights = Int32List(h);
  var foreground = 0;
  for (final pixel in pixels) {
    final i = pixel.y * w + pixel.x;
    final a = (alpha == null ? 1.0 : alpha[i] / 255) * pixel.a / 255;
    if (a >= .5) {
      foreground++;
      rowCounts[pixel.y]++;
      lefts[pixel.y] = math.min(lefts[pixel.y], pixel.x);
      rights[pixel.y] = math.max(rights[pixel.y], pixel.x);
    }
    pixel.setRgba(
      red + (pixel.r - red) * a,
      green + (pixel.g - green) * a,
      blue + (pixel.b - blue) * a,
      255,
    );
  }
  if (foreground < w * h * .008 || foreground > w * h * .995)
    throw const FormatException(_noSubject);
  final minRow = math.max(1, (w * .008).round());
  final top = rowCounts.indexWhere((n) => n >= minRow);
  final bottom = rowCounts.lastIndexWhere((n) => n >= minRow);
  if (top < 0 || bottom <= top) throw const FormatException(_noSubject);
  final height = bottom - top + 1;
  // Use the upper silhouette to keep the face centered even for landscape shots.
  final upperEnd = math.min(bottom, top + (height * .37).ceil());
  var left = w - 1, right = 0;
  for (var y = top; y <= upperEnd; y++) {
    if (rowCounts[y] >= minRow) {
      left = math.min(left, lefts[y]);
      right = math.max(right, rights[y]);
    }
  }
  final side = math.min(
    height * 1.24,
    math.max(height * .43, (right - left + 1) * 1.65),
  );
  final x0 = (left + right) / 2 - side / 2, y0 = top - side * .115;
  final avatar = image.Image(width: 240, height: 240);
  for (final p in avatar) {
    final x = x0 + (p.x + .5) * side / avatar.width,
        y = y0 + (p.y + .5) * side / avatar.height;
    if (x < 0 || y < 0 || x > w - 1 || y > h - 1) {
      p.setRgb(red, green, blue);
    } else {
      p.set(
        pixels.getPixelInterpolate(
          x,
          y,
          interpolation: image.Interpolation.linear,
        ),
      );
    }
  }
  final photo = base64Encode(image.encodeJpg(avatar, quality: 88));
  if (photo.length > maxPlayerPhotoLength)
    throw const FormatException('This photo could not be resized.');
  return photo;
}
