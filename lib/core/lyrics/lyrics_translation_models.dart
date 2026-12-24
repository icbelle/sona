/// Pure domain models for on-demand lyrics translation.
///
/// Ownership: `lib/core/lyrics/`. Pure Dart; never imports Flutter UI libraries.
library;

enum LyricsTranslationMode { original, both, translated }

enum LyricsTranslationStatus { idle, loading, ready, error }

final class LyricsTranslation {
  LyricsTranslation({
    required this.trackId,
    required this.targetLocale,
    required this.sourceHash,
    required List<String?> lines,
    required this.translatedAtMs,
    this.detectedSourceLang,
    this.fromCache = false,
  }) : lines = List<String?>.unmodifiable(lines);

  final String trackId;
  final String targetLocale;
  final String sourceHash;
  final String? detectedSourceLang;

  /// Exact 1-to-1 line array aligned with the source lyrics document lines.
  /// Entries corresponding to blank or instrumental lines are `null`.
  final List<String?> lines;
  final int translatedAtMs;
  final bool fromCache;

  String? lineAt(int index) {
    if (index < 0 || index >= lines.length) return null;
    final value = lines[index]?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  LyricsTranslation copyWith({bool? fromCache}) {
    return LyricsTranslation(
      trackId: trackId,
      targetLocale: targetLocale,
      sourceHash: sourceHash,
      detectedSourceLang: detectedSourceLang,
      lines: lines,
      translatedAtMs: translatedAtMs,
      fromCache: fromCache ?? this.fromCache,
    );
  }
}

final class LyricsTranslationSnapshot {
  const LyricsTranslationSnapshot({
    this.videoId,
    this.targetLocale = 'en',
    this.detectedSourceLang,
    this.sourceHash,
    this.hasTranslatableLyrics = false,
    this.mode = LyricsTranslationMode.original,
    this.preferredMode = LyricsTranslationMode.original,
    this.status = LyricsTranslationStatus.idle,
    this.translation,
    this.errorMessage,
  });

  static const LyricsTranslationSnapshot initial = LyricsTranslationSnapshot();

  final String? videoId;
  final String targetLocale;
  final String? detectedSourceLang;
  final String? sourceHash;
  final bool hasTranslatableLyrics;
  final LyricsTranslationMode mode;
  final LyricsTranslationMode preferredMode;
  final LyricsTranslationStatus status;
  final LyricsTranslation? translation;
  final String? errorMessage;

  bool get isLoading => status == LyricsTranslationStatus.loading;

  /// True only when translatable lyrics exist and the detected language differs
  /// from the active app locale.
  bool get canTranslate {
    if (!hasTranslatableLyrics) return false;
    final detected = detectedSourceLang?.trim().toLowerCase();
    final target = targetLocale.trim().toLowerCase();
    if (detected == null || detected.isEmpty || target.isEmpty) return false;
    return detected != target;
  }

  bool get isTranslationActive =>
      canTranslate && mode != LyricsTranslationMode.original;

  LyricsTranslationSnapshot copyWith({
    String? videoId,
    bool clearVideoId = false,
    String? targetLocale,
    String? detectedSourceLang,
    bool clearDetectedSourceLang = false,
    String? sourceHash,
    bool clearSourceHash = false,
    bool? hasTranslatableLyrics,
    LyricsTranslationMode? mode,
    LyricsTranslationMode? preferredMode,
    LyricsTranslationStatus? status,
    LyricsTranslation? translation,
    bool clearTranslation = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LyricsTranslationSnapshot(
      videoId: clearVideoId ? null : (videoId ?? this.videoId),
      targetLocale: targetLocale ?? this.targetLocale,
      detectedSourceLang: clearDetectedSourceLang
          ? null
          : (detectedSourceLang ?? this.detectedSourceLang),
      sourceHash: clearSourceHash ? null : (sourceHash ?? this.sourceHash),
      hasTranslatableLyrics:
          hasTranslatableLyrics ?? this.hasTranslatableLyrics,
      mode: mode ?? this.mode,
      preferredMode: preferredMode ?? this.preferredMode,
      status: status ?? this.status,
      translation: clearTranslation ? null : (translation ?? this.translation),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final class LyricsTranslationException implements Exception {
  const LyricsTranslationException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode == null
      ? 'LyricsTranslationException: $message'
      : 'LyricsTranslationException($statusCode): $message';
}
