import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/update/update_config.dart';
import 'package:ytmusic_client/core/update/update_models.dart';
import 'package:ytmusic_client/core/update/update_service.dart';

enum UpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  installing,
  error,
}

enum UpdateFailure { repositoryMissing, check, download, install }

final class UpdateState extends ChangeNotifier {
  UpdateState(this._service, {this.currentVersion = kAppVersion});

  final UpdateService? _service;
  final String currentVersion;
  Timer? _startupCheck;
  bool _startupScheduled = false;
  bool _disposed = false;
  UpdateStatus _status = UpdateStatus.idle;
  AppReleaseInfo? _availableRelease;
  double _downloadProgress = 0;
  UpdateFailure? _failure;
  String? _errorMessage;
  String? _dismissedVersion;

  bool get isSupported => _service != null;
  UpdateStatus get status => _status;
  AppReleaseInfo? get availableRelease => _availableRelease;
  double get downloadProgress => _downloadProgress;
  UpdateFailure? get failure => _failure;
  String? get errorMessage => _errorMessage;
  bool get dismissedBanner =>
      _dismissedVersion != null &&
      _dismissedVersion == _availableRelease?.version;
  bool get isBusy => switch (_status) {
    UpdateStatus.checking ||
    UpdateStatus.downloading ||
    UpdateStatus.installing => true,
    _ => false,
  };

  void scheduleStartupCheck() {
    if (_disposed || _service == null || _startupScheduled) return;
    _startupScheduled = true;
    _startupCheck = Timer(const Duration(milliseconds: 3500), () {
      if (_status == UpdateStatus.idle) {
        unawaited(checkForUpdates(silent: true));
      }
    });
  }

  Future<void> checkForUpdates({bool silent = false}) async {
    final service = _service;
    if (_disposed || service == null || isBusy) return;
    _failure = null;
    _errorMessage = null;
    final previous = _status;
    _setStatus(UpdateStatus.checking);
    try {
      final release = await service.checkLatestRelease(
        currentVersion: currentVersion,
      );
      if (_disposed) return;
      _availableRelease = release;
      _setStatus(
        release == null ? UpdateStatus.upToDate : UpdateStatus.available,
      );
    } catch (error) {
      if (_disposed) return;
      if (silent) {
        _setStatus(
          previous == UpdateStatus.error ? UpdateStatus.idle : previous,
        );
        return;
      }
      _setError(
        error is UpdateCheckException && error.repositoryMissing
            ? UpdateFailure.repositoryMissing
            : UpdateFailure.check,
        error,
      );
    }
  }

  Future<void> downloadAndInstall() async {
    final service = _service;
    final release = _availableRelease;
    if (_disposed || service == null || release == null || isBusy) return;
    _failure = null;
    _errorMessage = null;
    _downloadProgress = 0;
    _setStatus(UpdateStatus.downloading);
    try {
      final installer = await service.downloadInstaller(
        release,
        onProgress: (value) {
          if (_disposed ||
              _status != UpdateStatus.downloading ||
              !value.isFinite) {
            return;
          }
          final progress = value.clamp(0.0, 1.0);
          if (progress <= _downloadProgress) return;
          _downloadProgress = progress;
          notifyListeners();
        },
      );
      if (_disposed) return;
      _downloadProgress = 1;
      _setStatus(UpdateStatus.installing);
      await service.launchInstallerAndExit(installer);
    } catch (error) {
      if (_disposed) return;
      _setError(
        _status == UpdateStatus.installing
            ? UpdateFailure.install
            : UpdateFailure.download,
        error,
      );
    }
  }

  void dismissBanner() {
    if (_disposed || _status != UpdateStatus.available || dismissedBanner) {
      return;
    }
    _dismissedVersion = _availableRelease?.version;
    notifyListeners();
  }

  void _setError(UpdateFailure failure, Object error) {
    _failure = failure;
    _errorMessage = error.toString();
    _setStatus(UpdateStatus.error);
  }

  void _setStatus(UpdateStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _startupCheck?.cancel();
    super.dispose();
  }
}
