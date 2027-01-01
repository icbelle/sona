/// Shared defensive JSON navigation and continuation helpers reused across InnerTube adapters.
///
/// Ownership: `lib/core/innertube/`. Pure Dart; confines raw InnerTube JSON key access inside `core/innertube/`.
library;

import 'package:ytmusic_client/core/innertube/home_adapter.dart';
import 'package:ytmusic_client/core/innertube/innertube_client.dart';
import 'package:ytmusic_client/core/innertube/models/models.dart';
import 'package:ytmusic_client/core/innertube/radio_adapter.dart';

final class BrowseAdapter {
  const BrowseAdapter(this._client);

  static const String exploreBrowseId = 'FEmusic_explore';
  static const String libraryLandingBrowseId = 'FEmusic_library_landing';
  static const String likedPlaylistsBrowseId = 'FEmusic_liked_playlists';
  static const String likedAlbumsBrowseId = 'FEmusic_liked_albums';
  static const String libraryArtistsBrowseId =
      'FEmusic_library_corpus_track_artists';
  static const String subscribedArtistsBrowseId =
      'FEmusic_library_corpus_artists';
  static const String librarySongsBrowseId = 'FEmusic_liked_videos';

  final InnerTubeClient _client;

  Future<HomeFeed> fetchExplore() async {
    final json = await _client.post('browse', {'browseId': exploreBrowseId});
    return HomeAdapter.parseHomeResponse(json);
  }

  Future<HomeFeed> fetchLibraryLanding() async {
    final json = await _client.post('browse', {
      'browseId': libraryLandingBrowseId,
    });
    return HomeAdapter.parseHomeResponse(json);
  }

  Future<HomeFeed> fetchListeningHistory({String? continuation}) async {
    final json = continuation == null
        ? await _client.post('browse', {'browseId': 'FEmusic_history'})
        : await _client.post(
            'browse',
            {'continuation': continuation},
            queryParams: {
              'ctoken': continuation,
              'continuation': continuation,
              'type': 'next',
            },
          );
    return HomeAdapter.parseHistoryResponse(json);
  }

  /// Fetches the "Related" (`RELATED`, `MPTR...`) shelves for a playing track.
  Future<HomeFeed> fetchRelated(String relatedBrowseId) async {
    final cleanId = relatedBrowseId.trim();
    if (cleanId.isEmpty) {
      return const HomeFeed(rows: []);
    }
    final json = await _client.post('browse', {'browseId': cleanId});
    return HomeAdapter.parseHomeResponse(json);
  }

  Future<HomeFeed> fetchContinuation(String continuation) async {
    final json = await _client.post(
      'browse',
      {'continuation': continuation},
      queryParams: {
        'ctoken': continuation,
        'continuation': continuation,
        'type': 'next',
      },
    );
    return HomeAdapter.parseHomeResponse(json);
  }

  /// Fetches the signed-in user's saved & created playlists (`FEmusic_liked_playlists`).
  Future<List<LibraryPlaylist>> fetchLibraryPlaylists() async {
    final json = await _client.post('browse', {
      'browseId': likedPlaylistsBrowseId,
    });
    final parsed = parseLibraryPlaylistsResponse(json);
    if (parsed.isNotEmpty) {
      return parsed;
    }
    final landingJson = await _client.post('browse', {
      'browseId': libraryLandingBrowseId,
    });
    return parseLibraryPlaylistsResponse(landingJson);
  }

  /// Fetches saved albums (`FEmusic_liked_albums`) or continuation page.
  Future<LibrarySectionPage<LibraryAlbum>> fetchLibraryAlbums({
    String? continuation,
  }) async {
    final json = continuation != null && continuation.isNotEmpty
        ? await _client.post(
            'browse',
            {'continuation': continuation},
            queryParams: {
              'ctoken': continuation,
              'continuation': continuation,
              'type': 'next',
            },
          )
        : await _client.post('browse', {'browseId': likedAlbumsBrowseId});
    return parseLibraryAlbumsResponse(json);
  }

  /// Fetches followed (`subscribed == true`) or library track artists.
  Future<LibrarySectionPage<LibraryArtist>> fetchLibraryArtists({
    bool subscribedOnly = false,
    String? continuation,
  }) async {
    final json = continuation != null && continuation.isNotEmpty
        ? await _client.post(
            'browse',
            {'continuation': continuation},
            queryParams: {
              'ctoken': continuation,
              'continuation': continuation,
              'type': 'next',
            },
          )
        : await _client.post('browse', {
            'browseId': subscribedOnly
                ? subscribedArtistsBrowseId
                : libraryArtistsBrowseId,
          });
    return parseLibraryArtistsResponse(json, defaultFollowed: subscribedOnly);
  }

  /// Fetches saved library songs (`FEmusic_liked_videos`) or continuation page.
  Future<LibrarySectionPage<LibrarySong>> fetchLibrarySongs({
    String? continuation,
  }) async {
    final json = continuation != null && continuation.isNotEmpty
        ? await _client.post(
            'browse',
            {'continuation': continuation},
            queryParams: {
              'ctoken': continuation,
              'continuation': continuation,
              'type': 'next',
            },
          )
        : await _client.post('browse', {'browseId': librarySongsBrowseId});
    return parseLibrarySongsResponse(json);
  }

  /// Sends a YouTube Music `feedback` token (e.g., Remove from library).
  Future<bool> sendFeedbackToken(String feedbackToken) async {
    final clean = feedbackToken.trim();
    if (clean.isEmpty) return false;
    final json = await _client.post('feedback', {
      'feedbackTokens': [clean],
    });
    return json['error'] == null;
  }

  /// Creates a new YouTube Music playlist via InnerTube `playlist/create`.
  Future<String> createPlaylist({
    required String title,
    String description = '',
    String privacyStatus = 'PRIVATE',
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const FormatException('Playlist title cannot be empty.');
    }
    final normalizedPrivacy = switch (privacyStatus.trim().toUpperCase()) {
      'PUBLIC' => 'PUBLIC',
      'UNLISTED' => 'UNLISTED',
      _ => 'PRIVATE',
    };
    final json = await _client.post('playlist/create', {
      'title': cleanTitle,
      'description': description.trim(),
      'privacyStatus': normalizedPrivacy,
    });
    final playlistId = asNonEmptyString(json['playlistId']);
    if (playlistId == null ||
        json['error'] != null ||
        (json['status'] != null && json['status'] != 'STATUS_SUCCEEDED')) {
      throw const InnerTubeShapeException(
        'playlist/create succeeded without returning playlistId.',
      );
    }
    return playlistId;
  }

  /// Applies a YouTube Music rating (`like/like`, `like/dislike`, or `like/removelike`).
  Future<void> setTrackRating(String videoId, TrackRating rating) async {
    final cleanId = videoId.trim();
    if (cleanId.isEmpty) {
      throw const FormatException('videoId cannot be empty.');
    }
    final endpoint = switch (rating) {
      TrackRating.liked => 'like/like',
      TrackRating.disliked => 'like/dislike',
      TrackRating.none => 'like/removelike',
    };
    final result = await _client.post(endpoint, {
      'target': {'videoId': cleanId},
    });
    if (result['error'] != null ||
        (result['status'] != null && result['status'] != 'STATUS_SUCCEEDED')) {
      throw const FormatException('Rating denied');
    }
  }

  /// Appends a track to a user playlist via InnerTube `browse/edit_playlist`.
  Future<void> addTrackToPlaylist({
    required String playlistId,
    required String videoId,
  }) async {
    final cleanPlaylist = playlistId.trim().startsWith('VL')
        ? playlistId.trim().substring(2)
        : playlistId.trim();
    final cleanVideo = videoId.trim();
    if (cleanPlaylist.isEmpty || cleanVideo.isEmpty) {
      throw const FormatException('playlistId and videoId cannot be empty.');
    }
    final result = await _client.post('browse/edit_playlist', {
      'playlistId': cleanPlaylist,
      'actions': [
        {'addedVideoId': cleanVideo, 'action': 'ACTION_ADD_VIDEO'},
      ],
    });
    final changes = result['playlistEditResults'];
    if (result['error'] != null ||
        (result['status'] != 'STATUS_SUCCEEDED' &&
            (result['status'] != null ||
                changes is! List ||
                !changes.any(
                  (e) =>
                      e is Map && e['playlistEditVideoAddedResultData'] != null,
                )))) {
      final status = asNonEmptyString(result['status']);
      final reason =
          status != null && RegExp(r'^STATUS_[A-Z_]{1,48}$').hasMatch(status)
          ? status
          : 'unconfirmed';
      throw InnerTubeShapeException('Playlist edit denied ($reason).');
    }
  }

  /// Appends multiple tracks to a user playlist in batched `browse/edit_playlist`
  /// requests (chunks of 25), falling back to individual additions if a chunk fails
  /// so one restricted/unavailable video never aborts the rest of the batch.
  Future<int> addTracksToPlaylist({
    required String playlistId,
    required List<String> videoIds,
    int chunkSize = 25,
  }) async {
    final cleanPlaylist = playlistId.trim().startsWith('VL')
        ? playlistId.trim().substring(2)
        : playlistId.trim();
    if (cleanPlaylist.isEmpty) {
      throw const FormatException('playlistId cannot be empty.');
    }
    final cleanIds = videoIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    if (cleanIds.isEmpty) return 0;

    final step = chunkSize.clamp(1, 50);
    var added = 0;
    for (var start = 0; start < cleanIds.length; start += step) {
      final end = (start + step < cleanIds.length)
          ? start + step
          : cleanIds.length;
      final chunk = cleanIds.sublist(start, end);
      try {
        final result = await _client.post('browse/edit_playlist', {
          'playlistId': cleanPlaylist,
          'actions': [
            for (final id in chunk)
              {'addedVideoId': id, 'action': 'ACTION_ADD_VIDEO'},
          ],
        });
        final changes = result['playlistEditResults'];
        final addedEntries = changes is List
            ? changes
                  .where(
                    (e) =>
                        e is Map &&
                        e['playlistEditVideoAddedResultData'] != null,
                  )
                  .length
            : 0;
        final ok =
            result['error'] == null &&
            (result['status'] == 'STATUS_SUCCEEDED' ||
                (result['status'] == null && addedEntries > 0));
        if (ok) {
          added += addedEntries > 0 ? addedEntries : chunk.length;
          continue;
        }
      } catch (_) {
        // Fall through to individual retries for this chunk.
      }

      for (final id in chunk) {
        try {
          await addTrackToPlaylist(playlistId: cleanPlaylist, videoId: id);
          added++;
        } catch (_) {
          // Skip a single restricted/duplicate video without failing the import.
        }
      }
    }
    return added;
  }

  static const Set<String> _editablePlaylistIconTypes = {
    'PLAYLIST_EDIT',
    'DELETE',
    'DELETE_OUTLINE',
    'DELETE_SWEEP',
    'TRASH',
    'PLAYLIST_DELETE',
    'EDIT',
    'EDIT_OUTLINE',
    'CREATE',
    'PENCIL',
  };

  static bool? _explicitEditability(Map<dynamic, dynamic> node) {
    for (final key in const [
      'isEditable',
      'canEdit',
      'isEditablePlaylist',
      'isOwned',
      'isOwner',
    ]) {
      final value = node[key];
      if (value is bool) return value;
    }
    return null;
  }

  static bool _nodeIndicatesEditablePlaylist(Object? node) {
    if (node is Map) {
      final explicit = _explicitEditability(node);
      if (explicit != null) return explicit;
      if (node.containsKey('playlistEditorEndpoint') ||
          node.containsKey('deletePlaylistServiceEndpoint') ||
          node.containsKey('editPlaylistEndpoint') ||
          node.containsKey('musicPlaylistEditHeaderRenderer') ||
          node.containsKey('musicEditablePlaylistDetailHeaderRenderer')) {
        return true;
      }
      final iconType = asNonEmptyString(node['iconType']);
      if (iconType != null && _editablePlaylistIconTypes.contains(iconType)) {
        return true;
      }
      for (final value in node.values) {
        if (_nodeIndicatesEditablePlaylist(value)) return true;
      }
      return false;
    }
    if (node is List) {
      for (final item in node) {
        if (_nodeIndicatesEditablePlaylist(item)) return true;
      }
    }
    return false;
  }

  static bool _hasDeleteConfirmationPayload(Object? node) {
    if (node is Map) {
      if (node.containsKey('removeFromGuideSectionAction') ||
          node.containsKey('deletePlaylistAction') ||
          node.containsKey('showToastCommand')) {
        return true;
      }
      final notifText = asJsonMap(node['notificationTextRenderer']);
      if (notifText != null &&
          notifText['successResponseText'] != null &&
          notifText['failureResponseText'] == null) {
        return true;
      }
      final notifAction = asJsonMap(node['notificationActionRenderer']);
      if (notifAction != null &&
          notifAction['responseText'] != null &&
          notifAction['failureResponseText'] == null) {
        return true;
      }
      final browseEp = asJsonMap(node['browseEndpoint']);
      final redirectBrowseId = asNonEmptyString(browseEp?['browseId']);
      if (redirectBrowseId == likedPlaylistsBrowseId ||
          redirectBrowseId == libraryLandingBrowseId) {
        return true;
      }
      for (final value in node.values) {
        if (_hasDeleteConfirmationPayload(value)) return true;
      }
      return false;
    }
    if (node is List) {
      for (final item in node) {
        if (_hasDeleteConfirmationPayload(item)) return true;
      }
    }
    return false;
  }

