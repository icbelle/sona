/// Lightweight pure-Dart audio tag, duration, and embedded artwork reader for
/// MP3 (ID3v2/ID3v1), FLAC, M4A/MP4, WAV, and OGG/Opus files.
///
/// Designed to run inside `Isolate.run` without blocking the UI thread and
/// without requiring native helper binaries.
///
/// Ownership: `lib/core/local_music/`. Pure Dart; zero Flutter imports.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

final class ParsedAudioMetadata {
  const ParsedAudioMetadata({
    required this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.year,
    this.discNumber,
    this.trackNumber,
    this.isCompilation = false,
    this.musicBrainzAlbumId,
    this.durationMs = 0,
    this.coverBytes,
    this.coverExt = '.jpg',
  });

  final String title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final int? year;
  final int? discNumber;
  final int? trackNumber;
  final bool isCompilation;
  final String? musicBrainzAlbumId;
  final int durationMs;
  final Uint8List? coverBytes;
  final String coverExt;
}

/// Reads metadata from [filePath] defensively, always falling back to clean
/// filename/folder heuristics if tags are absent or malformed.
ParsedAudioMetadata readLocalAudioMetadata(String filePath) {
  final file = File(filePath);
  final fallback = _fallbackFromPath(filePath);
  try {
    if (!file.existsSync()) return fallback;
    final totalLength = file.lengthSync();
    if (totalLength <= 0) return fallback;

    final ext = p.extension(filePath).toLowerCase();
    // Read at most the first 2 MiB for headers/embedded art to stay fast and
    // bounded in memory even on giant lossless files.
    final raf = file.openSync(mode: FileMode.read);
    try {
      final headLen = totalLength < 2 * 1024 * 1024
          ? totalLength
          : 2 * 1024 * 1024;
      final head = raf.readSync(headLen);

      ParsedAudioMetadata? parsed;
      switch (ext) {
        case '.mp3':
          parsed = _parseMp3(head, raf, totalLength, fallback);
        case '.flac':
          parsed = _parseFlac(head, fallback);
        case '.wav':
          parsed = _parseWav(head, fallback);
        case '.m4a':
        case '.aac':
          parsed = _parseMp4(head, fallback);
        case '.ogg':
        case '.opus':
          parsed = _parseOgg(head, raf, totalLength, fallback);
        default:
          parsed = fallback;
      }
      return parsed;
    } finally {
      raf.closeSync();
    }
  } catch (_) {
    return fallback;
  }
}

ParsedAudioMetadata _fallbackFromPath(String filePath) {
  final baseName = p.basenameWithoutExtension(filePath).trim();
  // Strip leading track numbers like "01 - Title" or "02. Title".
  final cleaned = baseName.replaceFirst(RegExp(r'^\d{1,3}\s*[-._)]\s*'), '');
  String title = cleaned.isEmpty ? baseName : cleaned;
  String? artist;
  final sepIdx = title.indexOf(' - ');
  if (sepIdx > 0 && sepIdx + 3 < title.length) {
    artist = title.substring(0, sepIdx).trim();
    title = title.substring(sepIdx + 3).trim();
  }
  // Never turn filesystem directory names into user-visible album titles.
  return ParsedAudioMetadata(
    title: title.isEmpty ? baseName : title,
    artist: (artist != null && artist.isNotEmpty) ? artist : null,
    album: null,
  );
}

int? _parseLeadingPositiveInt(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'(\d+)').firstMatch(raw.trim());
  if (m == null) return null;
  final v = int.tryParse(m.group(1)!);
  return (v != null && v > 0) ? v : null;
}

int? _parseYear(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'\b(1[89]\d{2}|20\d{2}|21\d{2})\b').firstMatch(raw.trim());
  if (m == null) return null;
  return int.tryParse(m.group(1)!);
}

bool _parseCompilationFlag(String? raw) {
  final v = raw?.trim().toLowerCase() ?? '';
  return v == '1' || v == 'true' || v == 'yes';
}

