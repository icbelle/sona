import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'update_models.dart';

abstract interface class UpdateService {
  Future<AppReleaseInfo?> checkLatestRelease({required String currentVersion});
  Future<File> downloadInstaller(
    AppReleaseInfo release, {
    required void Function(double progress) onProgress,
  });
  Future<void> launchInstallerAndExit(File installerFile);
}

final class UpdateCheckException implements Exception {
  const UpdateCheckException(this.message, {this.repositoryMissing = false});

  final String message;
  final bool repositoryMissing;

  @override
  String toString() => message;
}

final class GitHubUpdateService implements UpdateService {
  GitHubUpdateService({
    required this._client,
    required this.repo,
    Directory? tempDirectory,
    this._beforeExit,
    this.minInstallerBytes = defaultMinInstallerBytes,
    this.postLaunchDelay = defaultPostLaunchDelay,
    Future<Process> Function(
      String executable,
      List<String> arguments, {
      ProcessStartMode mode,
    })?
    startProcess,
    void Function(int code)? exitProcess,
  }) : _tempDirectory = tempDirectory ?? Directory.systemTemp,
       _startProcess = startProcess ?? _defaultStartProcess,
       _exitProcess = exitProcess ?? exit;

  static const int defaultMinInstallerBytes = 1024 * 1024;
  static const Duration defaultPostLaunchDelay = Duration(milliseconds: 250);
  static const List<String> installerLaunchArgs = [
    '--update',
    '/CLOSEAPPLICATIONS',
    '/RESTARTAPPLICATIONS',
    '/SONAUPDATE=1',
  ];

  static const _requestTimeout = Duration(seconds: 8);
  static const _downloadTimeout = Duration(seconds: 30);
  static final _repoPattern = RegExp(r'^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$');
  static final _exePattern = RegExp(
    r'^[A-Za-z0-9_-][A-Za-z0-9_.+-]*\.exe$',
    caseSensitive: false,
  );
  static final _sha256Pattern = RegExp(
    r'^sha256:([a-f0-9]{64})$',
    caseSensitive: false,
  );

  final http.Client _client;
  final Directory _tempDirectory;
  final Future<void> Function()? _beforeExit;
  final int minInstallerBytes;
  final Duration postLaunchDelay;
  final Future<Process> Function(
    String executable,
    List<String> arguments, {
    ProcessStartMode mode,
  })
  _startProcess;
  final void Function(int code) _exitProcess;
  final String repo;

  static Future<Process> _defaultStartProcess(
    String executable,
    List<String> arguments, {
    ProcessStartMode mode = ProcessStartMode.detached,
  }) => Process.start(executable, arguments, mode: mode);

  /// Verifies the downloaded installer exists, meets the minimum binary size,
  /// and starts with the Windows PE `MZ` magic bytes (rejecting HTML error pages).
  static Future<void> validateInstallerFile(
    File file, {
    int minBytes = defaultMinInstallerBytes,
  }) async {
    if (!await file.exists()) {
      throw const HttpException('Installer file does not exist.');
    }
    final length = await file.length();
    if (length < minBytes) {
      throw HttpException(
        'Installer file is unexpectedly small ($length bytes; expected at least $minBytes bytes).',
      );
    }
    final raf = await file.open(mode: FileMode.read);
    try {
      final header = await raf.read(2);
      if (header.length < 2 || header[0] != 0x4D || header[1] != 0x5A) {
        throw const HttpException(
          'Downloaded installer is not a valid Windows executable (missing MZ header).',
        );
      }
    } finally {
      await raf.close();
    }
  }

