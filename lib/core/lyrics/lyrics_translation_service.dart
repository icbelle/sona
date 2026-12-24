/// Cache-first batched lyrics translation service using Google's keyless
/// `translate_a/single` (`client=gtx`) endpoint and SQLite `lyrics_translations`.
///
/// Preserves exact 1-to-1 line alignment for synced LRC and plain lyrics,
/// skipping empty and instrumental (`• • •`) lines.
///
/// Ownership: `lib/core/lyrics/`. Pure Dart; never imports Flutter UI libraries.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:ytmusic_client/core/update/update_config.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_language_detector.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_models.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_models.dart';
import 'package:ytmusic_client/core/storage/lyrics_translation_dao.dart';

final class LyricsTranslationService {
  LyricsTranslationService({
    required this._cacheDao,
    required this._httpClient,
    DateTime Function()? now,
    this.requestTimeout = const Duration(seconds: 10),
    this.maxChunkChars = 3400,
  }) : _now = now ?? DateTime.now;

  final LyricsTranslationDao _cacheDao;
  final http.Client _httpClient;
  final DateTime Function() _now;
  final Duration requestTimeout;
  final int maxChunkChars;

  /// Returns the canonical ordered list of source lyric lines for [document],
  /// matching the exact line indices rendered in synced or plain mode.
  static List<String> extractSourceLines(LyricsDocument document) {
    if (document.synced && document.lines.isNotEmpty) {
      return document.lines.map((l) => l.text).toList(growable: false);
    }
    return document.displayPlainLines;
  }

  /// Computes a stable SHA-256 hash of [document]'s mode and source lines so
  /// upgraded or refreshed lyrics never collide with stale cached translations.
  static String computeSourceHash(LyricsDocument document) {
    final lines = extractSourceLines(document);
    final payload = '${document.synced ? 'LRC' : 'PLAIN'}\n${lines.join('\n')}';
    return sha256.convert(utf8.encode(payload)).toString();
  }

  /// Looks up a cached translation in SQLite without touching the network.
  Future<LyricsTranslation?> findCached({
    required LyricsDocument document,
    required String targetLocale,
  }) async {
    final normalizedTarget = LyricsLanguageDetector.normalizeCode(targetLocale);
    if (normalizedTarget == null ||
        !document.hasLyrics ||
        document.instrumental) {
      return null;
    }
    final sourceLines = extractSourceLines(document);
    if (sourceLines.isEmpty) return null;
    final hash = computeSourceHash(document);
    try {
      final cached = await _cacheDao.find(
        trackId: document.videoId,
        targetLocale: normalizedTarget,
        sourceHash: hash,
      );
      if (cached != null && cached.lines.length == sourceLines.length) {
        return cached;
      }
    } catch (_) {
      // Ignore transient cache errors.
    }
    return null;
  }

