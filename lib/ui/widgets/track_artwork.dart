/// Rounded cover-art widget with graceful offline/error placeholder and
/// flash-free crossfade transitions when switching active tracks.
///
/// Ownership: `lib/ui/widgets/`. NEVER imports `lib/core/`.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/theme/sona_icons.dart';
import 'package:ytmusic_client/ui/widgets/visual_effects_preferences.dart';

final class _ResolvedArtEntry {
  const _ResolvedArtEntry({
    required this.provider,
    required this.cacheKey,
    required this.cacheConfig,
    required this.edge,
  });

  final ImageProvider<Object> provider;
  final Object cacheKey;
  final ImageConfiguration cacheConfig;
  final double edge;
}

final class TrackArtwork extends StatefulWidget {
  const TrackArtwork({
    super.key,
    required this.url,
    required this.size,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.fallbackIcon = SonaIcons.musicNote,
    this.glowColor,
    this.showBorder = true,
    this.keepPreviousOnChange,
    @visibleForTesting this.imageProviderOverride,
  });

  final String? url;
  final double size;
  final double? width;
  final double? height;
  final double borderRadius;
  final IconData fallbackIcon;
  final Color? glowColor;
  final bool showBorder;

  /// When `true`, keeps the previous track's decoded cover visible while the
  /// next track's image loads (and across fallback retries) so track changes
  /// never flash a dark placeholder box. Defaults to `true` for large covers
  /// (`>= 160px`) and `false` for compact scrolling list tiles.
  final bool? keepPreviousOnChange;

  /// Optional test hook allowing widget tests to supply deterministic
  /// `ImageProvider`s without hitting live HTTP.
  final ImageProvider<Object> Function(String url)? imageProviderOverride;

  static final _googleSize = RegExp(r'=(?:w(\d+)-h(\d+)|s(\d+))(?=-|$)');
  static final _youtubeThumb = RegExp(
    r'^/vi(?:_webp)?/([A-Za-z0-9_-]{11})/(?:default|mqdefault|hqdefault|sddefault|hq720|maxresdefault)\.(?:jpg|webp)$',
  );
  static const int _maxResolvedCacheEntries = 96;
  static final LinkedHashMap<String, _ResolvedArtEntry> _resolvedCache =
      LinkedHashMap<String, _ResolvedArtEntry>();
  static final Map<String, Set<VoidCallback>> _canonicalWaiters =
      <String, Set<VoidCallback>>{};

  @visibleForTesting
  static void clearResolvedCacheForTest() {
    _resolvedCache.clear();
    _canonicalWaiters.clear();
  }

  static void _notifyCanonicalWaiters(String canonicalKey) {
    final waiters = _canonicalWaiters[canonicalKey];
    if (waiters == null || waiters.isEmpty) return;
    for (final callback in List<VoidCallback>.of(waiters)) {
      callback();
    }
  }

