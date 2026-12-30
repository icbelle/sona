/// Modal dialog for importing public Spotify and Apple Music playlists into
/// the active YouTube Music library, keeping or customizing name & cover art.
///
/// Ownership: `lib/ui/widgets/`. Imports `lib/state/` and `lib/ui/` only; NEVER `lib/core/`.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/state/playlist_cover_store.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/app_controls.dart';
import 'package:ytmusic_client/ui/widgets/file_drop_zone.dart';
import 'package:ytmusic_client/ui/widgets/motion/notice_stack.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

Future<void> showPlaylistImportDialog(
  BuildContext context, {
  required AppState appState,
  required AppStrings strings,
  required ValueChanged<LibraryPlaylist> onOpenPlaylist,
  String? initialUrl,
  ExternalPlaylistInfo? preloadedPlaylist,
}) async {
  if (!appState.playlistImport.isBusy) {
    if (preloadedPlaylist != null) {
      appState.playlistImport.seedPreviewPlaylist(preloadedPlaylist);
    } else {
      appState.playlistImport.reset();
    }
  }
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _PlaylistImportDialog(
      appState: appState,
      strings: strings,
      onOpenPlaylist: onOpenPlaylist,
      initialUrl: initialUrl,
    ),
  );
}

final class _PlaylistImportDialog extends StatefulWidget {
  const _PlaylistImportDialog({
    required this.appState,
    required this.strings,
    required this.onOpenPlaylist,
    this.initialUrl,
  });

  final AppState appState;
  final AppStrings strings;
  final ValueChanged<LibraryPlaylist> onOpenPlaylist;
  final String? initialUrl;

  @override
  State<_PlaylistImportDialog> createState() => _PlaylistImportDialogState();
}