({String desc, String value})? _parseId3Txxx(Uint8List data) {
  if (data.length < 3) return null;
  final encoding = data[0];
  final body = Uint8List.sublistView(data, 1);
  if (encoding == 1 || encoding == 2) {
    // UTF-16: find 2-byte null separator aligned to 2 bytes
    var sep = -1;
    for (var i = 0; i + 1 < body.length; i += 2) {
      if (body[i] == 0 && body[i + 1] == 0) {
        sep = i;
        break;
      }
    }
    if (sep < 0 || sep + 2 >= body.length) return null;
    final desc = _decodeUtf16(
      Uint8List.sublistView(body, 0, sep),
      defaultBigEndian: encoding == 2,
    );
    final val = _decodeUtf16(
      Uint8List.sublistView(body, sep + 2),
      defaultBigEndian: encoding == 2,
    );
    if (desc == null || val == null) return null;
    return (desc: desc, value: val);
  }
  final sep = body.indexOf(0);
  if (sep < 0 || sep + 1 >= body.length) return null;
  final descBytes = Uint8List.sublistView(body, 0, sep);
  final valBytes = Uint8List.sublistView(body, sep + 1);
  final desc = encoding == 3
      ? _nonEmpty(utf8.decode(descBytes, allowMalformed: true))
      : _decodeLatin1Clean(descBytes);
  final val = encoding == 3
      ? _nonEmpty(
          utf8.decode(valBytes, allowMalformed: true).replaceAll('\x00', ''),
        )
      : _decodeLatin1Clean(valBytes);
  if (desc == null || val == null) return null;
  return (desc: desc, value: val);
}

// ── MP3 (ID3v2.3 / ID3v2.4 + ID3v1 + MPEG header duration estimate) ─────────

ParsedAudioMetadata _parseMp3(
  Uint8List head,
  RandomAccessFile raf,
  int totalLength,
  ParsedAudioMetadata fallback,
) {
  String? title;
  String? artist;
  String? album;
  String? albumArtist;
  int? year;
  int? discNumber;
  int? trackNumber;
  var isCompilation = false;
  String? musicBrainzAlbumId;
  int durationMs = 0;
  Uint8List? coverBytes;
  String coverExt = '.jpg';
  var audioStartOffset = 0;

  if (head.length >= 10 &&
      head[0] == 0x49 &&
      head[1] == 0x44 &&
      head[2] == 0x33) {
    final versionMajor = head[3];
    final flags = head[5];
    final tagSize = _synchsafeInt(head, 6);
    audioStartOffset = 10 + tagSize;
    final limit = (10 + tagSize) < head.length ? (10 + tagSize) : head.length;
    var pos = 10;
    if ((flags & 0x40) != 0 && pos + 4 <= limit) {
      final extSize = versionMajor == 4
          ? _synchsafeInt(head, pos)
          : _bigEndian32(head, pos);
      pos += extSize > 0 ? extSize : 0;
    }

    if (versionMajor == 3 || versionMajor == 4) {
      while (pos + 10 <= limit) {
        if (head[pos] == 0) break;
        final frameId = String.fromCharCodes(head.sublist(pos, pos + 4));
        final frameSize = versionMajor == 4
            ? _synchsafeInt(head, pos + 4)
            : _bigEndian32(head, pos + 4);
        pos += 10;
        if (frameSize <= 0 || pos + frameSize > limit) break;
        final data = Uint8List.sublistView(head, pos, pos + frameSize);
        pos += frameSize;

        switch (frameId) {
          case 'TIT2':
            title = _decodeId3Text(data) ?? title;
          case 'TPE1':
            artist = _decodeId3Text(data) ?? artist;
          case 'TPE2':
            albumArtist = _decodeId3Text(data) ?? albumArtist;
          case 'TALB':
            album = _decodeId3Text(data) ?? album;
          case 'TDRC':
          case 'TYER':
            year ??= _parseYear(_decodeId3Text(data));
          case 'TPOS':
            discNumber ??= _parseLeadingPositiveInt(_decodeId3Text(data));
          case 'TRCK':
            trackNumber ??= _parseLeadingPositiveInt(_decodeId3Text(data));
          case 'TCMP':
            if (_parseCompilationFlag(_decodeId3Text(data))) {
              isCompilation = true;
            }
          case 'TXXX':
            final txxx = _parseId3Txxx(data);
            if (txxx != null) {
              final d = txxx.desc.trim().toLowerCase();
              if (d == 'musicbrainz album id' ||
                  d == 'musicbrainz_albumid' ||
                  d == 'musicbrainz release id') {
                musicBrainzAlbumId ??= _nonEmpty(txxx.value);
              } else if (d == 'album artist' || d == 'albumartist') {
                albumArtist ??= _nonEmpty(txxx.value);
              } else if (d == 'compilation' &&
                  _parseCompilationFlag(txxx.value)) {
                isCompilation = true;
              }
            }
          case 'TLEN':
            final rawMs = int.tryParse(_decodeId3Text(data)?.trim() ?? '');
            if (rawMs != null && rawMs > 0) durationMs = rawMs;
          case 'APIC':
            if (coverBytes == null) {
              final pic = _parseId3Apic(data);
              if (pic != null) {
                coverBytes = pic.$1;
                coverExt = pic.$2;
              }
            }
        }
      }
    }
  }

  // ID3v1 fallback at last 128 bytes
  if ((title == null || artist == null || album == null || year == null) &&
      totalLength >= 128) {
    try {
      raf.setPositionSync(totalLength - 128);
      final tail = raf.readSync(128);
      if (tail.length == 128 &&
          tail[0] == 0x54 &&
          tail[1] == 0x41 &&
          tail[2] == 0x47) {
        title ??= _decodeLatin1Clean(tail.sublist(3, 33));
        artist ??= _decodeLatin1Clean(tail.sublist(33, 63));
        album ??= _decodeLatin1Clean(tail.sublist(63, 93));
        year ??= _parseYear(_decodeLatin1Clean(tail.sublist(93, 97)));
      }
    } catch (_) {}
  }

  if (durationMs <= 0) {
    durationMs = _estimateMp3DurationMs(head, audioStartOffset, totalLength);
  }

  return ParsedAudioMetadata(
    title: _nonEmpty(title) ?? fallback.title,
    artist: _nonEmpty(artist) ?? _nonEmpty(albumArtist) ?? fallback.artist,
    album: _nonEmpty(album),
    albumArtist: _nonEmpty(albumArtist),
    year: year,
    discNumber: discNumber,
    trackNumber: trackNumber,
    isCompilation: isCompilation,
    musicBrainzAlbumId: _nonEmpty(musicBrainzAlbumId),
    durationMs: durationMs,
    coverBytes: coverBytes,
    coverExt: coverExt,
  );
}

