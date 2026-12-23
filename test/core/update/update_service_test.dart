import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ytmusic_client/core/update/update_config.dart';
import 'package:ytmusic_client/core/update/update_models.dart';
import 'package:ytmusic_client/core/update/update_service.dart';
import 'package:ytmusic_client/state/update_state.dart';

import '../../helpers/fake_update_service.dart';

void main() {
  test('Default updater config targets icbelle/sona at 1.0.3', () {
    expect(kUpdateRepo, 'icbelle/sona');
    expect(kAppVersion, '1.0.3');
  });

  test('SemVer precedence supports tags, build metadata, and prereleases', () {
    expect(isNewerVersion('0.8.1', '0.8.0'), isTrue);
    expect(isNewerVersion('v1.0.0', '0.9.9'), isTrue);
    expect(isNewerVersion('v1.0.1', '1.0.0'), isTrue);
    expect(isNewerVersion('v1.0.2', '1.0.1'), isTrue);
    expect(isNewerVersion('v1.0.6', '1.0.5+6'), isTrue);
    expect(isNewerVersion('1.0.6+7', '1.0.5+6'), isTrue);
    expect(isNewerVersion('1.0.6', '1.0.5+1'), isTrue);
    expect(isNewerVersion('0.8.0', '0.8.0'), isFalse);
    expect(isNewerVersion('0.7.9', '0.8.0'), isFalse);
    expect(isNewerVersion('v0.8.1+1', '0.8.0+2'), isTrue);
    expect(isNewerVersion('0.8.1+9', '0.8.1+1'), isFalse);
    expect(isNewerVersion('1.0.0-rc.10', '1.0.0-rc.2'), isTrue);
    expect(isNewerVersion('1.0.0', '1.0.0-rc.10'), isTrue);
    expect(isNewerVersion('1.0.0-rc.10', '1.0.0'), isFalse);
    expect(isNewerVersion('latest', '0.8.1'), isFalse);
  });

  Map<String, dynamic> asset(String name, {String repo = 'sona/releases'}) => {
    'name': name,
    'size': 4,
    'browser_download_url':
        'https://github.com/$repo/releases/download/v1.0.1/$name',
  };

  test(
    'GitHub release check supplies headers and prefers the Sona installer',
    () async {
      final client = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.github.com/repos/sona/releases/releases/latest',
        );
        expect(request.headers['user-agent'], 'Sona-Desktop/1.0.0+1');
        expect(request.headers['accept'], 'application/vnd.github+json');
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.1',
            'body': 'New release',
            'published_at': '2026-12-11T00:00:00Z',
            'assets': [
              asset('portable.zip'),
              asset('Sona-Setup-other.exe', repo: 'another/repo'),
              asset('setup.exe'),
              asset('Sona-Setup-1.0.1.exe'),
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      final service = GitHubUpdateService(
        client: client,
        repo: 'sona/releases',
      );
      final release = (await service.checkLatestRelease(
        currentVersion: '1.0.0+1',
      ))!;
      expect(release.version, '1.0.1');
      expect(release.tagName, 'v1.0.1');
      expect(release.releaseNotes, 'New release');
      expect(release.assetName, 'Sona-Setup-1.0.1.exe');
      expect(release.assetSizeBytes, 4);
      expect(release.publishedAt, DateTime.utc(2026, 12, 11));
    },
  );

  test(
    'No latest release is benign and rate limiting is a recoverable error',
    () async {
      var status = 404;
      final client = MockClient((_) async => http.Response('', status));
      addTearDown(client.close);
      final service = GitHubUpdateService(
        client: client,
        repo: 'sona/releases',
      );
      expect(await service.checkLatestRelease(currentVersion: '1.0.0'), isNull);
      status = 429;
      await expectLater(
        service.checkLatestRelease(currentVersion: '1.0.0'),
        throwsA(isA<UpdateCheckException>()),
      );
    },
  );

  test('Downloads stream through an approved redirect and only publish verified files', () async {
    final temp = await Directory.systemTemp.createTemp('sona-update-test-');
    addTearDown(() => temp.delete(recursive: true));
    const bytes = [0x4D, 0x5A, 0x90, 0x00];
    var truncated = false;
    final client = MockClient.streaming((request, _) async {
      if (request.url.host == 'github.com') {
        expect(request.followRedirects, isFalse);
        return http.StreamedResponse(
          const Stream.empty(),
          302,
          headers: {
            'location': 'https://release-assets.githubusercontent.com/test',
          },
        );
      }
      expect(request.url.host, 'release-assets.githubusercontent.com');
      return http.StreamedResponse(
        Stream.fromIterable([
          bytes.sublist(0, 2),
          if (!truncated) bytes.sublist(2),
        ]),
        200,
      );
    });
    addTearDown(client.close);
    final service = GitHubUpdateService(
      client: client,
      repo: 'sona/releases',
      tempDirectory: temp,
      minInstallerBytes: 4,
    );
    final release = AppReleaseInfo(
      version: fakeUpdateRelease.version,
      tagName: fakeUpdateRelease.tagName,
      releaseNotes: '',
      downloadUrl: fakeUpdateRelease.downloadUrl,
      assetName: fakeUpdateRelease.assetName,
      assetSizeBytes: 4,
      publishedAt: null,
      sha256Digest: sha256.convert(bytes).toString(),
    );
    final progress = <double>[];
    final file = await service.downloadInstaller(
      release,
      onProgress: progress.add,
    );
    expect(await file.readAsBytes(), bytes);
    expect(progress, [0, 0.5, 1]);
    expect(await File('${file.path}.part').exists(), isFalse);

    truncated = true;
    await expectLater(
      service.downloadInstaller(release, onProgress: (_) {}),
      throwsA(isA<HttpException>()),
    );
    expect(await file.parent.parent.list().length, 1);
  });

  test(
    'Update state recovers from errors and publishes download progress',
    () async {
      final service = FakeUpdateService();
      final state = UpdateState(service);
      addTearDown(state.dispose);
      final statuses = <UpdateStatus>[state.status];
      state.addListener(() {
        if (statuses.last != state.status) statuses.add(state.status);
      });
      service.onCheck = () async => throw const SocketException('offline');
      await state.checkForUpdates(silent: true);
      expect(state.status, UpdateStatus.idle);
      await state.checkForUpdates();
      expect(state.status, UpdateStatus.error);
      expect(state.failure, UpdateFailure.check);
      expect(state.errorMessage, contains('offline'));

      service.onCheck = null;
      await state.checkForUpdates();
      expect(state.availableRelease, fakeUpdateRelease);
      state.dismissBanner();
      await state.checkForUpdates();
      expect(state.dismissedBanner, isTrue);

      final download = Completer<File>();
      service.onDownload = (progress) {
        progress(0.42);
        return download.future;
      };
      final installation = state.downloadAndInstall();
      expect(state.downloadProgress, 0.42);
      download.complete(File(fakeUpdateRelease.assetName));
      await installation;
      expect(statuses, [
        UpdateStatus.idle,
        UpdateStatus.checking,
        UpdateStatus.idle,
        UpdateStatus.checking,
        UpdateStatus.error,
        UpdateStatus.checking,
        UpdateStatus.available,
        UpdateStatus.checking,
        UpdateStatus.available,
        UpdateStatus.downloading,
        UpdateStatus.installing,
      ]);
      expect(state.errorMessage, isNull);
      expect(service.launchedInstaller?.path, fakeUpdateRelease.assetName);
    },
  );

  test('validateInstallerFile rejects HTML/non-MZ and sub-1MB files, and launchInstallerAndExit passes --update flags detached', () async {
    final temp = await Directory.systemTemp.createTemp('sona-validate-test-');
    addTearDown(() => temp.delete(recursive: true));

    final htmlFile = File('${temp.path}${Platform.pathSeparator}bad.exe')
      ..writeAsBytesSync(
        List<int>.filled(GitHubUpdateService.defaultMinInstallerBytes, 0x3C),
      );
    await expectLater(
      GitHubUpdateService.validateInstallerFile(htmlFile),
      throwsA(isA<HttpException>()),
    );

    final tinyMz = File('${temp.path}${Platform.pathSeparator}tiny.exe')
      ..writeAsBytesSync([0x4D, 0x5A, 0x00, 0x00]);
    await expectLater(
      GitHubUpdateService.validateInstallerFile(tinyMz),
      throwsA(isA<HttpException>()),
    );

    final validExe =
        File(
          '${temp.path}${Platform.pathSeparator}Sona Setup 1.0.3.exe',
        )..writeAsBytesSync([
          0x4D,
          0x5A,
          ...List<int>.filled(GitHubUpdateService.defaultMinInstallerBytes, 0),
        ]);
    await GitHubUpdateService.validateInstallerFile(validExe);

    if (Platform.isWindows) {
      String? startedPath;
      List<String>? startedArgs;
      ProcessStartMode? startedMode;
      var beforeExitCalled = false;
      int? exitCode;

      final service = GitHubUpdateService(
        client: MockClient((_) async => http.Response('', 404)),
        repo: 'sona/releases',
        postLaunchDelay: const Duration(milliseconds: 20),
        beforeExit: () async {
          expect(startedPath, validExe.path);
          beforeExitCalled = true;
        },
        startProcess: (exe, args, {mode = ProcessStartMode.detached}) async {
          startedPath = exe;
          startedArgs = args;
          startedMode = mode;
          return _FakeProcess();
        },
        exitProcess: (code) => exitCode = code,
      );

      await service.launchInstallerAndExit(validExe);
      expect(startedPath, validExe.path);
      expect(startedArgs, GitHubUpdateService.installerLaunchArgs);
      expect(startedMode, ProcessStartMode.detached);
      expect(beforeExitCalled, isTrue);
      expect(exitCode, 0);
    }
  });
}

final class _FakeProcess implements Process {
  @override
  Future<int> get exitCode => Future<int>.value(0);
  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => true;
  @override
  int get pid => 12345;
  @override
  Stream<List<int>> get stderr => const Stream.empty();
  @override
  IOSink get stdin => throw UnimplementedError();
  @override
  Stream<List<int>> get stdout => const Stream.empty();
}