  /// Translates [document] into [targetLocale], checking SQLite first and
  /// otherwise issuing a single batched request (or minimal safe chunks for
  /// unusually long songs).
  Future<LyricsTranslation> translateDocument({
    required LyricsDocument document,
    required String targetLocale,
    bool forceRefresh = false,
  }) async {
    final normalizedTarget = LyricsLanguageDetector.normalizeCode(targetLocale);
    if (normalizedTarget == null) {
      throw const LyricsTranslationException('Unsupported target language.');
    }
    if (!document.hasLyrics || document.instrumental) {
      throw const LyricsTranslationException('No translatable lyrics.');
    }

    final sourceLines = extractSourceLines(document);
    final hash = computeSourceHash(document);

    if (!forceRefresh) {
      final cached = await findCached(
        document: document,
        targetLocale: normalizedTarget,
      );
      if (cached != null) return cached;
    }

    // Collect only non-empty, non-instrumental line indices.
    final translatableIndices = <int>[];
    final translatableTexts = <String>[];
    for (var i = 0; i < sourceLines.length; i++) {
      final raw = sourceLines[i].trim();
      if (LyricsLanguageDetector.isTranslatableLine(raw)) {
        translatableIndices.add(i);
        // Strip embedded newlines so every item maps strictly to 1 line.
        translatableTexts.add(raw.replaceAll(RegExp(r'[\r\n]+'), ' '));
      }
    }

    if (translatableIndices.isEmpty) {
      throw const LyricsTranslationException('No translatable lyric lines.');
    }

    final chunks = _partitionChunks(translatableTexts);
    final translatedFlat = <String?>[];
    String? detectedLang;

    for (final chunk in chunks) {
      final batch = await _translateBatch(
        chunkLines: chunk,
        targetLocale: normalizedTarget,
      );
      detectedLang ??= batch.detectedSourceLang;
      translatedFlat.addAll(batch.lines);
    }

    final aligned = List<String?>.filled(sourceLines.length, null);
    for (var k = 0; k < translatableIndices.length; k++) {
      final translated = k < translatedFlat.length ? translatedFlat[k] : null;
      final clean = translated?.trim();
      if (clean != null && clean.isNotEmpty) {
        aligned[translatableIndices[k]] = clean;
      }
    }

    final result = LyricsTranslation(
      trackId: document.videoId,
      targetLocale: normalizedTarget,
      sourceHash: hash,
      detectedSourceLang:
          detectedLang ?? LyricsLanguageDetector.detect(sourceLines),
      lines: aligned,
      translatedAtMs: _now().toUtc().millisecondsSinceEpoch,
      fromCache: false,
    );

    try {
      await _cacheDao.upsert(result);
    } catch (_) {
      // Cache persistence is best-effort and must not fail the live translation.
    }

    return result;
  }

  List<List<String>> _partitionChunks(List<String> lines) {
    final chunks = <List<String>>[];
    var current = <String>[];
    var currentLen = 0;
    for (final line in lines) {
      final added = line.length + (current.isEmpty ? 0 : 1);
      if (current.isNotEmpty && currentLen + added > maxChunkChars) {
        chunks.add(current);
        current = <String>[line];
        currentLen = line.length;
      } else {
        current.add(line);
        currentLen += added;
      }
    }
    if (current.isNotEmpty) {
      chunks.add(current);
    }
    return chunks;
  }

