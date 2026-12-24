/// Isolated reactive state for on-demand lyrics translation.
///
/// Observes only structural lyrics document changes (videoId / sourceHash) and
/// active app locale changes — never reacts to playback position ticks or hover
/// transitions — so `AppShell` and transport widgets remain unaffected.
///
/// Ownership: `lib/state/`. Foundation-only reactivity (`ChangeNotifier`).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_language_detector.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_models.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_models.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_service.dart';
import 'package:ytmusic_client/state/lyrics_state.dart';
import 'package:ytmusic_client/state/settings_state.dart';

final class LyricsTranslationState extends ChangeNotifier {
  LyricsTranslationService? _service;
  LyricsState? _lyrics;
  SettingsState? _settings;
  bool _disposed = false;

  LyricsTranslationSnapshot _snapshot = LyricsTranslationSnapshot.initial;
  String? _lastVideoId;
  LyricsDocument? _lastDocument;
  String _lastLocaleCode = SettingsState.defaultLocaleCode;
  int _requestGeneration = 0;

  LyricsTranslationSnapshot get snapshot => _snapshot;

  void attach({
    required LyricsTranslationService service,
    required LyricsState lyrics,
    required SettingsState settings,
  }) {
    _lyrics?.removeListener(_onLyricsChanged);
    _settings?.removeListener(_onSettingsChanged);
    _service = service;
    _lyrics = lyrics;
    _settings = settings;
    _lastLocaleCode = SettingsState.normalizeLocaleCode(settings.localeCode);
    _lyrics?.addListener(_onLyricsChanged);
    _settings?.addListener(_onSettingsChanged);
    _syncFromInputs(force: true);
  }

  void _onLyricsChanged() {
    if (_disposed) return;
    final lyricsSnap = _lyrics?.snapshot;
    if (lyricsSnap == null) return;
    // Ignore high-frequency activeLineIndex updates during playback ticks.
    if (lyricsSnap.videoId == _lastVideoId &&
        identical(lyricsSnap.document, _lastDocument)) {
      return;
    }
    _syncFromInputs();
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    final nextLocale = SettingsState.normalizeLocaleCode(_settings?.localeCode);
    if (nextLocale == _lastLocaleCode) return;
    _lastLocaleCode = nextLocale;
    _syncFromInputs(localeChanged: true);
  }

  void _syncFromInputs({bool force = false, bool localeChanged = false}) {
    final lyricsSnap = _lyrics?.snapshot;
    final doc = lyricsSnap?.document;
    final videoId = doc?.videoId ?? lyricsSnap?.videoId;
    final targetLocale = _lastLocaleCode;

    if (!force &&
        !localeChanged &&
        videoId == _lastVideoId &&
        identical(doc, _lastDocument)) {
      return;
    }

    final prevHash = _snapshot.sourceHash;
    final prevVideoId = _snapshot.videoId;
    final prevTarget = _snapshot.targetLocale;

    _lastVideoId = videoId;
    _lastDocument = doc;

    if (doc == null || !doc.hasLyrics || doc.instrumental) {
      _requestGeneration++;
      _snapshot = LyricsTranslationSnapshot(
        videoId: videoId,
        targetLocale: targetLocale,
        preferredMode: _snapshot.preferredMode,
        mode: LyricsTranslationMode.original,
        status: LyricsTranslationStatus.idle,
        hasTranslatableLyrics: false,
      );
      _notify();
      return;
    }

    final sourceLines = LyricsTranslationService.extractSourceLines(doc);
    final hasTranslatable = sourceLines.any(
      LyricsLanguageDetector.isTranslatableLine,
    );
    final sourceHash = LyricsTranslationService.computeSourceHash(doc);

    if (!force &&
        !localeChanged &&
        videoId == prevVideoId &&
        sourceHash == prevHash &&
        targetLocale == prevTarget) {
      return;
    }

    _requestGeneration++;
    final detected = hasTranslatable
        ? LyricsLanguageDetector.detect(sourceLines)
        : null;
    final canTranslate =
        hasTranslatable &&
        LyricsLanguageDetector.isDifferentLanguage(
          detectedLang: detected,
          targetLocale: targetLocale,
        );

    final reusableTranslation =
        _snapshot.translation != null &&
            _snapshot.translation!.trackId == doc.videoId &&
            _snapshot.translation!.targetLocale == targetLocale &&
            _snapshot.translation!.sourceHash == sourceHash
        ? _snapshot.translation
        : null;

    if (!canTranslate) {
      // Keep preferredMode intact so switching back to a foreign-language song
      // restores the user's preferred translation view automatically.
      _snapshot = LyricsTranslationSnapshot(
        videoId: doc.videoId,
        targetLocale: targetLocale,
        detectedSourceLang: detected,
        sourceHash: sourceHash,
        hasTranslatableLyrics: hasTranslatable,
        mode: LyricsTranslationMode.original,
        preferredMode: _snapshot.preferredMode,
        status: LyricsTranslationStatus.idle,
      );
      _notify();
      return;
    }

    final desiredMode = _snapshot.preferredMode;
    if (desiredMode == LyricsTranslationMode.original) {
      _snapshot = LyricsTranslationSnapshot(
        videoId: doc.videoId,
        targetLocale: targetLocale,
        detectedSourceLang: detected,
        sourceHash: sourceHash,
        hasTranslatableLyrics: true,
        mode: LyricsTranslationMode.original,
        preferredMode: LyricsTranslationMode.original,
        status: reusableTranslation != null
            ? LyricsTranslationStatus.ready
            : LyricsTranslationStatus.idle,
        translation: reusableTranslation,
      );
      _notify();
      return;
    }

    if (reusableTranslation != null) {
      _snapshot = LyricsTranslationSnapshot(
        videoId: doc.videoId,
        targetLocale: targetLocale,
        detectedSourceLang: detected,
        sourceHash: sourceHash,
        hasTranslatableLyrics: true,
        mode: desiredMode,
        preferredMode: desiredMode,
        status: LyricsTranslationStatus.ready,
        translation: reusableTranslation,
      );
      _notify();
      return;
    }

    _snapshot = LyricsTranslationSnapshot(
      videoId: doc.videoId,
      targetLocale: targetLocale,
      detectedSourceLang: detected,
      sourceHash: sourceHash,
      hasTranslatableLyrics: true,
      mode: desiredMode,
      preferredMode: desiredMode,
      status: LyricsTranslationStatus.loading,
    );
    _notify();
    unawaited(
      _fetchTranslation(
        document: doc,
        targetLocale: targetLocale,
        sourceHash: sourceHash,
        targetMode: desiredMode,
        generation: _requestGeneration,
      ),
    );
  }