  static bool _hasFailureResponseText(Object? node) {
    if (node is Map) {
      if (node['failureResponseText'] != null) return true;
      for (final value in node.values) {
        if (_hasFailureResponseText(value)) return true;
      }
      return false;
    }
    if (node is List) {
      for (final item in node) {
        if (_hasFailureResponseText(item)) return true;
      }
    }
    return false;
  }

  Future<bool> deletePlaylist(String id) async {
    final trimmed = id.trim();
    final cleanId = trimmed.startsWith('VL') ? trimmed.substring(2) : trimmed;
    if (cleanId.isEmpty) return false;
    final result = await _client.post('playlist/delete', {
      'playlistId': cleanId,
    });
    if (result['error'] != null ||
        result['errors'] != null ||
        (result['playlistId'] != null && result['playlistId'] != cleanId) ||
        _hasFailureResponseText(result)) {
      return false;
    }
    if (result['status'] != null) return result['status'] == 'STATUS_SUCCEEDED';
    // WEB_REMIX delete responses may carry toast/notification actions,
    // guide-removal actions, or a redirect command back to Library/Playlists.
    if (_hasDeleteConfirmationPayload(result['actions']) ||
        _hasDeleteConfirmationPayload(result['command']) ||
        _hasDeleteConfirmationPayload(result['onResponseReceivedActions'])) {
      return true;
    }
    // A successful delete may return only responseContext. Verify against a
    // complete library response. A partial page or malformed body is inconclusive.
    if (result.isNotEmpty &&
        result['responseContext'] is! Map &&
        result['actions'] is! List &&
        result['command'] is! Map &&
        result['onResponseReceivedActions'] is! List) {
      return false;
    }
    final check = await _client.post('browse', {
      'browseId': likedPlaylistsBrowseId,
    });
    if (check['contents'] is! Map ||
        check['error'] != null ||
        check['errors'] != null) {
      return false;
    }
    bool hasKey(Object? value, String key) => value is Map
        ? value.containsKey(key) || value.values.any((v) => hasKey(v, key))
        : value is List && value.any((v) => hasKey(v, key));
    // Reject only actual pagination continuations; ignore reloadContinuationData.
    if (hasKey(check, 'continuationItemRenderer') ||
        hasKey(check, 'nextContinuationData')) {
      return false;
    }
    bool mentionsPlaylist(Object? value) => value is Map
        ? value.values.any(mentionsPlaylist)
        : value is List
        ? value.any(mentionsPlaylist)
        : value == cleanId || value == 'VL$cleanId';
    if (mentionsPlaylist(check['contents'])) return false;
    final playlists = parseLibraryPlaylistsResponse(check);
    return (playlists.isNotEmpty ||
            hasKey(check, 'musicNoResultsRenderer') ||
            hasKey(check, 'gridRenderer')) &&
        playlists.every((p) => p.playlistId != cleanId);
  }

  static String? _normalizePrivacyStatus(Object? raw) {
    if (raw is! String) return null;
    return switch (raw.trim().toUpperCase()) {
      'PUBLIC' => 'PUBLIC',
      'UNLISTED' => 'UNLISTED',
      'PRIVATE' => 'PRIVATE',
      _ => null,
    };
  }

  Future<bool> updatePlaylist(
    String id,
    String title,
    String? description, {
    String? privacyStatus,
  }) async {
    if (id.isEmpty || title.trim().isEmpty) return false;
    final normalizedPrivacy = _normalizePrivacyStatus(privacyStatus);
    final result = await _client.post('browse/edit_playlist', {
      'playlistId': id,
      'actions': [
        {'action': 'ACTION_SET_PLAYLIST_NAME', 'playlistName': title.trim()},
        if (description != null)
          {
            'action': 'ACTION_SET_PLAYLIST_DESCRIPTION',
            'playlistDescription': description.trim(),
          },
        if (normalizedPrivacy != null)
          {
            'action': 'ACTION_SET_PLAYLIST_PRIVACY',
            'playlistPrivacy': normalizedPrivacy,
          },
      ],
    });
    return result['error'] == null && result['status'] == 'STATUS_SUCCEEDED';
  }

  Future<bool> removeTrackFromPlaylist(String id, Track track) async {
    final setId = track.setVideoId;
    if (setId == null || setId.isEmpty) return false;
    final result = await _client.post('browse/edit_playlist', {
      'playlistId': id,
      'actions': [
        {
          'action': 'ACTION_REMOVE_VIDEO',
          'removedVideoId': track.videoId,
          'setVideoId': setId,
        },
      ],
    });
    return result['error'] == null && result['status'] == 'STATUS_SUCCEEDED';
  }

  /// Reorders a track inside a user-owned YouTube Music playlist via
  /// `browse/edit_playlist` (`ACTION_MOVE_VIDEO_AFTER`).
  ///
  /// Pass `movedSetVideoIdPredecessor == null` to move the item to index 0.
  Future<bool> moveTrackInPlaylist({
    required String playlistId,
    required String setVideoId,
    String? movedSetVideoIdPredecessor,
  }) async {
    final cleanPlaylist = playlistId.trim().startsWith('VL')
        ? playlistId.trim().substring(2)
        : playlistId.trim();
    final cleanSetId = setVideoId.trim();
    if (cleanPlaylist.isEmpty || cleanSetId.isEmpty) return false;
    final predecessor = movedSetVideoIdPredecessor?.trim();
    final action = <String, dynamic>{
      'action': 'ACTION_MOVE_VIDEO_AFTER',
      'setVideoId': cleanSetId,
      if (predecessor != null && predecessor.isNotEmpty)
        'movedSetVideoIdPredecessor': predecessor,
    };
    final result = await _client.post('browse/edit_playlist', {
      'playlistId': cleanPlaylist,
      'actions': [action],
    });
    return result['error'] == null && result['status'] == 'STATUS_SUCCEEDED';
  }

  /// Normalizes YouTube Music artist channel IDs (`MPLAUC...` -> `UC...`).
  static String normalizeArtistChannelId(String? rawId) {
    final clean = (rawId ?? '').trim();
    if (clean.startsWith('MPLAUC')) {
      return clean.substring(4);
    }
    return clean;
  }

  /// Interprets a `subscription/subscribe` or `subscription/unsubscribe` response
  /// from YouTube Music (`WEB_REMIX`) or YouTube (`WEB`).
  ///
  /// Returns `true` on explicit confirmation, `false` on explicit rejection,
  /// or `null` when the payload is indeterminate (e.g. an empty `{}` body) and
  /// requires a follow-up `fetchArtistPage` check. Throws [InnerTubeAuthException]
  /// when YouTube returns a blocking sign-in or YouTube-channel-creation popup.
  static bool? interpretSubscribeResponse(
    Map<String, dynamic> result, {
    required String channelId,
    required bool enabled,
    void Function(String line)? onDiagnosticLog,
  }) {
    if (result['error'] != null) {
      onDiagnosticLog?.call('[artist:follow] error field present in response');
      return false;
    }

    final allActions = <dynamic>[
      ...asJsonList(result['actions']),
      ...asJsonList(result['onResponseReceivedActions']),
      ...asJsonList(result['onResponseReceivedEndpoints']),
    ];

    var sawSuccessToast = false;
    bool? explicitButtonState;

    for (final raw in allActions) {
      final entry = asJsonMap(raw);
      if (entry == null) continue;

      final updateBtn =
          asJsonMap(entry['updateSubscribeButtonAction']) ??
          asJsonMap(entry['updateSubscribeButtonCommand']);
      if (updateBtn != null && updateBtn['subscribed'] is bool) {
        final actionChannelId = asNonEmptyString(updateBtn['channelId']);
        if (actionChannelId == null || actionChannelId == channelId) {
          explicitButtonState = updateBtn['subscribed'] as bool;
        }
      }

      final openPopup = asJsonMap(entry['openPopupAction']);
      if (openPopup != null) {
        final popup = asJsonMap(openPopup['popup']);
        final popupKeys = popup?.keys.join(',') ?? 'unknown';
        final lowerPopup = (popup?.toString() ?? '').toLowerCase();
        if (lowerPopup.contains('channelcreation') ||
            lowerPopup.contains('createchannel') ||
            lowerPopup.contains('create a channel')) {
          onDiagnosticLog?.call(
            '[artist:follow] blocked by YouTube channel creation popup ($popupKeys)',
          );
          throw const InnerTubeAuthException(
            'Create a YouTube channel on music.youtube.com first to follow artists.',
          );
        }
        if (lowerPopup.contains('signinendpoint') ||
            lowerPopup.contains('session has expired') ||
            lowerPopup.contains('sign in to subscribe')) {
          onDiagnosticLog?.call(
            '[artist:follow] blocked by sign-in popup ($popupKeys)',
          );
          throw const InnerTubeAuthException(
            'YouTube Music session expired. Sign in again to follow artists.',
          );
        }
        onDiagnosticLog?.call(
          '[artist:follow] unexpected openPopupAction ($popupKeys)',
        );
        return false;
      }

      final toastAction = asJsonMap(entry['addToToastAction']);
      if (toastAction != null) {
        final item = asJsonMap(toastAction['item']);
        final textRenderer = asJsonMap(item?['notificationTextRenderer']);
        final actionRenderer = asJsonMap(item?['notificationActionRenderer']);
        if (textRenderer?['failureResponseText'] != null ||
            actionRenderer?['failureResponseText'] != null) {
          final failText =
              extractRunsText(textRenderer?['failureResponseText']) ??
              extractRunsText(actionRenderer?['failureResponseText']) ??
              'failureResponseText';
          onDiagnosticLog?.call('[artist:follow] failure toast: $failText');
          return false;
        }
        final toastText =
            extractRunsText(textRenderer?['successResponseText']) ??
            extractRunsText(actionRenderer?['responseText']);
        if (toastText != null && toastText.isNotEmpty) {
          if (RegExp(
            r"couldn'?t|unable|error|failed|something went wrong|try again|cannot|limit",
            caseSensitive: false,
          ).hasMatch(toastText)) {
            onDiagnosticLog?.call('[artist:follow] error toast: $toastText');
            return false;
          }
          sawSuccessToast = true;
        }
      }
    }

    if (explicitButtonState != null) {
      return explicitButtonState == enabled;
    }
    if (sawSuccessToast) {
      return true;
    }
    if (enabled && result['newNotificationButton'] != null) {
      return true;
    }
    if (result['timestamp'] is Map) {
      return true;
    }
    return null;
  }

  Future<bool> subscribe(
    ArtistPage artist,
    bool enabled, {
    void Function(String line)? onDiagnosticLog,
  }) async {
    final id = normalizeArtistChannelId(artist.channelId ?? artist.browseId);
    if (!id.startsWith('UC')) {
      onDiagnosticLog?.call(
        '[artist:follow] non-UC channel id (channelId=${artist.channelId}, browseId=${artist.browseId})',
      );
      return false;
    }
    final endpoint = enabled
        ? 'subscription/subscribe'
        : 'subscription/unsubscribe';
    final params = enabled ? artist.subscribeParams : artist.unsubscribeParams;
    final body = <String, dynamic>{
      'channelIds': [id],
      if (params != null && params.isNotEmpty) 'params': params,
    };

    Map<String, dynamic> result;
    try {
      result = await _client.post(endpoint, body);
    } on InnerTubeNetworkException catch (e) {
      if (e.statusCode == 400 && params != null && params.isNotEmpty) {
        onDiagnosticLog?.call(
          '[artist:follow] $endpoint HTTP 400 with params; retrying without params',
        );
        result = await _client.post(endpoint, {
          'channelIds': [id],
        });
      } else {
        rethrow;
      }
    }

    final interpreted = interpretSubscribeResponse(
      result,
      channelId: id,
      enabled: enabled,
      onDiagnosticLog: onDiagnosticLog,
    );
    if (interpreted != null) {
      return interpreted;
    }

    final updated = await fetchArtistPage(artist.browseId);
    final matched = updated.subscribed == enabled;
    if (!matched) {
      onDiagnosticLog?.call(
        '[artist:follow] $endpoint returned indeterminate keys=${result.keys.join(",")} '
        'and refreshed browse subscribed=${updated.subscribed} (expected $enabled)',
      );
    }
    return matched;
  }

