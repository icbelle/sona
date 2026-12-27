/// Keyless metadata extraction and YouTube Music matching for public Spotify
/// and Apple Music tracks, albums, artists, and playlists.
///
/// Ownership: `lib/core/links/`. Pure Dart; zero Flutter imports.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:ytmusic_client/core/innertube/browse_adapter.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/search_adapter.dart';
import 'package:ytmusic_client/core/links/external_music_models.dart';
import 'package:ytmusic_client/core/links/link_parser.dart';

final class ExternalMusicService {
  const ExternalMusicService({required this.httpClient, this.searchAdapter});

  static const Duration _httpTimeout = Duration(seconds: 12);
  static const int _maxRedirects = 5;
  static const String _browserUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/131.0.0.0 Safari/537.36';

  static final RegExp _nextDataRegex = RegExp(
    r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>',
    dotAll: true,
    caseSensitive: false,
  );
  static final RegExp _appleServerDataRegex = RegExp(
    r'<script[^>]*id="serialized-server-data"[^>]*>(.*?)</script>',
    dotAll: true,
    caseSensitive: false,
  );
  static final RegExp _ldJsonRegex = RegExp(
    r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>',
    dotAll: true,
    caseSensitive: false,
  );
  static final RegExp _ogTitleRegex = RegExp(
    r'<meta[^>]*property="og:title"[^>]*content="([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _ogImageRegex = RegExp(
    r'<meta[^>]*property="og:image"[^>]*content="([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _ogDescRegex = RegExp(
    r'<meta[^>]*property="og:description"[^>]*content="([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _spotifySongCountRegex = RegExp(
    r'(\d[\d,\.\s]*)\s+(?:songs|items|tracks|şarkı|canciones|titres|músicas|трек)',
    caseSensitive: false,
  );

  static const List<String> _variantKeywords = [
    'karaoke',
    '8d',
    'slowed',
    'reverb',
    'nightcore',
    'sped up',
    'speed up',
    'instrumental',
    'acoustic',
    'cover',
    'live',
    'remix',
    'tribute',
    'lullaby',
    '8-bit',
    'piano version',
    'lo-fi',
    'lofi',
  ];

  final http.Client httpClient;
  final SearchAdapter? searchAdapter;

  // ---------------------------------------------------------------------------
  // Short link expansion
  // ---------------------------------------------------------------------------

  static bool _isAllowedRedirectHost(String host) {
    final lower = host.toLowerCase();
    return lower == 'open.spotify.com' ||
        lower == 'play.spotify.com' ||
        lower == 'spotify.com' ||
        lower == 'www.spotify.com' ||
        lower == 'spotify.link' ||
        lower == 'spoti.fi' ||
        lower == 'spotify.app.link' ||
        lower.endsWith('.spotify.com') ||
        lower.endsWith('.app.link') ||
        lower == 'apple.co' ||
        lower == 'music.apple.com' ||
        lower == 'itunes.apple.com' ||
        lower == 'geo.music.apple.com' ||
        lower == 'geo.itunes.apple.com' ||
        lower.endsWith('.apple.com');
  }

  /// Safely expands `spotify.link`, `spoti.fi`, or `apple.co` short links into
  /// a concrete [ParsedLink] (capped redirects, HTTPS + allowlisted hosts only).
  Future<ParsedLink> expandShortLink(ParsedLink parsed) async {
    if (parsed.kind != ParsedLinkKind.shortLink) return parsed;
    final startUrl = parsed.normalizedUrl;
    if (startUrl == null || startUrl.isEmpty) {
      throw const FormatException('Short link URL is missing.');
    }

    var currentUri = Uri.parse(startUrl);
    for (var hop = 0; hop < _maxRedirects; hop++) {
      if (!currentUri.isScheme('https') ||
          !_isAllowedRedirectHost(currentUri.host)) {
        throw FormatException(
          'Redirect target host is not allowed: ${currentUri.host}',
        );
      }
      final req = http.Request('GET', currentUri)
        ..followRedirects = false
        ..headers['User-Agent'] = _browserUserAgent
        ..headers['Accept-Language'] = 'en-US,en;q=0.9';
      final streamed = await httpClient.send(req).timeout(_httpTimeout);
      final location = streamed.headers['location']?.trim();
      final status = streamed.statusCode;

      if (status >= 300 &&
          status < 400 &&
          location != null &&
          location.isNotEmpty) {
        await streamed.stream.drain<void>();
        final nextUri = currentUri.resolve(location);
        final nextParsed = LinkParser.parse(nextUri.toString());
        if (nextParsed.isSupported &&
            nextParsed.kind != ParsedLinkKind.shortLink) {
          return nextParsed;
        }
        currentUri = nextUri;
        continue;
      }

      // Some short links (like spotify.link) return an HTML page with canonical
      // or og:url / JS redirect to open.spotify.com.
      final bodyBytes = await streamed.stream.toBytes().timeout(_httpTimeout);
      final html = utf8.decode(bodyBytes, allowMalformed: true);
      final match = RegExp(
        r'https://(?:open\.spotify\.com|music\.apple\.com)/[^\s"<>\\]+',
      ).firstMatch(html);
      if (match != null) {
        final extracted = _decodeHtmlEntities(match.group(0)!);
        final resolved = LinkParser.parse(extracted);
        if (resolved.isSupported && resolved.kind != ParsedLinkKind.shortLink) {
          return resolved;
        }
      }
      break;
    }

    throw const FormatException(
      'Could not expand short music link. Try copying the full Spotify or Apple Music URL.',
    );
  }

  // ---------------------------------------------------------------------------
  // Metadata Fetching (Spotify + Apple Music)
  // ---------------------------------------------------------------------------

  Future<ExternalTrackInfo> fetchTrack(ParsedLink parsed) async {
    final effective = parsed.kind == ParsedLinkKind.shortLink
        ? await expandShortLink(parsed)
        : parsed;
    if (effective.kind != ParsedLinkKind.track) {
      throw const FormatException('Link is not a track.');
    }
    return switch (effective.provider) {
      LinkSourceProvider.spotify => _fetchSpotifyTrack(effective),
      LinkSourceProvider.appleMusic => _fetchAppleTrack(effective),
      LinkSourceProvider.youtube => throw const FormatException(
        'Expected Spotify or Apple Music link.',
      ),
    };
  }