int _estimateMp3DurationMs(Uint8List head, int startOffset, int totalLength) {
  final audioBytes = totalLength - startOffset;
  if (audioBytes <= 0) return 0;
  final searchStart = startOffset < head.length ? startOffset : 0;
  final searchEnd = (searchStart + 8192) < head.length
      ? (searchStart + 8192)
      : head.length;
  const bitratesMpeg1L3 = [
    0,
    32,
    40,
    48,
    56,
    64,
    80,
    96,
    112,
    128,
    160,
    192,
    224,
    256,
    320,
    0,
  ];
  for (var i = searchStart; i + 4 < searchEnd; i++) {
    if (head[i] == 0xFF && (head[i + 1] & 0xE0) == 0xE0) {
      final versionBits = (head[i + 1] >> 3) & 0x03;
      final layerBits = (head[i + 1] >> 1) & 0x03;
      final bitrateIdx = (head[i + 2] >> 4) & 0x0F;
      if (versionBits == 3 &&
          layerBits == 1 &&
          bitrateIdx > 0 &&
          bitrateIdx < 15) {
        final kbps = bitratesMpeg1L3[bitrateIdx];
        if (kbps > 0) {
          return ((audioBytes * 8) / kbps).round();
        }
      }
    }
  }
  return 0;
}

String? _decodeId3Text(Uint8List data) {
  if (data.isEmpty) return null;
  final encoding = data[0];
  final body = Uint8List.sublistView(data, 1);
  if (body.isEmpty) return null;
  if (encoding == 0) {
    return _decodeLatin1Clean(body);
  }
  if (encoding == 3) {
    return _nonEmpty(
      utf8.decode(body, allowMalformed: true).replaceAll('\x00', ''),
    );
  }
  if (encoding == 1 || encoding == 2) {
    return _decodeUtf16(body, defaultBigEndian: encoding == 2);
  }
  return _nonEmpty(
    utf8.decode(body, allowMalformed: true).replaceAll('\x00', ''),
  );
}

