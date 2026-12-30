/// Floating instant link preview card displayed below the global search bar
/// when the user pastes a YouTube, YouTube Music, Spotify, or Apple Music link.
///
/// Ownership: `lib/ui/widgets/`. Imports `lib/state/` and `lib/ui/` only; NEVER `lib/core/`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/formatters.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/beat_indicator.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

final class LinkPreviewCard extends StatelessWidget {
  const LinkPreviewCard({
    super.key,
    required this.snapshot,
    required this.width,
    required this.strings,
    required this.accentColor,
    required this.onActivate,
    this.onAddToQueue,
  });

  static const double cardHeight = 76.0;

  final LinkPreviewSnapshot snapshot;
  final double width;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<LinkPreview> onActivate;
  final ValueChanged<LinkPreview>? onAddToQueue;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('search_link_preview_card'),
      width: width,
      height: cardHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF121215),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF26262E)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: switch (snapshot.phase) {
        LinkPreviewPhase.loading => _buildLoading(),
        LinkPreviewPhase.ready when snapshot.preview != null => _buildReady(
          snapshot.preview!,
        ),
        LinkPreviewPhase.error => _buildError(),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _buildLoading() {
    return Padding(
      key: const Key('link_preview_loading'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C22),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: BeatIndicator.compact(size: 16, color: accentColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 13,
                  width: 180,
                  decoration: BoxDecoration(
                    color: const Color(0xFF202028),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 10,
                  width: 118,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A21),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      key: const Key('link_preview_error'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A20),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              SonaIcons.cloudOff,
              size: 18,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              strings.linkPreviewNotFound,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReady(LinkPreview preview) {
    final subtitleParts = <String>[];
    if (preview.kind == LinkPreviewKind.track) {
      final artist = preview.subtitle?.trim();
      if (artist != null && artist.isNotEmpty) {
        subtitleParts.add(strings.localizeArtist(artist));
      }
      final duration = preview.duration;
      if (duration != null && duration > Duration.zero) {
        subtitleParts.add(formatClockDuration(duration));
      }
    } else if (preview.kind == LinkPreviewKind.externalPlaylist) {
      final providerLabel =
          preview.parsed.provider == LinkSourceProvider.spotify
          ? 'Spotify'
          : 'Apple Music';
      subtitleParts.add(providerLabel);
      if (preview.trackCount != null) {
        subtitleParts.add(strings.trackCountLabel(preview.trackCount!));
      }
    } else {
      if (preview.trackCount != null) {
        subtitleParts.add(strings.trackCountLabel(preview.trackCount!));
      } else {
        subtitleParts.add(strings.itemPlaylist);
      }
    }

    final subtitleLine = subtitleParts.join(' · ');

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: const Key('link_preview_activate'),
        onTap: () => onActivate(preview),
        hoverColor: AppColors.cardHover,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TrackArtwork(
                key: const Key('link_preview_artwork'),
                url: preview.thumbnailUrl,
                size: 52,
                width: 52,
                height: 52,
                borderRadius: 8,
                fallbackIcon: preview.isPlaylist
                    ? SonaIcons.playlist
                    : SonaIcons.musicNote,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preview.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitleLine.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitleLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontFeatures: AppTheme.tabularNums,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (preview.isTrack && onAddToQueue != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  key: const Key('link_preview_add_to_queue'),
                  tooltip: strings.actionAddToQueue,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onAddToQueue!(preview),
                  icon: const Icon(
                    SonaIcons.queue,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
              ] else if (preview.kind == LinkPreviewKind.externalPlaylist) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Text(
                    strings.importPlaylistCardTitle,
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
