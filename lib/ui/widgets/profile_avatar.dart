/// Circular user profile avatar supporting local file paths, `http(s)` URLs, and initials fallback.
///
/// Ownership: `lib/ui/widgets/`. Uses `package:material_ui/material_ui.dart` only; NEVER imports `lib/core/`.
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/track_artwork.dart';

/// Computes 1–2 uppercase initials from a display name or email address.
String computeProfileInitials({
  String? displayName,
  String? email,
  bool authenticated = false,
}) {
  final cleanName = displayName?.trim() ?? '';
  if (cleanName.isNotEmpty) {
    final parts = cleanName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    if (parts.first.length >= 2) {
      return parts.first.substring(0, 2).toUpperCase();
    }
    return parts.first.toUpperCase();
  }
  final cleanEmail = email?.trim() ?? '';
  if (cleanEmail.isNotEmpty) {
    final local = cleanEmail.split('@').first;
    if (local.length >= 2) {
      return local.substring(0, 2).toUpperCase();
    }
    return local.toUpperCase();
  }
  return authenticated ? 'YT' : 'SO';
}

final class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.initials,
    this.source,
    this.size = 30,
    this.borderColor,
  });

  /// Local image file path or `http(s)://` URL.
  final String? source;
  final String initials;
  final double size;
  final Color? borderColor;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

final class _ProfileAvatarState extends State<ProfileAvatar> {
  String _cleanSource = '';
  bool _isRemote = false;
  File? _localFile;
  bool _localFileExists = false;

  @override
  void initState() {
    super.initState();
    _resolveSource(widget.source);
  }

  @override
  void didUpdateWidget(covariant ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      _resolveSource(widget.source);
    }
  }

  void _resolveSource(String? raw) {
    final clean = raw?.trim() ?? '';
    _cleanSource = clean;
    if (clean.isEmpty) {
      _isRemote = false;
      _localFile = null;
      _localFileExists = false;
      return;
    }
    _isRemote = clean.startsWith('http://') || clean.startsWith('https://');
    if (_isRemote) {
      _localFile = null;
      _localFileExists = false;
      return;
    }
    final parsed = Uri.tryParse(clean);
    final file = parsed != null && parsed.isScheme('file')
        ? File.fromUri(parsed)
        : File(clean);
    _localFile = file;
    // Evaluated once per source change (never on every build() repaint).
    _localFileExists = file.existsSync();
  }

  Widget _buildFallback() => Container(
    width: widget.size,
    height: widget.size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppColors.card,
      border: widget.borderColor != null
          ? Border.all(color: widget.borderColor!, width: 1)
          : null,
    ),
    alignment: Alignment.center,
    child: Text(
      widget.initials,
      style: TextStyle(
        fontSize: (widget.size * 0.38).clamp(10.0, 20.0),
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
  );

  static bool _isGifSource(String source) {
    final uri = Uri.tryParse(source);
    final path = (uri?.path ?? source).toLowerCase();
    return path.endsWith('.gif');
  }

  @override
  Widget build(BuildContext context) {
    if (_cleanSource.isEmpty || (!_isRemote && !_localFileExists)) {
      return _buildFallback();
    }

    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 4.0);
    final decodePx = (widget.size * dpr).round().clamp(48, 256);

    final Widget image = _isGifSource(_cleanSource)
        ? TrackArtwork(
            url: _isRemote ? _cleanSource : _localFile!.uri.toString(),
            size: widget.size,
            borderRadius: widget.size / 2,
            showBorder: false,
          )
        : _isRemote
        ? Image.network(
            _cleanSource,
            width: widget.size,
            height: widget.size,
            cacheWidth: decodePx,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => _buildFallback(),
          )
        : Image.file(
            _localFile!,
            width: widget.size,
            height: widget.size,
            cacheWidth: decodePx,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => _buildFallback(),
          );

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.card,
        border: widget.borderColor != null
            ? Border.all(color: widget.borderColor!, width: 1)
            : null,
      ),
      child: ClipOval(child: image),
    );
  }
}
