import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

const int kMaxCoverBytes = 32 * 1024 * 1024;
const String _kBrowserUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const String _kImageAcceptHeader =
    'image/gif,image/png,image/jpeg,image/webp;q=0.85,image/*;q=0.7,*/*;q=0.5';

String? _detectImageExtensionFromBytes(List<int> raw) {
  if (_isGifBytes(raw)) return '.gif';
  if (raw.length >= 8 &&
      raw[0] == 0x89 &&
      raw[1] == 0x50 &&
      raw[2] == 0x4E &&
      raw[3] == 0x47 &&
      raw[4] == 0x0D &&
      raw[5] == 0x0A &&
      raw[6] == 0x1A &&
      raw[7] == 0x0A) {
    return '.png';
  }
  if (raw.length >= 3 && raw[0] == 0xFF && raw[1] == 0xD8 && raw[2] == 0xFF) {
    return '.jpg';
  }
  if (raw.length >= 12 &&
      raw[0] == 0x52 &&
      raw[1] == 0x49 &&
      raw[2] == 0x46 &&
      raw[3] == 0x46 &&
      raw[8] == 0x57 &&
      raw[9] == 0x45 &&
      raw[10] == 0x42 &&
      raw[11] == 0x50) {
    return '.webp';
  }
  if (raw.length >= 2 && raw[0] == 0x42 && raw[1] == 0x4D) {
    return '.bmp';
  }
  return null;
}

/// Unwraps common search-engine image-redirect URLs (e.g. Google Images
/// `imgres?imgurl=...` or Bing `mediaurl=...`) back to the underlying image URL.
String unwrapDroppedImageUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return trimmed;
  }
  for (final param in const ['imgurl', 'mediaurl']) {
    final nested = uri.queryParameters[param]?.trim();
    if (nested != null && nested.isNotEmpty) {
      final parsed = Uri.tryParse(nested);
      if (parsed != null &&
          (parsed.isScheme('https') || parsed.isScheme('http')) &&
          parsed.host.isNotEmpty) {
        return nested;
      }
    }
  }
  return trimmed;
}

bool _looksLikeHtmlBytes(List<int> bytes) {
  var i = 0;
  while (i < bytes.length &&
      i < 64 &&
      (bytes[i] == 0x20 ||
          bytes[i] == 0x09 ||
          bytes[i] == 0x0A ||
          bytes[i] == 0x0D ||
          bytes[i] == 0xEF ||
          bytes[i] == 0xBB ||
          bytes[i] == 0xBF)) {
    i++;
  }
  if (i >= bytes.length) return false;
  return bytes[i] == 0x3C; // '<'
}