  /// Fetches the signed-in Google/YouTube Music account display name and avatar via
  /// `account/account_menu`. Gracefully returns `null` when anonymous or on failure.
  Future<AccountProfile?> fetchAccountProfile({
    bool rejectInvalidCredentials = false,
  }) async {
    if (!_client.auth.status.isAuthenticated) {
      return null;
    }
    try {
      final json = await _client.post('account/account_menu', const {});
      return parseAccountMenuResponse(json);
    } on InnerTubeAuthException {
      if (rejectInvalidCredentials) {
        throw const FormatException(
          'YouTube Music rejected the imported session.',
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Pure defensive parser for InnerTube `account/account_menu` responses.
  static AccountProfile? parseAccountMenuResponse(Map<String, dynamic> json) {
    Map<String, dynamic>? findActiveHeader(Object? node) {
      if (node is Map) {
        final direct = asJsonMap(node['activeAccountHeaderRenderer']);
        if (direct != null) return direct;
        for (final value in node.values) {
          final found = findActiveHeader(value);
          if (found != null) return found;
        }
      } else if (node is List) {
        for (final item in node) {
          final found = findActiveHeader(item);
          if (found != null) return found;
        }
      }
      return null;
    }

    final header = findActiveHeader(json);
    if (header == null) return null;

    final displayName = extractRunsText(header['accountName']);
    if (displayName == null || displayName.isEmpty) {
      return null;
    }

    final accountHandle =
        extractRunsText(header['channelHandle']) ??
        extractRunsText(header['email']);

    final thumbs = extractThumbnails(header['accountPhoto']);
    String? avatarUrl;
    if (thumbs.isNotEmpty) {
      final sorted = List<Thumbnail>.of(thumbs)
        ..sort((a, b) => b.width.compareTo(a.width));
      final raw = sorted.first.url.trim();
      if (raw.startsWith('//')) {
        avatarUrl = 'https:$raw';
      } else if (raw.isNotEmpty) {
        avatarUrl = raw;
      }
    }

    return AccountProfile(
      displayName: displayName,
      accountHandle: accountHandle,
      avatarUrl: avatarUrl,
    );
  }

  /// Extracts the primary artist name from multi-artist credit strings
  /// (e.g. `"Petite Meller, Kalman..."`, `"A feat. B"`, `"X & Y"`).
  static String extractPrimaryArtistName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final splitter = RegExp(
      r'\s*(?:,|&|•|·|\bfeat\.?\b|\bft\.?\b|\bwith\b|\bx\b)\s*',
      caseSensitive: false,
    );
    final parts = trimmed.split(splitter);
    final first = parts.first.trim();
    return first.isEmpty ? trimmed : first;
  }

  /// Fetches and parses a YouTube Music Artist page (`UC...` / `MPLA...`).
  Future<ArtistPage> fetchArtistPage(String browseId) async {
    final cleanId = browseId.trim();
    if (cleanId.isEmpty) {
      throw const FormatException('Artist browseId cannot be empty.');
    }
    final json = await _client.post('browse', {'browseId': cleanId});
    return parseArtistPageResponse(json, browseId: cleanId);
  }

  /// Pure defensive parser for InnerTube artist `browse` responses.
  static ArtistPage parseArtistPageResponse(
    Map<String, dynamic> json, {
    required String browseId,
  }) {
    final headerMap = asJsonMap(json['header']);
    final header =
        asJsonMap(headerMap?['musicImmersiveHeaderRenderer']) ??
        asJsonMap(headerMap?['musicVisualHeaderRenderer']) ??
        asJsonMap(headerMap?['musicDetailHeaderRenderer']);

    final name = extractRunsText(header?['title']) ?? 'Artist';
    final description = extractRunsText(header?['description']);
    final thumbnails = extractThumbnails(
      header?['thumbnail'] ?? header?['foregroundThumbnail'],
    );

    // Subscriber / monthly-listener subtitle
    String? subtitle = extractRunsText(header?['monthlyListenerCount']);
    Map<String, dynamic>? findNestedMap(Object? node, String targetKey) {
      if (node is Map) {
        final direct = asJsonMap(node[targetKey]);
        if (direct != null) return direct;
        return findNestedMap(node.values, targetKey);
      }
      if (node is Iterable) {
        for (final item in node) {
          final found = findNestedMap(item, targetKey);
          if (found != null) return found;
        }
      }
      return null;
    }

    final subBtn = findNestedMap(headerMap, 'subscribeButtonRenderer');
    final subscribeEndpoint = findNestedMap(subBtn, 'subscribeEndpoint');
    final unsubscribeEndpoint = findNestedMap(subBtn, 'unsubscribeEndpoint');
    String? firstChannelId(Map<String, dynamic>? endpoint) {
      for (final raw in asJsonList(endpoint?['channelIds'])) {
        final normalized = normalizeArtistChannelId(raw?.toString());
        if (normalized.startsWith('UC')) return normalized;
      }
      return null;
    }

    final subBtnChannelId = normalizeArtistChannelId(
      asNonEmptyString(subBtn?['channelId']),
    );
    final parsedChannelId =
        firstChannelId(subscribeEndpoint) ??
        firstChannelId(unsubscribeEndpoint) ??
        (subBtnChannelId.isNotEmpty ? subBtnChannelId : null) ??
        (browseId.startsWith('MPLAUC') ? browseId.substring(4) : null);
    final subscribeParams = asNonEmptyString(subscribeEndpoint?['params']);
    final unsubscribeParams = asNonEmptyString(unsubscribeEndpoint?['params']);

    if (subtitle == null || subtitle.isEmpty) {
      subtitle =
          extractRunsText(subBtn?['longSubscriberCountText']) ??
          extractRunsText(subBtn?['subscriberCountText']) ??
          extractRunsText(header?['subtitle']);
    }

    String? extractPlaylistFromButton(Object? btnObj) {
      final btn = asJsonMap(btnObj);
      final renderer = asJsonMap(btn?['buttonRenderer']);
      final nav = asJsonMap(renderer?['navigationEndpoint']);
      final wp = asJsonMap(nav?['watchPlaylistEndpoint']);
      final w = asJsonMap(nav?['watchEndpoint']);
      return asNonEmptyString(wp?['playlistId']) ??
          asNonEmptyString(w?['playlistId']);
    }

    final shufflePlaylistId = extractPlaylistFromButton(header?['playButton']);
    final radioPlaylistId = extractPlaylistFromButton(
      header?['startRadioButton'],
    );

    // Extract sectionListRenderer contents (Top Songs + Albums / Singles / Videos / Related Artists)
    final contents = asJsonMap(json['contents']);
    final singleCol = asJsonMap(contents?['singleColumnBrowseResultsRenderer']);
    final tabs = asJsonList(singleCol?['tabs']);
    Map<String, dynamic>? sectionList = asJsonMap(
      contents?['sectionListRenderer'],
    );
    if (sectionList == null && tabs.isNotEmpty) {
      final firstTab = asJsonMap(asJsonMap(tabs.first)?['tabRenderer']);
      sectionList = asJsonMap(
        asJsonMap(firstTab?['content'])?['sectionListRenderer'],
      );
    }

    final topSongs = <Track>[];
    String? topSongsBrowseId;
    final shelves = <FeedRow>[];

    for (final rawSection in asJsonList(sectionList?['contents'])) {
      final section = asJsonMap(rawSection);
      if (section == null) continue;

      final songShelf = asJsonMap(section['musicShelfRenderer']);
      if (songShelf != null) {
        final title = extractRunsText(songShelf['title']) ?? 'Songs';
        final parsedItems = HomeAdapter.parseShelfItems(
          asJsonList(songShelf['contents']),
          shelfTitle: title,
        );
        final tracks = parsedItems
            .whereType<FeedTrack>()
            .map((f) => f.track)
            .toList(growable: false);
        if (tracks.isNotEmpty && topSongs.isEmpty) {
          topSongs.addAll(tracks);
          final bottomBrowse = asJsonMap(
            asJsonMap(songShelf['bottomEndpoint'])?['browseEndpoint'],
          );
          topSongsBrowseId = asNonEmptyString(bottomBrowse?['browseId']);
        } else if (parsedItems.isNotEmpty) {
          shelves.add(FeedRow(title: title, items: parsedItems));
        }
        continue;
      }

      final carousel = asJsonMap(section['musicCarouselShelfRenderer']);
      if (carousel != null) {
        final basicHeader = asJsonMap(
          asJsonMap(
            carousel['header'],
          )?['musicCarouselShelfBasicHeaderRenderer'],
        );
        final title = extractRunsText(basicHeader?['title']) ?? 'More';
        final items = HomeAdapter.parseShelfItems(
          asJsonList(carousel['contents']),
          shelfTitle: title,
        );
        if (items.isNotEmpty) {
          shelves.add(FeedRow(title: title, items: items));
        }
      }
    }

    return ArtistPage(
      subscribed: subBtn?['subscribed'] is bool
          ? subBtn!['subscribed'] as bool
          : null,
      channelId: parsedChannelId,
      subscribeParams: subscribeParams,
      unsubscribeParams: unsubscribeParams,
      browseId: browseId,
      name: name,
      subtitle: subtitle,
      description: description,
      thumbnails: thumbnails,
      topSongs: List.unmodifiable(topSongs),
      topSongsBrowseId: topSongsBrowseId,
      shelves: List.unmodifiable(shelves),
      shufflePlaylistId: shufflePlaylistId,
      radioPlaylistId: radioPlaylistId,
    );
  }

  /// Pure parser extracting sidebar/library playlists from `FEmusic_liked_playlists` or
  /// `FEmusic_library_landing` responses.
  static List<LibraryPlaylist> parseLibraryPlaylistsResponse(
    Map<String, dynamic> json,
  ) {
    final out = <LibraryPlaylist>[];
    final seen = <String>{};

    void addPlaylist(LibraryPlaylist pl) {
      if (pl.browseId.isEmpty || seen.contains(pl.browseId)) return;
      seen.add(pl.browseId);
      out.add(pl);
    }

    bool? detectMenuEditable(Map<String, dynamic> renderer) {
      final permission = _explicitEditability(renderer);
      if (permission != null) return permission;
      final menu = asJsonMap(asJsonMap(renderer['menu'])?['menuRenderer']);
      // A compact menu may only include Play or Share, even for an owned playlist.
      if (_nodeIndicatesEditablePlaylist(menu)) return true;
      return null;
    }

    void inspectTwoRow(Map<String, dynamic> renderer) {
      final title = extractRunsText(renderer['title']);
      if (title == null) return;
      final nav = asJsonMap(renderer['navigationEndpoint']);
      final browse = asJsonMap(nav?['browseEndpoint']);
      final browseId = asNonEmptyString(browse?['browseId']);
      if (browseId == null) return; // skips "New playlist" creation card
      final pageType = extractMusicPageType(browse);
      final looksLikePlaylist =
          pageType == 'MUSIC_PAGE_TYPE_PLAYLIST' ||
          browseId.startsWith('VL') ||
          browseId == 'LM';
      if (!looksLikePlaylist) return;
      final subtitle = extractRunsText(renderer['subtitle']) ?? '';
      final thumbnails = extractThumbnails(renderer['thumbnailRenderer']);
      final isPinned = browseId == 'VLLM' || browseId == 'LM';
      addPlaylist(
        LibraryPlaylist(
          browseId: browseId,
          title: title,
          subtitle: subtitle,
          thumbnails: thumbnails,
          isPinned: isPinned,
          isEditable: detectMenuEditable(renderer),
        ),
      );
    }

    void inspectResponsive(Map<String, dynamic> renderer) {
      final nav = asJsonMap(renderer['navigationEndpoint']);
      final browse = asJsonMap(nav?['browseEndpoint']);
      final browseId = asNonEmptyString(browse?['browseId']);
      if (browseId == null) return;
      final pageType = extractMusicPageType(browse);
      final looksLikePlaylist =
          pageType == 'MUSIC_PAGE_TYPE_PLAYLIST' ||
          browseId.startsWith('VL') ||
          browseId == 'LM';
      if (!looksLikePlaylist) return;

      final flexCols = asJsonList(renderer['flexColumns']);
      if (flexCols.isEmpty) return;
      final col0 = asJsonMap(
        asJsonMap(flexCols[0])?['musicResponsiveListItemFlexColumnRenderer'],
      );
      final title = extractRunsText(col0?['text']);
      if (title == null) return;
      String subtitle = '';
      if (flexCols.length > 1) {
        final col1 = asJsonMap(
          asJsonMap(flexCols[1])?['musicResponsiveListItemFlexColumnRenderer'],
        );
        subtitle = extractRunsText(col1?['text']) ?? '';
      }
      final thumbnails = extractThumbnails(renderer['thumbnail']);
      final isPinned = browseId == 'VLLM' || browseId == 'LM';
      addPlaylist(
        LibraryPlaylist(
          browseId: browseId,
          title: title,
          subtitle: subtitle,
          thumbnails: thumbnails,
          isPinned: isPinned,
          isEditable: detectMenuEditable(renderer),
        ),
      );
    }

    void walkNodes(List<dynamic> nodes) {
      for (final raw in nodes) {
        final map = asJsonMap(raw);
        if (map == null) continue;

        final twoRow = asJsonMap(map['musicTwoRowItemRenderer']);
        if (twoRow != null) {
          inspectTwoRow(twoRow);
          continue;
        }
        final responsive = asJsonMap(map['musicResponsiveListItemRenderer']);
        if (responsive != null) {
          inspectResponsive(responsive);
          continue;
        }
        final grid = asJsonMap(map['gridRenderer']);
        if (grid != null) {
          walkNodes(asJsonList(grid['items']));
          continue;
        }
        final carousel = asJsonMap(map['musicCarouselShelfRenderer']);
        if (carousel != null) {
          walkNodes(asJsonList(carousel['contents']));
          continue;
        }
        final shelf = asJsonMap(map['musicShelfRenderer']);
        if (shelf != null) {
          walkNodes(asJsonList(shelf['contents']));
          continue;
        }
        final itemSection = asJsonMap(map['itemSectionRenderer']);
        if (itemSection != null) {
          walkNodes(asJsonList(itemSection['contents']));
          continue;
        }
      }
    }

    final contents = asJsonMap(json['contents']);
    final singleCol = asJsonMap(contents?['singleColumnBrowseResultsRenderer']);
    for (final rawTab in asJsonList(singleCol?['tabs'])) {
      final tabRenderer = asJsonMap(asJsonMap(rawTab)?['tabRenderer']);
      final tabContent = asJsonMap(tabRenderer?['content']);
      final sectionList = asJsonMap(tabContent?['sectionListRenderer']);
      if (sectionList != null) {
        walkNodes(asJsonList(sectionList['contents']));
      }
    }

    // Keep Liked Music (VLLM / LM) pinned at the top just like YT Music.
    out.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return 0;
    });
    return List<LibraryPlaylist>.unmodifiable(out);
  }

  static String? _extractLibraryContinuation(Map<String, dynamic> json) {
    String? found;
    void scan(dynamic node) {
      if (found != null) return;
      if (node is Map) {
        final contData = asJsonMap(node['nextContinuationData']);
        final token = asNonEmptyString(contData?['continuation']);
        if (token != null) {
          found = token;
          return;
        }
        final contCmd = asJsonMap(
          asJsonMap(node['continuationEndpoint'])?['continuationCommand'],
        );
        final cmdToken = asNonEmptyString(contCmd?['token']);
        if (cmdToken != null) {
          found = cmdToken;
          return;
        }
        for (final v in node.values) {
          scan(v);
          if (found != null) return;
        }
      } else if (node is List) {
        for (final item in node) {
          scan(item);
          if (found != null) return;
        }
      }
    }

    scan(json);
    return found;
  }

  static String? _extractRemoveFromLibraryToken(Map<String, dynamic> renderer) {
    final menu = asJsonMap(asJsonMap(renderer['menu'])?['menuRenderer']);
    for (final rawItem in asJsonList(menu?['items'])) {
      final item = asJsonMap(rawItem);
      if (item == null) continue;
      final toggle = asJsonMap(item['toggleMenuServiceItemRenderer']);
      if (toggle != null) {
        final defaultIcon = asNonEmptyString(
          asJsonMap(toggle['defaultIcon'])?['iconType'],
        );
        if (defaultIcon == 'LIBRARY_SAVED' || defaultIcon == 'DELETE') {
          final tok = asNonEmptyString(
            asJsonMap(
              asJsonMap(toggle['defaultServiceEndpoint'])?['feedbackEndpoint'],
            )?['feedbackToken'],
          );
          if (tok != null) return tok;
        }
      }
      final svc = asJsonMap(item['menuServiceItemRenderer']);
      if (svc != null) {
        final icon = asNonEmptyString(asJsonMap(svc['icon'])?['iconType']);
        if (icon == 'LIBRARY_REMOVE' || icon == 'DELETE') {
          final tok = asNonEmptyString(
            asJsonMap(
              asJsonMap(svc['serviceEndpoint'])?['feedbackEndpoint'],
            )?['feedbackToken'],
          );
          if (tok != null) return tok;
        }
      }
    }
    return null;
  }

  static LibraryAlbumType _parseAlbumType(String subtitle) {
    final lower = subtitle.toLowerCase();
    if (RegExp(r'\bsingle\b|\btekli\b').hasMatch(lower)) {
      return LibraryAlbumType.single;
    }
    if (RegExp(r'\bep\b').hasMatch(lower)) {
      return LibraryAlbumType.ep;
    }
    if (RegExp(r'\balbum\b|\balbüm\b|\bálbum\b|\bальбом\b').hasMatch(lower)) {
      return LibraryAlbumType.album;
    }
    return LibraryAlbumType.album;
  }

  static int? _parseYearFromText(String text) {
    final match = RegExp(r'\b(19\d{2}|20\d{2})\b').firstMatch(text);
    return match != null ? int.tryParse(match.group(1)!) : null;
  }

  static int? _parseTrackCountFromText(String text) {
    final match = RegExp(
      r'(\d+)\s*(?:songs?|tracks?|şarkı|canciones?|titel|músicas?|titres?|трек)',
      caseSensitive: false,
    ).firstMatch(text);
    return match != null ? int.tryParse(match.group(1)!) : null;
  }

  /// Pure parser for `FEmusic_liked_albums` and its continuations.
  static LibrarySectionPage<LibraryAlbum> parseLibraryAlbumsResponse(
    Map<String, dynamic> json,
  ) {
    final out = <LibraryAlbum>[];
    final seen = <String>{};
    var order = 0;

    void inspectTwoRow(Map<String, dynamic> renderer) {
      final title = extractRunsText(renderer['title']);
      if (title == null) return;
      final browse = asJsonMap(
        asJsonMap(renderer['navigationEndpoint'])?['browseEndpoint'],
      );
      final browseId = asNonEmptyString(browse?['browseId']);
      if (browseId == null || !seen.add(browseId)) return;
      final pageType = extractMusicPageType(browse);
      if (pageType != null &&
          pageType != 'MUSIC_PAGE_TYPE_ALBUM' &&
          !browseId.startsWith('MPREb_')) {
        return;
      }
      final subtitle = extractRunsText(renderer['subtitle']) ?? '';
      String artistName = '';
      String? artistBrowseId;
      for (final rawRun in asJsonList(
        asJsonMap(renderer['subtitle'])?['runs'],
      )) {
        final run = asJsonMap(rawRun);
        final text = asNonEmptyString(run?['text']);
        if (text == null || text == ' • ' || text == ' · ') continue;
        final runBrowse = asJsonMap(
          asJsonMap(run?['navigationEndpoint'])?['browseEndpoint'],
        );
        final runId = asNonEmptyString(runBrowse?['browseId']);
        if (runId != null &&
            (runId.startsWith('UC') ||
                extractMusicPageType(runBrowse) == 'MUSIC_PAGE_TYPE_ARTIST')) {
          artistName = text;
          artistBrowseId = runId;
          break;
        }
      }
      if (artistName.isEmpty) {
        final parts = subtitle
            .split(RegExp(r'\s*[•·]\s*'))
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toList();
        for (final p in parts) {
          if (_parseYearFromText(p) != null) continue;
          if (RegExp(
            r'^(album|albüm|single|tekli|ep|álbum|альбом)$',
            caseSensitive: false,
          ).hasMatch(p)) {
            continue;
          }
          artistName = p;
          break;
        }
      }
      out.add(
        LibraryAlbum(
          browseId: browseId,
          title: title,
          artistName: artistName,
          artistBrowseId: artistBrowseId,
          year: _parseYearFromText(subtitle),
          albumType: _parseAlbumType(subtitle),
          trackCount: _parseTrackCountFromText(subtitle),
          subtitle: subtitle,
          thumbnails: extractThumbnails(renderer['thumbnailRenderer']),
          removeFeedbackToken: _extractRemoveFromLibraryToken(renderer),
          addedOrder: order++,
        ),
      );
    }

    void walk(dynamic node) {
      if (node is Map<String, dynamic>) {
        final twoRow = asJsonMap(node['musicTwoRowItemRenderer']);
        if (twoRow != null) {
          inspectTwoRow(twoRow);
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final item in node) {
          walk(item);
        }
      }
    }

    walk(json);
    return LibrarySectionPage<LibraryAlbum>(
      items: List<LibraryAlbum>.unmodifiable(out),
      continuation: _extractLibraryContinuation(json),
    );
  }

  /// Pure parser for `FEmusic_library_corpus_artists` & `FEmusic_library_corpus_track_artists`.
  static LibrarySectionPage<LibraryArtist> parseLibraryArtistsResponse(
    Map<String, dynamic> json, {
    bool defaultFollowed = false,
  }) {
    final out = <LibraryArtist>[];
    final seen = <String>{};
    var order = 0;

    void inspectResponsive(Map<String, dynamic> renderer) {
      final browse = asJsonMap(
        asJsonMap(renderer['navigationEndpoint'])?['browseEndpoint'],
      );
      final browseId = asNonEmptyString(browse?['browseId']);
      if (browseId == null || !seen.add(browseId)) return;
      final flexCols = asJsonList(renderer['flexColumns']);
      if (flexCols.isEmpty) return;
      final col0 = asJsonMap(
        asJsonMap(flexCols[0])?['musicResponsiveListItemFlexColumnRenderer'],
      );
      final name = extractRunsText(col0?['text']);
      if (name == null) return;
      String subtitle = '';
      if (flexCols.length > 1) {
        final col1 = asJsonMap(
          asJsonMap(flexCols[1])?['musicResponsiveListItemFlexColumnRenderer'],
        );
        subtitle = extractRunsText(col1?['text']) ?? '';
      }
      out.add(
        LibraryArtist(
          browseId: browseId,
          name: name,
          subtitle: subtitle,
          thumbnails: extractThumbnails(renderer['thumbnail']),
          isFollowed:
              defaultFollowed ||
              RegExp(
                r'subscrib|abone|takip',
                caseSensitive: false,
              ).hasMatch(subtitle),
          libraryTrackCount: _parseTrackCountFromText(subtitle),
          addedOrder: order++,
        ),
      );
    }

    void inspectTwoRow(Map<String, dynamic> renderer) {
      final name = extractRunsText(renderer['title']);
      if (name == null) return;
      final browse = asJsonMap(
        asJsonMap(renderer['navigationEndpoint'])?['browseEndpoint'],
      );
      final browseId = asNonEmptyString(browse?['browseId']);
      if (browseId == null || !seen.add(browseId)) return;
      final pageType = extractMusicPageType(browse);
      if (pageType != null &&
          pageType != 'MUSIC_PAGE_TYPE_ARTIST' &&
          pageType != 'MUSIC_PAGE_TYPE_LIBRARY_ARTIST') {
        return;
      }
      final subtitle = extractRunsText(renderer['subtitle']) ?? '';
      out.add(
        LibraryArtist(
          browseId: browseId,
          name: name,
          subtitle: subtitle,
          thumbnails: extractThumbnails(renderer['thumbnailRenderer']),
          isFollowed: defaultFollowed,
          libraryTrackCount: _parseTrackCountFromText(subtitle),
          addedOrder: order++,
        ),
      );
    }

    void walk(dynamic node) {
      if (node is Map<String, dynamic>) {
        final resp = asJsonMap(node['musicResponsiveListItemRenderer']);
        if (resp != null) {
          inspectResponsive(resp);
          return;
        }
        final twoRow = asJsonMap(node['musicTwoRowItemRenderer']);
        if (twoRow != null) {
          inspectTwoRow(twoRow);
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final item in node) {
          walk(item);
        }
      }
    }

    walk(json);
    return LibrarySectionPage<LibraryArtist>(
      items: List<LibraryArtist>.unmodifiable(out),
      continuation: _extractLibraryContinuation(json),
    );
  }

  /// Pure parser for `FEmusic_liked_videos` (Library Songs) and its continuations.
  static LibrarySectionPage<LibrarySong> parseLibrarySongsResponse(
    Map<String, dynamic> json,
  ) {
    final out = <LibrarySong>[];
    final seen = <String>{};
    var order = 0;

    void inspectResponsive(Map<String, dynamic> renderer) {
      final videoId = asNonEmptyString(
        asJsonMap(renderer['playlistItemData'])?['videoId'],
      );
      if (videoId == null || !seen.add(videoId)) return;

      final flexCols = asJsonList(renderer['flexColumns']);
      if (flexCols.isEmpty) return;
      final col0 = asJsonMap(
        asJsonMap(flexCols[0])?['musicResponsiveListItemFlexColumnRenderer'],
      );
      final title = extractRunsText(col0?['text']) ?? videoId;

      final artists = <ArtistRef>[];
      AlbumRef? album;
      for (var ci = 1; ci < flexCols.length; ci++) {
        final col = asJsonMap(
          asJsonMap(flexCols[ci])?['musicResponsiveListItemFlexColumnRenderer'],
        );
        for (final rawRun in asJsonList(asJsonMap(col?['text'])?['runs'])) {
          final run = asJsonMap(rawRun);
          final text = asNonEmptyString(run?['text']);
          if (text == null || text == ' • ' || text == ' · ' || text == ', ') {
            continue;
          }
          final browse = asJsonMap(
            asJsonMap(run?['navigationEndpoint'])?['browseEndpoint'],
          );
          final bId = asNonEmptyString(browse?['browseId']);
          final pageType = extractMusicPageType(browse);
          if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
              (bId != null && bId.startsWith('MPREb_'))) {
            album ??= AlbumRef(
              id: bId,
              name: text,
              source: (bId != null && bId.isNotEmpty)
                  ? AlbumMetadataSource.verifiedYoutubeId
                  : AlbumMetadataSource.structuredTrackMeta,
            );
          } else if (pageType == 'MUSIC_PAGE_TYPE_ARTIST' ||
              (bId != null && bId.startsWith('UC'))) {
            artists.add(ArtistRef(id: bId, name: text));
          } else if (ci == 1 && artists.isEmpty) {
            artists.add(ArtistRef(name: text));
          } else if (ci == 2 && album == null) {
            album = AlbumRef(
              name: text,
              source: AlbumMetadataSource.structuredTrackMeta,
            );
          }
        }
      }

      Duration duration = Duration.zero;
      for (final rawFixed in asJsonList(renderer['fixedColumns'])) {
        final col = asJsonMap(
          asJsonMap(rawFixed)?['musicResponsiveListItemFixedColumnRenderer'],
        );
        final text = extractRunsText(col?['text']);
        if (text != null) {
          final parsed = _parseDurationText(text);
          if (parsed != null && parsed > Duration.zero) {
            duration = parsed;
            break;
          }
        }
      }

      final track = Track(
        videoId: videoId,
        title: title,
        artists: List<ArtistRef>.unmodifiable(artists),
        album: album,
        duration: duration,
        thumbnails: extractThumbnails(renderer['thumbnail']),
      );
      out.add(
        LibrarySong(
          track: track,
          addedOrder: order++,
          removeFeedbackToken: _extractRemoveFromLibraryToken(renderer),
        ),
      );
    }

    void walk(dynamic node) {
      if (node is Map<String, dynamic>) {
        final resp = asJsonMap(node['musicResponsiveListItemRenderer']);
        if (resp != null) {
          inspectResponsive(resp);
          return;
        }
        for (final v in node.values) {
          walk(v);
        }
      } else if (node is List) {
        for (final item in node) {
          walk(item);
        }
      }
    }

    walk(json);
    return LibrarySectionPage<LibrarySong>(
      items: List<LibrarySong>.unmodifiable(out),
      continuation: _extractLibraryContinuation(json),
    );
  }