  Future<ExternalAlbumInfo> fetchAlbum(ParsedLink parsed) async {
    final effective = parsed.kind == ParsedLinkKind.shortLink
        ? await expandShortLink(parsed)
        : parsed;
    if (effective.kind != ParsedLinkKind.album) {
      throw const FormatException('Link is not an album.');
    }
    return switch (effective.provider) {
      LinkSourceProvider.spotify => _fetchSpotifyAlbum(effective),
      LinkSourceProvider.appleMusic => _fetchAppleAlbum(effective),
      LinkSourceProvider.youtube => throw const FormatException(
        'Expected Spotify or Apple Music link.',
      ),
    };
  }

  Future<ExternalArtistInfo> fetchArtist(ParsedLink parsed) async {
    final effective = parsed.kind == ParsedLinkKind.shortLink
        ? await expandShortLink(parsed)
        : parsed;
    if (effective.kind != ParsedLinkKind.artist) {
      throw const FormatException('Link is not an artist.');
    }
    return switch (effective.provider) {
      LinkSourceProvider.spotify => _fetchSpotifyArtist(effective),
      LinkSourceProvider.appleMusic => _fetchAppleArtist(effective),
      LinkSourceProvider.youtube => throw const FormatException(
        'Expected Spotify or Apple Music link.',
      ),
    };
  }

  /// Fetches a public Spotify or Apple Music playlist from a raw URL string.
  Future<ExternalPlaylistInfo> fetchPlaylistFromUrl(String rawUrl) async {
    final parsed = LinkParser.parse(rawUrl);
    if (!parsed.isSupported || !parsed.isExternal) {
      throw FormatException(
        parsed.errorReason ??
            'Please enter a valid Spotify or Apple Music playlist URL.',
      );
    }
    final effective = parsed.kind == ParsedLinkKind.shortLink
        ? await expandShortLink(parsed)
        : parsed;
    if (effective.kind != ParsedLinkKind.playlist) {
      throw const FormatException(
        'This link does not point to a playlist. Paste a Spotify or Apple Music playlist link.',
      );
    }
    return fetchPlaylist(effective);
  }

  Future<ExternalPlaylistInfo> fetchPlaylist(ParsedLink parsed) async {
    final effective = parsed.kind == ParsedLinkKind.shortLink
        ? await expandShortLink(parsed)
        : parsed;
    if (effective.kind != ParsedLinkKind.playlist) {
      throw const FormatException('Link is not a playlist.');
    }
    return switch (effective.provider) {
      LinkSourceProvider.spotify => _fetchSpotifyPlaylist(effective),
      LinkSourceProvider.appleMusic => _fetchApplePlaylist(effective),
      LinkSourceProvider.youtube => throw const FormatException(
        'Expected Spotify or Apple Music playlist link.',
      ),
    };
  }

  // ── Spotify Implementation ────────────────────────────────────────────────