  /// Normalizes size variants of the same YouTube / Google album cover to one
  /// canonical key so large covers (`NowPlayingScreen`, `QueueDrawer`) can
  /// display an already-cached smaller cover on Frame 0 while upgrading to HD.
  static String canonicalArtKey(String url) {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.isScheme('https')) return trimmed;
    final host = uri.host;
    if (host == 'img.youtube.com' ||
        host == 'ytimg.com' ||
        host.endsWith('.ytimg.com')) {
      final videoId = _youtubeThumb.firstMatch(uri.path)?[1];
      if (videoId != null) {
        return 'ytimg:$videoId';
      }
    }
    if (host.endsWith('.googleusercontent.com') ||
        host.endsWith('.ggpht.com')) {
      final match = _googleSize.firstMatch(uri.path);
      if (match != null) {
        final normalizedPath = uri.path.replaceRange(
          match.start,
          match.end,
          '=sz',
        );
        return '$host$normalizedPath';
      }
    }
    return trimmed;
  }

  static void _recordResolvedEntry({
    required String canonicalKey,
    required ImageProvider<Object> provider,
    required Object cacheKey,
    required ImageConfiguration cacheConfig,
    required double edge,
  }) {
    final existing = _resolvedCache[canonicalKey];
    if (existing != null && existing.edge > edge) {
      final status = PaintingBinding.instance.imageCache.statusForKey(
        existing.cacheKey,
      );
      if (status.keepAlive || status.live) {
        // Keep the higher-resolution live cached entry and refresh LRU order.
        _resolvedCache.remove(canonicalKey);
        _resolvedCache[canonicalKey] = existing;
        _notifyCanonicalWaiters(canonicalKey);
        return;
      }
    }
    _resolvedCache.remove(canonicalKey);
    _resolvedCache[canonicalKey] = _ResolvedArtEntry(
      provider: provider,
      cacheKey: cacheKey,
      cacheConfig: cacheConfig,
      edge: edge,
    );
    while (_resolvedCache.length > _maxResolvedCacheEntries) {
      _resolvedCache.remove(_resolvedCache.keys.first);
    }
    _notifyCanonicalWaiters(canonicalKey);
  }

  /// Proactively warms [url]'s high-resolution cover candidate chain into
  /// Flutter's `ImageCache` and registers the winning provider for instant
  /// Frame-0 rendering when opening `NowPlayingScreen` or switching tracks.
  static void precacheCover(
    BuildContext context,
    String? url, {
    double edge = 560,
    ImageProvider<Object> Function(String url)? providerBuilder,
  }) {
    unawaited(
      precacheCoverAsync(
        context,
        url,
        edge: edge,
        providerBuilder: providerBuilder,
      ),
    );
  }

  /// Awaits warming [url]'s cover candidate chain into Flutter's `ImageCache`
  /// (bounded by [timeout] so slow or offline networks never block UI updates)
  /// and registers the winning provider under [canonicalArtKey].
  ///
  /// Returns `true` if a candidate decoded cleanly into `ImageCache`.
  static Future<bool> precacheCoverAsync(
    BuildContext context,
    String? url, {
    double edge = 560,
    ImageProvider<Object> Function(String url)? providerBuilder,
    Duration timeout = const Duration(milliseconds: 1800),
  }) async {
    final clean = url?.trim();
    if (!context.mounted || clean == null || clean.isEmpty) return false;
    final candidates = imageCandidates(clean, edge);
    if (candidates.isEmpty) return false;
    final canonicalKey = canonicalArtKey(clean);
    final config = createLocalImageConfiguration(
      context,
      size: Size(edge, edge),
    );

    final deadline = DateTime.now().add(timeout);
    for (final candidateUrl in candidates) {
      if (!context.mounted) return false;
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) return false;

      final provider = providerBuilder != null
          ? providerBuilder(candidateUrl)
          : providerForUrl(candidateUrl);
      var failed = false;
      var timedOut = false;
      try {
        await precacheImage(
          provider,
          context,
          onError: (_, _) {
            failed = true;
          },
        ).timeout(
          remaining,
          onTimeout: () {
            timedOut = true;
          },
        );
      } catch (_) {
        failed = true;
      }
      if (timedOut) return false;
      if (failed) continue;

      try {
        final cacheKey = await provider.obtainKey(config);
        _recordResolvedEntry(
          canonicalKey: canonicalKey,
          provider: provider,
          cacheKey: cacheKey,
          cacheConfig: config,
          edge: edge,
        );
      } catch (_) {
        // Non-fatal: Flutter's ImageCache already holds the decoded image.
      }
      return true;
    }
    return false;
  }

  /// Builds an [ImageProvider] for a resolved artwork candidate URL (`file:` or `https:`).
  static ImageProvider<Object> providerForUrl(String imageUrl) {
    if (imageUrl.startsWith('file:')) {
      return FileImage(File.fromUri(Uri.parse(imageUrl)));
    }
    return NetworkImage(imageUrl);
  }

  /// Prefer larger CDN variants for artwork. The original signed thumbnail
  /// remains available when the upload has no high-resolution still.
  static List<String> imageCandidates(String url, double edge) {
    final uri = Uri.tryParse(url);
    if (edge < 160 && uri != null && uri.scheme == 'https') {
      if (uri.host.endsWith('.googleusercontent.com') ||
          uri.host.endsWith('.ggpht.com')) {
        final match = _googleSize.firstMatch(uri.path);
        if (match != null) {
          final size = int.parse(match[1] ?? match[3]!);
          final target = edge <= 80 ? 192 : 320;
          if (size > target && (match[2] == null || match[1] == match[2])) {
            final dims = match[3] == null ? '=w$target-h$target' : '=s$target';
            return [
              uri
                  .replace(
                    path: uri.path.replaceRange(match.start, match.end, dims),
                  )
                  .toString(),
              url,
            ];
          }
        }
      }
      if (uri.host.endsWith('.ytimg.com') &&
          _youtubeThumb.hasMatch(uri.path) &&
          (uri.path.contains('maxresdefault') ||
              uri.path.contains('sddefault'))) {
        final id = _youtubeThumb.firstMatch(uri.path)![1];
        return ['https://i.ytimg.com/vi/$id/hqdefault.jpg', url];
      }
    }
    if (edge < 160 || uri == null || !uri.isScheme('https')) {
      return [url];
    }
    final host = uri.host;
    if (host.endsWith('.googleusercontent.com') ||
        host.endsWith('.ggpht.com')) {
      final match = _googleSize.firstMatch(uri.path);
      if (match == null) return [url];
      final width = int.tryParse(match[1] ?? match[3]!) ?? 0;
      final height = int.tryParse(match[2] ?? match[3]!) ?? 0;
      if (width <= 0 || height <= 0) return [url];
      final longSide = width > height ? width : height;
      final variants = <String>[];
      for (final size in [if (edge >= 320) 1080, 640]) {
        if (longSide >= size) continue;
        final dimensions = match[3] == null
            ? '=w${(width * size / longSide).round()}-h${(height * size / longSide).round()}'
            : '=s$size';
        variants.add(
          uri
              .replace(
                path: uri.path.replaceRange(match.start, match.end, dimensions),
              )
              .toString(),
        );
      }
      return [...variants, url];
    }
    if (host == 'img.youtube.com' ||
        host == 'ytimg.com' ||
        host.endsWith('.ytimg.com')) {
      final videoId = _youtubeThumb.firstMatch(uri.path)?[1];
      if (videoId != null) {
        final base = 'https://i.ytimg.com/vi/$videoId';
        return <String>{
          if (edge >= 320 ||
              uri.path.contains('maxresdefault') ||
              uri.path.contains('hq720'))
            '$base/maxresdefault.jpg',
          if (uri.path.contains('hq720')) url,
          '$base/sddefault.jpg',
          '$base/hqdefault.jpg',
          url,
        }.toList();
      }
    }
    return [url];
  }

  @override
  State<TrackArtwork> createState() => _TrackArtworkState();
}