  static Duration? _parseDurationText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(':');
    if (parts.length < 2 || parts.length > 3) return null;
    final nums = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part.trim());
      if (value == null || value < 0) return null;
      nums.add(value);
    }
    if (nums.length == 2) {
      return Duration(minutes: nums[0], seconds: nums[1]);
    }
    return Duration(hours: nums[0], minutes: nums[1], seconds: nums[2]);
  }

  /// Resolves a YouTube / YouTube Music playlist ID (`PL...`, `OLAK...`, `RD...`, `LM`, or `VL...`).
  Future<bool?> fetchPlaylistEditability(String browseId) async {
    final id = browseId.startsWith('VL') ? browseId : 'VL$browseId';
    final json = await _client.post('browse', {'browseId': id});
    return parsePlaylistBrowseResponse(json).isEditablePlaylist;
  }

  Future<RadioPage> fetchPlaylist(String playlistId) async {
    RadioPage parseFirstPage(
      Map<String, dynamic> json, {
      String? sourceBrowseId,
    }) {
      final failed = asJsonList(json['alerts']).any(
        (raw) =>
            asJsonMap(asJsonMap(raw)?['alertRenderer'])?['type'] == 'ERROR',
      );
      if (failed ||
          (json['contents'] == null &&
              json['header'] == null &&
              json['continuationContents'] == null &&
              !json.keys.any((key) => key.startsWith('onResponseReceived')))) {
        throw const InnerTubeShapeException(
          'The playlist could not be loaded.',
        );
      }
      return parsePlaylistBrowseResponse(json, sourceBrowseId: sourceBrowseId);
    }

    final clean = playlistId.trim();
    if (clean.isEmpty) {
      return const RadioPage(tracks: []);
    }

    if (clean.startsWith('MP') || clean.startsWith('FE')) {
      final browseJson = await _client.post('browse', {'browseId': clean});
      return parseFirstPage(browseJson, sourceBrowseId: clean);
    }
    final isBrowsePreferred =
        clean == 'VLLM' || clean == 'LM' || clean.startsWith('VL');
    if (isBrowsePreferred) {
      final browseId = clean.startsWith('VL') ? clean : 'VL$clean';
      try {
        final browseJson = await _client.post('browse', {'browseId': browseId});
        final browsePage = parseFirstPage(browseJson, sourceBrowseId: browseId);
        if (browsePage.tracks.isNotEmpty ||
            browsePage.playlistDescription != null ||
            browsePage.playlistPrivacy != null ||
            browsePage.isEditablePlaylist != null) {
          return browsePage;
        }
      } catch (_) {
        // Fall through to `next`.
      }
    }

    try {
      final nextJson = await _client.post('next', {
        'playlistId': clean.startsWith('VL') ? clean.substring(2) : clean,
        'isAudioOnly': true,
      });
      final nextPage = RadioAdapter.parseRadioResponse(nextJson);
      if (nextPage.tracks.isNotEmpty) {
        return nextPage;
      }
    } catch (_) {
      // Fall through to VL<playlistId> browse endpoint.
    }

    final browseId = clean.startsWith('VL') ? clean : 'VL$clean';
    final browseJson = await _client.post('browse', {'browseId': browseId});
    return parseFirstPage(browseJson, sourceBrowseId: browseId);
  }

  /// Maximum safety cap on continuation pages for a single playlist (~10,000 tracks).
  static const int defaultMaxPlaylistPages = 100;

  /// Fetches the next page of a playlist using its [continuation] token.
  ///
  /// Automatically routes to `next` when [useNextEndpoint] is `true` (for
  /// playlists resolved via `/next`) and to `browse` (modern JSON body
  /// `{'continuation': token}`, avoiding query-param double-encoding) otherwise.
  Future<RadioPage> fetchPlaylistContinuation(
    String continuation, {
    bool useNextEndpoint = false,
  }) async {
    final token = continuation.trim();
    if (token.isEmpty) {
      return const RadioPage(tracks: []);
    }
    if (useNextEndpoint) {
      final json = await _client.post('next', {
        'continuation': token,
        'isAudioOnly': true,
      });
      return RadioAdapter.parseRadioResponse(json);
    }
    final json = await _client.post('browse', {'continuation': token});
    return parsePlaylistBrowseResponse(json);
  }

  /// Appends [incoming] into [target] while filtering duplicates across pages.
  ///
  /// Editable playlists carry a per-entry `setVideoId`, so repeated pagination
  /// entries with the same `setVideoId` are skipped while distinct server rows
  /// retain exact index alignment. Entries without `setVideoId` deduplicate by
  /// `videoId`. Returns the number of newly appended tracks.
  static int appendUniquePlaylistTracks({
    required List<Track> target,
    required Iterable<Track> incoming,
    required Set<String> seenSetVideoIds,
    required Set<String> seenVideoIds,
  }) {
    var added = 0;
    for (final track in incoming) {
      final videoId = track.videoId.trim();
      if (videoId.isEmpty) continue;
      final setId = track.setVideoId?.trim();
      if (setId != null && setId.isNotEmpty) {
        if (!seenSetVideoIds.add(setId)) continue;
        seenVideoIds.add(videoId);
        target.add(track);
        added++;
      } else {
        if (!seenVideoIds.add(videoId)) continue;
        target.add(track);
        added++;
      }
    }
    return added;
  }

  /// Fetches a playlist completely by following all continuation pages up to
  /// [maxPages], guarding against repeated/empty continuation tokens and
  /// duplicate tracks.
  Future<RadioPage> fetchAllPlaylistTracks(
    String playlistId, {
    int maxPages = defaultMaxPlaylistPages,
  }) async {
    final first = await fetchPlaylist(playlistId);
    if (maxPages <= 1 ||
        first.continuation == null ||
        first.continuation!.trim().isEmpty) {
      return first;
    }

    final collected = <Track>[];
    final seenSetIds = <String>{};
    final seenVideoIds = <String>{};
    appendUniquePlaylistTracks(
      target: collected,
      incoming: first.tracks,
      seenSetVideoIds: seenSetIds,
      seenVideoIds: seenVideoIds,
    );

    final seenTokens = <String>{};
    var token = first.continuation?.trim();
    var useNext = first.continuationUsesNext;
    var pagesFetched = 1;

    while (token != null &&
        token.isNotEmpty &&
        pagesFetched < maxPages &&
        seenTokens.add(token)) {
      try {
        final nextPage = await fetchPlaylistContinuation(
          token,
          useNextEndpoint: useNext,
        );
        pagesFetched++;
        final added = appendUniquePlaylistTracks(
          target: collected,
          incoming: nextPage.tracks,
          seenSetVideoIds: seenSetIds,
          seenVideoIds: seenVideoIds,
        );
        final nextToken = nextPage.continuation?.trim();
        if (nextToken == null ||
            nextToken.isEmpty ||
            (added == 0 && nextPage.tracks.isEmpty)) {
          token = null;
          break;
        }
        token = nextToken;
        useNext = nextPage.continuationUsesNext;
      } catch (_) {
        // Keep everything loaded so far along with the paused continuation token.
        break;
      }
    }

    return RadioPage(
      tracks: List<Track>.unmodifiable(collected),
      continuation: token != null && !seenTokens.contains(token) ? token : null,
      continuationUsesNext: useNext,
      playlistDescription: first.playlistDescription,
      playlistPrivacy: first.playlistPrivacy,
      isEditablePlaylist: first.isEditablePlaylist,
      lyricsBrowseId: first.lyricsBrowseId,
      relatedBrowseId: first.relatedBrowseId,
      chips: first.chips,
    );
  }

  /// Fetches the user's YouTube Music Liked Music playlist (`VLLM`) following up to
  /// [maxPages] continuation pages (~2,500 liked tracks by default).
  ///
  /// Best-effort: returns an empty list when anonymous or on network failure.
  Future<List<Track>> fetchLikedMusicTracks({int maxPages = 25}) async {
    if (!_client.auth.status.isAuthenticated || maxPages <= 0) {
      return const [];
    }
    final collected = <Track>[];
    final seenSetIds = <String>{};
    final seenVideoIds = <String>{};
    final seenTokens = <String>{};
    try {
      final firstJson = await _client.post('browse', {'browseId': 'VLLM'});
      var page = parsePlaylistBrowseResponse(firstJson);
      appendUniquePlaylistTracks(
        target: collected,
        incoming: page.tracks,
        seenSetVideoIds: seenSetIds,
        seenVideoIds: seenVideoIds,
      );
      var pagesFetched = 1;
      var token = page.continuation?.trim();
      while (token != null &&
          token.isNotEmpty &&
          pagesFetched < maxPages &&
          seenTokens.add(token)) {
        page = await fetchPlaylistContinuation(token);
        final added = appendUniquePlaylistTracks(
          target: collected,
          incoming: page.tracks,
          seenSetVideoIds: seenSetIds,
          seenVideoIds: seenVideoIds,
        );
        pagesFetched++;
        final nextToken = page.continuation?.trim();
        if (nextToken == null ||
            nextToken.isEmpty ||
            (added == 0 && page.tracks.isEmpty)) {
          break;
        }
        token = nextToken;
      }
    } catch (_) {
      // Return whatever pages succeeded before failure; never block startup/playback.
    }
    return List<Track>.unmodifiable(collected);
  }

  /// Pure parser for `browse` (`VL<playlistId>`, `MPREb_...` albums, etc.) pages
  /// and `browse` playlist continuation responses (both modern `continuationItemRenderer`
  /// + `onResponseReceivedActions`/`onResponseReceivedCommands` and legacy
  /// `continuations` / `continuationContents`).
  ///
  /// Strictly separates verified Album/Single/EP browse pages from user, auto,
  /// mix, or radio playlists so playlist titles, playlist IDs, playlist owners,
  /// and playlist covers are NEVER written onto tracks as album metadata.
  static RadioPage parsePlaylistBrowseResponse(
    Map<String, dynamic> json, {
    String? sourceBrowseId,
  }) {
    final tracks = <Track>[];
    var sawPlaylistShelf = false;
    var sawEditableHeader = false;
    var sawExplicitAlbumSignal = false;
    var sawExplicitPlaylistSignal = false;
    String? headerAlbumBrowseId;
    int? headerAlbumYear;
    String? playlistShelfContinuation;
    String? fallbackContinuation;
    List<Thumbnail> headerThumbnails = const [];
    List<ArtistRef> headerArtists = const [];
    String? headerTitle;
    int? playlistTrackCount;
    String? playlistDescription;
    String? playlistPrivacy;
    bool? isEditablePlaylist;

    final cleanSourceId = sourceBrowseId?.trim();
    if (cleanSourceId != null && cleanSourceId.isNotEmpty) {
      if (cleanSourceId.startsWith('MPREb')) {
        sawExplicitAlbumSignal = true;
        headerAlbumBrowseId = cleanSourceId;
      } else if (cleanSourceId.startsWith('VL') ||
          cleanSourceId.startsWith('PL') ||
          cleanSourceId.startsWith('RD') ||
          cleanSourceId.startsWith('FE') ||
          cleanSourceId == 'LM' ||
          cleanSourceId.startsWith('UU') ||
          cleanSourceId.startsWith('LL') ||
          cleanSourceId.startsWith('WL')) {
        sawExplicitPlaylistSignal = true;
      }
    }

    final microformat = asJsonMap(
      asJsonMap(json['microformat'])?['microformatDataRenderer'],
    );
    final canonicalUrl = asNonEmptyString(microformat?['urlCanonical']);
    if (canonicalUrl != null) {
      final albumMatch = RegExp(r'/browse/(MPREb[A-Za-z0-9_-]+)')
          .firstMatch(canonicalUrl);
      if (albumMatch != null) {
        sawExplicitAlbumSignal = true;
        headerAlbumBrowseId ??= albumMatch.group(1);
      } else if (canonicalUrl.contains('list=OLAK5uy_')) {
        sawExplicitAlbumSignal = true;
      } else if (RegExp(r'list=(?:PL|RD|LM|UU|LL|WL)').hasMatch(canonicalUrl)) {
        sawExplicitPlaylistSignal = true;
      }
    }

    final albumTypeSubtitleRegex = RegExp(
      r'^(?:album|single|ep|albüm|tekli|álbum|sencillo|альбом|сингл)$',
      caseSensitive: false,
    );
    final playlistTypeSubtitleRegex = RegExp(
      r'\b(?:playlist|mix|radio|recap|auto\s+playlist|çalma\s+listesi|oynatma\s+listesi|radyo|miks|lista\s+de\s+reproducción|wiedergabeliste|плейлист)\b',
      caseSensitive: false,
    );

    void scanNodeForPageType(Object? node, [int depth = 0]) {
      if (depth > 8 || node == null) return;
      if (node is Map) {
        final browse = asJsonMap(node['browseEndpoint']);
        if (browse != null) {
          final bid = asNonEmptyString(browse['browseId']);
          final pType = extractMusicPageType(browse);
          if (pType == 'MUSIC_PAGE_TYPE_ALBUM' ||
              (bid != null && bid.startsWith('MPREb'))) {
            sawExplicitAlbumSignal = true;
            if (bid != null && bid.startsWith('MPREb')) {
              headerAlbumBrowseId ??= bid;
            }
          }
        }
        final watchPlaylist = asJsonMap(node['watchPlaylistEndpoint']);
        if (watchPlaylist != null) {
          final pid = asNonEmptyString(watchPlaylist['playlistId']);
          if (pid != null) {
            if (pid.startsWith('OLAK5uy_')) {
              sawExplicitAlbumSignal = true;
            } else if (pid.startsWith('PL') ||
                pid.startsWith('RD') ||
                pid == 'LM') {
              sawExplicitPlaylistSignal = true;
            }
          }
        }
        for (final entry in node.entries) {
          if (entry.key == 'contents' || entry.key == 'items') continue;
          scanNodeForPageType(entry.value, depth + 1);
        }
      } else if (node is List) {
        for (final item in node) {
          scanNodeForPageType(item, depth + 1);
        }
      }
    }

    int? parseHeaderTrackCount(Object? textObj) {
      final raw = extractRunsText(textObj);
      if (raw == null || raw.isEmpty) return null;
      final match = RegExp(
        r'(\d[\d,.\u00A0\s]*)\s+(?:songs?|tracks?|videos?|episodes?|items?|şarkı|parça|video|canciones?|pistas?|titel|músicas?|faixas?|titres?|morceaux?|трек\w*|пес\w*)',
        caseSensitive: false,
      ).firstMatch(raw);
      if (match == null) return null;
      final digits = match.group(1)!.replaceAll(RegExp(r'[^\d]'), '');
      final parsed = int.tryParse(digits);
      return (parsed != null && parsed > 0) ? parsed : null;
    }

    void inspectHeader(Map<String, dynamic> header) {
      headerTitle ??= extractRunsText(header['title']);
      playlistTrackCount ??=
          parseHeaderTrackCount(header['secondSubtitle']) ??
          parseHeaderTrackCount(header['subtitle']);
      final subText = extractRunsText(header['subtitle']) ?? '';
      if (subText.isNotEmpty) {
        if (playlistTypeSubtitleRegex.hasMatch(subText)) {
          sawExplicitPlaylistSignal = true;
        }
        final parts = subText
            .split(RegExp(r'\s*[•·]\s*'))
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty);
        for (final part in parts) {
          if (albumTypeSubtitleRegex.hasMatch(part)) {
            sawExplicitAlbumSignal = true;
          } else if (RegExp(r'^\d{4}$').hasMatch(part)) {
            headerAlbumYear ??= int.tryParse(part);
          }
        }
      }
      scanNodeForPageType(header['buttons']);
      scanNodeForPageType(header['menu']);
      final description = asJsonMap(header['description']);
      final shelf = asJsonMap(description?['musicDescriptionShelfRenderer']);
      playlistDescription ??= extractRunsText(
        shelf?['description'] ?? description,
      );
      final editHeader = asJsonMap(header['editHeader']);
      final editRenderer = asJsonMap(
        editHeader?['musicPlaylistEditHeaderRenderer'],
      );
      if (editRenderer != null) {
        sawEditableHeader = true;
        sawExplicitPlaylistSignal = true;
      }
      playlistPrivacy ??=
          _normalizePrivacyStatus(editRenderer?['privacy']) ??
          _normalizePrivacyStatus(header['privacy']) ??
          _normalizePrivacyStatus(header['privacyStatus']);
      if (headerThumbnails.isEmpty) {
        headerThumbnails = extractThumbnails(
          header['thumbnail'] ?? header['foregroundThumbnail'],
        );
      }
      if (headerArtists.isEmpty) {
        final strapline = parseBylineRuns(header['straplineTextOne']);
        if (strapline.artists.isNotEmpty) {
          headerArtists = strapline.artists;
        } else {
          final sub = parseBylineRuns(header['subtitle']);
          if (sub.artists.isNotEmpty) {
            headerArtists = sub.artists;
          }
        }
      }
    }

    bool isVerifiedAlbumPage() {
      if (sawEditableHeader ||
          sawPlaylistShelf ||
          sawExplicitPlaylistSignal ||
          isEditablePlaylist == true) {
        return false;
      }
      return sawExplicitAlbumSignal;
    }

    Track enrichTrack(Track track) {
      // ONLY verified Album / Single / EP pages may inherit page-level album,
      // primary artist, or album cover onto tracks missing row-level fields.
      // User playlists, auto-playlists, mixes, and radios must NEVER pollute
      // Track.album, Track.artists, or Track.thumbnails.
      final verifiedAlbum = isVerifiedAlbumPage();
      final needsThumb =
          verifiedAlbum &&
          track.thumbnails.isEmpty &&
          headerThumbnails.isNotEmpty;
      final needsArtists =
          verifiedAlbum && track.artists.isEmpty && headerArtists.isNotEmpty;
      final needsAlbum =
          verifiedAlbum &&
          track.album == null &&
          headerTitle != null &&
          headerTitle!.isNotEmpty;
      final needsAlbumId =
          verifiedAlbum &&
          track.album != null &&
          (track.album!.id == null || track.album!.id!.isEmpty) &&
          headerAlbumBrowseId != null &&
          track.album!.name.trim().toLowerCase() ==
              (headerTitle?.trim().toLowerCase() ?? '');
      if (!needsThumb && !needsArtists && !needsAlbum && !needsAlbumId) {
        return track;
      }
      final headerAlbumArtist = headerArtists.isNotEmpty
          ? headerArtists.map((a) => a.name).join(', ')
          : null;
      final pageSource =
          (headerAlbumBrowseId != null && headerAlbumBrowseId!.isNotEmpty)
          ? AlbumMetadataSource.verifiedYoutubeId
          : AlbumMetadataSource.verifiedAlbumPage;
      final resolvedAlbum = needsAlbum
          ? AlbumRef(
              id: headerAlbumBrowseId,
              name: headerTitle!,
              year: headerAlbumYear,
              albumArtist: headerAlbumArtist,
              source: pageSource,
            )
          : (needsAlbumId
                ? AlbumRef(
                    id: headerAlbumBrowseId,
                    name: track.album!.name,
                    year: track.album!.year ?? headerAlbumYear,
                    albumArtist: track.album!.albumArtist ?? headerAlbumArtist,
                    isCompilation: track.album!.isCompilation,
                    musicBrainzAlbumId: track.album!.musicBrainzAlbumId,
                    source: pageSource,
                  )
                : track.album);
      return Track(
        videoId: track.videoId,
        setVideoId: track.setVideoId,
        title: track.title,
        artists: needsArtists ? headerArtists : track.artists,
        album: resolvedAlbum,
        duration: track.duration,
        thumbnails: needsThumb ? headerThumbnails : track.thumbnails,
        explicit: track.explicit,
        videoType: track.videoType,
        itagHint: track.itagHint,
        likeStatus: track.likeStatus,
        pairedVideoId: track.pairedVideoId,
        isVideo: track.isVideo,
        subtitle: track.subtitle,
      );
    }

    final topHeader = asJsonMap(json['header']);
    final detailHeader =
        asJsonMap(topHeader?['musicDetailHeaderRenderer']) ??
        asJsonMap(topHeader?['musicResponsiveHeaderRenderer']) ??
        asJsonMap(topHeader?['musicEditablePlaylistDetailHeaderRenderer']);
    if (topHeader?['musicEditablePlaylistDetailHeaderRenderer'] != null ||
        (detailHeader != null &&
            _nodeIndicatesEditablePlaylist(detailHeader))) {
      sawEditableHeader = true;
      sawExplicitPlaylistSignal = true;
      isEditablePlaylist = true;
    } else if (topHeader?['musicDetailHeaderRenderer'] != null ||
        topHeader?['musicResponsiveHeaderRenderer'] != null) {
      isEditablePlaylist ??= false;
    }
    if (detailHeader != null) {
      inspectHeader(detailHeader);
      final innerHeader = asJsonMap(detailHeader['header']);
      final innerResponsive =
          asJsonMap(innerHeader?['musicResponsiveHeaderRenderer']) ??
          asJsonMap(innerHeader?['musicDetailHeaderRenderer']);
      if (innerResponsive != null) {
        inspectHeader(innerResponsive);
      }
    }

    void walkShelfContents(
      List<dynamic> contents, {
      bool inPlaylistShelf = false,
      bool fromContinuation = false,
    }) {
      for (final raw in contents) {
        final map = asJsonMap(raw);
        if (map == null) continue;

        if (map.containsKey('continuationItemRenderer')) {
          final token = extractContinuationItemToken([map]);
          if (token != null) {
            if (inPlaylistShelf || fromContinuation) {
              playlistShelfContinuation ??= token;
            } else {
              fallbackContinuation ??= token;
            }
          }
          continue;
        }

        final responsiveHeader = asJsonMap(
          map['musicResponsiveHeaderRenderer'],
        );
        if (responsiveHeader != null) {
          if (_nodeIndicatesEditablePlaylist(responsiveHeader)) {
            isEditablePlaylist = true;
          } else {
            isEditablePlaylist ??= false;
          }
          inspectHeader(responsiveHeader);
          continue;
        }

        final editableHeader = asJsonMap(
          map['musicEditablePlaylistDetailHeaderRenderer'],
        );
        if (editableHeader != null) {
          sawEditableHeader = true;
          sawExplicitPlaylistSignal = true;
          isEditablePlaylist = true;
          inspectHeader(editableHeader);
          final inner = asJsonMap(editableHeader['header']);
          final innerResp =
              asJsonMap(inner?['musicResponsiveHeaderRenderer']) ??
              asJsonMap(inner?['musicDetailHeaderRenderer']);
          if (innerResp != null) inspectHeader(innerResp);
          continue;
        }

        final responsive = asJsonMap(map['musicResponsiveListItemRenderer']);
        if (responsive != null) {
          final track = extractTrackFromResponsiveListItem(responsive);
          if (track != null) {
            tracks.add(track);
          }
          continue;
        }

        final twoRow = asJsonMap(map['musicTwoRowItemRenderer']);
        if (twoRow != null) {
          final parsed = HomeAdapter.parseTwoRowItem(twoRow);
          if (parsed is FeedTrack) {
            tracks.add(parsed.track);
          }
          continue;
        }

        final playlistShelf = asJsonMap(map['musicPlaylistShelfRenderer']);
        if (playlistShelf != null) {
          sawPlaylistShelf = true;
          playlistShelfContinuation ??= extractContinuationToken(
            playlistShelf['continuations'],
          );
          walkShelfContents(
            asJsonList(playlistShelf['contents']),
            inPlaylistShelf: true,
            fromContinuation: fromContinuation,
          );
          continue;
        }

        final musicShelf = asJsonMap(map['musicShelfRenderer']);
        if (musicShelf != null) {
          // Once a dedicated `musicPlaylistShelfRenderer` was parsed on this
          // playlist page, skip trailing sibling `musicShelfRenderer` blocks
          // (such as YouTube Music's "Suggestions" shelf) so recommended songs
          // are never appended into the playlist's real track list.
          if (sawPlaylistShelf && !inPlaylistShelf && !fromContinuation) {
            continue;
          }
          final shelfToken = extractContinuationToken(
            musicShelf['continuations'],
          );
          if (inPlaylistShelf || fromContinuation) {
            playlistShelfContinuation ??= shelfToken;
          } else {
            fallbackContinuation ??= shelfToken;
          }
          walkShelfContents(
            asJsonList(musicShelf['contents']),
            inPlaylistShelf: inPlaylistShelf,
            fromContinuation: fromContinuation,
          );
          continue;
        }

        final carousel = asJsonMap(map['musicCarouselShelfRenderer']);
        if (carousel != null) {
          if (sawPlaylistShelf && !inPlaylistShelf && !fromContinuation) {
            continue;
          }
          walkShelfContents(
            asJsonList(carousel['contents']),
            inPlaylistShelf: inPlaylistShelf,
            fromContinuation: fromContinuation,
          );
          continue;
        }

        final grid = asJsonMap(map['gridRenderer']);
        if (grid != null) {
          walkShelfContents(
            asJsonList(grid['items']),
            inPlaylistShelf: inPlaylistShelf,
            fromContinuation: fromContinuation,
          );
          continue;
        }

        final itemSection = asJsonMap(map['itemSectionRenderer']);
        if (itemSection != null) {
          final sectionToken = extractContinuationToken(
            itemSection['continuations'],
          );
          if (inPlaylistShelf || fromContinuation) {
            playlistShelfContinuation ??= sectionToken;
          } else {
            fallbackContinuation ??= sectionToken;
          }
          walkShelfContents(
            asJsonList(itemSection['contents']),
            inPlaylistShelf: inPlaylistShelf,
            fromContinuation: fromContinuation,
          );
          continue;
        }
      }
    }

    // 1. Modern WEB_REMIX continuation responses (`onResponseReceivedActions`,
    //    `onResponseReceivedCommands`, and `onResponseReceivedEndpoints`).
    for (final key in const [
      'onResponseReceivedActions',
      'onResponseReceivedCommands',
      'onResponseReceivedEndpoints',
    ]) {
      for (final rawAction in asJsonList(json[key])) {
        final action = asJsonMap(rawAction);
        if (action == null) continue;
        final append = asJsonMap(action['appendContinuationItemsAction']);
        if (append != null) {
          walkShelfContents(
            asJsonList(append['continuationItems']),
            fromContinuation: true,
          );
        }
        final reload = asJsonMap(action['reloadContinuationItemsCommand']);
        if (reload != null) {
          walkShelfContents(
            asJsonList(reload['continuationItems']),
            fromContinuation: true,
          );
        }
      }
    }

    // 2. Classic `continuationContents` payloads.
    final contContents = asJsonMap(json['continuationContents']);
    if (contContents != null) {
      for (final key in const [
        'musicPlaylistShelfContinuation',
        'musicShelfContinuation',
      ]) {
        final shelfCont = asJsonMap(contContents[key]);
        if (shelfCont != null) {
          playlistShelfContinuation ??= extractContinuationToken(
            shelfCont['continuations'],
          );
          walkShelfContents(
            asJsonList(shelfCont['contents']),
            fromContinuation: true,
          );
        }
      }
      final sectionCont = asJsonMap(contContents['sectionListContinuation']);
      if (sectionCont != null) {
        fallbackContinuation ??= extractContinuationToken(
          sectionCont['continuations'],
        );
        walkShelfContents(asJsonList(sectionCont['contents']));
      }
      final gridCont = asJsonMap(contContents['gridContinuation']);
      if (gridCont != null) {
        playlistShelfContinuation ??= extractContinuationToken(
          gridCont['continuations'],
        );
        walkShelfContents(
          asJsonList(gridCont['items']),
          fromContinuation: true,
        );
      }
    }

    // 3. Initial single-column and two-column browse responses.
    final contents = asJsonMap(json['contents']);
    final singleCol = asJsonMap(contents?['singleColumnBrowseResultsRenderer']);
    for (final rawTab in asJsonList(singleCol?['tabs'])) {
      final tabRenderer = asJsonMap(asJsonMap(rawTab)?['tabRenderer']);
      final tabContent = asJsonMap(tabRenderer?['content']);
      final sectionList = asJsonMap(tabContent?['sectionListRenderer']);
      if (sectionList != null) {
        fallbackContinuation ??= extractContinuationToken(
          sectionList['continuations'],
        );
        walkShelfContents(asJsonList(sectionList['contents']));
      }
    }

    // Walk tabs before secondaryContents so album/playlist header metadata
    // (artwork & primary artist) is collected before enriching track rows.
    final twoCol = asJsonMap(contents?['twoColumnBrowseResultsRenderer']);
    for (final rawTab in asJsonList(twoCol?['tabs'])) {
      final tabRenderer = asJsonMap(asJsonMap(rawTab)?['tabRenderer']);
      final tabContent = asJsonMap(tabRenderer?['content']);
      final sectionList = asJsonMap(tabContent?['sectionListRenderer']);
      if (sectionList != null) {
        fallbackContinuation ??= extractContinuationToken(
          sectionList['continuations'],
        );
        walkShelfContents(asJsonList(sectionList['contents']));
      }
    }
    final secondary = asJsonMap(twoCol?['secondaryContents']);
    final secondarySection = asJsonMap(secondary?['sectionListRenderer']);
    if (secondarySection != null) {
      fallbackContinuation ??= extractContinuationToken(
        secondarySection['continuations'],
      );
      walkShelfContents(asJsonList(secondarySection['contents']));
    }

    final resolvedContinuation = sawPlaylistShelf
        ? playlistShelfContinuation
        : (playlistShelfContinuation ?? fallbackContinuation);

    return RadioPage(
      tracks: List.unmodifiable(tracks.map(enrichTrack)),
      playlistTitle: headerTitle,
      playlistThumbnails: List<Thumbnail>.unmodifiable(headerThumbnails),
      playlistTrackCount: playlistTrackCount,
      playlistDescription: playlistDescription,
      playlistPrivacy: playlistPrivacy,
      isEditablePlaylist: isEditablePlaylist,
      continuation: resolvedContinuation,
    );
  }
}

