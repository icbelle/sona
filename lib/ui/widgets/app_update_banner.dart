import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/update_state.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/release_notes_dialog.dart';

final class AppUpdateBanner extends StatelessWidget {
  const AppUpdateBanner({
    super.key,
    required this.updates,
    required this.strings,
  });

  final UpdateState updates;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: updates,
      builder: (context, _) {
        final release = updates.availableRelease;
        if (release == null) return const SizedBox.shrink();
        final available =
            updates.status == UpdateStatus.available &&
            !updates.dismissedBanner;
        final downloading = updates.status == UpdateStatus.downloading;
        final installing = updates.status == UpdateStatus.installing;
        if (!available && !downloading && !installing) {
          return const SizedBox.shrink();
        }

        final label = switch (updates.status) {
          UpdateStatus.downloading => strings.updateDownloading(
            (updates.downloadProgress * 100).round(),
          ),
          UpdateStatus.installing => strings.updateInstalling,
          _ => strings.updateAvailable(release.version),
        };
        return Container(
          key: const Key('app_update_banner'),
          margin: const EdgeInsets.fromLTRB(12, 2, 12, 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.card,
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    SonaIcons.download,
                    size: 16,
                    color: AppColors.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabularNums,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (available && release.releaseNotes.trim().isNotEmpty)
                          TextButton(
                            onPressed: () => showReleaseNotes(
                              context,
                              strings: strings,
                              version: release.version,
                              notes: release.releaseNotes,
                            ),
                            child: Text(strings.updateWhatsNew),
                          ),
                      ],
                    ),
                  ),
                  if (available) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: updates.downloadAndInstall,
                      child: Text(strings.updateAction),
                    ),
                    IconButton(
                      onPressed: updates.dismissBanner,
                      icon: Icon(
                        SonaIcons.close,
                        size: 16,
                        semanticLabel: strings.updateDismiss,
                      ),
                    ),
                  ],
                ],
              ),
              if (downloading) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: updates.downloadProgress,
                  minHeight: 3,
                  color: AppColors.defaultAccent,
                  backgroundColor: AppColors.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