  Future<Map<String, dynamic>> _fetchSpotifyEmbedEntity(
    String type,
    String id,
  ) async {
    final uri = Uri.https('open.spotify.com', '/embed/$type/$id');
    final response = await httpClient
        .get(
          uri,
          headers: const {
            'User-Agent': _browserUserAgent,
            'Accept-Language': 'en-US,en;q=0.9',
          },
        )
        .timeout(_httpTimeout);
    if (response.statusCode == 404) {
      throw const FormatException(
        'Spotify item was not found or is private. Make sure the link is public.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('Spotify returned HTTP ${response.statusCode}.');
    }
    final html = utf8.decode(response.bodyBytes, allowMalformed: true);
    final entity = parseSpotifyEmbedEntityFromHtml(html);
    if (entity == null) {
      throw const FormatException(
        'Could not read Spotify metadata. The item may be private or unavailable.',
      );
    }
    return entity;
  }

  /// Pure parser extracting `props.pageProps.state.data.entity` from Spotify's
  /// embed HTML `<script id="__NEXT_DATA__">`.
  static Map<String, dynamic>? parseSpotifyEmbedEntityFromHtml(String html) {
    final match = _nextDataRegex.firstMatch(html);
    if (match == null) return null;
    try {
      final decoded = jsonDecode(match.group(1)!);
      final root = asJsonMap(decoded);
      final props = asJsonMap(root?['props']);
      final pageProps = asJsonMap(props?['pageProps']);
      final state = asJsonMap(pageProps?['state']);
      final data = asJsonMap(state?['data']);
      return asJsonMap(data?['entity']);
    } catch (_) {
      return null;
    }
  }

  static String? _extractSpotifyBestCoverUrl(Map<String, dynamic> entity) {
    String? bestUrl;
    var bestWidth = -1;

    void inspectImages(List<dynamic> list) {
      for (final item in list) {
        final map = asJsonMap(item);
        final url = asNonEmptyString(map?['url']);
        if (url == null || !url.startsWith('https://')) continue;
        final w =
            asIntValue(map?['maxWidth']) ?? asIntValue(map?['width']) ?? 0;
        if (bestUrl == null || w > bestWidth) {
          bestUrl = url;
          bestWidth = w;
        }
      }
    }

    final visual = asJsonMap(entity['visualIdentity']);
    inspectImages(asJsonList(visual?['image']));
    final coverArt = asJsonMap(entity['coverArt']);
    inspectImages(asJsonList(coverArt?['sources']));
    return bestUrl;
  }

  static List<String> _extractSpotifyArtists(Map<String, dynamic> entity) {
    final artists = <String>[];
    for (final raw in asJsonList(entity['artists'])) {
      final name = _cleanSpaces(
        asNonEmptyString(asJsonMap(raw)?['name']) ?? '',
      );
      if (name.isNotEmpty) artists.add(name);
    }
    if (artists.isNotEmpty) return artists;
    final sub = _cleanSpaces(asNonEmptyString(entity['subtitle']) ?? '');
    if (sub.isEmpty) return const [];
    return sub
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
  }

  static List<ExternalTrackInfo> _parseSpotifyTrackList(
    Map<String, dynamic> entity, {
    String? fallbackArtist,
    String? fallbackAlbum,
    String? fallbackCoverUrl,
  }) {
    final out = <ExternalTrackInfo>[];
    for (final raw in asJsonList(entity['trackList'])) {
      final item = asJsonMap(raw);
      if (item == null) continue;
      final title = _cleanSpaces(
        asNonEmptyString(item['title']) ?? asNonEmptyString(item['name']) ?? '',
      );
      if (title.isEmpty) continue;
      final subtitle = _cleanSpaces(asNonEmptyString(item['subtitle']) ?? '');
      final artists = subtitle.isNotEmpty
          ? subtitle
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList(growable: false)
          : (fallbackArtist != null && fallbackArtist.isNotEmpty
                ? [fallbackArtist]
                : const <String>[]);
      final durationMs = asIntValue(item['duration']) ?? 0;
      out.add(
        ExternalTrackInfo(
          title: title,
          artists: artists,
          album: fallbackAlbum,
          duration: durationMs > 0
              ? Duration(milliseconds: durationMs)
              : Duration.zero,
          coverUrl: fallbackCoverUrl,
        ),
      );
    }
    return out;
  }

  Future<ExternalTrackInfo> _fetchSpotifyTrack(ParsedLink parsed) async {
    final id = parsed.externalId!;
    try {
      final entity = await _fetchSpotifyEmbedEntity('track', id);
      final title = _cleanSpaces(
        asNonEmptyString(entity['name']) ??
            asNonEmptyString(entity['title']) ??
            '',
      );
      if (title.isEmpty) {
        throw const FormatException('Spotify track title is missing.');
      }
      final artists = _extractSpotifyArtists(entity);
      final durationMs = asIntValue(entity['duration']) ?? 0;
      return ExternalTrackInfo(
        title: title,
        artists: artists,
        duration: durationMs > 0
            ? Duration(milliseconds: durationMs)
            : Duration.zero,
        coverUrl: _extractSpotifyBestCoverUrl(entity),
        sourceUrl: parsed.normalizedUrl,
      );
    } catch (_) {
      final fallback = await _fetchSpotifyOEmbed(
        parsed.normalizedUrl ?? 'https://open.spotify.com/track/$id',
      );
      if (fallback != null) {
        return ExternalTrackInfo(
          title: fallback.title,
          coverUrl: fallback.coverUrl,
          sourceUrl: parsed.normalizedUrl,
        );
      }
      rethrow;
    }
  }

  Future<ExternalAlbumInfo> _fetchSpotifyAlbum(ParsedLink parsed) async {
    final id = parsed.externalId!;
    final entity = await _fetchSpotifyEmbedEntity('album', id);
    final title = _cleanSpaces(
      asNonEmptyString(entity['name']) ??
          asNonEmptyString(entity['title']) ??
          '',
    );
    if (title.isEmpty) {
      throw const FormatException('Spotify album title is missing.');
    }
    final artists = _extractSpotifyArtists(entity);
    final artist = artists.join(', ');
    final coverUrl = _extractSpotifyBestCoverUrl(entity);
    final tracks = _parseSpotifyTrackList(
      entity,
      fallbackArtist: artists.isNotEmpty ? artists.first : null,
      fallbackAlbum: title,
      fallbackCoverUrl: coverUrl,
    );
    return ExternalAlbumInfo(
      provider: LinkSourceProvider.spotify,
      title: title,
      artist: artist,
      coverUrl: coverUrl,
      tracks: tracks,
      sourceUrl: parsed.normalizedUrl,
    );
  }

  Future<ExternalArtistInfo> _fetchSpotifyArtist(ParsedLink parsed) async {
    final id = parsed.externalId!;
    final entity = await _fetchSpotifyEmbedEntity('artist', id);
    final name = _cleanSpaces(
      asNonEmptyString(entity['name']) ??
          asNonEmptyString(entity['title']) ??
          '',
    );
    if (name.isEmpty) {
      throw const FormatException('Spotify artist name is missing.');
    }
    final coverUrl = _extractSpotifyBestCoverUrl(entity);
    final topTracks = _parseSpotifyTrackList(
      entity,
      fallbackArtist: name,
      fallbackCoverUrl: coverUrl,
    );
    return ExternalArtistInfo(
      provider: LinkSourceProvider.spotify,
      name: name,
      coverUrl: coverUrl,
      topTracks: topTracks,
      sourceUrl: parsed.normalizedUrl,
    );
  }

  Future<ExternalPlaylistInfo> _fetchSpotifyPlaylist(ParsedLink parsed) async {
    final id = parsed.externalId!;
    final entity = await _fetchSpotifyEmbedEntity('playlist', id);
    final title = _cleanSpaces(
      asNonEmptyString(entity['name']) ??
          asNonEmptyString(entity['title']) ??
          '',
    );
    if (title.isEmpty) {
      throw const FormatException('Spotify playlist could not be loaded.');
    }
    final owner = _cleanSpaces(asNonEmptyString(entity['subtitle']) ?? '');
    final coverUrl = _extractSpotifyBestCoverUrl(entity);
    final tracks = _parseSpotifyTrackList(entity, fallbackCoverUrl: coverUrl);
    if (tracks.isEmpty) {
      throw const FormatException('This Spotify playlist is empty or private.');
    }

    int? totalTrackCount = tracks.length;
    // Spotify embeds cap `trackList` at 100 items. Probe the public page meta
    // description only when we hit 100 so we can warn the user accurately.
    if (tracks.length >= 100) {
      final hintedTotal = await _probeSpotifyPlaylistTotalCount(id);
      if (hintedTotal != null && hintedTotal > tracks.length) {
        totalTrackCount = hintedTotal;
      }
    }

    return ExternalPlaylistInfo(
      provider: LinkSourceProvider.spotify,
      sourceUrl:
          parsed.normalizedUrl ?? 'https://open.spotify.com/playlist/$id',
      externalId: id,
      title: title,
      owner: owner.isNotEmpty ? owner : null,
      coverUrl: coverUrl,
      tracks: tracks,
      totalTrackCount: totalTrackCount,
    );
  }

  Future<int?> _probeSpotifyPlaylistTotalCount(String id) async {
    try {
      final uri = Uri.https('open.spotify.com', '/playlist/$id');
      final response = await httpClient
          .get(
            uri,
            headers: const {
              'User-Agent': _browserUserAgent,
              'Accept-Language': 'en-US,en;q=0.9',
            },
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final html = utf8.decode(response.bodyBytes, allowMalformed: true);
      final descMatch = _ogDescRegex.firstMatch(html);
      if (descMatch == null) return null;
      final desc = _decodeHtmlEntities(descMatch.group(1)!);
      final countMatch = _spotifySongCountRegex.firstMatch(desc);
      if (countMatch == null) return null;
      final digits = countMatch.group(1)!.replaceAll(RegExp(r'[^\d]'), '');
      return int.tryParse(digits);
    } catch (_) {
      return null;
    }
  }

  Future<({String title, String? coverUrl})?> _fetchSpotifyOEmbed(
    String targetUrl,
  ) async {
    try {
      final uri = Uri.https('open.spotify.com', '/oembed', {'url': targetUrl});
      final response = await httpClient.get(uri).timeout(_httpTimeout);
      if (response.statusCode != 200) return null;
      final decoded = asJsonMap(
        jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true)),
      );
      final title = _cleanSpaces(asNonEmptyString(decoded?['title']) ?? '');
      if (title.isEmpty) return null;
      final thumb = asNonEmptyString(decoded?['thumbnail_url']);
      return (title: title, coverUrl: thumb);
    } catch (_) {
      return null;
    }
  }