final class _TrackArtworkState extends State<TrackArtwork>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _fadeController;
  late final CurvedAnimation _fadeCurve;

  List<String> _candidates = const [];
  int _candidateIndex = 0;
  String? _lastCleanUrl;
  String? _lastCanonicalKey;
  int? _lastDecodeWidth;
  ImageStream? _activeStream;
  ImageStreamListener? _activeListener;
  ImageInfo? _currentInfo;
  ImageInfo? _previousInfo;
  int _resolveGeneration = 0;
  bool _inLifecycleSync = false;
  bool _hasResolvedForCurrentUrl = false;
  bool _showingPreviewForCurrentUrl = false;
  String? _registeredWaiterKey;
  AppLifecycleState? _lifecycleState;
  bool _performanceMode = false;
  bool _pauseWhenUnfocused = true;
  bool _tickerEnabled = true;
  bool _isActiveCandidateGif = false;

  @visibleForTesting
  bool get debugHasActiveImageStream => _activeStream != null;

  /// Keep animated GIFs playing while Sona is focused (including in Performance
  /// Mode), and when unfocused if Performance Mode is off and "Pause animations
  /// when unfocused" is disabled (e.g. second monitor). Always freeze when
  /// hidden/minimized or offstage.
  bool get _shouldFreezeGif =>
      !_tickerEnabled ||
      !lifecycleAllowsAnimation(
        _lifecycleState,
        pauseWhenUnfocused: _performanceMode || _pauseWhenUnfocused,
      );

  static bool _isGifUrl(String url) {
    final uri = Uri.tryParse(url);
    final path = (uri?.path ?? url).toLowerCase();
    return path.endsWith('.gif');
  }

  double get _w => widget.width ?? widget.size;
  double get _h => widget.height ?? widget.size;
  bool get _isLargeCover => _w >= 160 || _h >= 160;
  bool get _keepPrevious => widget.keepPreviousOnChange ?? _isLargeCover;

  @override
  void initState() {
    super.initState();
    _lifecycleState = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _fadeCurve = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _fadeController.addStatusListener(_handleFadeStatus);
  }

  void _handleFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _previousInfo != null) {
      final stale = _previousInfo;
      _previousInfo = null;
      if (mounted) {
        setState(() {});
      }
      _disposeImageInfoSafely(stale);
    }
  }

  void _disposeImageInfoSafely(ImageInfo? info) {
    if (info == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      info.dispose();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prefs = VisualEffectsPreferences.maybeOf(context);
    _performanceMode = prefs?.performanceMode ?? false;
    _pauseWhenUnfocused = prefs?.pauseAnimationsWhenUnfocused ?? true;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _inLifecycleSync = true;
    try {
      _syncImageIfNeeded();
      _syncGifAnimationState();
    } finally {
      _inLifecycleSync = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncGifAnimationState();
  }

  void _syncGifAnimationState() {
    if (!mounted || !_isActiveCandidateGif || _candidates.isEmpty) return;
    if (_shouldFreezeGif) {
      // Once frame 1 is decoded and displayed, detach the ImageStream so
      // MultiFrameImageStreamCompleter stops ticking GIF frames on CPU/GPU.
      if (_currentInfo != null && _activeStream != null) {
        _detachStream();
      }
    } else if (_activeStream == null && _candidateIndex < _candidates.length) {
      _resolveCurrentCandidate();
    }
  }

  @override
  void didUpdateWidget(covariant TrackArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    _inLifecycleSync = true;
    try {
      _syncImageIfNeeded(
        force: oldWidget.imageProviderOverride != widget.imageProviderOverride,
      );
      _syncGifAnimationState();
    } finally {
      _inLifecycleSync = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resolveGeneration++;
    _unregisterCanonicalWaiter();
    _detachStream();
    _fadeController.removeStatusListener(_handleFadeStatus);
    _fadeCurve.dispose();
    _fadeController.dispose();
    _currentInfo?.dispose();
    _currentInfo = null;
    _previousInfo?.dispose();
    _previousInfo = null;
    super.dispose();
  }

  int? _computeDecodeWidth(BuildContext context) {
    if (_isLargeCover) return null;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 4.0);
    final requested = (_w * dpr).round().clamp((_w * 2).round(), 640);
    return const [
      128,
      192,
      320,
      480,
      640,
    ].firstWhere((bucket) => bucket >= requested);
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _syncImageIfNeeded({bool force = false}) {
    final cleanUrl = widget.url?.trim();
    final hasUrl = cleanUrl != null && cleanUrl.isNotEmpty;
    final decodeWidth = _computeDecodeWidth(context);
    final edge = _w > _h ? _w : _h;
    final candidates = hasUrl
        ? TrackArtwork.imageCandidates(cleanUrl, edge)
        : const <String>[];

    final nextCanonicalKey = hasUrl
        ? TrackArtwork.canonicalArtKey(cleanUrl)
        : null;
    if (!force &&
        cleanUrl == _lastCleanUrl &&
        decodeWidth == _lastDecodeWidth &&
        _listEquals(candidates, _candidates)) {
      return;
    }

    // If a compact tile already decoded the exact same canonical artwork at
    // the same decode bucket (e.g. YouTube refreshed a signed `?sqp=` / `rs=`
    // token on `hq720.jpg`), keep the live bitmap with zero flash or re-fetch.
    if (!force &&
        !_isLargeCover &&
        nextCanonicalKey != null &&
        nextCanonicalKey == _lastCanonicalKey &&
        _hasResolvedForCurrentUrl &&
        _currentInfo != null &&
        decodeWidth == _lastDecodeWidth) {
      _lastCleanUrl = cleanUrl;
      _candidates = candidates;
      return;
    }

    _lastCleanUrl = cleanUrl;
    _lastCanonicalKey = nextCanonicalKey;
    _lastDecodeWidth = decodeWidth;
    _candidates = candidates;
    _candidateIndex = 0;
    _isActiveCandidateGif = false;
    _hasResolvedForCurrentUrl = false;
    _showingPreviewForCurrentUrl = false;
    _resolveGeneration++;
    _unregisterCanonicalWaiter();
    _detachStream();

    if (candidates.isEmpty) {
      _clearDisplayedImages();
      return;
    }

    if (!_keepPrevious) {
      _clearDisplayedImages();
    }

    _resolveCurrentCandidate();

    // If the target high-res candidate was not synchronously in ImageCache,
    // immediately seed any live cached smaller variant for the same cover so
    // opening NowPlayingScreen or switching tracks NEVER flashes a dark box.
    if (!_hasResolvedForCurrentUrl && _lastCanonicalKey != null) {
      _trySeedCachedPreview(_lastCanonicalKey!);
      // If no sibling variant is cached yet, listen so the first sibling card
      // (e.g. Quick Access vs Listen Again) that finishes decoding shares its
      // bitmap immediately instead of leaving this card as a blank placeholder.
      if (!_hasResolvedForCurrentUrl && _currentInfo == null) {
        _registerCanonicalWaiter(_lastCanonicalKey!);
      }
    }
  }

  void _registerCanonicalWaiter(String canonicalKey) {
    _unregisterCanonicalWaiter();
    _registeredWaiterKey = canonicalKey;
    (TrackArtwork._canonicalWaiters[canonicalKey] ??= <VoidCallback>{}).add(
      _onCanonicalArtAvailable,
    );
  }

  void _unregisterCanonicalWaiter() {
    final key = _registeredWaiterKey;
    if (key == null) return;
    _registeredWaiterKey = null;
    final waiters = TrackArtwork._canonicalWaiters[key];
    if (waiters == null) return;
    waiters.remove(_onCanonicalArtAvailable);
    if (waiters.isEmpty) {
      TrackArtwork._canonicalWaiters.remove(key);
    }
  }

  void _onCanonicalArtAvailable() {
    if (!mounted ||
        _hasResolvedForCurrentUrl ||
        _currentInfo != null ||
        _lastCanonicalKey == null) {
      _unregisterCanonicalWaiter();
      return;
    }
    _trySeedCachedPreview(_lastCanonicalKey!);
    if (_currentInfo != null) {
      _unregisterCanonicalWaiter();
      if (!_inLifecycleSync && mounted) {
        setState(() {});
      }
    }
  }

  void _trySeedCachedPreview(String canonicalKey) {
    final entry = TrackArtwork._resolvedCache[canonicalKey];
    if (entry == null) return;
    final status = PaintingBinding.instance.imageCache.statusForKey(
      entry.cacheKey,
    );
    if (!status.keepAlive && !status.live) {
      return;
    }
    final previewStream = entry.provider.resolve(entry.cacheConfig);
    ImageInfo? syncInfo;
    final tempListener = ImageStreamListener((
      ImageInfo info,
      bool synchronousCall,
    ) {
      if (synchronousCall && syncInfo == null) {
        syncInfo = info.clone();
      }
    }, onError: (_, _) {});
    previewStream.addListener(tempListener);
    previewStream.removeListener(tempListener);
    final seeded = syncInfo;
    if (seeded == null) return;

    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final hadCurrent = _currentInfo != null;
    final oldPrev = _previousInfo;
    _showingPreviewForCurrentUrl = true;
    if (hadCurrent && _keepPrevious && !disableAnim) {
      _previousInfo = _currentInfo;
      _currentInfo = seeded;
      _disposeImageInfoSafely(oldPrev);
      _fadeController.forward(from: 0.0);
    } else {
      final oldCurr = _currentInfo;
      _previousInfo = null;
      _currentInfo = seeded;
      _fadeController.value = 1.0;
      _disposeImageInfoSafely(oldPrev);
      _disposeImageInfoSafely(oldCurr);
    }
  }

  void _clearDisplayedImages() {
    final oldCurr = _currentInfo;
    final oldPrev = _previousInfo;
    _currentInfo = null;
    _previousInfo = null;
    _fadeController.value = 1.0;
    _disposeImageInfoSafely(oldCurr);
    _disposeImageInfoSafely(oldPrev);
  }

  void _detachStream() {
    if (_activeStream != null && _activeListener != null) {
      _activeStream!.removeListener(_activeListener!);
    }
    _activeStream = null;
    _activeListener = null;
  }

  void _resolveCurrentCandidate() {
    if (!mounted) return;
    if (_candidateIndex >= _candidates.length) {
      _unregisterCanonicalWaiter();
      _detachStream();
      if (!_showingPreviewForCurrentUrl &&
          (_currentInfo != null || _previousInfo != null)) {
        _clearDisplayedImages();
        if (!_inLifecycleSync && mounted) {
          setState(() {});
        }
      }
      return;
    }

    final url = _candidates[_candidateIndex];
    final isGif = _isGifUrl(url);
    _isActiveCandidateGif = isGif;
    final baseProvider = widget.imageProviderOverride != null
        ? widget.imageProviderOverride!(url)
        : TrackArtwork.providerForUrl(url);
    // Avoid resizing animated GIFs per frame so native multi-frame playback stays smooth.
    final effectiveProvider = isGif
        ? baseProvider
        : ResizeImage.resizeIfNeeded(_lastDecodeWidth, null, baseProvider);

    final gen = _resolveGeneration;
    final canonicalKey = _lastCanonicalKey;
    final resolvedEdge = _w > _h ? _w : _h;
    final config = createLocalImageConfiguration(context, size: Size(_w, _h));
    final stream = effectiveProvider.resolve(config);
    var detachAfterSyncSubscribe = false;
    final listener = ImageStreamListener(
      (ImageInfo info, bool synchronousCall) {
        if (!mounted || gen != _resolveGeneration) return;
        final disableAnim = MediaQuery.disableAnimationsOf(context);
        final cloned = info.clone();
        final hadCurrent = _currentInfo != null;
        final isFirstFrameForUrl = !_hasResolvedForCurrentUrl;
        final upgradingSameTrackPreview = _showingPreviewForCurrentUrl;
        _hasResolvedForCurrentUrl = true;
        _showingPreviewForCurrentUrl = false;
        _unregisterCanonicalWaiter();
        final oldPrev = _previousInfo;

        if (canonicalKey != null && isFirstFrameForUrl) {
          unawaited(
            effectiveProvider
                .obtainKey(config)
                .then((cacheKey) {
                  TrackArtwork._recordResolvedEntry(
                    canonicalKey: canonicalKey,
                    provider: effectiveProvider,
                    cacheKey: cacheKey,
                    cacheConfig: config,
                    edge: resolvedEdge,
                  );
                })
                .catchError((_) {}),
          );
        }

        if (upgradingSameTrackPreview &&
            _fadeController.isAnimating &&
            _previousInfo != null) {
          // Sharpen to HD in-place without snapping an ongoing crossfade.
          final oldCurr = _currentInfo;
          _currentInfo = cloned;
          _disposeImageInfoSafely(oldCurr);
        } else if (hadCurrent &&
            isFirstFrameForUrl &&
            !upgradingSameTrackPreview &&
            _keepPrevious &&
            !disableAnim) {
          _previousInfo = _currentInfo;
          _currentInfo = cloned;
          _disposeImageInfoSafely(oldPrev);
          _fadeController.forward(from: 0.0);
        } else {
          final oldCurr = _currentInfo;
          _previousInfo = null;
          _currentInfo = cloned;
          _fadeController.value = 1.0;
          _disposeImageInfoSafely(oldPrev);
          _disposeImageInfoSafely(oldCurr);
        }

        if (isGif && _shouldFreezeGif) {
          if (synchronousCall) {
            detachAfterSyncSubscribe = true;
          } else {
            _detachStream();
          }
        }

        if (!synchronousCall && !_inLifecycleSync && mounted) {
          setState(() {});
        }
      },
      onError: (Object error, StackTrace? stackTrace) {
        if (!mounted || gen != _resolveGeneration) return;
        _detachStream();
        _candidateIndex++;
        scheduleMicrotask(() {
          if (!mounted || gen != _resolveGeneration) return;
          _resolveCurrentCandidate();
        });
      },
    );

    _activeStream = stream;
    _activeListener = listener;
    stream.addListener(listener);
    if (detachAfterSyncSubscribe && mounted && gen == _resolveGeneration) {
      _detachStream();
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = _w;
    final h = _h;
    final filterQuality = _isLargeCover
        ? FilterQuality.high
        : FilterQuality.medium;

    Widget content;
    final current = _currentInfo;
    final previous = _previousInfo;
    if (current == null) {
      content = _PlaceholderArt(size: h, icon: widget.fallbackIcon);
    } else if (previous == null) {
      content = RawImage(
        image: current.image,
        scale: current.scale,
        width: w,
        height: h,
        fit: BoxFit.cover,
        filterQuality: filterQuality,
      );
    } else {
      content = Stack(
        fit: StackFit.expand,
        children: [
          RawImage(
            image: previous.image,
            scale: previous.scale,
            width: w,
            height: h,
            fit: BoxFit.cover,
            filterQuality: filterQuality,
          ),
          FadeTransition(
            opacity: _fadeCurve,
            child: RawImage(
              image: current.image,
              scale: current.scale,
              width: w,
              height: h,
              fit: BoxFit.cover,
              filterQuality: filterQuality,
            ),
          ),
        ],
      );
    }

    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: widget.showBorder
            ? Border.all(color: AppColors.border, width: 1)
            : null,
        boxShadow: widget.glowColor == null
            ? null
            : [
                BoxShadow(
                  color: widget.glowColor!.withValues(alpha: 0.30),
                  blurRadius: 42,
                  spreadRadius: -6,
                  offset: const Offset(0, 18),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

final class _PlaceholderArt extends StatelessWidget {
  const _PlaceholderArt({required this.size, required this.icon});

  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final iconSize = (size * 0.38).clamp(16.0, 64.0);
    return ColoredBox(
      color: AppColors.card,
      child: Center(
        child: Icon(icon, size: iconSize, color: AppColors.textDim),
      ),
    );
  }
}