String? _extractMetaImageUrlFromHtml(String html, Uri baseUri) {
  final metaPattern = RegExp(
    r'<meta\b[^>]*>',
    caseSensitive: false,
    multiLine: true,
  );
  final attrPattern = RegExp(
    r'''([a-zA-Z0-9_:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
  );

  String? fallbackImage;
  for (final match in metaPattern.allMatches(html)) {
    final tag = match.group(0)!;
    String? key;
    String? content;
    for (final attr in attrPattern.allMatches(tag)) {
      final name = attr.group(1)!.toLowerCase();
      final value = (attr.group(2) ?? attr.group(3) ?? attr.group(4) ?? '')
          .replaceAll('&amp;', '&')
          .trim();
      if (name == 'property' || name == 'name') {
        key = value.toLowerCase();
      } else if (name == 'content') {
        content = value;
      }
    }
    if (key == null || content == null || content.isEmpty) continue;
    const allowedKeys = {
      'og:image',
      'og:image:secure_url',
      'og:image:url',
      'twitter:image',
      'twitter:image:src',
    };
    if (!allowedKeys.contains(key)) continue;
    final resolved = baseUri.resolve(content);
    if (!(resolved.isScheme('https') || resolved.isScheme('http')) ||
        resolved.host.isEmpty) {
      continue;
    }
    final urlStr = resolved.toString();
    if (resolved.path.toLowerCase().endsWith('.gif')) {
      return urlStr;
    }
    fallbackImage ??= urlStr;
  }
  return fallbackImage;
}

/// Decodes a `data:image/...;base64,...` URI (e.g., dragged from Google Images
/// in a browser) into a temporary local image/GIF file.
Future<String> materializeDataImageUriToTemp(String dataUri) async {
  final trimmed = dataUri.trim();
  final lowerPrefix = trimmed
      .substring(0, trimmed.length < 96 ? trimmed.length : 96)
      .toLowerCase();
  final marker = lowerPrefix.indexOf(';base64,');
  if (!lowerPrefix.startsWith('data:image/') || marker < 0) {
    throw const FormatException('Invalid data image URI.');
  }
  final encoded = trimmed
      .substring(marker + ';base64,'.length)
      .replaceAll(RegExp(r'\s+'), '');
  if (encoded.isEmpty) {
    throw const FormatException('Empty base64 image payload.');
  }
  final bytes = base64Decode(encoded);
  if (bytes.isEmpty || bytes.length > kMaxCoverBytes) {
    throw const FormatException('Invalid image payload size.');
  }
  final ext = _detectImageExtensionFromBytes(bytes);
  if (ext == null) {
    throw const FormatException('Unsupported data image format.');
  }
  final digest = sha256.convert(bytes).toString().substring(0, 16);
  final dir = Directory(p.join(Directory.systemTemp.path, 'sona_drop_cache'));
  await dir.create(recursive: true);
  final out = File(p.join(dir.path, 'cover-$digest$ext'));
  await out.writeAsBytes(bytes, flush: true);
  return out.path;
}

Future<({int statusCode, Uint8List bytes})> _fetchDroppedBytes(
  HttpClient client,
  Uri uri, {
  String? referer,
}) async {
  final request = await client.getUrl(uri).timeout(const Duration(seconds: 12));
  request.followRedirects = true;
  request.maxRedirects = 6;
  request.headers.set(HttpHeaders.userAgentHeader, _kBrowserUserAgent);
  request.headers.set(HttpHeaders.acceptHeader, _kImageAcceptHeader);
  if (referer != null && referer.isNotEmpty) {
    request.headers.set(HttpHeaders.refererHeader, referer);
  }
  final response = await request.close().timeout(const Duration(seconds: 15));
  if (response.contentLength > kMaxCoverBytes) {
    await response.drain<void>();
    throw const FormatException('Cover image exceeds size limit.');
  }
  final builder = BytesBuilder(copy: false);
  var total = 0;
  await for (final chunk in response.timeout(const Duration(seconds: 15))) {
    total += chunk.length;
    if (total > kMaxCoverBytes) {
      throw const FormatException('Cover image exceeds size limit.');
    }
    builder.add(chunk);
  }
  return (statusCode: response.statusCode, bytes: builder.takeBytes());
}

/// Downloads an `http(s)://` image or animated GIF dropped from a browser/app
/// into a temporary local file after verifying size and magic bytes.
///
/// Uses a standard browser `User-Agent`, retries with a same-origin `Referer`
/// if a CDN blocks hotlinking with HTTP 403, unwraps Google/Bing image redirect
/// URLs, and extracts `og:image` / `twitter:image` once if a GIF/image share
/// page (such as Tenor or Giphy) was dropped instead of the direct `<img>`.
Future<String> downloadDroppedCoverToTemp(
  String rawUrl, {
  HttpClient Function()? httpClientFactory,
  int maxHtmlFollows = 1,
}) async {
  final normalized = unwrapDroppedImageUrl(rawUrl);
  final uri = Uri.tryParse(normalized);
  if (uri == null ||
      !(uri.isScheme('https') || uri.isScheme('http')) ||
      uri.host.isEmpty) {
    throw const FormatException('Only http(s):// image URLs are supported.');
  }
  final client = (httpClientFactory?.call() ?? HttpClient())
    ..connectionTimeout = const Duration(seconds: 12)
    ..userAgent = _kBrowserUserAgent;
  try {
    var result = await _fetchDroppedBytes(client, uri);
    if (result.statusCode == HttpStatus.forbidden) {
      result = await _fetchDroppedBytes(client, uri, referer: '${uri.origin}/');
    }
    if (result.statusCode < 200 || result.statusCode >= 300) {
      throw const FormatException('Cover image download failed.');
    }
    final bytes = result.bytes;
    final ext = _detectImageExtensionFromBytes(bytes);
    if (ext == null) {
      if (maxHtmlFollows > 0 &&
          bytes.length <= 512 * 1024 &&
          _looksLikeHtmlBytes(bytes)) {
        final html = utf8.decode(bytes, allowMalformed: true);
        final metaUrl = _extractMetaImageUrlFromHtml(html, uri);
        if (metaUrl != null && metaUrl != normalized) {
          return await downloadDroppedCoverToTemp(
            metaUrl,
            httpClientFactory: httpClientFactory,
            maxHtmlFollows: maxHtmlFollows - 1,
          );
        }
      }
      throw const FormatException('Dropped URL did not return an image.');
    }
    final digest = sha256.convert(bytes).toString().substring(0, 16);
    final dir = Directory(p.join(Directory.systemTemp.path, 'sona_drop_cache'));
    await dir.create(recursive: true);
    final out = File(p.join(dir.path, 'cover-$digest$ext'));
    await out.writeAsBytes(bytes, flush: true);
    return out.path;
  } finally {
    client.close(force: true);
  }
}

/// Resolves any dropped image/GIF input (`data:image/`, `http(s)://`, `file://`,
/// or a local filesystem path) into a verified existing local [File].
Future<File> resolveDroppedImageToLocalFile(
  String rawInput, {
  HttpClient Function()? httpClientFactory,
}) async {
  final trimmed = rawInput.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('Empty cover drop input.');
  }
  final lowerPrefix = trimmed
      .substring(0, trimmed.length < 96 ? trimmed.length : 96)
      .toLowerCase();
  final isDataImage =
      lowerPrefix.startsWith('data:image/') && lowerPrefix.contains(';base64,');
  final uri = isDataImage ? null : Uri.tryParse(trimmed);
  final isWebUrl =
      uri != null &&
      (uri.isScheme('https') || uri.isScheme('http')) &&
      uri.host.isNotEmpty;

  final String localPath;
  if (isDataImage) {
    localPath = await materializeDataImageUriToTemp(trimmed);
  } else if (isWebUrl) {
    localPath = await downloadDroppedCoverToTemp(
      trimmed,
      httpClientFactory: httpClientFactory,
    );
  } else if (uri != null && uri.isScheme('file')) {
    localPath = File.fromUri(uri).path;
  } else {
    localPath = trimmed;
  }
  final file = File(localPath);
  if (!await file.exists()) {
    throw const FormatException('Dropped cover file does not exist.');
  }
  return file;
}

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
    final parsed = Uri.tryParse(uri);
    final path = parsed != null && parsed.isScheme('file')
        ? File.fromUri(parsed).path
        : uri;
    return Isolate.run(() => _storeCover(path, folder, stem));
  }

  Future<void> discard(String previous) async {
    final parsed = Uri.tryParse(previous);
    final old = parsed != null && parsed.isScheme('file')
        ? File.fromUri(parsed)
        : File(previous);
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

/// Persists dropped/picked custom profile images and animated GIFs into a
/// profile-local folder so temp-directory cleanup never breaks profile avatars.
final class ProfileAvatarStore {
  ProfileAvatarStore(String account, {String? root})
    : folder = p.join(
        root ??
            Platform.environment['LOCALAPPDATA'] ??
            Directory.systemTemp.path,
        'ytmusic_client',
        'profile_avatars',
        account,
      ),
      stem = 'avatar';

  final String folder;
  final String stem;

  Future<String> importFile(String pathOrUri) async {
    final parsed = Uri.tryParse(pathOrUri);
    final path = parsed != null && parsed.isScheme('file')
        ? File.fromUri(parsed).path
        : pathOrUri;
    final storedUri = await Isolate.run(() => _storeCover(path, folder, stem));
    return File.fromUri(Uri.parse(storedUri)).path;
  }

  Future<void> discard(String previousPath) async {
    final parsed = Uri.tryParse(previousPath);
    final old = parsed != null && parsed.isScheme('file')
        ? File.fromUri(parsed)
        : File(previousPath);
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

bool _hasValidGifStructure(List<int> raw) {
  if (!_isGifBytes(raw) || raw.length < 14) return false;
  final width = raw[6] | (raw[7] << 8);
  final height = raw[8] | (raw[9] << 8);
  if (width <= 0 || height <= 0) return false;
  // Require GIF trailer byte (0x3B) near the end of the file.
  final minScan = raw.length > 64 ? raw.length - 64 : 13;
  for (var i = raw.length - 1; i >= minScan && i >= 13; i--) {
    if (raw[i] == 0x3B) return true;
  }
  return false;
}

// Keep a private local copy so moving the original image/GIF cannot break playlists.
Future<String> _storeCover(String path, String folder, String stem) async {
  final source = File(path);
  if (await source.length() > kMaxCoverBytes) throw const FormatException();
  final rawBytes = await source.readAsBytes();

  // Preserve animated GIFs losslessly so frame timing and transparency stay intact.
  if (_isGifBytes(rawBytes)) {
    var validGif = false;
    try {
      final decodedGif = img.decodeGif(rawBytes);
      validGif =
          decodedGif != null && decodedGif.width > 0 && decodedGif.height > 0;
    } catch (_) {
      validGif = _hasValidGifStructure(rawBytes);
    }
    if (!validGif) {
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
