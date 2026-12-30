/// Transient multi-select controller and floating dark-island action bar for
/// playlists, albums, and queue lists (zero permanent checkboxes or toolbars).
///
/// Ownership: `lib/ui/widgets/`. Imports `lib/state/` and `lib/ui/` only; NEVER `lib/core/`.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';

/// Lightweight registry allowing AppShell's global `Esc` handler to dismiss an
/// active multi-selection before closing overlays such as Now Playing.
abstract final class TrackMultiSelectionEscapeRegistry {
  static final List<VoidCallback> _handlers = <VoidCallback>[];

  static bool get hasActiveSelection => _handlers.isNotEmpty;

  static void register(VoidCallback cancel) {
    if (!_handlers.contains(cancel)) {
      _handlers.add(cancel);
    }
  }

  static void unregister(VoidCallback cancel) {
    _handlers.remove(cancel);
  }

  /// Dismisses the most recently activated selection. Returns `true` if handled.
  static bool dismissActiveOnEscape() {
    if (_handlers.isEmpty) return false;
    final handler = _handlers.last;
    handler();
    return true;
  }
}

/// Manages transient track selection with context-menu `Select`, `Ctrl+click`
/// individual toggle, `Shift+click` range selection, and automatic `Esc` dismiss.
final class TrackMultiSelectionController extends ChangeNotifier {
  final Set<String> _selectedKeys = <String>{};
  int? _anchorIndex;
  bool _registeredEscape = false;
  bool _disposed = false;

  bool get isActive => _selectedKeys.isNotEmpty;
  int get count => _selectedKeys.length;
  int? get anchorIndex => _anchorIndex;
  Set<String> get selectedKeys => Set<String>.unmodifiable(_selectedKeys);

  bool isSelected(String key) => _selectedKeys.contains(key);

  /// Enters transient selection mode with [key] selected at [index] (from menu `Select`).
  void selectFromMenu({required String key, required int index}) {
    if (_disposed) return;
    _selectedKeys.add(key);
    _anchorIndex = index;
    _syncEscapeRegistration();
    notifyListeners();
  }

  /// Handles a track row click.
  ///
  /// Returns `false` when selection mode is inactive and neither `Ctrl`/`Meta`
  /// nor `Shift` is pressed, allowing normal playback click behavior to proceed.
  /// Returns `true` when the click was consumed by selection logic.
  bool handleRowTap({
    required String key,
    required int index,
    required List<String> orderedKeys,
    bool? ctrlPressed,
    bool? shiftPressed,
  }) {
    if (_disposed) return false;
    final ctrl =
        ctrlPressed ??
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed);
    final shift = shiftPressed ?? HardwareKeyboard.instance.isShiftPressed;

    if (!isActive && !ctrl && !shift) {
      return false;
    }

    if (shift && orderedKeys.isNotEmpty) {
      final validAnchor =
          _anchorIndex != null &&
          _anchorIndex! >= 0 &&
          _anchorIndex! < orderedKeys.length;
      final start = validAnchor ? _anchorIndex! : index;
      final lo = math.min(start, index).clamp(0, orderedKeys.length - 1);
      final hi = math.max(start, index).clamp(0, orderedKeys.length - 1);
      if (!ctrl) {
        _selectedKeys.clear();
      }
      for (var i = lo; i <= hi; i++) {
        _selectedKeys.add(orderedKeys[i]);
      }
      _anchorIndex ??= index;
      _syncEscapeRegistration();
      notifyListeners();
      return true;
    }

    if (_selectedKeys.contains(key)) {
      _selectedKeys.remove(key);
      if (_selectedKeys.isEmpty) {
        _anchorIndex = null;
      } else {
        _anchorIndex = index;
      }
    } else {
      _selectedKeys.add(key);
      _anchorIndex = index;
    }
    _syncEscapeRegistration();
    notifyListeners();
    return true;
  }

  /// Removes keys that are no longer present in the underlying list without
  /// triggering extra rebuilds when nothing changed.
  void pruneToValidKeys(Iterable<String> validKeys) {
    if (_disposed || _selectedKeys.isEmpty) return;
    final valid = validKeys.toSet();
    final before = _selectedKeys.length;
    _selectedKeys.removeWhere((k) => !valid.contains(k));
    if (_selectedKeys.length != before) {
      if (_selectedKeys.isEmpty) {
        _anchorIndex = null;
      }
      _syncEscapeRegistration();
      notifyListeners();
    }
  }

  void clear() {
    if (_disposed) return;
    final hadSelection = _selectedKeys.isNotEmpty || _anchorIndex != null;
    _selectedKeys.clear();
    _anchorIndex = null;
    _syncEscapeRegistration();
    if (hadSelection) {
      notifyListeners();
    }
  }

  void _syncEscapeRegistration() {
    if (_selectedKeys.isNotEmpty && !_registeredEscape) {
      TrackMultiSelectionEscapeRegistry.register(clear);
      _registeredEscape = true;
    } else if (_selectedKeys.isEmpty && _registeredEscape) {
      TrackMultiSelectionEscapeRegistry.unregister(clear);
      _registeredEscape = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_registeredEscape) {
      TrackMultiSelectionEscapeRegistry.unregister(clear);
      _registeredEscape = false;
    }
    super.dispose();
  }
}

