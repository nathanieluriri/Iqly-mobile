import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

/// The system share sheet. The real one wraps share_plus with the PNG;
/// the demo keeps what it was asked to share.
abstract class ShareService {
  Future<void> shareImage(Uint8List png, {required String name, String? text});

  /// The named target opens the system share sheet with the PNG attached.
  Future<void> shareImageTo(
    ShareApp app,
    Uint8List png, {
    required String name,
    String? text,
  });

  /// Into the photo library; false when the person refused access.
  Future<bool> saveImage(Uint8List png, {required String name});
}

class DemoShareService implements ShareService {
  final shared = <({String name, String? text, int bytes})>[];

  @override
  Future<void> shareImage(
    Uint8List png, {
    required String name,
    String? text,
  }) async {
    shared.add((name: name, text: text, bytes: png.length));
  }

  final sharedTo = <({ShareApp app, String name, String? text, int bytes})>[];
  final saved = <({String name, int bytes})>[];

  @override
  Future<void> shareImageTo(
    ShareApp app,
    Uint8List png, {
    required String name,
    String? text,
  }) async {
    sharedTo.add((app: app, name: name, text: text, bytes: png.length));
  }

  @override
  Future<bool> saveImage(Uint8List png, {required String name}) async {
    saved.add((name: name, bytes: png.length));
    return true;
  }
}

class DeviceShareService implements ShareService {
  const DeviceShareService();

  @override
  Future<void> shareImage(
    Uint8List png, {
    required String name,
    String? text,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: [name],
        text: text,
      ),
    );
  }

  @override
  Future<void> shareImageTo(
    ShareApp app,
    Uint8List png, {
    required String name,
    String? text,
  }) {
    // File attachments go through the system sheet on every target.
    return shareImage(png, name: name, text: text);
  }

  @override
  Future<bool> saveImage(Uint8List png, {required String name}) async {
    try {
      final imageName = name.endsWith('.png')
          ? name.substring(0, name.length - 4)
          : name;
      await Gal.putImageBytes(png, name: imageName);
      return true;
    } on GalException {
      return false;
    }
  }
}

final shareServiceProvider = Provider<ShareService>(
  (ref) => DemoShareService(),
);

/// The apps the share sheet offers by name (Exp/ShareTarget).
enum ShareApp { whatsapp, instagram, x, telegram }
