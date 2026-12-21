import 'dart:io';

import 'package:ytmusic_client/core/update/update_models.dart';
import 'package:ytmusic_client/core/update/update_service.dart';

final fakeUpdateRelease = AppReleaseInfo(
  version: '1.0.1',
  tagName: 'v1.0.1',
  releaseNotes: '## Improvements\n- **Performance** settings are now unified.',
  downloadUrl: Uri.parse(
    'https://github.com/sona/releases/releases/download/v1.0.1/Sona-Setup-1.0.1.exe',
  ),
  assetName: 'Sona-Setup-1.0.1.exe',
  assetSizeBytes: 4,
  publishedAt: DateTime.utc(2026, 12, 11),
);

final class FakeUpdateService implements UpdateService {
  Future<AppReleaseInfo?> Function()? onCheck;
  Future<File> Function(void Function(double))? onDownload;
  File? launchedInstaller;
  int checks = 0;

  @override
  Future<AppReleaseInfo?> checkLatestRelease({
    required String currentVersion,
  }) async {
    checks++;
    return onCheck == null ? fakeUpdateRelease : await onCheck!();
  }

  @override
  Future<File> downloadInstaller(
    AppReleaseInfo release, {
    required void Function(double progress) onProgress,
  }) async {
    return onDownload == null
        ? File(release.assetName)
        : await onDownload!(onProgress);
  }

  @override
  Future<void> launchInstallerAndExit(File installerFile) async {
    launchedInstaller = installerFile;
  }
}