  Future<({List<String?> lines, String? detectedSourceLang})> _translateBatch({
    required List<String> chunkLines,
    required String targetLocale,
  }) async {
    final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
      'client': 'gtx',
      'sl': 'auto',
      'tl': targetLocale,
      'dt': 't',
    });

    final joined = chunkLines.join('\n');
    final http.Response response;
    try {
      response = await _httpClient
          .post(
            uri,
            headers: {
              'Content-Type':
                  'application/x-www-form-urlencoded; charset=utf-8',
              'Accept': 'application/json',
              'User-Agent': 'Sona/$kAppVersion',
            },
            body: 'q=${Uri.encodeQueryComponent(joined)}',
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const LyricsTranslationException('Translation request timed out.');
    } catch (e) {
      throw LyricsTranslationException('Translation request failed: $e');
    }

    if (response.statusCode == 429) {
      throw const LyricsTranslationException(
        'Translation rate limit reached.',
        statusCode: 429,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw LyricsTranslationException(
        'Translation endpoint returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      throw LyricsTranslationException('Malformed translation response: $e');
    }

    return parseGoogleTranslateResponse(decoded, chunkLines);
  }

  /// Parses `translate_a/single` JSON into an exact-length line list matching
  /// [chunkLines], using source-segment newline alignment as fallback if the
  /// translator merges or inserts line breaks.
  static ({List<String?> lines, String? detectedSourceLang})
  parseGoogleTranslateResponse(Object? decoded, List<String> chunkLines) {
    if (decoded is! List || decoded.isEmpty || decoded[0] is! List) {
      throw const LyricsTranslationException(
        'Unexpected translation payload shape.',
      );
    }

    final rawLang = decoded.length > 2 && decoded[2] is String
        ? decoded[2] as String
        : null;
    final detectedLang = LyricsLanguageDetector.normalizeCode(rawLang);

    final segments = decoded[0] as List;
    final translatedBuffer = StringBuffer();
    final pairs = <(String translated, String? original)>[];

    for (final seg in segments) {
      if (seg is! List || seg.isEmpty) continue;
      final translatedPart = seg[0] is String ? seg[0] as String : '';
      final originalPart = seg.length > 1 && seg[1] is String
          ? seg[1] as String
          : null;
      translatedBuffer.write(translatedPart);
      pairs.add((translatedPart, originalPart));
    }

    final fullTranslated = translatedBuffer
        .toString()
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final directLines = fullTranslated.split('\n');

    // Fast path (99%): exact newline count matches input line count 1-to-1.
    if (directLines.length == chunkLines.length) {
      return (
        lines: directLines
            .map<String?>((s) {
              final t = s.trim();
              return t.isEmpty ? null : t;
            })
            .toList(growable: false),
        detectedSourceLang: detectedLang,
      );
    }

    // Fallback: align by source-segment newline boundaries so a stray line
    // merge/split in one stanza never shifts subsequent timestamps out of sync.
    final hasOriginals = pairs.any((p) => p.$2 != null && p.$2!.isNotEmpty);
    if (hasOriginals) {
      final aligned = _alignBySourceSegments(pairs, chunkLines.length);
      return (lines: aligned, detectedSourceLang: detectedLang);
    }

    // Last-resort positional map clamped to chunkLines.length.
    final fallback = List<String?>.filled(chunkLines.length, null);
    for (var i = 0; i < chunkLines.length && i < directLines.length; i++) {
      final t = directLines[i].trim();
      if (t.isNotEmpty) fallback[i] = t;
    }
    return (lines: fallback, detectedSourceLang: detectedLang);
  }

  static List<String?> _alignBySourceSegments(
    List<(String translated, String? original)> pairs,
    int expectedCount,
  ) {
    final buffers = List<StringBuffer>.generate(
      expectedCount,
      (_) => StringBuffer(),
    );
    var lineIdx = 0;

    void appendToLine(int idx, String text) {
      if (idx < 0 || idx >= expectedCount) return;
      final clean = text.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
      if (clean.isEmpty) return;
      if (buffers[idx].isNotEmpty) buffers[idx].write(' ');
      buffers[idx].write(clean);
    }

    for (final (translatedRaw, originalRaw) in pairs) {
      if (lineIdx >= expectedCount) break;
      final orig = (originalRaw ?? '').replaceAll('\r\n', '\n');
      final trans = translatedRaw.replaceAll('\r\n', '\n');

      final origTrailingNewlines = _countTrailingNewlines(orig);
      final origCore = orig.substring(0, orig.length - origTrailingNewlines);
      final origInternalParts = origCore.split('\n');

      if (origInternalParts.length <= 1) {
        appendToLine(lineIdx, trans);
        lineIdx += origTrailingNewlines;
      } else {
        final transCore = trans.trimRight();
        final transParts = transCore.split('\n');
        if (transParts.length == origInternalParts.length) {
          for (var j = 0; j < origInternalParts.length; j++) {
            appendToLine(lineIdx + j, transParts[j]);
          }
        } else {
          // Spread translated parts across covered source lines without
          // shifting indices beyond this segment.
          for (
            var j = 0;
            j < transParts.length && j < origInternalParts.length;
            j++
          ) {
            appendToLine(lineIdx + j, transParts[j]);
          }
          if (transParts.length > origInternalParts.length) {
            final overflow = transParts
                .sublist(origInternalParts.length)
                .join(' ');
            appendToLine(lineIdx + origInternalParts.length - 1, overflow);
          }
        }
        lineIdx += (origInternalParts.length - 1) + origTrailingNewlines;
      }
    }

    return buffers
        .map<String?>((b) {
          final text = b.toString().trim();
          return text.isEmpty ? null : text;
        })
        .toList(growable: false);
  }

  static int _countTrailingNewlines(String value) {
    var count = 0;
    for (var i = value.length - 1; i >= 0 && value.codeUnitAt(i) == 0x0A; i--) {
      count++;
    }
    return count;
  }
}