  // ── Apple Music Implementation ────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _itunesLookup(
    String id, {
    String? country,
    String? entity,
  }) async {
    Future<List<Map<String, dynamic>>> run(String? cc) async {
      final params = <String, String>{
        'id': id,
        if (cc != null && cc.isNotEmpty) 'country': cc,
        if (entity != null && entity.isNotEmpty) 'entity': entity,
      };
      final uri = Uri.https('itunes.apple.com', '/lookup', params);
      final response = await httpClient.get(uri).timeout(_httpTimeout);
      if (response.statusCode != 200) return const [];
      final decoded = asJsonMap(
        jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true)),
      );
      return asJsonList(decoded?['results'])
          .map(asJsonMap)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    }

    final first = await run(country);
    if (first.isNotEmpty || country == null || country.toLowerCase() == 'us') {
      return first;
    }
    return run(null);
  }

  static String? _upgradeAppleArtworkUrl(String? raw, {int size = 600}) {
    if (raw == null || raw.trim().isEmpty) return null;
    var url = raw.trim();
    if (url.startsWith('//')) {
      url = 'https:$url';
    }
    if (!url.startsWith('https://')) return null;
    url = url
        .replaceAll('{w}', '$size')
        .replaceAll('{h}', '$size')
        .replaceAll('{c}', 'bb')
        .replaceAll('{f}', 'jpg');
    url = url.replaceAllMapped(
      RegExp(r'/\d+x\d+bb\.(jpg|jpeg|png|webp)$', caseSensitive: false),
      (m) => '/${size}x${size}bb.${m.group(1)}',
    );
    return url;
  }

  Future<ExternalTrackInfo> _fetchAppleTrack(ParsedLink parsed) async {
    final id = parsed.externalId!;
    final results = await _itunesLookup(id, country: parsed.countryCode);
    for (final item in results) {
      if (item['wrapperType'] == 'track' || item['trackName'] != null) {
        final title = _cleanSpaces(asNonEmptyString(item['trackName']) ?? '');
        if (title.isEmpty) continue;
        final artist = _cleanSpaces(asNonEmptyString(item['artistName']) ?? '');
        final album = _cleanSpaces(
          asNonEmptyString(item['collectionName']) ?? '',
        );
        final durationMs = asIntValue(item['trackTimeMillis']) ?? 0;
        final cover = _upgradeAppleArtworkUrl(
          asNonEmptyString(item['artworkUrl100']) ??
              asNonEmptyString(item['artworkUrl60']),
        );
        return ExternalTrackInfo(
          title: title,
          artists: artist.isNotEmpty ? [artist] : const [],
          album: album.isNotEmpty ? album : null,
          duration: durationMs > 0
              ? Duration(milliseconds: durationMs)
              : Duration.zero,
          coverUrl: cover,
          sourceUrl: parsed.normalizedUrl,
        );
      }
    }

    // Fallback to scraping the Apple Music web page (e.g. storefront exclusives).
    final pageUrl = parsed.normalizedUrl;
    if (pageUrl != null) {
      final html = await _fetchAppleHtml(pageUrl);
      final parsedTrack = parseAppleTrackFromHtml(html, sourceUrl: pageUrl);
      if (parsedTrack != null) return parsedTrack;
    }

    throw const FormatException('Could not load Apple Music track metadata.');
  }

  Future<ExternalAlbumInfo> _fetchAppleAlbum(ParsedLink parsed) async {
    final id = parsed.externalId!;
    final results = await _itunesLookup(
      id,
      country: parsed.countryCode,
      entity: 'song',
    );
    Map<String, dynamic>? collection;
    final tracks = <ExternalTrackInfo>[];
    for (final item in results) {
      if (item['wrapperType'] == 'collection') {
        collection ??= item;
      } else if (item['wrapperType'] == 'track' || item['trackName'] != null) {
        final title = _cleanSpaces(asNonEmptyString(item['trackName']) ?? '');
        if (title.isEmpty) continue;
        final artist = _cleanSpaces(asNonEmptyString(item['artistName']) ?? '');
        final durationMs = asIntValue(item['trackTimeMillis']) ?? 0;
        tracks.add(
          ExternalTrackInfo(
            title: title,
            artists: artist.isNotEmpty ? [artist] : const [],
            album: _cleanSpaces(asNonEmptyString(item['collectionName']) ?? ''),
            duration: durationMs > 0
                ? Duration(milliseconds: durationMs)
                : Duration.zero,
            coverUrl: _upgradeAppleArtworkUrl(
              asNonEmptyString(item['artworkUrl100']),
            ),
          ),
        );
      }
    }
    if (collection != null) {
      final title = _cleanSpaces(
        asNonEmptyString(collection['collectionName']) ?? '',
      );
      if (title.isNotEmpty) {
        return ExternalAlbumInfo(
          provider: LinkSourceProvider.appleMusic,
          title: title,
          artist: _cleanSpaces(
            asNonEmptyString(collection['artistName']) ?? '',
          ),
          coverUrl: _upgradeAppleArtworkUrl(
            asNonEmptyString(collection['artworkUrl100']),
          ),
          tracks: tracks,
          sourceUrl: parsed.normalizedUrl,
        );
      }
    }

    throw const FormatException('Could not load Apple Music album metadata.');
  }

  Future<ExternalArtistInfo> _fetchAppleArtist(ParsedLink parsed) async {
    final id = parsed.externalId!;
    final results = await _itunesLookup(id, country: parsed.countryCode);
    for (final item in results) {
      if (item['wrapperType'] == 'artist' || item['artistName'] != null) {
        final name = _cleanSpaces(asNonEmptyString(item['artistName']) ?? '');
        if (name.isNotEmpty) {
          return ExternalArtistInfo(
            provider: LinkSourceProvider.appleMusic,
            name: name,
            sourceUrl: parsed.normalizedUrl,
          );
        }
      }
    }
    throw const FormatException('Could not load Apple Music artist metadata.');
  }

  Future<String> _fetchAppleHtml(String url) async {
    final uri = Uri.parse(url);
    final response = await httpClient
        .get(
          uri,
          headers: const {
            'User-Agent': _browserUserAgent,
            'Accept-Language': 'en-US,en;q=0.9',
          },
        )
        .timeout(_httpTimeout);
    if (response.statusCode == 404) {
      throw const FormatException(
        'Apple Music item was not found or is private. Make sure the playlist is public.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException(
        'Apple Music returned HTTP ${response.statusCode}.',
      );
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<ExternalPlaylistInfo> _fetchApplePlaylist(ParsedLink parsed) async {
    final url = parsed.normalizedUrl;
    if (url == null || url.isEmpty) {
      throw const FormatException('Apple Music playlist URL is missing.');
    }
    final html = await _fetchAppleHtml(url);
    final playlist = parseApplePlaylistFromHtml(
      html,
      sourceUrl: url,
      externalId: parsed.externalId ?? '',
    );
    if (playlist == null || playlist.tracks.isEmpty) {
      throw const FormatException(
        'Could not read tracks from this Apple Music playlist. Make sure the playlist is public and shared.',
      );
    }
    return playlist;
  }

  /// Pure parser for Apple Music song pages (`serialized-server-data` / `og:title`).
  static ExternalTrackInfo? parseAppleTrackFromHtml(
    String html, {
    String? sourceUrl,
  }) {
    final serverMatch = _appleServerDataRegex.firstMatch(html);
    if (serverMatch != null) {
      try {
        final decoded = jsonDecode(serverMatch.group(1)!);
        final sections = _extractAppleServerSections(decoded);
        String? title;
        String? artist;
        String? cover;
        for (final section in sections) {
          final kind = asNonEmptyString(section['itemKind']) ?? '';
          final items = asJsonList(section['items']);
          if (items.isEmpty) continue;
          final first = asJsonMap(items.first);
          if (first == null) continue;
          if (kind == 'songDetailHeader' || kind == 'trackLockup') {
            title ??= _cleanSpaces(asNonEmptyString(first['title']) ?? '');
            artist ??= _extractAppleItemArtist(first);
            cover ??= _extractAppleArtwork(first);
          } else if (artist == null || artist.isEmpty) {
            final maybeArtist = _cleanSpaces(
              asNonEmptyString(first['artistName']) ?? '',
            );
            if (maybeArtist.isNotEmpty) artist = maybeArtist;
          }
        }
        if (title != null && title.isNotEmpty) {
          return ExternalTrackInfo(
            title: title,
            artists: artist != null && artist.isNotEmpty ? [artist] : const [],
            coverUrl: cover,
            sourceUrl: sourceUrl,
          );
        }
      } catch (_) {}
    }

    final ogTitle = _ogTitleRegex.firstMatch(html)?.group(1);
    if (ogTitle != null) {
      final decodedTitle = _decodeHtmlEntities(ogTitle).trim();
      final cleaned = decodedTitle.replaceAll(
        RegExp(r'\s+on Apple Music$', caseSensitive: false),
        '',
      );
      if (cleaned.isNotEmpty) {
        final parts = cleaned.split(' by ');
        return ExternalTrackInfo(
          title: parts.first.trim(),
          artists: parts.length > 1
              ? [parts.sublist(1).join(' by ').trim()]
              : const [],
          coverUrl: _upgradeAppleArtworkUrl(
            _ogImageRegex.firstMatch(html)?.group(1),
          ),
          sourceUrl: sourceUrl,
        );
      }
    }
    return null;
  }

  /// Pure parser for Apple Music playlist HTML (`serialized-server-data` + JSON-LD fallback).
  static ExternalPlaylistInfo? parseApplePlaylistFromHtml(
    String html, {
    required String sourceUrl,
    required String externalId,
  }) {
    String? title;
    String? owner;
    String? coverUrl;
    final tracks = <ExternalTrackInfo>[];

    // 1. Primary: `<script id="serialized-server-data">`
    final serverMatch = _appleServerDataRegex.firstMatch(html);
    if (serverMatch != null) {
      try {
        final decoded = jsonDecode(serverMatch.group(1)!);
        final sections = _extractAppleServerSections(decoded);
        for (final section in sections) {
          final kind = asNonEmptyString(section['itemKind']) ?? '';
          final id = (asNonEmptyString(section['id']) ?? '').toLowerCase();
          final items = asJsonList(section['items']);

          if (kind == 'containerDetailHeaderLockup' ||
              id.contains('detail-header')) {
            final header = items.isNotEmpty ? asJsonMap(items.first) : null;
            if (header != null) {
              title ??= _cleanSpaces(asNonEmptyString(header['title']) ?? '');
              owner ??= _extractAppleSubtitleLinks(header);
              coverUrl ??= _extractAppleArtwork(header);
            }
          } else if (kind == 'trackLockup' || id.startsWith('track-list')) {
            for (final rawItem in items) {
              final item = asJsonMap(rawItem);
              if (item == null) continue;
              final trackTitle = _cleanSpaces(
                asNonEmptyString(item['title']) ?? '',
              );
              if (trackTitle.isEmpty) continue;
              final artistLabel = _extractAppleItemArtist(item);
              final artists = artistLabel.isNotEmpty
                  ? artistLabel
                        .split(RegExp(r',\s*|\s*&\s*'))
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList(growable: false)
                  : const <String>[];
              final durationMs = asIntValue(item['duration']) ?? 0;
              tracks.add(
                ExternalTrackInfo(
                  title: trackTitle,
                  artists: artists,
                  duration: durationMs > 0
                      ? Duration(milliseconds: durationMs)
                      : Duration.zero,
                  coverUrl: _extractAppleArtwork(item, size: 300),
                ),
              );
            }
          }
        }
      } catch (_) {}
    }

    // 2. Fallback: `<script type="application/ld+json">` (MusicPlaylist)
    if (tracks.isEmpty) {
      for (final match in _ldJsonRegex.allMatches(html)) {
        try {
          final decoded = jsonDecode(match.group(1)!);
          final map = asJsonMap(decoded);
          if (map == null) continue;
          final type = (asNonEmptyString(map['@type']) ?? '').toLowerCase();
          if (type != 'musicplaylist') continue;
          title ??= _cleanSpaces(asNonEmptyString(map['name']) ?? '');
          coverUrl ??= _upgradeAppleArtworkUrl(asNonEmptyString(map['image']));
          for (final rawTrack in asJsonList(map['track'])) {
            final tm = asJsonMap(rawTrack);
            if (tm == null) continue;
            final trackName = _cleanSpaces(asNonEmptyString(tm['name']) ?? '');
            if (trackName.isEmpty) continue;
            final byArtist = tm['byArtist'];
            final artists = <String>[];
            if (byArtist is Map) {
              final n = _cleanSpaces(asNonEmptyString(byArtist['name']) ?? '');
              if (n.isNotEmpty) artists.add(n);
            } else if (byArtist is List) {
              for (final a in byArtist) {
                final n = _cleanSpaces(
                  asNonEmptyString(asJsonMap(a)?['name']) ?? '',
                );
                if (n.isNotEmpty) artists.add(n);
              }
            }
            tracks.add(
              ExternalTrackInfo(
                title: trackName,
                artists: artists,
                duration: _parseIso8601Duration(
                  asNonEmptyString(tm['duration']),
                ),
              ),
            );
          }
          if (tracks.isNotEmpty) break;
        } catch (_) {}
      }
    }

    // 3. Fill missing title/cover from Open Graph meta tags.
    if (title == null || title.isEmpty) {
      final ogTitle = _ogTitleRegex.firstMatch(html)?.group(1);
      if (ogTitle != null) {
        title = _decodeHtmlEntities(ogTitle)
            .replaceAll(RegExp(r'\s+on Apple Music$', caseSensitive: false), '')
            .trim();
      }
    }
    if (coverUrl == null || coverUrl.isEmpty) {
      final ogImg = _ogImageRegex.firstMatch(html)?.group(1);
      if (ogImg != null) {
        coverUrl = _upgradeAppleArtworkUrl(_decodeHtmlEntities(ogImg));
      }
    }

    if (title == null || title.isEmpty) return null;

    return ExternalPlaylistInfo(
      provider: LinkSourceProvider.appleMusic,
      sourceUrl: sourceUrl,
      externalId: externalId,
      title: title,
      owner: (owner != null && owner.isNotEmpty) ? owner : null,
      coverUrl: coverUrl,
      tracks: tracks,
      totalTrackCount: tracks.length,
    );
  }

  static List<Map<String, dynamic>> _extractAppleServerSections(
    Object? decoded,
  ) {
    final sections = <Map<String, dynamic>>[];
    List<dynamic> rootEntries;
    if (decoded is List) {
      rootEntries = decoded;
    } else if (decoded is Map) {
      rootEntries = asJsonList(decoded['data']);
      if (rootEntries.isEmpty) {
        rootEntries = [decoded];
      }
    } else {
      return sections;
    }

    for (final entry in rootEntries) {
      final map = asJsonMap(entry);
      final innerData = asJsonMap(map?['data']) ?? map;
      for (final rawSec in asJsonList(innerData?['sections'])) {
        final sec = asJsonMap(rawSec);
        if (sec != null) sections.add(sec);
      }
    }
    return sections;
  }

  static String _extractAppleItemArtist(Map<String, dynamic> item) {
    final direct = _cleanSpaces(asNonEmptyString(item['artistName']) ?? '');
    if (direct.isNotEmpty) return direct;
    return _extractAppleSubtitleLinks(item);
  }

  static String _extractAppleSubtitleLinks(Map<String, dynamic> item) {
    final names = <String>[];
    for (final raw in asJsonList(item['subtitleLinks'])) {
      final t = _cleanSpaces(asNonEmptyString(asJsonMap(raw)?['title']) ?? '');
      if (t.isNotEmpty) names.add(t);
    }
    return names.join(', ');
  }

  static String? _extractAppleArtwork(
    Map<String, dynamic> item, {
    int size = 600,
  }) {
    final art = asJsonMap(item['artwork']);
    final dict = asJsonMap(art?['dictionary']);
    final template =
        asNonEmptyString(dict?['url']) ?? asNonEmptyString(art?['template']);
    return _upgradeAppleArtworkUrl(template, size: size);
  }

  static Duration _parseIso8601Duration(String? raw) {
    if (raw == null || raw.isEmpty) return Duration.zero;
    final m = RegExp(
      r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    if (m == null) return Duration.zero;
    final h = int.tryParse(m.group(1) ?? '') ?? 0;
    final min = int.tryParse(m.group(2) ?? '') ?? 0;
    final s = int.tryParse(m.group(3) ?? '') ?? 0;
    return Duration(hours: h, minutes: min, seconds: s);
  }

  // ---------------------------------------------------------------------------
  // Smart YouTube Music Matching
  // ---------------------------------------------------------------------------

  /// Matches an [ExternalTrackInfo] to the best YouTube Music [Track].
  Future<Track?> matchTrack(ExternalTrackInfo source) async {
    final adapter = searchAdapter;
    if (adapter == null) return null;

    final query = buildTrackSearchQuery(source);
    if (query.isEmpty) return null;

    Track? bestTrack;
    var bestScore = double.negativeInfinity;

    void considerResults(SearchResults results) {
      for (final candidate in _collectTrackCandidates(results)) {
        final score = scoreTrackMatch(source, candidate);
        if (score > bestScore) {
          bestScore = score;
          bestTrack = candidate;
        }
      }
    }

    try {
      final songResults = await adapter.search(
        query,
        filter: SearchFilter.songs,
      );
      considerResults(songResults);
    } catch (_) {}

    // If Songs search already found a confident match, skip the fallback query.
    if (bestTrack != null && bestScore >= 45) {
      return bestTrack;
    }

    try {
      final allResults = await adapter.search(query, filter: SearchFilter.all);
      considerResults(allResults);
    } catch (_) {}

    return bestScore >= 24 ? bestTrack : null;
  }

  /// Matches an [ExternalAlbumInfo] to a YouTube Music [FeedAlbum].
  Future<FeedAlbum?> matchAlbum(ExternalAlbumInfo source) async {
    final adapter = searchAdapter;
    if (adapter == null) return null;
    final query = _cleanSpaces('${source.title} ${source.artist}');
    if (query.isEmpty) return null;

    FeedAlbum? best;
    var bestScore = double.negativeInfinity;

    void consider(SearchResults results) {
      final items = <FeedItem>[
        if (results.topResult != null) results.topResult!,
        ...results.topResultSubItems,
        for (final shelf in results.shelves) ...shelf.items,
      ];
      for (final item in items.whereType<FeedAlbum>()) {
        var score =
            _textSimilarity(
              _normalizeForCompare(source.title),
              _normalizeForCompare(item.album.name),
            ) *
            60;
        if (source.artist.isNotEmpty) {
          final candArtist = item.artistName ?? item.subtitle ?? '';
          score +=
              _textSimilarity(
                _normalizeForCompare(source.artist),
                _normalizeForCompare(candArtist),
              ) *
              40;
        }
        if (score > bestScore) {
          bestScore = score;
          best = item;
        }
      }
    }

    try {
      consider(await adapter.search(query, filter: SearchFilter.albums));
    } catch (_) {}
    if (best != null && bestScore >= 45) return best;

    try {
      consider(await adapter.search(query, filter: SearchFilter.all));
    } catch (_) {}
    return bestScore >= 30 ? best : null;
  }

  /// Matches an [ExternalArtistInfo] to a YouTube Music [FeedArtist].
  Future<FeedArtist?> matchArtist(ExternalArtistInfo source) async {
    final adapter = searchAdapter;
    if (adapter == null) return null;
    final query = _cleanSpaces(source.name);
    if (query.isEmpty) return null;

    FeedArtist? best;
    var bestScore = double.negativeInfinity;

    try {
      final results = await adapter.search(query, filter: SearchFilter.artists);
      final items = <FeedItem>[
        if (results.topResult != null) results.topResult!,
        ...results.topResultSubItems,
        for (final shelf in results.shelves) ...shelf.items,
      ];
      final targetNorm = _normalizeForCompare(source.name);
      for (final item in items.whereType<FeedArtist>()) {
        final candNorm = _normalizeForCompare(item.name);
        var score = _textSimilarity(targetNorm, candNorm) * 100;
        if (candNorm == targetNorm) score += 20;
        if (score > bestScore) {
          bestScore = score;
          best = item;
        }
      }
    } catch (_) {}

    return bestScore >= 35 ? best : null;
  }

  /// Matches a list of playlist tracks with bounded concurrency, preserving
  /// original playlist order and supporting clean cancellation.
  Future<List<ExternalTrackMatchResult>> matchTracksBatch(
    List<ExternalTrackInfo> tracks, {
    int concurrency = 3,
    bool Function()? isCancelled,
    void Function(int processed, int matched)? onProgress,
  }) async {
    if (tracks.isEmpty) return const [];
    final results = List<ExternalTrackMatchResult?>.filled(tracks.length, null);
    final workerCount = math.min(math.max(1, concurrency), tracks.length);
    var nextIndex = 0;
    var processed = 0;
    var matched = 0;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() == true) return;
        final idx = nextIndex++;
        if (idx >= tracks.length) return;

        final source = tracks[idx];
        Track? found;
        try {
          found = await matchTrack(source);
        } catch (_) {
          found = null;
        }
        if (isCancelled?.call() == true) return;

        results[idx] = ExternalTrackMatchResult(
          source: source,
          matchedTrack: found,
        );
        processed++;
        if (found != null) matched++;
        onProgress?.call(processed, matched);
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));

    final out = <ExternalTrackMatchResult>[];
    for (var i = 0; i < tracks.length; i++) {
      out.add(results[i] ?? ExternalTrackMatchResult(source: tracks[i]));
    }
    return List<ExternalTrackMatchResult>.unmodifiable(out);
  }

  /// Builds a crisp search query string for [source].
  static String buildTrackSearchQuery(ExternalTrackInfo source) {
    final title = _stripEditionNoise(source.title);
    final artist = source.primaryArtist.isNotEmpty
        ? source.primaryArtist
        : (source.artists.isNotEmpty ? source.artists.first : '');
    return _cleanSpaces('$title $artist');
  }

  /// Deterministic relevance score comparing a Spotify/Apple track to a YTM
  /// search candidate. Exposed for unit testing.
  static double scoreTrackMatch(ExternalTrackInfo source, Track candidate) {
    final srcTitleRaw = source.title.toLowerCase();
    final candTitleRaw = candidate.title.toLowerCase();

    final srcTitle = _normalizeForCompare(_stripEditionNoise(source.title));
    final candTitle = _normalizeForCompare(_stripEditionNoise(candidate.title));
    if (srcTitle.isEmpty || candTitle.isEmpty) return -100;

    var score = 0.0;

    // 1. Title similarity (up to +58)
    if (srcTitle == candTitle) {
      score += 58;
    } else if (candTitle.contains(srcTitle) || srcTitle.contains(candTitle)) {
      score += 44;
    } else {
      score += _textSimilarity(srcTitle, candTitle) * 42;
    }

    // 2. Artist similarity (up to +36)
    final cleanedCandArtist = _normalizeForCompare(
      candidate.artistLabel
          .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
          .replaceAll(RegExp(r'VEVO$', caseSensitive: false), ''),
    );
    if (source.artists.isNotEmpty && cleanedCandArtist.isNotEmpty) {
      var bestArtistSim = 0.0;
      for (final a in source.artists) {
        final normA = _normalizeForCompare(a);
        if (normA.isEmpty) continue;
        if (cleanedCandArtist == normA ||
            cleanedCandArtist.contains(normA) ||
            normA.contains(cleanedCandArtist)) {
          bestArtistSim = 1.0;
          break;
        }
        final sim = _textSimilarity(normA, cleanedCandArtist);
        if (sim > bestArtistSim) bestArtistSim = sim;
      }
      score += bestArtistSim * 36;
      if (bestArtistSim < 0.2) {
        score -= 18;
      }
    }

    // 3. Duration proximity (up to +16, penalty if way off)
    if (source.duration > Duration.zero && candidate.duration > Duration.zero) {
      final diffSec = (source.duration - candidate.duration).inSeconds.abs();
      if (diffSec <= 3) {
        score += 16;
      } else if (diffSec <= 8) {
        score += 10;
      } else if (diffSec <= 15) {
        score += 4;
      } else if (diffSec > 90) {
        score -= 28;
      } else if (diffSec > 45) {
        score -= 16;
      }
    }

    // 4. Prefer official audio songs over music videos/UGC uploads
    if (!candidate.isVideo) {
      score += 8;
    }

    // 5. Variant guard: reject karaoke/cover/slowed/remix unless source asked for it
    for (final kw in _variantKeywords) {
      final srcHas = srcTitleRaw.contains(kw);
      final candHas = candTitleRaw.contains(kw);
      if (candHas && !srcHas) {
        score -= (kw == 'karaoke' || kw == 'cover' || kw == '8d') ? 45 : 30;
      } else if (srcHas && candHas) {
        score += 10;
      }
    }

    return score;
  }

  static List<Track> _collectTrackCandidates(SearchResults results) {
    final out = <Track>[];
    final seen = <String>{};
    void addItem(FeedItem item) {
      if (item is FeedTrack && seen.add(item.track.videoId)) {
        out.add(item.track);
      }
    }

    if (results.topResult != null) addItem(results.topResult!);
    for (final item in results.topResultSubItems) {
      addItem(item);
    }
    for (final shelf in results.shelves) {
      for (final item in shelf.items) {
        addItem(item);
      }
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // Text helpers
  // ---------------------------------------------------------------------------

  static String _cleanSpaces(String input) =>
      input.replaceAll('\u00A0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _stripEditionNoise(String title) {
    var s = _cleanSpaces(title);
    // Remove common remaster/deluxe/official suffixes that hurt exact search.
    s = s.replaceAll(
      RegExp(
        r'\s*[\(\[](?:official\s*(?:music\s*)?(?:video|audio|lyric\s*video)|'
        r'remaster(?:ed)?(?:\s*\d{4})?|'
        r'\d{4}\s*remaster(?:ed)?|'
        r'deluxe(?:\s*edition)?|'
        r'explicit|clean|radio\s*edit|'
        r'feat\.?[^\)\]]+|ft\.?[^\)\]]+)[\)\]]',
        caseSensitive: false,
      ),
      '',
    );
    s = s.replaceAll(
      RegExp(r'\s+-\s+(?:\d{4}\s+)?remaster(?:ed)?$', caseSensitive: false),
      '',
    );
    return _cleanSpaces(s);
  }

  static String _normalizeForCompare(String input) {
    final lower = _cleanSpaces(input).toLowerCase();
    // Keep all Unicode letters/digits (including Turkish, Cyrillic, CJK, etc.)
    // while stripping punctuation and collapsing whitespace.
    return lower
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static double _textSimilarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    if (a == b) return 1.0;
    final tokensA = a.split(' ').where((t) => t.isNotEmpty).toSet();
    final tokensB = b.split(' ').where((t) => t.isNotEmpty).toSet();
    if (tokensA.isEmpty || tokensB.isEmpty) return 0.0;
    final intersection = tokensA.intersection(tokensB).length;
    final union = tokensA.union(tokensB).length;
    if (union == 0) return 0.0;
    final jaccard = intersection / union;
    // Also check containment ratio for short titles inside longer ones.
    final minLen = math.min(tokensA.length, tokensB.length);
    final containment = minLen > 0 ? intersection / minLen : 0.0;
    return math.max(jaccard, containment * 0.85);
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
          final code = int.tryParse(m.group(1)!, radix: 16);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        })
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
          final code = int.tryParse(m.group(1)!);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        });
  }
}