/// Confirmation dialog shown before removing multiple selected tracks from a playlist.
Future<bool> showMultiSelectRemoveConfirmDialog(
  BuildContext context, {
  required AppStrings strings,
  required int count,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF121216),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.borderHover),
      ),
      title: Text(strings.multiSelectRemoveConfirmTitle(count)),
      content: Text(
        strings.multiSelectRemoveConfirmBody(count),
        style: const TextStyle(color: AppColors.textMuted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('multi_select_confirm_remove_btn'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(strings.actionRemoveFromList),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Compact transient floating bottom island displayed only while 1+ tracks are selected.
final class MultiSelectActionBar extends StatelessWidget {
  const MultiSelectActionBar({
    super.key,
    required this.count,
    required this.strings,
    required this.accentColor,
    required this.onAddToPlaylist,
    required this.onAddToQueue,
    required this.onCancel,
    this.onRemoveFromList,
    this.busy = false,
    this.reducedMotion = false,
  });

  final int count;
  final AppStrings strings;
  final Color accentColor;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onAddToQueue;
  final VoidCallback? onRemoveFromList;
  final VoidCallback onCancel;
  final bool busy;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final duration = reducedMotion || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return IgnorePointer(
      ignoring: !active,
      child: AnimatedSlide(
        offset: active ? Offset.zero : const Offset(0, 0.35),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: active ? 1.0 : 0.0,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: active
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 520;
                    return Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          compact ? 10 : 20,
                          0,
                          compact ? 10 : 20,
                          compact ? 12 : 18,
                        ),
                        child: Container(
                          key: const Key('multi_select_action_bar'),
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 10 : 14,
                            vertical: compact ? 8 : 9,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF121216),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderHover),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.65),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: compact
                              ? _buildCompactContent()
                              : _buildWideContent(),
                        ),
                      ),
                    );
                  },
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _buildWideContent() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CountPill(
          label: strings.multiSelectCount(count),
          accentColor: accentColor,
        ),
        const SizedBox(width: 10),
        _ActionButton(
          key: const Key('multi_select_add_playlist_btn'),
          icon: SonaIcons.addToPlaylist,
          label: strings.actionSaveToPlaylist,
          onPressed: busy ? null : onAddToPlaylist,
        ),
        const SizedBox(width: 4),
        _ActionButton(
          key: const Key('multi_select_add_queue_btn'),
          icon: SonaIcons.queue,
          label: strings.actionAddToQueue,
          onPressed: busy ? null : onAddToQueue,
        ),
        if (onRemoveFromList != null) ...[
          const SizedBox(width: 8),
          Container(width: 1, height: 20, color: AppColors.border),
          const SizedBox(width: 8),
          _ActionButton(
            key: const Key('multi_select_remove_btn'),
            icon: SonaIcons.trash,
            label: strings.actionRemoveFromList,
            foreground: AppColors.danger,
            hoverBackground: AppColors.danger.withValues(alpha: 0.14),
            onPressed: busy ? null : onRemoveFromList,
          ),
        ],
        const SizedBox(width: 8),
        Container(width: 1, height: 20, color: AppColors.border),
        const SizedBox(width: 6),
        _ActionButton(
          key: const Key('multi_select_cancel_btn'),
          label: strings.cancel,
          foreground: AppColors.textMuted,
          onPressed: onCancel,
        ),
      ],
    );
  }

  Widget _buildCompactContent() {
    return Wrap(
      spacing: 4,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      children: [
        _CountPill(
          label: strings.multiSelectCount(count),
          accentColor: accentColor,
        ),
        _CompactIconButton(
          key: const Key('multi_select_add_playlist_btn'),
          icon: SonaIcons.addToPlaylist,
          tooltip: strings.actionSaveToPlaylist,
          onPressed: busy ? null : onAddToPlaylist,
        ),
        _CompactIconButton(
          key: const Key('multi_select_add_queue_btn'),
          icon: SonaIcons.queue,
          tooltip: strings.actionAddToQueue,
          onPressed: busy ? null : onAddToQueue,
        ),
        if (onRemoveFromList != null) ...[
          Container(width: 1, height: 18, color: AppColors.border),
          _CompactIconButton(
            key: const Key('multi_select_remove_btn'),
            icon: SonaIcons.trash,
            tooltip: strings.actionRemoveFromList,
            color: AppColors.danger,
            onPressed: busy ? null : onRemoveFromList,
          ),
        ],
        Container(width: 1, height: 18, color: AppColors.border),
        Tooltip(
          message: strings.cancel,
          child: InkWell(
            key: const Key('multi_select_cancel_btn'),
            onTap: onCancel,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                strings.cancel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.accentColor});

  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accentColor.withValues(alpha: 0.32)),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          fontFeatures: AppTheme.tabularNums,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

final class _ActionButton extends StatefulWidget {
  const _ActionButton({
    super.key,
    this.icon,
    required this.label,
    this.foreground = AppColors.textPrimary,
    this.hoverBackground,
    required this.onPressed,
  });

  final IconData? icon;
  final String label;
  final Color foreground;
  final Color? hoverBackground;
  final VoidCallback? onPressed;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

final class _ActionButtonState extends State<_ActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final fg = enabled
        ? widget.foreground
        : widget.foreground.withValues(alpha: 0.45);
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: enabled && _hovered
                ? (widget.hoverBackground ??
                      Colors.white.withValues(alpha: 0.08))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _CompactIconButton extends StatelessWidget {
  const _CompactIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.color = AppColors.textPrimary,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 17,
            color: onPressed != null ? color : color.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}
