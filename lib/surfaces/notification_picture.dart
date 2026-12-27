import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'notification_content.dart';

const _width = 1200;
const _wait = Duration(seconds: 3);
const _waitForAll = Duration(seconds: 6);

/// The file a notification shows its picture from: the business's own cover
/// whole, else the bundled poster of its kind. Null when neither is ready in
/// time, so the words still go out. The push extensions follow the same rule.
Future<String?> notificationPicture(
  SurfaceNotification note, {
  Future<String?> Function(SurfaceNotification note) store = _stored,
}) => store(note).timeout(_waitForAll, onTimeout: () => null);

Future<String?> _stored(SurfaceNotification note) async {
  final cache = DefaultCacheManager();
  final cover = note.cover;
  try {
    Uint8List? bytes;
    if (cover != null) {
      try {
        bytes = await wholeCover(
          cover.startsWith('http')
              ? await (await cache.getSingleFile(cover).timeout(_wait))
                    .readAsBytes()
              : await _asset(cover),
        );
      } on Object {
        bytes = null;
      }
    }
    bytes ??= await _asset(note.poster.asset);
    final file = await cache.putFile(
      'notification-${note.key}',
      bytes,
      fileExtension: 'png',
    );
    return file.path;
  } on Object {
    return null;
  }
}

Future<Uint8List> _asset(String path) async =>
    (await rootBundle.load(path)).buffer.asUint8List();

/// Android crops a big picture that is not wide, so a square or tall cover
/// sits whole on a wide blur of itself.
Future<Uint8List> wholeCover(Uint8List source) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(source);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (w, h) => ui.TargetImageSize(width: w > _width ? _width : w),
  );
  final cover = (await codec.getNextFrame()).image;
  codec.dispose();
  final ratio = cover.width / cover.height;
  final wide = ratio >= 1.6 && ratio <= 2.4;
  final size = wide
      ? ui.Size(cover.width.toDouble(), cover.height.toDouble())
      : const ui.Size(_width + 0.0, _width * 9 / 16);
  final box = ui.Offset.zero & size;
  final from =
      ui.Offset.zero & ui.Size(cover.width.toDouble(), cover.height.toDouble());
  ui.Rect placed(double scale) => ui.Rect.fromCenter(
    center: box.center,
    width: from.width * scale,
    height: from.height * scale,
  );
  final fit = [size.width / from.width, size.height / from.height]..sort();

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, box);
  if (!wide) {
    canvas
      ..clipRect(box)
      ..drawImageRect(
        cover,
        from,
        placed(fit.last),
        ui.Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: 48,
            sigmaY: 48,
            tileMode: ui.TileMode.clamp,
          ),
      );
  }
  canvas.drawImageRect(
    cover,
    from,
    placed(fit.first),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  cover.dispose();
  return data!.buffer.asUint8List();
}
