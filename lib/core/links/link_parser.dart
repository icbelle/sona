/// Pure URL parser and normalizer for YouTube, YouTube Music, Spotify, and Apple Music links.
///
/// Ownership: `lib/core/links/`. Zero Flutter or I/O imports.
library;

enum LinkSourceProvider { youtube, spotify, appleMusic }

enum ParsedLinkKind {
  track,
  album,
  artist,
  playlist,
  channel,
  browse,
  shortLink,
  unsupported,
}

final class ParsedLink {
  const ParsedLink({
    required this.kind,
    required this.rawInput,
    this.provider = LinkSourceProvider.youtube,
    this.normalizedUrl,
    this.videoId,
    this.playlistId,
    this.browseId,
    this.externalId,
    this.countryCode,
    this.startPosition,
    this.errorReason,
  });

  final ParsedLinkKind kind;
  final String rawInput;
  final LinkSourceProvider provider;
  final String? normalizedUrl;
  final String? videoId;
  final String? playlistId;
  final String? browseId;
  final String? externalId;
  final String? countryCode;
  final Duration? startPosition;
  final String? errorReason;

  bool get isSupported => kind != ParsedLinkKind.unsupported;
  bool get isExternal => provider != LinkSourceProvider.youtube;

  @override
  bool operator ==(Object other) {
    return other is ParsedLink &&
        other.kind == kind &&
        other.rawInput == rawInput &&
        other.provider == provider &&
        other.normalizedUrl == normalizedUrl &&
        other.videoId == videoId &&
        other.playlistId == playlistId &&
        other.browseId == browseId &&
        other.externalId == externalId &&
        other.countryCode == countryCode &&
        other.startPosition == startPosition &&
        other.errorReason == errorReason;
  }

  @override
  int get hashCode => Object.hash(
    kind,
    rawInput,
    provider,
    normalizedUrl,
    videoId,
    playlistId,
    browseId,
    externalId,
    countryCode,
    startPosition,
    errorReason,
  );
}

final class LinkParser {
  LinkParser._();

  static final RegExp _videoIdRegex = RegExp(r'^[A-Za-z0-9_-]{11}$');
  static final RegExp _playlistIdRegex = RegExp(r'^[A-Za-z0-9_-]{2,128}$');
  static final RegExp _browseIdRegex = RegExp(r'^[A-Za-z0-9_-]{2,128}$');
  static final RegExp _spotifyIdRegex = RegExp(r'^[A-Za-z0-9]{10,40}$');
  static final RegExp _spotifyLocaleSegment = RegExp(
    r'^intl-[a-z]{2}(?:-[a-z]{2})?$',
    caseSensitive: false,
  );
  static final RegExp _appleCountrySegment = RegExp(
    r'^[a-z]{2}$',
    caseSensitive: false,
  );
  static final RegExp _appleNumericIdRegex = RegExp(r'^\d{4,20}$');
  static final RegExp _applePlaylistIdRegex = RegExp(
    r'^pl\.[A-Za-z0-9._-]{4,80}$',
  );

  static const Set<String> _youtubeHosts = {
    'music.youtube.com',
    'www.youtube.com',
    'youtube.com',
    'm.youtube.com',
    'youtu.be',
  };

  static const Set<String> _spotifyHosts = {
    'open.spotify.com',
    'play.spotify.com',
    'www.spotify.com',
    'spotify.com',
  };

  static const Set<String> _spotifyShortHosts = {
    'spotify.link',
    'spoti.fi',
    'spotify.app.link',
  };

  static const Set<String> _appleMusicHosts = {
    'music.apple.com',
    'itunes.apple.com',
    'geo.music.apple.com',
    'geo.itunes.apple.com',
    'embed.music.apple.com',
  };

  static const Set<String> _appleShortHosts = {'apple.co'};

