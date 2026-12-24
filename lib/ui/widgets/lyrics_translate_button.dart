/// Progressive-disclosure morphing translate control for the expanded `LYRICS` view.
///
/// Anchored on its right edge so hovering morphs smoothly leftward from a `36x36`
/// dark matte circle into a compact pill showing the active translation mode,
/// without shifting adjacent controls (such as `UP NEXT / LYRICS / RELATED`).
/// Clicking opens an `Overlay`-based dropdown beneath the pill showing the other
/// two modes with graceful pointer-leave dismiss, outside-tap close, and `Escape`
/// handling. Uses zero `BackdropFilter` passes.
///
/// Ownership: `lib/ui/widgets/`. Uses `package:material_ui/material_ui.dart` and
/// `lib/state/models/` only. NEVER imports `lib/core/`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';

final class LyricsTranslateButton extends StatefulWidget {
  const LyricsTranslateButton({
    super.key,
    required this.visible,
    required this.mode,
    required this.isLoading,
    required this.strings,
    required this.accentColor,
    required this.onSelectMode,
    this.errorTooltip,
  });

  final bool visible;
  final LyricsTranslationMode mode;
  final bool isLoading;
  final AppStrings strings;
  final Color accentColor;
  final ValueChanged<LyricsTranslationMode> onSelectMode;
  final String? errorTooltip;

  @override
  State<LyricsTranslateButton> createState() => _LyricsTranslateButtonState();
}

final class _LyricsTranslateButtonState extends State<LyricsTranslateButton> {
  static const double _size = 36.0;
  static const Color _surfaceColor = Color(0xFF18181C);
  static const Color _borderColor = Color(0xFF30303C);
  static const Color _mutedIconColor = Color(0xFFA1A1AA);
  static const Duration _morphDuration = Duration(milliseconds: 180);
  static const Duration _dismissDelay = Duration(milliseconds: 180);

  final LayerLink _layerLink = LayerLink();
  final GlobalKey _triggerBoxKey = GlobalKey();
  final GlobalKey _menuBoxKey = GlobalKey();

  OverlayEntry? _overlayEntry;
  Timer? _dismissTimer;
  bool _hoverTrigger = false;
  bool _hoverMenu = false;
  bool _expanded = false;
  bool _dropdownOpen = false;
  bool _escapeHandlerAttached = false;

  String _labelForMode(LyricsTranslationMode mode) {
    return switch (mode) {
      LyricsTranslationMode.original =>
        widget.strings.lyricsTranslateModeOriginal,
      LyricsTranslationMode.both => widget.strings.lyricsTranslateModeBoth,
      LyricsTranslationMode.translated =>
        widget.strings.lyricsTranslateModeTranslated,
    };
  }

  List<LyricsTranslationMode> get _otherModes => [
    for (final m in LyricsTranslationMode.values)
      if (m != widget.mode) m,
  ];

  double _measureLabelWidth(String label, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  double _computeExpandedWidth(TextStyle labelStyle) {
    final activeText = widget.isLoading
        ? widget.strings.lyricsTranslating
        : _labelForMode(widget.mode);
    final labelW = _measureLabelWidth(activeText, labelStyle);
    // 10px left pad + 18px icon slot + 7px gap + label + 13px right pad + 2px border.
    return math.max(92.0, (50.0 + labelW).ceilToDouble());
  }

  double _computeMenuWidth(TextStyle labelStyle, double pillWidth) {
    var widest = pillWidth;
    for (final m in LyricsTranslationMode.values) {
      final w = 26.0 + _measureLabelWidth(_labelForMode(m), labelStyle);
      if (w > widest) widest = w;
    }
    return widest.ceilToDouble();
  }

  @override
  void didUpdateWidget(covariant LyricsTranslateButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible && (_dropdownOpen || _expanded)) {
      _cancelDismissTimer();
      _removeOverlay();
      _hoverTrigger = false;
      _hoverMenu = false;
      _expanded = false;
      _dropdownOpen = false;
    } else if (_dropdownOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _overlayEntry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _cancelDismissTimer();
    _removeOverlay();
    super.dispose();
  }

  void _cancelDismissTimer() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
  }