Track? extractTrackFromResponsiveListItem(Map<String, dynamic> renderer) {
  final flexColumns = asJsonList(renderer['flexColumns']);
  if (flexColumns.isEmpty) {
    return null;
  }

  final firstCol = asJsonMap(
    asJsonMap(flexColumns[0])?['musicResponsiveListItemFlexColumnRenderer'],
  );
  final titleObj = asJsonMap(firstCol?['text']);
  final title = extractRunsText(titleObj);
  if (title == null) {
    return null;
  }

  final thumbnails = extractThumbnails(renderer['thumbnail']);

  Map<String, dynamic>? watchEndpoint;
  final titleRuns = asJsonList(titleObj?['runs']);
  if (titleRuns.isNotEmpty) {
    final firstRunNav = asJsonMap(
      asJsonMap(titleRuns.first)?['navigationEndpoint'],
    );
    watchEndpoint = asJsonMap(firstRunNav?['watchEndpoint']);
  }

  if (watchEndpoint == null) {
    final overlay = asJsonMap(renderer['overlay']);
    final thumbOverlay = asJsonMap(
      overlay?['musicItemThumbnailOverlayRenderer'],
    );
    final playBtn = asJsonMap(
      asJsonMap(thumbOverlay?['content'])?['musicPlayButtonRenderer'],
    );
    final playNav = asJsonMap(playBtn?['playNavigationEndpoint']);
    watchEndpoint = asJsonMap(playNav?['watchEndpoint']);
  }

  final playlistItemData = asJsonMap(renderer['playlistItemData']);
  final videoId =
      asNonEmptyString(watchEndpoint?['videoId']) ??
      asNonEmptyString(playlistItemData?['videoId']);
  if (videoId == null) {
    return null;
  }

  final secondCol = flexColumns.length > 1
      ? asJsonMap(
          asJsonMap(
            flexColumns[1],
          )?['musicResponsiveListItemFlexColumnRenderer'],
        )
      : null;
  final byline = parseBylineRuns(secondCol?['text']);

  // On YouTube Music playlist rows, the verified album link lives in
  // `flexColumns[2]` (e.g. `MPREb_...` / `MUSIC_PAGE_TYPE_ALBUM`). Extract it
  // explicitly without mistaking trailing play-count columns for artists.
  var resolvedAlbum = byline.album;
  if (resolvedAlbum == null && flexColumns.length > 2) {
    for (final col in flexColumns.skip(2)) {
      final colRenderer = asJsonMap(
        asJsonMap(col)?['musicResponsiveListItemFlexColumnRenderer'],
      );
      final parsedCol = parseBylineRuns(colRenderer?['text']);
      if (parsedCol.album != null) {
        resolvedAlbum = parsedCol.album;
        break;
      }
    }
  }
  if (resolvedAlbum == null) {
    final menuItems = asJsonList(
      asJsonMap(asJsonMap(renderer['menu'])?['menuRenderer'])?['items'],
    );
    for (final rawItem in menuItems) {
      final navItem = asJsonMap(
        asJsonMap(rawItem)?['menuNavigationItemRenderer'],
      );
      final browse = asJsonMap(
        asJsonMap(navItem?['navigationEndpoint'])?['browseEndpoint'],
      );
      final browseId = asNonEmptyString(browse?['browseId']);
      final pageType = extractMusicPageType(browse);
      if (browseId != null &&
          (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
              browseId.startsWith('MPREb'))) {
        final colText = flexColumns.length > 2
            ? extractRunsText(
                asJsonMap(
                  asJsonMap(
                    flexColumns[2],
                  )?['musicResponsiveListItemFlexColumnRenderer'],
                )?['text'],
              )
            : null;
        if (colText != null && colText.isNotEmpty) {
          resolvedAlbum = AlbumRef(
            id: browseId,
            name: colText,
            source: AlbumMetadataSource.verifiedYoutubeId,
          );
        }
        break;
      }
    }
  }

  var duration = byline.duration;
  if (duration == Duration.zero) {
    for (final fixed in asJsonList(renderer['fixedColumns'])) {
      final fixedRenderer = asJsonMap(
        asJsonMap(fixed)?['musicResponsiveListItemFixedColumnRenderer'],
      );
      final parsed = parseDurationText(extractRunsText(fixedRenderer?['text']));
      if (parsed > Duration.zero) {
        duration = parsed;
        break;
      }
    }
  }

  return Track(
    videoId: videoId,
    setVideoId: asNonEmptyString(
      playlistItemData?['playlistSetVideoId'] ??
          playlistItemData?['setVideoId'] ??
          watchEndpoint?['playlistSetVideoId'],
    ),
    title: title,
    artists: byline.artists,
    album: resolvedAlbum,
    duration: duration,
    thumbnails: thumbnails,
    explicit: hasExplicitBadge(renderer['badges']),
    videoType: extractMusicVideoType(watchEndpoint),
    likeStatus: extractLikeStatus(renderer),
  );
}