  static const Set<String> _allKnownHosts = {
    ..._youtubeHosts,
    ..._spotifyHosts,
    ..._spotifyShortHosts,
    ..._appleMusicHosts,
    ..._appleShortHosts,
  };

  /// Fast check used by the search bar to avoid firing autocomplete requests
  /// when the user pastes a URL or `spotify:` URI.
  static bool looksLikeSupportedLink(String rawInput) {
    final trimmed = rawInput.trim().toLowerCase();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('spotify:')) {
      return true;
    }
    return _allKnownHosts.any((h) => trimmed == h || trimmed.startsWith('$h/'));
  }

  /// Parses YouTube / YouTube Music, Spotify, and Apple Music URLs, `spotify:`
  /// URIs, or bare 11-char YouTube `videoId`s.
  static ParsedLink parse(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'URL or videoId cannot be empty.',
      );
    }

    // Spotify URI format: spotify:track:<id>, spotify:album:<id>,
    // spotify:artist:<id>, spotify:playlist:<id>, spotify:user:<user>:playlist:<id>
    if (trimmed.toLowerCase().startsWith('spotify:')) {
      return _parseSpotifyUri(rawInput, trimmed);
    }

    // Convenience fallback: bare 11-character YouTube videoId.
    if (_videoIdRegex.hasMatch(trimmed) && !trimmed.contains('/')) {
      return ParsedLink(
        kind: ParsedLinkKind.track,
        rawInput: rawInput,
        provider: LinkSourceProvider.youtube,
        videoId: trimmed,
        normalizedUrl: 'https://music.youtube.com/watch?v=$trimmed',
      );
    }

    var candidate = trimmed;
    if (!candidate.contains('://')) {
      final lower = candidate.toLowerCase();
      final startsWithKnownHost = _allKnownHosts.any(
        (h) => lower == h || lower.startsWith('$h/'),
      );
      if (startsWithKnownHost) {
        candidate = 'https://$candidate';
      }
    }

    final uri = Uri.tryParse(candidate);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Not a valid URL or 11-character YouTube videoId.',
      );
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Unsupported URL scheme: ${uri.scheme}',
      );
    }

    final host = uri.host.toLowerCase();
    if (_spotifyShortHosts.contains(host)) {
      return _parseShortLink(rawInput, uri, LinkSourceProvider.spotify);
    }
    if (_spotifyHosts.contains(host)) {
      return _parseSpotifyUrl(rawInput, uri);
    }
    if (_appleShortHosts.contains(host)) {
      return _parseShortLink(rawInput, uri, LinkSourceProvider.appleMusic);
    }
    if (_appleMusicHosts.contains(host)) {
      return _parseAppleMusicUrl(rawInput, uri);
    }
    if (!_youtubeHosts.contains(host)) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Unsupported host: $host',
      );
    }

    return _parseYouTubeUrl(rawInput, uri, host);
  }

  static ParsedLink _parseShortLink(
    String rawInput,
    Uri uri,
    LinkSourceProvider provider,
  ) {
    final segments = uri.pathSegments
        .where((s) => s.trim().isNotEmpty)
        .toList();
    if (segments.isEmpty) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        provider: provider,
        errorReason: 'Short link is missing its target path.',
      );
    }
    final normalized = uri.replace(scheme: 'https').toString();
    return ParsedLink(
      kind: ParsedLinkKind.shortLink,
      rawInput: rawInput,
      provider: provider,
      normalizedUrl: normalized,
      externalId: segments.join('/'),
    );
  }

  static ParsedLink _parseSpotifyUri(String rawInput, String trimmed) {
    final parts = trimmed.split(':').where((s) => s.isNotEmpty).toList();
    // spotify:<type>:<id> or spotify:user:<user>:playlist:<id>
    String? type;
    String? id;
    if (parts.length == 3) {
      type = parts[1].toLowerCase();
      id = parts[2];
    } else if (parts.length == 5 &&
        parts[1].toLowerCase() == 'user' &&
        parts[3].toLowerCase() == 'playlist') {
      type = 'playlist';
      id = parts[4];
    }
    if (type == null || id == null || !_spotifyIdRegex.hasMatch(id)) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        provider: LinkSourceProvider.spotify,
        errorReason: 'Invalid Spotify URI.',
      );
    }
    return _buildSpotifyParsed(rawInput, type, id);
  }

  static ParsedLink _parseSpotifyUrl(String rawInput, Uri uri) {
    final segments = uri.pathSegments
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    var idx = 0;
    while (idx < segments.length) {
      final seg = segments[idx].toLowerCase();
      if (_spotifyLocaleSegment.hasMatch(seg) || seg == 'embed') {
        idx++;
        continue;
      }
      break;
    }

    // Legacy user playlist URL: /user/<username>/playlist/<id>
    if (idx + 3 < segments.length &&
        segments[idx].toLowerCase() == 'user' &&
        segments[idx + 2].toLowerCase() == 'playlist') {
      final id = segments[idx + 3];
      if (_spotifyIdRegex.hasMatch(id)) {
        return _buildSpotifyParsed(rawInput, 'playlist', id);
      }
    }

    if (idx + 1 < segments.length) {
      final type = segments[idx].toLowerCase();
      final id = segments[idx + 1];
      if (_spotifyIdRegex.hasMatch(id)) {
        return _buildSpotifyParsed(rawInput, type, id);
      }
    }

    return ParsedLink(
      kind: ParsedLinkKind.unsupported,
      rawInput: rawInput,
      provider: LinkSourceProvider.spotify,
      errorReason: 'Unsupported Spotify URL path: ${uri.path}',
    );
  }

  static ParsedLink _buildSpotifyParsed(
    String rawInput,
    String type,
    String id,
  ) {
    final kind = switch (type) {
      'track' => ParsedLinkKind.track,
      'album' => ParsedLinkKind.album,
      'artist' => ParsedLinkKind.artist,
      'playlist' => ParsedLinkKind.playlist,
      _ => ParsedLinkKind.unsupported,
    };
    if (kind == ParsedLinkKind.unsupported) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        provider: LinkSourceProvider.spotify,
        errorReason: 'Unsupported Spotify resource type: $type',
      );
    }
    return ParsedLink(
      kind: kind,
      rawInput: rawInput,
      provider: LinkSourceProvider.spotify,
      externalId: id,
      playlistId: kind == ParsedLinkKind.playlist ? id : null,
      normalizedUrl: 'https://open.spotify.com/$type/$id',
    );
  }

  static ParsedLink _parseAppleMusicUrl(String rawInput, Uri uri) {
    final segments = uri.pathSegments
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (segments.isEmpty) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        provider: LinkSourceProvider.appleMusic,
        errorReason: 'Unsupported Apple Music URL path.',
      );
    }

    var idx = 0;
    String countryCode = 'us';
    if (_appleCountrySegment.hasMatch(segments.first)) {
      countryCode = segments.first.toLowerCase();
      idx = 1;
    }

    if (idx >= segments.length) {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        provider: LinkSourceProvider.appleMusic,
        errorReason: 'Unsupported Apple Music URL path.',
      );
    }

    final section = segments[idx].toLowerCase();
    if (section == 'library') {
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        provider: LinkSourceProvider.appleMusic,
        errorReason: 'Private Apple Music library links cannot be opened. Share a public link instead.',
      );
    }

    final remaining = segments.sublist(idx + 1);
    final rawLast = remaining.isNotEmpty ? remaining.last : '';
    // Classic iTunes URLs may prefix numeric IDs with `id` (e.g. `id1440857781`).
    final normalizedNumericLast =
        rawLast.toLowerCase().startsWith('id') &&
            _appleNumericIdRegex.hasMatch(rawLast.substring(2))
        ? rawLast.substring(2)
        : rawLast;
    final cleanWebUri = uri.replace(
      scheme: 'https',
      host: 'music.apple.com',
      fragment: '',
    );

    if (section == 'album') {
      final trackParam = uri.queryParameters['i']?.trim() ?? '';
      if (_appleNumericIdRegex.hasMatch(trackParam)) {
        return ParsedLink(
          kind: ParsedLinkKind.track,
          rawInput: rawInput,
          provider: LinkSourceProvider.appleMusic,
          externalId: trackParam,
          countryCode: countryCode,
          normalizedUrl: cleanWebUri.toString(),
        );
      }
      if (_appleNumericIdRegex.hasMatch(normalizedNumericLast)) {
        return ParsedLink(
          kind: ParsedLinkKind.album,
          rawInput: rawInput,
          provider: LinkSourceProvider.appleMusic,
          externalId: normalizedNumericLast,
          countryCode: countryCode,
          normalizedUrl: cleanWebUri.toString(),
        );
      }
    }

    if (section == 'song' || section == 'music-video') {
      if (_appleNumericIdRegex.hasMatch(normalizedNumericLast)) {
        return ParsedLink(
          kind: ParsedLinkKind.track,
          rawInput: rawInput,
          provider: LinkSourceProvider.appleMusic,
          externalId: normalizedNumericLast,
          countryCode: countryCode,
          normalizedUrl: cleanWebUri.toString(),
        );
      }
    }

    if (section == 'artist') {
      if (_appleNumericIdRegex.hasMatch(normalizedNumericLast)) {
        return ParsedLink(
          kind: ParsedLinkKind.artist,
          rawInput: rawInput,
          provider: LinkSourceProvider.appleMusic,
          externalId: normalizedNumericLast,
          countryCode: countryCode,
          normalizedUrl: cleanWebUri.toString(),
        );
      }
    }

    if (section == 'playlist') {
      if (_applePlaylistIdRegex.hasMatch(rawLast)) {
        return ParsedLink(
          kind: ParsedLinkKind.playlist,
          rawInput: rawInput,
          provider: LinkSourceProvider.appleMusic,
          externalId: rawLast,
          playlistId: rawLast,
          countryCode: countryCode,
          normalizedUrl: cleanWebUri.toString(),
        );
      }
    }

    return ParsedLink(
      kind: ParsedLinkKind.unsupported,
      rawInput: rawInput,
      provider: LinkSourceProvider.appleMusic,
      errorReason: 'Unsupported Apple Music URL path: ${uri.path}',
    );
  }

  static ParsedLink _parseYouTubeUrl(String rawInput, Uri uri, String host) {
    final segments = uri.pathSegments
        .where((s) => s.trim().isNotEmpty)
        .toList();
    final startPos = _parseTimestampParam(
      uri.queryParameters['t'] ?? uri.queryParameters['start'],
    );
    final rawList = uri.queryParameters['list']?.trim();
    final validList = (rawList != null && _playlistIdRegex.hasMatch(rawList))
        ? rawList
        : null;

    // 1. Short links: youtu.be/<id>
    if (host == 'youtu.be') {
      final id = segments.isNotEmpty ? segments.first.trim() : '';
      if (_videoIdRegex.hasMatch(id)) {
        return ParsedLink(
          kind: ParsedLinkKind.track,
          rawInput: rawInput,
          videoId: id,
          playlistId: validList,
          startPosition: startPos,
          normalizedUrl: _canonicalWatchUrl(
            id,
            listId: validList,
            start: startPos,
          ),
        );
      }
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Missing or invalid videoId in youtu.be link.',
      );
    }

    // 2. /watch?v=<id>
    if (segments.isNotEmpty && segments.first == 'watch') {
      final rawV = uri.queryParameters['v']?.trim() ?? '';
      if (_videoIdRegex.hasMatch(rawV)) {
        return ParsedLink(
          kind: ParsedLinkKind.track,
          rawInput: rawInput,
          videoId: rawV,
          playlistId: validList,
          startPosition: startPos,
          normalizedUrl: _canonicalWatchUrl(
            rawV,
            listId: validList,
            start: startPos,
          ),
        );
      }
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Missing or invalid v= videoId in watch URL.',
      );
    }

    // 3. /shorts/<id>, /live/<id>, /embed/<id>
    if (segments.length >= 2 &&
        (segments.first == 'shorts' ||
            segments.first == 'live' ||
            segments.first == 'embed')) {
      final id = segments[1].trim();
      if (_videoIdRegex.hasMatch(id)) {
        return ParsedLink(
          kind: ParsedLinkKind.track,
          rawInput: rawInput,
          videoId: id,
          playlistId: validList,
          startPosition: startPos,
          normalizedUrl: _canonicalWatchUrl(
            id,
            listId: validList,
            start: startPos,
          ),
        );
      }
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Invalid ${segments.first} videoId.',
      );
    }

    // 4. /playlist?list=<id>
    if (segments.isNotEmpty && segments.first == 'playlist') {
      if (validList != null) {
        return ParsedLink(
          kind: ParsedLinkKind.playlist,
          rawInput: rawInput,
          playlistId: validList,
          normalizedUrl: 'https://music.youtube.com/playlist?list=$validList',
        );
      }
      return ParsedLink(
        kind: ParsedLinkKind.unsupported,
        rawInput: rawInput,
        errorReason: 'Missing or invalid list= playlistId.',
      );
    }

    // 5. /channel/<id>
    if (segments.length >= 2 && segments.first == 'channel') {
      final channelId = segments[1].trim();
      if (_browseIdRegex.hasMatch(channelId)) {
        return ParsedLink(
          kind: ParsedLinkKind.channel,
          rawInput: rawInput,
          browseId: channelId,
          normalizedUrl: 'https://music.youtube.com/channel/$channelId',
        );
      }
    }

    // 6. /browse/<id>
    if (segments.length >= 2 && segments.first == 'browse') {
      final browseId = segments[1].trim();
      if (_browseIdRegex.hasMatch(browseId)) {
        return ParsedLink(
          kind: ParsedLinkKind.browse,
          rawInput: rawInput,
          browseId: browseId,
          normalizedUrl: 'https://music.youtube.com/browse/$browseId',
        );
      }
    }

    return ParsedLink(
      kind: ParsedLinkKind.unsupported,
      rawInput: rawInput,
      errorReason: 'Unsupported YouTube path: ${uri.path}',
    );
  }

  static Duration? _parseTimestampParam(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) return null;

    final plainSeconds = int.tryParse(trimmed);
    if (plainSeconds != null) {
      return plainSeconds > 0 ? Duration(seconds: plainSeconds) : Duration.zero;
    }

    final compound = RegExp(r'^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s?)?$');
    final match = compound.firstMatch(trimmed);
    if (match == null) {
      return null;
    }
    final h = int.tryParse(match.group(1) ?? '') ?? 0;
    final m = int.tryParse(match.group(2) ?? '') ?? 0;
    final s = int.tryParse(match.group(3) ?? '') ?? 0;
    if (match.group(1) == null &&
        match.group(2) == null &&
        match.group(3) == null) {
      return null;
    }
    return Duration(hours: h, minutes: m, seconds: s);
  }

  static String _canonicalWatchUrl(
    String videoId, {
    String? listId,
    Duration? start,
  }) {
    final params = <String, String>{
      'v': videoId,
      if (listId != null && listId.isNotEmpty) 'list': listId,
      if (start != null && start.inSeconds > 0) 't': '${start.inSeconds}',
    };
    return Uri(
      scheme: 'https',
      host: 'music.youtube.com',
      path: '/watch',
      queryParameters: params,
    ).toString();
  }
}