(Uint8List, String)? _parseId3Apic(Uint8List data) {
  if (data.length < 16) return null;
  final encoding = data[0];
  var pos = 1;
  final mimeEnd = data.indexOf(0, pos);
  if (mimeEnd < 0 || mimeEnd + 2 >= data.length) return null;
  final mime = latin1.decode(data.sublist(pos, mimeEnd)).toLowerCase();
  pos = mimeEnd + 2; // skip null + picture type byte
  // Skip description (1-byte or 2-byte null terminator)
  if (encoding == 1 || encoding == 2) {
    while (pos + 1 < data.length) {
      if (data[pos] == 0 && data[pos + 1] == 0) {
        pos += 2;
        break;
      }
      pos += 2;
    }
  } else {
    final descEnd = data.indexOf(0, pos);
    if (descEnd < 0) return null;
    pos = descEnd + 1;
  }
  if (pos >= data.length) return null;
  final imgBytes = Uint8List.fromList(data.sublist(pos));
  if (imgBytes.length < 32) return null;
  final ext = mime.contains('png') ? '.png' : '.jpg';
  return (imgBytes, ext);
}

// ── FLAC (STREAMINFO + VORBIS_COMMENT + PICTURE) ─────────────────────────────

ParsedAudioMetadata _parseFlac(Uint8List head, ParsedAudioMetadata fallback) {
  if (head.length < 42 ||
      head[0] != 0x66 ||
      head[1] != 0x4C ||
      head[2] != 0x61 ||
      head[3] != 0x43) {
    return fallback;
  }
  String? title;
  String? artist;
  String? album;
  String? albumArtist;
  int? year;
  int? discNumber;
  int? trackNumber;
  var isCompilation = false;
  String? musicBrainzAlbumId;
  int durationMs = 0;
  Uint8List? coverBytes;
  String coverExt = '.jpg';

  var pos = 4;
  while (pos + 4 <= head.length) {
    final header = head[pos];
    final isLast = (header & 0x80) != 0;
    final blockType = header & 0x7F;
    final blockLen =
        (head[pos + 1] << 16) | (head[pos + 2] << 8) | head[pos + 3];
    pos += 4;
    if (blockLen < 0 || pos + blockLen > head.length) break;
    final block = Uint8List.sublistView(head, pos, pos + blockLen);
    pos += blockLen;

    if (blockType == 0 && block.length >= 18) {
      // STREAMINFO: bytes 10..17 hold 20-bit sampleRate, 3-bit channels,
      // 5-bit bps, 36-bit totalSamples.
      final sampleRate =
          (block[10] << 12) | (block[11] << 4) | ((block[12] >> 4) & 0x0F);
      final totalSamples =
          ((block[13] & 0x0F) << 32) |
          (block[14] << 24) |
          (block[15] << 16) |
          (block[16] << 8) |
          block[17];
      if (sampleRate > 0 && totalSamples > 0) {
        durationMs = ((totalSamples * 1000) / sampleRate).round();
      }
    } else if (blockType == 4) {
      final tags = _parseVorbisComments(block);
      title ??= tags['title'];
      artist ??= tags['artist'];
      albumArtist ??= tags['albumartist'] ?? tags['album_artist'];
      album ??= tags['album'];
      year ??= _parseYear(tags['date'] ?? tags['year'] ?? tags['originaldate']);
      discNumber ??= _parseLeadingPositiveInt(
        tags['discnumber'] ?? tags['disc'],
      );
      trackNumber ??= _parseLeadingPositiveInt(
        tags['tracknumber'] ?? tags['track'],
      );
      if (_parseCompilationFlag(tags['compilation'])) {
        isCompilation = true;
      }
      musicBrainzAlbumId ??= _nonEmpty(
        tags['musicbrainz_albumid'] ?? tags['musicbrainz album id'],
      );
    } else if (blockType == 6 && coverBytes == null && block.length > 32) {
      final pic = _parseFlacPicture(block);
      if (pic != null) {
        coverBytes = pic.$1;
        coverExt = pic.$2;
      }
    }
    if (isLast) break;
  }

  return ParsedAudioMetadata(
    title: _nonEmpty(title) ?? fallback.title,
    artist: _nonEmpty(artist) ?? _nonEmpty(albumArtist) ?? fallback.artist,
    album: _nonEmpty(album),
    albumArtist: _nonEmpty(albumArtist),
    year: year,
    discNumber: discNumber,
    trackNumber: trackNumber,
    isCompilation: isCompilation,
    musicBrainzAlbumId: _nonEmpty(musicBrainzAlbumId),
    durationMs: durationMs,
    coverBytes: coverBytes,
    coverExt: coverExt,
  );
}