  void _scheduleDismiss() {
    _cancelDismissTimer();
    _dismissTimer = Timer(_dismissDelay, () {
      if (!mounted || _hoverTrigger || _hoverMenu) return;
      _closeDropdown(collapse: true);
    });
  }

  void _onTriggerEnter() {
    if (!widget.visible) return;
    _cancelDismissTimer();
    _hoverTrigger = true;
    if (!_expanded) {
      setState(() => _expanded = true);
    }
  }

  void _onTriggerExit() {
    _hoverTrigger = false;
    if (!_hoverMenu) {
      _scheduleDismiss();
    }
  }

  void _onMenuEnter() {
    _cancelDismissTimer();
    _hoverMenu = true;
  }

  void _onMenuExit() {
    _hoverMenu = false;
    if (!_hoverTrigger) {
      _scheduleDismiss();
    }
  }

  void _toggleDropdown() {
    if (!widget.visible) return;
    _cancelDismissTimer();
    if (_dropdownOpen) {
      _closeDropdown(collapse: !_hoverTrigger);
    } else {
      _openDropdown();
    }
  }

  void _openDropdown() {
    if (_dropdownOpen || !mounted) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    setState(() {
      _expanded = true;
      _dropdownOpen = true;
    });
    _attachEscapeHandler();
    _overlayEntry = OverlayEntry(builder: _buildDropdownOverlay);
    overlay.insert(_overlayEntry!);
  }

  void _closeDropdown({required bool collapse}) {
    _cancelDismissTimer();
    _removeOverlay();
    _hoverMenu = false;
    if (!mounted) return;
    final nextExpanded = collapse ? false : _hoverTrigger;
    if (_dropdownOpen || _expanded != nextExpanded) {
      setState(() {
        _dropdownOpen = false;
        _expanded = nextExpanded;
      });
    }
  }