  @override
  Future<AppReleaseInfo?> checkLatestRelease({
    required String currentVersion,
  }) async {
    if (!_repoPattern.hasMatch(repo)) {
      throw const UpdateCheckException(
        'No GitHub releases repository configured.',
        repositoryMissing: true,
      );
    }
    final response = await _client
        .get(
          Uri.https('api.github.com', '/repos/$repo/releases/latest'),
          headers: {
            'User-Agent': 'Sona-Desktop/$currentVersion',
            'Accept': 'application/vnd.github+json',
          },
        )
        .timeout(_requestTimeout);
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw UpdateCheckException(
        'GitHub returned HTTP ${response.statusCode}.',
      );
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map<String, dynamic>) {
      throw const UpdateCheckException('Invalid GitHub release response.');
    }
    final tag = data['tag_name'];
    final assets = data['assets'];
    if (tag is! String ||
        !isNewerVersion(tag, currentVersion) ||
        assets is! List) {
      return null;
    }
    final version = tag.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final notes = data['body'];
    final published = data['published_at'];
    AppReleaseInfo? fallback;
    for (final asset in assets.whereType<Map<String, dynamic>>()) {
      final name = asset['name'];
      final size = asset['size'];
      final rawUrl = asset['browser_download_url'];
      if (name is! String ||
          !_exePattern.hasMatch(name) ||
          size is! int ||
          size <= 0 ||
          rawUrl is! String) {
        continue;
      }
      final url = Uri.tryParse(rawUrl);
      if (url == null || !_matchesReleaseUrl(url, tag, name)) continue;
      final digest = asset['digest'];
      final info = AppReleaseInfo(
        version: version,
        tagName: tag,
        releaseNotes: notes is String ? notes : '',
        downloadUrl: url,
        assetName: name,
        assetSizeBytes: size,
        publishedAt: published is String ? DateTime.tryParse(published) : null,
        sha256Digest: digest is String
            ? _sha256Pattern.firstMatch(digest)?.group(1)?.toLowerCase()
            : null,
      );
      if (name.toLowerCase().startsWith('sona-setup-')) return info;
      fallback ??= info;
    }
    return fallback;
  }

  bool _matchesReleaseUrl(Uri url, String tag, String name) {
    if (!_repoPattern.hasMatch(repo) ||
        !_isHttps(url) ||
        url.host != 'github.com') {
      return false;
    }
    final segments = url.pathSegments;
    return segments.length == 6 &&
        '${segments[0]}/${segments[1]}'.toLowerCase() == repo.toLowerCase() &&
        segments[2] == 'releases' &&
        segments[3] == 'download' &&
        segments[4] == tag &&
        segments[5] == name;
  }

  static bool _isHttps(Uri url) =>
      url.scheme == 'https' && url.port == 443 && url.userInfo.isEmpty;

  Future<http.StreamedResponse> _getInstaller(Uri initialUrl) async {
    var url = initialUrl;
    for (var hop = 0; hop < 5; hop++) {
      final request = http.Request('GET', url)..followRedirects = false;
      final response = await _client.send(request).timeout(_requestTimeout);
      if (response.statusCode == 200) return response;
      final location = response.headers['location'];
      await response.stream.listen(null).cancel();
      if (response.statusCode < 300 ||
          response.statusCode >= 400 ||
          location == null) {
        throw HttpException(
          'Installer download returned HTTP ${response.statusCode}.',
        );
      }
      final next = url.resolve(location);
      if (!_isHttps(next) ||
          (next.host != 'release-assets.githubusercontent.com' &&
              next.host != 'objects.githubusercontent.com')) {
        throw const HttpException('Untrusted installer redirect.');
      }
      url = next;
    }
    throw const HttpException('Too many installer redirects.');
  }

  @override
  Future<File> downloadInstaller(
    AppReleaseInfo release, {
    required void Function(double progress) onProgress,
  }) async {
    if (!_exePattern.hasMatch(release.assetName) ||
        release.assetSizeBytes <= 0 ||
        !_matchesReleaseUrl(
          release.downloadUrl,
          release.tagName,
          release.assetName,
        )) {
      throw const HttpException('Invalid release installer.');
    }
    final root = await Directory(p.join(_tempDirectory.path, 'SonaUpdate'))
        .create(recursive: true);
    final staging = await root.createTemp('release-');
    final target = p.join(staging.path, release.assetName);
    final part = File('$target.part');
    try {
      onProgress(0);
      final response = await _getInstaller(release.downloadUrl);
      final size = release.assetSizeBytes;
      var received = 0;
      final output = part.openWrite();
      try {
        await output.addStream(
          response.stream.timeout(_downloadTimeout).map((bytes) {
            received += bytes.length;
            if (received > size) {
              throw const HttpException('Installer exceeded its release size.');
            }
            if (received < size) onProgress(received / size);
            return bytes;
          }),
        );
      } finally {
        await output.close();
      }
      if (received != size) {
        throw const HttpException('Installer download was incomplete.');
      }
      await validateInstallerFile(part, minBytes: minInstallerBytes);
      final expectedDigest = release.sha256Digest;
      if (expectedDigest != null &&
          (await sha256.bind(part.openRead()).first).toString() !=
              expectedDigest) {
        throw const HttpException(
          'Installer checksum did not match the release.',
        );
      }
      final installer = await part.rename(target);
      onProgress(1);
      return installer;
    } catch (_) {
      try {
        if (await part.exists()) await part.delete();
        await staging.delete();
      } on FileSystemException {
        // Preserve the original download error.
      }
      rethrow;
    }
  }

  @override
  Future<void> launchInstallerAndExit(File installerFile) async {
    if (!Platform.isWindows) throw UnsupportedError('Updates require Windows.');
    await validateInstallerFile(installerFile, minBytes: minInstallerBytes);
    await _startProcess(
      installerFile.path,
      installerLaunchArgs,
      mode: ProcessStartMode.detached,
    );
    if (postLaunchDelay > Duration.zero) {
      await Future<void>.delayed(postLaunchDelay);
    }
    try {
      await _beforeExit?.call();
    } finally {
      _exitProcess(0);
    }
  }
}