Map<String, String> _parseVorbisComments(Uint8List block) {
  final out = <String, String>{};
  if (block.length < 8) return out;
  var pos = 0;
  final vendorLen = _littleEndian32(block, pos);
  pos += 4 + vendorLen;
  if (pos + 4 > block.length) return out;
  final count = _littleEndian32(block, pos);
  pos += 4;
  for (var i = 0; i < count && pos + 4 <= block.length; i++) {
    final len = _littleEndian32(block, pos);
    pos += 4;
    if (len <= 0 || pos + len > block.length) break;
    final entry = utf8.decode(
      Uint8List.sublistView(block, pos, pos + len),
      allowMalformed: true,
    );
    pos += len;
    final eq = entry.indexOf('=');
    if (eq > 0 && eq + 1 < entry.length) {
      final key = entry.substring(0, eq).trim().toLowerCase();
      final value = entry.substring(eq + 1).trim();
      if (value.isNotEmpty) {
        out.putIfAbsent(key, () => value);
      }
    }
  }
  return out;
}

(Uint8List, String)? _parseFlacPicture(Uint8List block) {
  var pos = 4; // picture type
  if (pos + 4 > block.length) return null;
  final mimeLen = _bigEndian32(block, pos);
  pos += 4;
  if (mimeLen < 0 || pos + mimeLen + 4 > block.length) return null;
  final mime = latin1.decode(block.sublist(pos, pos + mimeLen)).toLowerCase();
  pos += mimeLen;
  final descLen = _bigEndian32(block, pos);
  pos += 4 + descLen + 16; // skip desc + width/height/depth/colors
  if (pos + 4 > block.length) return null;
  final dataLen = _bigEndian32(block, pos);
  pos += 4;
  if (dataLen < 32 || pos + dataLen > block.length) return null;
  final ext = mime.contains('png') ? '.png' : '.jpg';
  return (Uint8List.fromList(block.sublist(pos, pos + dataLen)), ext);
}

// ── WAV (RIFF / WAVE) ────────────────────────────────────────────────────────

ParsedAudioMetadata _parseWav(Uint8List head, ParsedAudioMetadata fallback) {
  if (head.length < 44 ||
      head[0] != 0x52 ||
      head[1] != 0x49 ||
      head[2] != 0x46 ||
      head[3] != 0x46) {
    return fallback;
  }
  var byteRate = 0;
  var dataSize = 0;
  var pos = 12;
  while (pos + 8 <= head.length) {
    final chunkId = String.fromCharCodes(head.sublist(pos, pos + 4));
    final chunkSize = _littleEndian32(head, pos + 4);
    pos += 8;
    if (chunkId == 'fmt ' && pos + 12 <= head.length) {
      byteRate = _littleEndian32(head, pos + 8);
    } else if (chunkId == 'data') {
      dataSize = chunkSize;
      break;
    }
    pos += chunkSize + (chunkSize & 1);
  }
  final durationMs = (byteRate > 0 && dataSize > 0)
      ? ((dataSize * 1000) / byteRate).round()
      : 0;
  return ParsedAudioMetadata(
    title: fallback.title,
    artist: fallback.artist,
    album: fallback.album,
    durationMs: durationMs,
  );
}

// ── M4A / MP4 (moov -> mvhd + udta -> meta -> ilst) ──────────────────────────