/// Defensively extracts YouTube Music `LIKE` / `DISLIKE` / `INDIFFERENT` status
/// from a track renderer (or its `menu.menuRenderer` like button).
TrackRating? extractLikeStatus(Map<String, dynamic> renderer) {
  TrackRating? parseRaw(String? raw) {
    return switch (raw?.trim().toUpperCase()) {
      'LIKE' => TrackRating.liked,
      'DISLIKE' => TrackRating.disliked,
      'INDIFFERENT' => TrackRating.none,
      _ => null,
    };
  }

  final direct = parseRaw(asNonEmptyString(renderer['likeStatus']));
  if (direct != null) return direct;

  final menu = asJsonMap(asJsonMap(renderer['menu'])?['menuRenderer']);
  if (menu != null) {
    for (final rawBtn in asJsonList(menu['topLevelButtons'])) {
      final likeBtn = asJsonMap(asJsonMap(rawBtn)?['likeButtonRenderer']);
      final status = parseRaw(asNonEmptyString(likeBtn?['likeStatus']));
      if (status != null) return status;
    }
  }
  return null;
}

Map<String, dynamic>? asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return null;
}

List<dynamic> asJsonList(Object? value) {
  return value is List ? value : const [];
}

String? asNonEmptyString(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return null;
}

int? asIntValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

