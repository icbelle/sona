import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

final class PlaylistCoverStore {
  PlaylistCoverStore(String account, String id, {String? root})
    : folder = p.join(
        root ??
            Platform.environment['LOCALAPPDATA'] ??
            Directory.systemTemp.path,
        'ytmusic_client',
        'playlist_covers',
        account,
      ),
      stem = sha256.convert(utf8.encode(id)).toString();

  final String folder;
  final String stem;

  Future<String> importFile(String uri) {
    final path = File.fromUri(Uri.parse(uri)).path;
    return Isolate.run(() => _storeCover(path, folder, stem));
  }

  Future<void> discard(String previous) async {
    final old = File.fromUri(Uri.parse(previous));
    if (p.equals(old.parent.path, folder) &&
        p.basename(old.path).startsWith('$stem-')) {
      try {
        await old.delete();
      } on FileSystemException {
        /* Already removed or in use. */
      }
    }
  }
}

bool _isGifBytes(List<int> raw) {
  if (raw.length < 6) return false;
  return raw[0] == 0x47 && // G
      raw[1] == 0x49 && // I
      raw[2] == 0x46 && // F
      raw[3] == 0x38 && // 8
      (raw[4] == 0x37 || raw[4] == 0x39) && // 7 or 9
      raw[5] == 0x61; // a
}

// Keep a private local copy so moving the original image/GIF cannot break playlists.
Future<String> _storeCover(String path, String folder, String stem) async {
  final source = File(path);
  if (await source.length() > 32 * 1024 * 1024) throw const FormatException();
  final rawBytes = await source.readAsBytes();

  // Preserve animated GIFs losslessly so frame timing and transparency stay intact.
  if (_isGifBytes(rawBytes)) {
    final img.Image? decodedGif;
    try {
      decodedGif = img.decodeGif(rawBytes);
    } catch (_) {
      throw const FormatException();
    }
    if (decodedGif == null || decodedGif.width <= 0 || decodedGif.height <= 0) {
      throw const FormatException();
    }
    final digest = sha256.convert(rawBytes);
    await Directory(folder).create(recursive: true);
    final target = File(p.join(folder, '$stem-$digest.gif'));
    await target.writeAsBytes(rawBytes, flush: true);
    return target.uri.toString();
  }

  final decoded = img.decodeImage(rawBytes, frame: 0);
  if (decoded == null) throw const FormatException();
  final image = img.bakeOrientation(decoded);
  final edge = (image.width < image.height ? image.width : image.height).clamp(
    1,
    800,
  );
  final square = img.copyResizeCropSquare(
    image,
    size: edge,
    interpolation: img.Interpolation.linear,
  );
  final bytes = img.encodeJpg(square, quality: 92);
  final digest = sha256.convert(bytes);
  await Directory(folder).create(recursive: true);
  final target = File(p.join(folder, '$stem-$digest.jpg'));
  await target.writeAsBytes(bytes, flush: true);
  return target.uri.toString();
}