  /// Switches the lyrics translation display mode (`Original` / `Both` /
  /// `Translated`). Loads from SQLite cache in 0 ms when available, or fires a
  /// single batched translation request on demand.
  Future<void> setMode(LyricsTranslationMode mode) async {
    if (_disposed) return;

    if (mode == LyricsTranslationMode.original) {
      _requestGeneration++;
      _snapshot = _snapshot.copyWith(
        mode: LyricsTranslationMode.original,
        preferredMode: LyricsTranslationMode.original,
        status: _snapshot.translation != null
            ? LyricsTranslationStatus.ready
            : LyricsTranslationStatus.idle,
        clearError: true,
      );
      _notify();
      return;
    }

    final doc = _lyrics?.snapshot.document;
    if (doc == null || !_snapshot.canTranslate) {
      return;
    }

    final sourceHash =
        _snapshot.sourceHash ?? LyricsTranslationService.computeSourceHash(doc);
    final targetLocale = _snapshot.targetLocale;

    // Instant in-memory hit when toggling between Original / Both / Translated
    // on the same track and locale.
    final existing = _snapshot.translation;
    if (existing != null &&
        existing.trackId == doc.videoId &&
        existing.targetLocale == targetLocale &&
        existing.sourceHash == sourceHash) {
      _snapshot = _snapshot.copyWith(
        mode: mode,
        preferredMode: mode,
        status: LyricsTranslationStatus.ready,
        clearError: true,
      );
      _notify();
      return;
    }

    final gen = ++_requestGeneration;
    _snapshot = _snapshot.copyWith(
      mode: mode,
      preferredMode: mode,
      status: LyricsTranslationStatus.loading,
      clearError: true,
    );
    _notify();

    await _fetchTranslation(
      document: doc,
      targetLocale: targetLocale,
      sourceHash: sourceHash,
      targetMode: mode,
      generation: gen,
    );
  }

  void clearError() {
    if (_disposed || _snapshot.errorMessage == null) return;
    _snapshot = _snapshot.copyWith(
      status: _snapshot.translation != null
          ? LyricsTranslationStatus.ready
          : LyricsTranslationStatus.idle,
      clearError: true,
    );
    _notify();
  }

  Future<void> _fetchTranslation({
    required LyricsDocument document,
    required String targetLocale,
    required String sourceHash,
    required LyricsTranslationMode targetMode,
    required int generation,
  }) async {
    final service = _service;
    if (service == null || _disposed) return;

    try {
      final result = await service.translateDocument(
        document: document,
        targetLocale: targetLocale,
      );
      if (_disposed || generation != _requestGeneration) return;
      if (_snapshot.videoId != document.videoId ||
          _snapshot.targetLocale != targetLocale ||
          _snapshot.sourceHash != sourceHash) {
        return;
      }

      // Refine undetermined local detection with endpoint metadata when present.
      var refinedSourceLang = _snapshot.detectedSourceLang;
      if ((refinedSourceLang == null || refinedSourceLang == 'und') &&
          result.detectedSourceLang != null) {
        refinedSourceLang = result.detectedSourceLang;
      }

      final stillDifferent = LyricsLanguageDetector.isDifferentLanguage(
        detectedLang: refinedSourceLang,
        targetLocale: targetLocale,
      );

      _snapshot = _snapshot.copyWith(
        detectedSourceLang: refinedSourceLang,
        translation: result,
        mode: stillDifferent ? targetMode : LyricsTranslationMode.original,
        preferredMode: targetMode,
        status: LyricsTranslationStatus.ready,
        clearError: true,
      );
      _notify();
    } catch (e) {
      if (_disposed || generation != _requestGeneration) return;
      if (_snapshot.videoId != document.videoId ||
          _snapshot.targetLocale != targetLocale) {
        return;
      }
      _snapshot = _snapshot.copyWith(
        mode: LyricsTranslationMode.original,
        status: LyricsTranslationStatus.error,
        errorMessage: e is LyricsTranslationException
            ? e.message
            : 'Translation unavailable',
      );
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _lyrics?.removeListener(_onLyricsChanged);
    _settings?.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