  void _removeOverlay() {
    _detachEscapeHandler();
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _attachEscapeHandler() {
    if (_escapeHandlerAttached) return;
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _escapeHandlerAttached = true;
  }

  void _detachEscapeHandler() {
    if (!_escapeHandlerAttached) return;
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _escapeHandlerAttached = false;
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!_dropdownOpen || !mounted) return false;
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _closeDropdown(collapse: true);
      return true;
    }
    return false;
  }

  bool _isPointInsideKey(GlobalKey key, Offset globalPosition) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final topLeft = box.localToGlobal(Offset.zero);
    return (topLeft & box.size).contains(globalPosition);
  }

  void _handleOutsidePointerDown(PointerDownEvent event) {
    if (!_dropdownOpen) return;
    if (_isPointInsideKey(_triggerBoxKey, event.position) ||
        _isPointInsideKey(_menuBoxKey, event.position)) {
      return;
    }
    _closeDropdown(collapse: true);
  }

  void _selectOption(LyricsTranslationMode mode) {
    _closeDropdown(collapse: !_hoverTrigger);
    widget.onSelectMode(mode);
  }

  Widget _buildDropdownOverlay(BuildContext context) {
    const labelStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.1,
    );
    final pillWidth = _computeExpandedWidth(labelStyle);
    final menuWidth = _computeMenuWidth(labelStyle, pillWidth);
    final options = _otherModes;

    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _handleOutsidePointerDown,
          ),
        ),
        CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomRight,
          followerAnchor: Alignment.topRight,
          offset: Offset.zero,
          child: MouseRegion(
            onEnter: (_) => _onMenuEnter(),
            onExit: (_) => _onMenuExit(),
            child: Padding(
              // Bridges the 4px visual gap inside the hover region so moving
              // straight from the pill into the menu never triggers dismiss.
              padding: const EdgeInsets.only(top: 4),
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  key: _menuBoxKey,
                  width: menuWidth,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.52),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    key: const Key('lyrics_translate_dropdown'),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final option in options)
                        _TranslateDropdownItem(
                          key: Key('lyrics_translate_option_${option.name}'),
                          label: _labelForMode(option),
                          onTap: () => _selectOption(option),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final morphDuration = reduced ? Duration.zero : _morphDuration;
    final visibilityDuration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 180);

    final isActive = widget.mode != LyricsTranslationMode.original;
    final activeColor = isActive ? widget.accentColor : _mutedIconColor;
    final borderColor = _dropdownOpen || isActive
        ? widget.accentColor.withValues(alpha: _dropdownOpen ? 0.52 : 0.40)
        : _borderColor;

    const labelStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.1,
    );
    final expandedWidth = _computeExpandedWidth(labelStyle);
    final targetWidth = _expanded ? expandedWidth : _size;
    final activeText = widget.isLoading
        ? widget.strings.lyricsTranslating
        : _labelForMode(widget.mode);

    final semanticLabel = widget.errorTooltip != null
        ? widget.strings.lyricsTranslationUnavailable
        : widget.strings.lyricsTranslateTooltip;

    return AnimatedSwitcher(
      key: const Key('lyrics_translate_visibility'),
      duration: visibilityDuration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: !widget.visible
          ? const SizedBox.shrink(key: ValueKey('lyrics_translate_hidden'))
          : Align(
              key: const ValueKey('lyrics_translate_shown'),
              alignment: Alignment.centerRight,
              widthFactor: 1.0,
              child: CompositedTransformTarget(
                link: _layerLink,
                child: Semantics(
                  button: true,
                  label: semanticLabel,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => _onTriggerEnter(),
                    onExit: (_) => _onTriggerExit(),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleDropdown,
                      child: KeyedSubtree(
                        key: _triggerBoxKey,
                        child: AnimatedContainer(
                          key: const Key('lyrics_translate_trigger'),
                          duration: morphDuration,
                          curve: Curves.easeOutCubic,
                          width: targetWidth,
                          height: _size,
                          clipBehavior: Clip.hardEdge,
                          decoration: BoxDecoration(
                            color: _surfaceColor,
                            borderRadius: BorderRadius.circular(
                              _expanded ? 12.0 : 18.0,
                            ),
                            border: Border.all(color: borderColor, width: 1),
                          ),
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              AnimatedPositioned(
                                duration: morphDuration,
                                curve: Curves.easeOutCubic,
                                left: _expanded ? 10.0 : 8.0,
                                top: 0,
                                bottom: 0,
                                child: SizedBox(
                                  width: 18,
                                  child: Center(
                                    child: widget.isLoading
                                        ? SizedBox(
                                            key: const Key(
                                              'lyrics_translate_loading',
                                            ),
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 1.8,
                                              color: isActive
                                                  ? widget.accentColor
                                                  : AppColors.textPrimary,
                                            ),
                                          )
                                        : Icon(
                                            Icons.translate_rounded,
                                            key: const Key(
                                              'lyrics_translate_icon',
                                            ),
                                            size: 17,
                                            color: activeColor,
                                          ),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 35,
                                top: 0,
                                bottom: 0,
                                child: IgnorePointer(
                                  child: AnimatedOpacity(
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 140),
                                    curve: Curves.easeOut,
                                    opacity: _expanded ? 1.0 : 0.0,
                                    child: Center(
                                      child: Text(
                                        activeText,
                                        key: const Key(
                                          'lyrics_translate_active_label',
                                        ),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.clip,
                                        style: labelStyle.copyWith(
                                          color: isActive
                                              ? AppColors.textPrimary
                                              : AppColors.textPrimary
                                                    .withValues(alpha: 0.88),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

final class _TranslateDropdownItem extends StatefulWidget {
  const _TranslateDropdownItem({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  State<_TranslateDropdownItem> createState() => _TranslateDropdownItemState();
}

final class _TranslateDropdownItemState extends State<_TranslateDropdownItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _hovered
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            widget.label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.1,
              color: _hovered
                  ? AppColors.textPrimary
                  : AppColors.textPrimary.withValues(alpha: 0.80),
            ),
          ),
        ),
      ),
    );
  }
}
