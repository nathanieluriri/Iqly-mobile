import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/surfaces/notification_content.dart';
import 'package:iqly_mobile/surfaces/notification_picture.dart';
import 'package:iqly_mobile/surfaces/surface_samples.dart';

Future<Uint8List> _cover(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawPaint(ui.Paint()..color = const ui.Color(0xFF0A7D3C));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<(int, int)> _sizeOf(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final image = (await codec.getNextFrame()).image;
  return (image.width, image.height);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a wide cover keeps its own shape, never cropped', () async {
    expect(await _sizeOf(await wholeCover(await _cover(1600, 900))), (
      1200,
      675,
    ));
  });

  test('a square or tall cover sits whole on a wide picture', () async {
    for (final (w, h) in [(800, 800), (600, 1200)]) {
      expect(await _sizeOf(await wholeCover(await _cover(w, h))), (1200, 675));
    }
  });

  testWidgets('storage that never answers does not hold the words back', (
    tester,
  ) async {
    final note = SurfaceSamples(DateTime(2026, 7, 28, 9, 41)).won;
    String? path = 'waiting';
    unawaited(
      notificationPicture(
        note,
        store: (_) => Completer<String?>().future,
      ).then((value) => path = value),
    );
    await tester.pump(const Duration(seconds: 7));
    expect(path, isNull);
  });

  test('every poster the app and both push extensions name is bundled, '
      'and none is spare', () {
    final kotlin = File(
      'android/app/src/main/kotlin/net/iqly/app/IqlyPushArtwork.kt',
    ).readAsStringSync();
    final swift = File(
      'ios/OneSignalNotificationServiceExtension/PushArtwork.swift',
    ).readAsStringSync();
    final bundled = {
      for (final file in Directory('assets/notifications').listSync())
        file.uri.pathSegments.last.replaceAll('.png', ''),
    };
    expect(bundled, hasLength(12));
    for (final name in bundled) {
      expect(kotlin, contains('"$name"'), reason: name);
      expect(swift, contains('"$name"'), reason: name);
    }
    for (final poster in NotificationPoster.values) {
      expect(bundled, contains(poster.name));
    }
  });
}