ParsedAudioMetadata _parseMp4(Uint8List head, ParsedAudioMetadata fallback) {
  String? title;
  String? artist;
  String? album;
  String? albumArtist;
  int? year;
  int? discNumber;
  int? trackNumber;
  var isCompilation = false;
  String? musicBrainzAlbumId;
  int durationMs = 0;
  Uint8List? coverBytes;
  String coverExt = '.jpg';

  void scanBoxes(int start, int end) {
    var pos = start;
    while (pos + 8 <= end) {
      var size = _bigEndian32(head, pos);
      final type = String.fromCharCodes(head.sublist(pos + 4, pos + 8));
      var headerLen = 8;
      if (size == 1 && pos + 16 <= end) {
        size = _bigEndian32(head, pos + 12);
        headerLen = 16;
      } else if (size == 0) {
        size = end - pos;
      }
      if (size < headerLen || pos + size > end) break;
      final bodyStart = pos + headerLen;
      final bodyEnd = pos + size;

      switch (type) {
        case 'moov':
        case 'udta':
        case 'ilst':
          scanBoxes(bodyStart, bodyEnd);
        case 'meta':
          if (bodyStart + 4 <= bodyEnd) {
            scanBoxes(bodyStart + 4, bodyEnd);
          }
        case 'mvhd':
          if (bodyStart + 20 <= bodyEnd) {
            final version = head[bodyStart];
            if (version == 0 && bodyStart + 20 <= bodyEnd) {
              final timescale = _bigEndian32(head, bodyStart + 12);
              final dur = _bigEndian32(head, bodyStart + 16);
              if (timescale > 0 && dur > 0) {
                durationMs = ((dur * 1000) / timescale).round();
              }
            }
          }
        case '\xA9nam':
          title ??= _extractMp4DataText(head, bodyStart, bodyEnd);
        case '\xA9ART':
          artist ??= _extractMp4DataText(head, bodyStart, bodyEnd);
        case 'aART':
          albumArtist ??= _extractMp4DataText(head, bodyStart, bodyEnd);
        case '\xA9alb':
          album ??= _extractMp4DataText(head, bodyStart, bodyEnd);
        case '\xA9day':
          year ??= _parseYear(_extractMp4DataText(head, bodyStart, bodyEnd));
        case 'trkn':
          trackNumber ??= _extractMp4PairFirstInt(head, bodyStart, bodyEnd);
        case 'disk':
          discNumber ??= _extractMp4PairFirstInt(head, bodyStart, bodyEnd);
        case 'cpil':
          if (_extractMp4Flag(head, bodyStart, bodyEnd)) {
            isCompilation = true;
          }
        case '----':
          final free = _extractMp4Freeform(head, bodyStart, bodyEnd);
          if (free != null) {
            final k = free.name.trim().toLowerCase();
            if (k == 'musicbrainz album id' || k == 'musicbrainz_albumid') {
              musicBrainzAlbumId ??= _nonEmpty(free.value);
            }
          }
        case 'covr':
          if (coverBytes == null) {
            final pic = _extractMp4Cover(head, bodyStart, bodyEnd);
            if (pic != null) {
              coverBytes = pic.$1;
              coverExt = pic.$2;
            }
          }
      }
      pos = bodyEnd;
    }
  }

  scanBoxes(0, head.length);
  return ParsedAudioMetadata(
    title: _nonEmpty(title) ?? fallback.title,
    artist: _nonEmpty(artist) ?? _nonEmpty(albumArtist) ?? fallback.artist,
    album: _nonEmpty(album),
    albumArtist: _nonEmpty(albumArtist),
    year: year,
    discNumber: discNumber,
    trackNumber: trackNumber,
    isCompilation: isCompilation,
    musicBrainzAlbumId: _nonEmpty(musicBrainzAlbumId),
    durationMs: durationMs,
    coverBytes: coverBytes,
    coverExt: coverExt,
  );
}

int? _extractMp4PairFirstInt(Uint8List buf, int start, int end) {
  var pos = start;
  while (pos + 16 <= end) {
    final size = _bigEndian32(buf, pos);
    final type = String.fromCharCodes(buf.sublist(pos + 4, pos + 8));
    if (size < 16 || pos + size > end) break;
    if (type == 'data' && pos + 20 <= end) {
      final v = (buf[pos + 18] << 8) | buf[pos + 19];
      if (v > 0) return v;
    }
    pos += size;
  }
  return null;
}