double? asDoubleValue(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

/// Concatenates `runs[].text` or falls back to `simpleText`.
String? extractRunsText(Object? textObject) {
  final map = asJsonMap(textObject);
  if (map == null) {
    return asNonEmptyString(textObject);
  }
  final simple = asNonEmptyString(map['simpleText']);
  if (simple != null) {
    return simple;
  }
  final runs = asJsonList(map['runs']);
  if (runs.isEmpty) {
    return null;
  }
  final buffer = StringBuffer();
  for (final run in runs) {
    final runMap = asJsonMap(run);
    final text = runMap?['text'];
    if (text is String) {
      buffer.write(text);
    }
  }
  final joined = buffer.toString().trim();
  return joined.isEmpty ? null : joined;
}

List<Thumbnail> extractThumbnails(Object? container) {
  final map = asJsonMap(container);
  if (map == null) {
    return const [];
  }

  List<dynamic> rawList = asJsonList(map['thumbnails']);
  if (rawList.isEmpty) {
    final innerThumb = asJsonMap(map['thumbnail']);
    rawList = asJsonList(innerThumb?['thumbnails']);
  }
  if (rawList.isEmpty) {
    final musicThumb = asJsonMap(map['musicThumbnailRenderer']);
    final innerThumb = asJsonMap(musicThumb?['thumbnail']);
    rawList = asJsonList(innerThumb?['thumbnails']);
  }

  final out = <Thumbnail>[];
  for (final entry in rawList) {
    final item = asJsonMap(entry);
    final url = asNonEmptyString(item?['url']);
    if (url == null) continue;
    out.add(
      Thumbnail(
        url: url,
        width: asIntValue(item?['width']) ?? 0,
        height: asIntValue(item?['height']) ?? 0,
      ),
    );
  }
  return List.unmodifiable(out);
}

/// Parses duration strings like `3:45` or `1:02:03` into a [Duration].
Duration parseDurationText(String? text) {
  if (text == null) {
    return Duration.zero;
  }
  final trimmed = text.trim();
  if (trimmed.isEmpty || !trimmed.contains(':')) {
    return Duration.zero;
  }
  final parts = trimmed.split(':');
  if (parts.length < 2 || parts.length > 3) {
    return Duration.zero;
  }
  final nums = <int>[];
  for (final p in parts) {
    final parsed = int.tryParse(p.trim());
    if (parsed == null || parsed < 0) {
      return Duration.zero;
    }
    nums.add(parsed);
  }
  if (nums.length == 2) {
    return Duration(minutes: nums[0], seconds: nums[1]);
  }
  return Duration(hours: nums[0], minutes: nums[1], seconds: nums[2]);
}

/// Extracts the first next-page continuation token from a `continuations` array.
///
/// Deliberately ignores `reloadContinuationData`, which YouTube Music uses for
/// live chip/view refreshes rather than next-page pagination.
String? extractContinuationToken(Object? continuations) {
  for (final entry in asJsonList(continuations)) {
    final map = asJsonMap(entry);
    if (map == null) continue;
    for (final key in const [
      'nextContinuationData',
      'nextRadioContinuationData',
    ]) {
      final data = asJsonMap(map[key]);
      final token = asNonEmptyString(data?['continuation']);
      if (token != null) {
        return token;
      }
    }
  }
  return null;
}

/// Extracts the first pagination token from a `continuationItemRenderer` entry
/// inside a `contents` / `items` / `continuationItems` array.
String? extractContinuationItemToken(Object? contents) {
  String? extractFromCommand(Map<String, dynamic>? cmd) {
    if (cmd == null) return null;
    final direct = asNonEmptyString(
      asJsonMap(cmd['continuationCommand'])?['token'],
    );
    if (direct != null) return direct;
    final getCont = asNonEmptyString(
      asJsonMap(cmd['getContinuationCommand'])?['token'],
    );
    if (getCont != null) return getCont;
    final executor = asJsonMap(cmd['commandExecutorCommand']);
    if (executor != null) {
      for (final raw in asJsonList(executor['commands'])) {
        final nested = extractFromCommand(asJsonMap(raw));
        if (nested != null) return nested;
      }
    }
    return null;
  }

  for (final entry in asJsonList(contents)) {
    final item = asJsonMap(asJsonMap(entry)?['continuationItemRenderer']);
    if (item == null) continue;
    final endpoint = asJsonMap(item['continuationEndpoint']);
    final token = extractFromCommand(endpoint);
    if (token != null) return token;

    final btn = asJsonMap(asJsonMap(item['button'])?['buttonRenderer']);
    final btnCmd =
        asJsonMap(btn?['command']) ?? asJsonMap(btn?['navigationEndpoint']);
    final btnToken = extractFromCommand(btnCmd);
    if (btnToken != null) return btnToken;
  }
  return null;
}

bool hasExplicitBadge(Object? badges) {
  for (final entry in asJsonList(badges)) {
    final map = asJsonMap(entry);
    final badge = asJsonMap(map?['musicInlineBadgeRenderer']);
    final iconType = asNonEmptyString(asJsonMap(badge?['icon'])?['iconType']);
    if (iconType == 'MUSIC_EXPLICIT_BADGE') {
      return true;
    }
  }
  return false;
}

String? extractMusicPageType(Map<String, dynamic>? browseEndpoint) {
  if (browseEndpoint == null) {
    return null;
  }
  final configs = asJsonMap(
    browseEndpoint['browseEndpointContextSupportedConfigs'],
  );
  final musicConfig = asJsonMap(configs?['browseEndpointContextMusicConfig']);
  return asNonEmptyString(musicConfig?['pageType']);
}

String? extractMusicVideoType(Map<String, dynamic>? watchEndpoint) {
  if (watchEndpoint == null) {
    return null;
  }
  final configs = asJsonMap(
    watchEndpoint['watchEndpointMusicSupportedConfigs'],
  );
  final musicConfig = asJsonMap(configs?['watchEndpointMusicConfig']);
  return asNonEmptyString(musicConfig?['musicVideoType']);
}

final class BylineMetadata {
  const BylineMetadata({
    required this.artists,
    this.album,
    this.year,
    this.duration = Duration.zero,
  });

  final List<ArtistRef> artists;
  final AlbumRef? album;
  final int? year;
  final Duration duration;
}

/// Credits can move between columns or separate bylines across search layouts.
/// Prefer explicit artist links and never borrow credits from a neighboring row.
BylineMetadata parseTrackByline(Map<String, dynamic> renderer) {
  final fields = <Object?>[
    for (final column in asJsonList(renderer['flexColumns']).skip(1))
      asJsonMap(
        asJsonMap(column)?['musicResponsiveListItemFlexColumnRenderer'],
      )?['text'],
    renderer['subtitle'],
    renderer['longBylineText'],
    renderer['shortBylineText'],
    renderer['secondSubtitle'],
    renderer['straplineTextOne'],
  ];
  final parts = fields
      .whereType<Map<String, dynamic>>()
      .map(parseBylineRuns)
      .toList();
  final linked = parts.where((p) => p.artists.firstOrNull?.id != null);
  final credits =
      linked.firstOrNull ??
      parts.where((p) => p.artists.isNotEmpty).firstOrNull;
  return BylineMetadata(
    artists: credits?.artists ?? const [],
    album: parts.map((p) => p.album).nonNulls.firstOrNull,
    duration:
        parts
            .map((p) => p.duration)
            .where((d) => d > Duration.zero)
            .firstOrNull ??
        Duration.zero,
  );
}

String? creditedSubtitle(String? subtitle, List<ArtistRef> artists) {
  if (artists.isEmpty) return subtitle;
  final credit = artists.map((a) => a.name).join(', ');
  if (subtitle == null || subtitle.trim().isEmpty) return credit;
  final parts = subtitle.split(RegExp(r'\s*[•·]\s*'));
  if (parts.any(
    (part) => part.toLowerCase().contains(artists.first.name.toLowerCase()),
  )) {
    return subtitle;
  }
  parts.insert(_isTypeLabel(parts.first) ? 1 : 0, credit);
  return parts.join(' · ');
}

/// Extracts artists, album, year, and duration defensively from YouTube Music `runs`.
BylineMetadata parseBylineRuns(Object? textObject) {
  final map = asJsonMap(textObject);
  final runs = asJsonList(map?['runs']);
  if (runs.isEmpty && map?['simpleText'] == null) {
    return const BylineMetadata(artists: []);
  }

  final artists = <ArtistRef>[];
  final fallbackPlainTexts = <String>[];
  String? albumId;
  String? albumName;
  int? year;
  var duration = Duration.zero;

  final entries = runs.isEmpty
      ? [
          {'text': map?['simpleText']},
        ]
      : runs;
  for (final entry in entries) {
    final run = asJsonMap(entry);
    final text = asNonEmptyString(run?['text']);
    if (text == null || _isSeparatorText(text)) {
      continue;
    }

    final nav = asJsonMap(run?['navigationEndpoint']);
    final browse = asJsonMap(nav?['browseEndpoint']);
    final browseId = asNonEmptyString(browse?['browseId']);
    final pageType = extractMusicPageType(browse);

    if (pageType == 'MUSIC_PAGE_TYPE_ARTIST' ||
        pageType == 'MUSIC_PAGE_TYPE_USER_CHANNEL' ||
        (browseId != null &&
            (browseId.startsWith('UC') || browseId.startsWith('MPLA')))) {
      artists.add(ArtistRef(id: browseId, name: text));
      continue;
    }

    if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' ||
        (browseId != null && browseId.startsWith('MPREb'))) {
      albumId = browseId;
      albumName = text;
      continue;
    }

    if (browse != null) continue;
    for (final part in text.split(RegExp(r'\s*[•·]\s*'))) {
      final token = part.trim();
      if (token.isEmpty || _isSeparatorText(token)) continue;
      if (RegExp(r'^\d{4}$').hasMatch(token)) {
        year = int.tryParse(token);
      } else if (RegExp(r'^\d{1,2}:\d{2}(?::\d{2})?$').hasMatch(token)) {
        duration = parseDurationText(token);
      } else if (!_isMetadataNoise(token)) {
        fallbackPlainTexts.add(token);
      }
    }
  }

  if (artists.isEmpty && fallbackPlainTexts.isNotEmpty) {
    artists.add(ArtistRef(name: fallbackPlainTexts.first));
  }

  final album = albumName != null
      ? AlbumRef(
          id: albumId,
          name: albumName,
          year: year,
          source: (albumId != null && albumId.isNotEmpty)
              ? AlbumMetadataSource.verifiedYoutubeId
              : AlbumMetadataSource.structuredTrackMeta,
        )
      : null;

  return BylineMetadata(
    artists: List.unmodifiable(artists),
    album: album,
    year: year,
    duration: duration,
  );
}