final class _PlaylistImportDialogState extends State<_PlaylistImportDialog> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();

  String _privacy = 'PRIVATE';
  String? _customCoverFileUri;
  bool _useSourceCover = true;
  bool _loadingDroppedCover = false;
  String? _hydratedSourceKey;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialUrl?.trim();
    if (initial != null && initial.isNotEmpty) {
      _urlController.text = initial;
    }
    _syncFromSnapshot(widget.appState.playlistImport.snapshot);
    widget.appState.playlistImport.addListener(_onImportStateChanged);
    if (initial != null &&
        initial.isNotEmpty &&
        widget.appState.playlistImport.snapshot.phase ==
            PlaylistImportPhase.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_fetchPlaylist());
      });
    }
  }

  @override
  void dispose() {
    widget.appState.playlistImport.removeListener(_onImportStateChanged);
    _urlController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _onImportStateChanged() {
    if (!mounted) return;
    _syncFromSnapshot(widget.appState.playlistImport.snapshot);
    setState(() {});
  }

  void _syncFromSnapshot(PlaylistImportSnapshot snap) {
    final source = snap.sourcePlaylist;
    if (source == null) {
      _hydratedSourceKey = null;
      return;
    }
    final key = '${source.provider.name}:${source.externalId}';
    if (_hydratedSourceKey != key) {
      _hydratedSourceKey = key;
      _titleController.text = source.title;
      _customCoverFileUri = null;
      _useSourceCover =
          source.coverUrl != null && source.coverUrl!.trim().isNotEmpty;
    }
  }

  void _showNotice(String message) {
    if (!mounted) return;
    AppToastHost.show(context, message: message);
  }

  Future<void> _pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty || !mounted) return;
      _urlController.text = text;
      _urlController.selection = TextSelection.collapsed(offset: text.length);
      setState(() {});
    } catch (_) {}
  }

  Future<void> _fetchPlaylist() async {
    final raw = _urlController.text.trim();
    if (raw.isEmpty) return;
    await widget.appState.playlistImport.fetchPlaylist(raw);
  }

  Future<void> _applyCoverPath(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(trimmed);
    final isWebUrl =
        uri != null &&
        (uri.isScheme('https') || uri.isScheme('http')) &&
        uri.host.isNotEmpty;
    if (isWebUrl && mounted) {
      setState(() => _loadingDroppedCover = true);
    }
    try {
      final file = await resolveDroppedImageToLocalFile(trimmed);
      if (!mounted) return;
      setState(() {
        _customCoverFileUri = file.uri.toString();
        _useSourceCover = false;
        _loadingDroppedCover = false;
      });
    } on FormatException {
      if (mounted) {
        setState(() => _loadingDroppedCover = false);
      }
      _showNotice(widget.strings.unsupportedCoverFormat);
    } catch (_) {
      if (mounted) {
        setState(() => _loadingDroppedCover = false);
      }
      _showNotice(widget.strings.writeFailure);
    }
  }

  Future<void> _pickCoverFile() async {
    try {
      final path = await const MethodChannel('ytmusic_client/window')
          .invokeMethod<String>('pickImageFile');
      if (path == null || path.isEmpty) return;
      await _applyCoverPath(path);
    } catch (_) {
      _showNotice(widget.strings.writeFailure);
    }
  }

  Future<void> _startImport(ExternalPlaylistInfo source) async {
    final enteredTitle = _titleController.text.trim();
    await widget.appState.playlistImport.importPlaylist(
      source: source,
      titleOverride: enteredTitle.isNotEmpty ? enteredTitle : source.title,
      privacyStatus: _privacy,
      customCoverFileUri: _customCoverFileUri,
      useSourceCover: _useSourceCover,
    );
  }

  String _providerLabel(LinkSourceProvider provider) => switch (provider) {
    LinkSourceProvider.spotify => 'Spotify',
    LinkSourceProvider.appleMusic => 'Apple Music',
    LinkSourceProvider.youtube => 'YouTube Music',
  };

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final snap = widget.appState.playlistImport.snapshot;
    final accent = AppPaletteColors.of(
      context,
      widget.appState.palette.palette,
    ).accent;
    final source = snap.sourcePlaylist;
    final hasSource =
        source != null &&
        (snap.phase == PlaylistImportPhase.ready ||
            snap.phase == PlaylistImportPhase.cancelled ||
            snap.phase == PlaylistImportPhase.error);

    Widget buildDialog(bool isDragHovering) {
      final Widget dialogBody;
      final List<Widget> actions;

      if (snap.phase == PlaylistImportPhase.matching ||
          snap.phase == PlaylistImportPhase.creating) {
        dialogBody = _buildProgressBody(snap, strings, accent);
        actions = [
          TextButton(
            key: const Key('playlist_import_cancel_button'),
            onPressed: widget.appState.playlistImport.cancel,
            child: Text(strings.cancel),
          ),
        ];
      } else if (snap.phase == PlaylistImportPhase.completed) {
        dialogBody = _buildCompletedBody(snap, strings);
        actions = [
          TextButton(
            key: const Key('playlist_import_close_button'),
            onPressed: () {
              widget.appState.playlistImport.reset();
              Navigator.of(context).pop();
            },
            child: Text(strings.importPlaylistCloseAction),
          ),
          if (snap.createdPlaylist != null)
            FilledButton(
              key: const Key('playlist_import_open_button'),
              onPressed: () {
                final created = snap.createdPlaylist!;
                widget.appState.playlistImport.reset();
                Navigator.of(context).pop();
                widget.onOpenPlaylist(created);
              },
              child: Text(strings.importPlaylistOpenAction),
            ),
        ];
      } else if (hasSource) {
        dialogBody = _buildCustomizeBody(
          source: source,
          snap: snap,
          strings: strings,
          accent: accent,
          isDragHovering: isDragHovering,
        );
        final titleValid = _titleController.text.trim().isNotEmpty;
        actions = [
          TextButton(
            key: const Key('playlist_import_back_button'),
            onPressed: () {
              _customCoverFileUri = null;
              _useSourceCover = true;
              widget.appState.playlistImport.reset();
            },
            child: Text(strings.importPlaylistBackAction),
          ),
          TextButton(
            onPressed: () {
              widget.appState.playlistImport.reset();
              Navigator.of(context).pop();
            },
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key('playlist_import_start_button'),
            onPressed: titleValid && !_loadingDroppedCover
                ? () => unawaited(_startImport(source))
                : null,
            child: Text(strings.importPlaylistStartAction),
          ),
        ];
      } else {
        dialogBody = _buildUrlStepBody(snap, strings, accent);
        final isFetching = snap.phase == PlaylistImportPhase.fetching;
        final canFetch = !isFetching && _urlController.text.trim().isNotEmpty;
        actions = [
          TextButton(
            onPressed: () {
              widget.appState.playlistImport.reset();
              Navigator.of(context).pop();
            },
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key('playlist_import_fetch_button'),
            onPressed: canFetch ? () => unawaited(_fetchPlaylist()) : null,
            child: Text(strings.importPlaylistFetchAction),
          ),
        ];
      }

      return AlertDialog(
        title: Row(
          children: [
            Icon(SonaIcons.download, size: 20, color: accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                strings.importPlaylistDialogTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        scrollable: true,
        content: SizedBox(width: 440, child: dialogBody),
        actions: actions,
      );
    }

    return PopScope(
      canPop: !snap.isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !widget.appState.playlistImport.isBusy) {
          widget.appState.playlistImport.reset();
        }
      },
      child: hasSource
          ? FileDropZone(
              key: const Key('playlist_import_cover_drop_zone'),
              acceptWindowDrop: true,
              onFileDropped: (path) => unawaited(_applyCoverPath(path)),
              onUnsupportedFile: () =>
                  _showNotice(strings.unsupportedCoverFormat),
              builder: (_, isDragHovering) => buildDialog(isDragHovering),
            )
          : buildDialog(false),
    );
  }

  Widget _buildUrlStepBody(
    PlaylistImportSnapshot snap,
    AppStrings strings,
    Color accent,
  ) {
    final isFetching = snap.phase == PlaylistImportPhase.fetching;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings.importPlaylistDialogSubtitle,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('playlist_import_url_field'),
                controller: _urlController,
                autofocus: true,
                enabled: !isFetching,
                decoration: InputDecoration(
                  labelText: strings.importPlaylistUrlLabel,
                  hintText: strings.importPlaylistUrlHint,
                  prefixIcon: const Icon(SonaIcons.link, size: 18),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (!isFetching && _urlController.text.trim().isNotEmpty) {
                    unawaited(_fetchPlaylist());
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton(
                key: const Key('playlist_import_paste_button'),
                onPressed: isFetching
                    ? null
                    : () => unawaited(_pasteFromClipboard()),
                child: Text(strings.importPlaylistPasteAction),
              ),
            ),
          ],
        ),
        if (isFetching) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.importPlaylistFetching,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (snap.phase == PlaylistImportPhase.error &&
            snap.errorMessage != null &&
            snap.errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 14),
          _ErrorBanner(message: snap.errorMessage!),
        ],
      ],
    );
  }

  Widget _buildCustomizeBody({
    required ExternalPlaylistInfo source,
    required PlaylistImportSnapshot snap,
    required AppStrings strings,
    required Color accent,
    required bool isDragHovering,
  }) {
    final effectivePreviewCover =
        _customCoverFileUri ?? (_useSourceCover ? source.coverUrl : null);
    final hasOriginalCover =
        source.coverUrl != null && source.coverUrl!.trim().isNotEmpty;
    final String coverHint;
    if (_loadingDroppedCover) {
      coverHint = strings.loading;
    } else if (_customCoverFileUri != null) {
      coverHint = strings.importPlaylistCustomCoverHint;
    } else if (_useSourceCover && hasOriginalCover) {
      coverHint = strings.importPlaylistOriginalCoverHint;
    } else {
      coverHint = strings.importPlaylistDefaultCoverHint;
    }

    final trackCountLabel = strings.localizeSubtitle(
      '${source.tracks.length} songs',
    );
    final providerText = _providerLabel(source.provider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cover picker / drop surface
        AnimatedContainer(
          key: const Key('playlist_import_cover_surface'),
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDragHovering
                ? accent.withValues(alpha: 0.12)
                : AppColors.card.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDragHovering
                  ? accent.withValues(alpha: 0.85)
                  : AppColors.border,
              width: isDragHovering ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: _loadingDroppedCover
                      ? null
                      : () => unawaited(_pickCoverFile()),
                  child: TrackArtwork(
                    url: effectivePreviewCover,
                    size: 68,
                    borderRadius: 8,
                    fallbackIcon: SonaIcons.playlist,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isDragHovering)
                      Row(
                        children: [
                          Icon(SonaIcons.image, size: 16, color: accent),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              strings.dropCoverHint,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TextButton.icon(
                            key: const Key('playlist_import_pick_cover'),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(SonaIcons.image, size: 16),
                            label: Text(strings.chooseCover),
                            onPressed: _loadingDroppedCover
                                ? null
                                : () => unawaited(_pickCoverFile()),
                          ),
                          if (hasOriginalCover &&
                              (_customCoverFileUri != null || !_useSourceCover))
                            TextButton(
                              key: const Key(
                                'playlist_import_use_original_cover',
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => setState(() {
                                _customCoverFileUri = null;
                                _useSourceCover = true;
                              }),
                              child: Text(
                                strings.importPlaylistUseOriginalCover,
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 4),
                    Text(
                      coverHint,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (effectivePreviewCover != null)
                IconButton(
                  key: const Key('playlist_import_clear_cover'),
                  tooltip: strings.delete,
                  onPressed: () => setState(() {
                    _customCoverFileUri = null;
                    _useSourceCover = false;
                  }),
                  icon: const Icon(SonaIcons.close, size: 18),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Editable playlist name (defaults to original source playlist name)
        TextField(
          key: const Key('playlist_import_title_field'),
          controller: _titleController,
          maxLength: 100,
          decoration: InputDecoration(labelText: strings.playlistTitleHint),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        // Privacy selector
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings.privacyLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              AppSegmentedControl<String>(
                key: const Key('playlist_import_privacy'),
                selected: _privacy,
                onSelected: (v) => setState(() => _privacy = v),
                options: [
                  AppSegmentOption(
                    value: 'PRIVATE',
                    label: strings.privacyPrivate,
                  ),
                  AppSegmentOption(
                    value: 'UNLISTED',
                    label: strings.privacyUnlisted,
                  ),
                  AppSegmentOption(
                    value: 'PUBLIC',
                    label: strings.privacyPublic,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Track preview header + list
        Row(
          children: [
            Text(
              strings.importPlaylistTracksPreviewTitle,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '$providerText · $trackCountLabel',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
        if (source.isTruncated) ...[
          const SizedBox(height: 6),
          Text(
            strings.importPlaylistTruncatedNotice(
              source.tracks.length,
              source.totalTrackCount!,
            ),
            style: TextStyle(
              fontSize: 11.5,
              color: accent.withValues(alpha: 0.9),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(maxHeight: 164),
          decoration: BoxDecoration(
            color: AppColors.card.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < source.tracks.length; index++) ...[
                  if (index > 0)
                    const Divider(height: 1, color: AppColors.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                source.tracks[index].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (source.tracks[index].artistLabel.isNotEmpty)
                                Text(
                                  source.tracks[index].artistLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (snap.phase == PlaylistImportPhase.cancelled) ...[
          const SizedBox(height: 12),
          Text(
            strings.importPlaylistCancelled,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
        ],
        if (snap.phase == PlaylistImportPhase.error &&
            snap.errorMessage != null &&
            snap.errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 12),
          _ErrorBanner(message: snap.errorMessage!),
        ],
      ],
    );
  }

  Widget _buildProgressBody(
    PlaylistImportSnapshot snap,
    AppStrings strings,
    Color accent,
  ) {
    final creating = snap.phase == PlaylistImportPhase.creating;
    final statusText = creating
        ? strings.importPlaylistCreatingStatus
        : strings.importPlaylistMatchingStatus(
            snap.processedCount,
            snap.totalCount,
            snap.matchedCount,
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            minHeight: 6,
            value: creating ? null : snap.matchProgress,
            color: accent,
            backgroundColor: AppColors.border,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          statusText,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (snap.sourcePlaylist != null) ...[
          const SizedBox(height: 6),
          Text(
            _titleController.text.trim().isNotEmpty
                ? _titleController.text.trim()
                : snap.sourcePlaylist!.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _buildCompletedBody(PlaylistImportSnapshot snap, AppStrings strings) {
    final wantedOriginalCover =
        _customCoverFileUri == null &&
        _useSourceCover &&
        (snap.sourcePlaylist?.coverUrl?.isNotEmpty ?? false);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              SonaIcons.checkCircleFill,
              size: 24,
              color: AppColors.statusGreen,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                strings.importPlaylistDoneTitle(
                  snap.matchedCount,
                  snap.totalCount,
                ),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        if (wantedOriginalCover && !snap.coverApplied) ...[
          const SizedBox(height: 10),
          Text(
            strings.importPlaylistDoneCoverFallback,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
        ],
        if (snap.unmatchedTracks.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            strings.importPlaylistUnmatchedTitle(snap.unmatchedTracks.length),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 140),
            decoration: BoxDecoration(
              color: AppColors.card.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final t in snap.unmatchedTracks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        t.artistLabel.isNotEmpty
                            ? '${t.title} — ${t.artistLabel}'
                            : t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

final class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(SonaIcons.warning, size: 17, color: AppColors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