bool _extractMp4Flag(Uint8List buf, int start, int end) {
  var pos = start;
  while (pos + 16 <= end) {
    final size = _bigEndian32(buf, pos);
    final type = String.fromCharCodes(buf.sublist(pos + 4, pos + 8));
    if (size < 16 || pos + size > end) break;
    if (type == 'data' && pos + 17 <= end) {
      return buf[pos + 16] != 0;
    }
    pos += size;
  }
  return false;
}

({String name, String value})? _extractMp4Freeform(
  Uint8List buf,
  int start,
  int end,
) {
  String? name;
  String? value;
  var pos = start;
  while (pos + 12 <= end) {
    final size = _bigEndian32(buf, pos);
    final type = String.fromCharCodes(buf.sublist(pos + 4, pos + 8));
    if (size < 12 || pos + size > end) break;
    if (type == 'name' && pos + 12 < pos + size) {
      name = _nonEmpty(
        utf8.decode(
          Uint8List.sublistView(buf, pos + 12, pos + size),
          allowMalformed: true,
        ),
      );
    } else if (type == 'data' && pos + 16 < pos + size) {
      value = _nonEmpty(
        utf8.decode(
          Uint8List.sublistView(buf, pos + 16, pos + size),
          allowMalformed: true,
        ),
      );
    }
    pos += size;
  }
  if (name == null || value == null) return null;
  return (name: name, value: value);
}

String? _extractMp4DataText(Uint8List buf, int start, int end) {
  var pos = start;
  while (pos + 16 <= end) {
    final size = _bigEndian32(buf, pos);
    final type = String.fromCharCodes(buf.sublist(pos + 4, pos + 8));
    if (size < 16 || pos + size > end) break;
    if (type == 'data') {
      final textBytes = Uint8List.sublistView(buf, pos + 16, pos + size);
      return _nonEmpty(utf8.decode(textBytes, allowMalformed: true));
    }
    pos += size;
  }
  return null;
}

(Uint8List, String)? _extractMp4Cover(Uint8List buf, int start, int end) {
  var pos = start;
  while (pos + 16 <= end) {
    final size = _bigEndian32(buf, pos);
    final type = String.fromCharCodes(buf.sublist(pos + 4, pos + 8));
    if (size < 16 || pos + size > end) break;
    if (type == 'data') {
      final dataType = _bigEndian32(buf, pos + 8);
      final bytes = Uint8List.fromList(buf.sublist(pos + 16, pos + size));
      if (bytes.length < 32) return null;
      return (bytes, dataType == 14 ? '.png' : '.jpg');
    }
    pos += size;
  }
  return null;
}

// ── OGG / Opus (VorbisComment / OpusTags) ────────────────────────────────────