/// Extracts the artist `browseId` from a track renderer's `menu.menuRenderer.items`
/// ("Go to artist" / localized equivalent) when present.
String? extractMenuArtistBrowseId(Map<String, dynamic> renderer) {
  final menu = asJsonMap(asJsonMap(renderer['menu'])?['menuRenderer']);
  for (final raw in asJsonList(menu?['items'])) {
    final navItem = asJsonMap(asJsonMap(raw)?['menuNavigationItemRenderer']);
    if (navItem == null) continue;
    final browse = asJsonMap(
      asJsonMap(navItem['navigationEndpoint'])?['browseEndpoint'],
    );
    final browseId = asNonEmptyString(browse?['browseId']);
    if (browseId == null) continue;
    final pageType = extractMusicPageType(browse);
    final iconType = asNonEmptyString(asJsonMap(navItem['icon'])?['iconType']);
    if (pageType == 'MUSIC_PAGE_TYPE_ARTIST' ||
        pageType == 'MUSIC_PAGE_TYPE_USER_CHANNEL' ||
        iconType == 'ARTIST') {
      return browseId;
    }
  }
  return null;
}

bool _isSeparatorText(String text) {
  return text == '•' || text == ',' || text == '&' || text == '·';
}

bool _isTypeLabel(String text) => const {
  'song',
  'video',
  'music video',
  'album',
  'single',
  'ep',
  'playlist',
  'artist',
  'şarkı',
  'şarki',
  'video klip',
  'müzik videosu',
  'albüm',
  'çalma listesi',
  'sanatçı',
  'canción',
  'titel',
  'música',
  'titre',
  'трек',
  'песня',
}.contains(text.trim().toLowerCase());

bool _isMetadataNoise(String text) {
  final lower = text.toLowerCase();
  return _isTypeLabel(lower) ||
      lower == 'unknown artist' ||
      lower == 'bilinmeyen sanatçı' ||
      lower.startsWith('aylık kitle') ||
      lower.startsWith('monthly audience') ||
      lower.endsWith(' oynatma') ||
      lower.endsWith(' dinlenme') ||
      lower.endsWith(' görüntüleme') ||
      lower.endsWith(' dinleyici') ||
      lower.endsWith(' abone') ||
      lower.endsWith(' play') ||
      lower.endsWith(' view') ||
      lower.endsWith(' plays') ||
      lower.endsWith(' views') ||
      lower.endsWith(' listeners') ||
      lower.endsWith(' subscribers');
}
