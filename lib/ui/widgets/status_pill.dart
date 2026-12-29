/// Compact status pill badge (`Offline`, `VISIONOS`, `EQ`, `Sync`, etc.).
///
/// Ownership: `lib/ui/widgets/`. NEVER imports `lib/core/`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';

final class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.filled = false,
  });

  final String label;
  final Color? color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.textMuted;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final duration = AppTheme.effectiveAccentControlDuration(
      disableAnimations: disableAnim,
    );

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: accent),
      duration: duration,
      curve: Curves.easeInOutCubic,
      builder: (context, animatedAccent, _) {
        final effective = animatedAccent ?? accent;
        final bg = filled ? effective.withValues(alpha: 0.16) : AppColors.card;
        final border = filled
            ? effective.withValues(alpha: 0.42)
            : AppColors.border;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: effective),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: effective,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