ParsedAudioMetadata _parseOgg(
  Uint8List head,
  RandomAccessFile raf,
  int totalLength,
  ParsedAudioMetadata fallback,
) {
  String? title;
  String? artist;
  String? album;
  String? albumArtist;
  int? year;
  int? discNumber;
  int? trackNumber;
  var isCompilation = false;
  String? musicBrainzAlbumId;
  int sampleRate = 48000;
  int durationMs = 0;

  void applyVorbisTags(Map<String, String> tags) {
    title = tags['title'];
    artist = tags['artist'];
    albumArtist = tags['albumartist'] ?? tags['album_artist'];
    album = tags['album'];
    year = _parseYear(tags['date'] ?? tags['year'] ?? tags['originaldate']);
    discNumber = _parseLeadingPositiveInt(tags['discnumber'] ?? tags['disc']);
    trackNumber = _parseLeadingPositiveInt(
      tags['tracknumber'] ?? tags['track'],
    );
    isCompilation = _parseCompilationFlag(tags['compilation']);
    musicBrainzAlbumId = _nonEmpty(
      tags['musicbrainz_albumid'] ?? tags['musicbrainz album id'],
    );
  }

  // Locate Vorbis comment header (`\x03vorbis`) or OpusTags (`OpusTags`)
  final opusIdx = _indexOfAscii(head, 'OpusTags');
  if (opusIdx >= 0 && opusIdx + 8 < head.length) {
    applyVorbisTags(
      _parseVorbisComments(Uint8List.sublistView(head, opusIdx + 8)),
    );
    sampleRate = 48000;
  } else {
    final vorbisIdx = _indexOfAscii(head, '\x03vorbis');
    if (vorbisIdx >= 0 && vorbisIdx + 7 < head.length) {
      applyVorbisTags(
        _parseVorbisComments(Uint8List.sublistView(head, vorbisIdx + 7)),
      );
    }
    final identIdx = _indexOfAscii(head, '\x01vorbis');
    if (identIdx >= 0 && identIdx + 16 <= head.length) {
      final sr = _littleEndian32(head, identIdx + 12);
      if (sr > 0) sampleRate = sr;
    }
  }

  // Read last 64 KiB for final OggS page granule position -> duration
  try {
    final tailLen = totalLength < 65536 ? totalLength : 65536;
    raf.setPositionSync(totalLength - tailLen);
    final tail = raf.readSync(tailLen);
    for (var i = tail.length - 14; i >= 0; i--) {
      if (tail[i] == 0x4F &&
          tail[i + 1] == 0x67 &&
          tail[i + 2] == 0x67 &&
          tail[i + 3] == 0x53) {
        final granule = _littleEndian64(tail, i + 6);
        if (granule > 0 && sampleRate > 0) {
          durationMs = ((granule * 1000) / sampleRate).round();
          break;
        }
      }
    }
  } catch (_) {}

  return ParsedAudioMetadata(
    title: _nonEmpty(title) ?? fallback.title,
    artist: _nonEmpty(artist) ?? _nonEmpty(albumArtist) ?? fallback.artist,
    album: _nonEmpty(album),
    albumArtist: _nonEmpty(albumArtist),
    year: year,
    discNumber: discNumber,
    trackNumber: trackNumber,
    isCompilation: isCompilation,
    musicBrainzAlbumId: _nonEmpty(musicBrainzAlbumId),
    durationMs: durationMs,
  );
}

int _indexOfAscii(Uint8List buf, String needle) {
  final target = needle.codeUnits;
  final max = buf.length - target.length;
  for (var i = 0; i <= max; i++) {
    var ok = true;
    for (var j = 0; j < target.length; j++) {
      if (buf[i + j] != target[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return i;
  }
  return -1;
}

int _synchsafeInt(Uint8List b, int offset) =>
    ((b[offset] & 0x7F) << 21) |
    ((b[offset + 1] & 0x7F) << 14) |
    ((b[offset + 2] & 0x7F) << 7) |
    (b[offset + 3] & 0x7F);

int _bigEndian32(Uint8List b, int offset) =>
    (b[offset] << 24) |
    (b[offset + 1] << 16) |
    (b[offset + 2] << 8) |
    b[offset + 3];

int _littleEndian32(Uint8List b, int offset) =>
    b[offset] |
    (b[offset + 1] << 8) |
    (b[offset + 2] << 16) |
    (b[offset + 3] << 24);

int _littleEndian64(Uint8List b, int offset) {
  var value = 0;
  for (var i = 7; i >= 0; i--) {
    value = (value << 8) | b[offset + i];
  }
  return value;
}

String? _decodeLatin1Clean(Uint8List bytes) {
  final zeroIdx = bytes.indexOf(0);
  final slice = zeroIdx >= 0 ? bytes.sublist(0, zeroIdx) : bytes;
  return _nonEmpty(latin1.decode(slice));
}

String? _decodeUtf16(Uint8List bytes, {required bool defaultBigEndian}) {
  if (bytes.length < 2) return null;
  var bigEndian = defaultBigEndian;
  var start = 0;
  if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
    bigEndian = false;
    start = 2;
  } else if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
    bigEndian = true;
    start = 2;
  }
  final units = <int>[];
  for (var i = start; i + 1 < bytes.length; i += 2) {
    final codeUnit = bigEndian
        ? (bytes[i] << 8) | bytes[i + 1]
        : bytes[i] | (bytes[i + 1] << 8);
    if (codeUnit == 0) break;
    units.add(codeUnit);
  }
  return _nonEmpty(String.fromCharCodes(units));
}

String? _nonEmpty(String? raw) {
  final trimmed = raw?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
