/// Production application root (`lib/ui/production_app.dart`).
///
/// Ownership: `lib/ui/`. Imports `lib/state/` and `lib/ui/` only; NEVER imports `lib/core/`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/sign_in_screen.dart';
import 'package:ytmusic_client/ui/shell/app_shell.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/dawn_intro.dart';
import 'package:ytmusic_client/ui/widgets/shore_backdrop.dart';
import 'package:ytmusic_client/ui/widgets/visual_effects_preferences.dart';

final class ProductionApp extends StatefulWidget {
  const ProductionApp({
    super.key,
    required this.appState,
    this.enableStartupSplash,
  });

  final AppState appState;

  /// When `null` (default), mounts `DawnIntro` on real app runs
  /// (`WidgetsFlutterBinding`) and skips it in headless widget tests unless
  /// explicitly set to `true`.
  final bool? enableStartupSplash;

  bool get _shouldShowSplash =>
      enableStartupSplash ?? (WidgetsBinding.instance is WidgetsFlutterBinding);

  @override
  State<ProductionApp> createState() => _ProductionAppState();
}

final class _ProductionAppState extends State<ProductionApp> {
  late TrackPalette _palette;
  late bool _reducedMotion;

  @override
  void initState() {
    super.initState();
    _palette = widget.appState.palette.palette;
    _reducedMotion = widget.appState.settings.reducedMotion;
    widget.appState.palette.addListener(_syncRootTheme);
    widget.appState.settings.addListener(_syncRootTheme);
  }

  @override
  void didUpdateWidget(ProductionApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.appState, widget.appState)) {
      oldWidget.appState.palette.removeListener(_syncRootTheme);
      oldWidget.appState.settings.removeListener(_syncRootTheme);
      _palette = widget.appState.palette.palette;
      _reducedMotion = widget.appState.settings.reducedMotion;
      widget.appState.palette.addListener(_syncRootTheme);
      widget.appState.settings.addListener(_syncRootTheme);
    }
  }

  @override
  void dispose() {
    widget.appState.palette.removeListener(_syncRootTheme);
    widget.appState.settings.removeListener(_syncRootTheme);
    super.dispose();
  }

  void _syncRootTheme() {
    if (!mounted) return;
    final nextPalette = widget.appState.palette.palette;
    final nextReducedMotion = widget.appState.settings.reducedMotion;
    if (nextPalette == _palette && nextReducedMotion == _reducedMotion) {
      return;
    }
    setState(() {
      _palette = nextPalette;
      _reducedMotion = nextReducedMotion;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sona',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const DesktopFriendlyScrollBehavior(),
      theme: AppTheme.buildDarkTheme(_palette),
      themeAnimationDuration: AppTheme.effectiveAccentDuration(
        reducedMotion: _reducedMotion,
      ),
      themeAnimationCurve: AppTheme.accentCurve,
      home: _ProductionSplashHost(
        appState: widget.appState,
        showSplash: widget._shouldShowSplash,
      ),
    );
  }
}

final class _ProductionSplashHost extends StatefulWidget {
  const _ProductionSplashHost({
    required this.appState,
    required this.showSplash,
  });

  final AppState appState;
  final bool showSplash;

  @override
  State<_ProductionSplashHost> createState() => _ProductionSplashHostState();
}

final class _ProductionSplashHostState extends State<_ProductionSplashHost>
    with SingleTickerProviderStateMixin {
  static const Duration _signOutDuration = Duration(milliseconds: 420);
  static const Duration _signInDuration = Duration(milliseconds: 650);

  late bool _splashMounted;
  late bool _hasAccount;
  late bool _performanceMode;
  late bool _pauseAnimationsWhenUnfocused;
  late bool _reducedMotion;
  late String _localeCode;
  late TrackPalette _palette;
  late final AnimationController _shellCtrl;

  @override
  void initState() {
    super.initState();
    final settings = widget.appState.settings;
    _splashMounted = widget.showSplash;
    _hasAccount = settings.hasSignedInSession;
    _performanceMode = settings.performanceMode;
    _pauseAnimationsWhenUnfocused = settings.pauseAnimationsWhenUnfocused;
    _reducedMotion = settings.reducedMotion;
    _localeCode = settings.localeCode;
    _palette = widget.appState.palette.palette;
    _shellCtrl = AnimationController(
      vsync: this,
      value: _hasAccount ? 1.0 : 0.0,
    );
    settings.addListener(_onSettingsChanged);
    widget.appState.palette.addListener(_onPaletteChanged);
  }

  @override
  void didUpdateWidget(_ProductionSplashHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.appState, widget.appState)) {
      oldWidget.appState.settings.removeListener(_onSettingsChanged);
      oldWidget.appState.palette.removeListener(_onPaletteChanged);
      final settings = widget.appState.settings;
      settings.addListener(_onSettingsChanged);
      widget.appState.palette.addListener(_onPaletteChanged);
      _hasAccount = settings.hasSignedInSession;
      _performanceMode = settings.performanceMode;
      _pauseAnimationsWhenUnfocused = settings.pauseAnimationsWhenUnfocused;
      _reducedMotion = settings.reducedMotion;
      _localeCode = settings.localeCode;
      _palette = widget.appState.palette.palette;
      _shellCtrl.value = _hasAccount ? 1.0 : 0.0;
    }
  }

  @override
  void dispose() {
    widget.appState.settings.removeListener(_onSettingsChanged);
    widget.appState.palette.removeListener(_onPaletteChanged);
    _shellCtrl.dispose();
    super.dispose();
  }

  void _onPaletteChanged() {
    if (!mounted) return;
    final nextPalette = widget.appState.palette.palette;
    if (nextPalette == _palette) return;
    _palette = nextPalette;
    if (!_hasAccount || _shellCtrl.value < 1.0) {
      setState(() {});
    }
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    final settings = widget.appState.settings;
    final nextHasAccount = settings.hasSignedInSession;
    final nextPerf = settings.performanceMode;
    final nextPauseUnfocused = settings.pauseAnimationsWhenUnfocused;
    final nextReduced = settings.reducedMotion;
    final nextLocale = settings.localeCode;

    final accountChanged = nextHasAccount != _hasAccount;
    final rootVisualChanged =
        nextPerf != _performanceMode ||
        nextPauseUnfocused != _pauseAnimationsWhenUnfocused ||
        nextReduced != _reducedMotion ||
        nextLocale != _localeCode;
    if (!accountChanged && !rootVisualChanged) return;

    final reduced =
        settings.reduceVisualMotion || MediaQuery.disableAnimationsOf(context);

    setState(() {
      _hasAccount = nextHasAccount;
      _performanceMode = nextPerf;
      _pauseAnimationsWhenUnfocused = nextPauseUnfocused;
      _reducedMotion = nextReduced;
      _localeCode = nextLocale;
    });

    if (!accountChanged) return;

    if (!nextHasAccount) {
      // Dismiss any open dialogs (such as the account switcher) immediately so
      // signing out jumps straight to SignInScreen with zero anonymous shell flash.
      Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
      if (reduced) {
        _shellCtrl.value = 0.0;
      } else {
        _shellCtrl.animateTo(
          0.0,
          duration: _signOutDuration,
          curve: Curves.linear,
        );
      }
    } else {
      if (reduced) {
        _shellCtrl.value = 1.0;
      } else {
        _shellCtrl.animateTo(
          1.0,
          duration: _signInDuration,
          curve: Curves.linear,
        );
      }
    }
  }

  void _onSplashFinished() {
    if (!mounted || !_splashMounted) return;
    setState(() => _splashMounted = false);
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.appState.settings;
    final strings = AppStrings.ofCode(settings.localeCode);
    final reducedMotion =
        settings.reducedMotion || MediaQuery.disableAnimationsOf(context);

    return VisualEffectsPreferences(
      performanceMode: settings.performanceMode,
      pauseAnimationsWhenUnfocused: settings.pauseAnimationsWhenUnfocused,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _shellCtrl,
            builder: (context, _) {
              final t = _shellCtrl.value.clamp(0.0, 1.0);
              final showOuterShore = !_hasAccount || t < 1.0;
              // Unmount AppShell immediately when signing out so an anonymous
              // empty-feed shell never flashes before SignInScreen.
              final mountShell = _hasAccount && t > 0.0;
              final mountSignIn = !_hasAccount || t < 1.0;

              final shellFade = Curves.easeInOutCubic.transform(
                ((t - 0.30) / 0.70).clamp(0.0, 1.0),
              );
              final signInFade = !_hasAccount
                  ? Curves.easeOutCubic.transform((1.0 - t).clamp(0.0, 1.0))
                  : Curves.easeOutCubic.transform(
                      ((0.45 - t) / 0.45).clamp(0.0, 1.0),
                    );

              return SharedShoreScope(
                outerShoreActive: showOuterShore,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (showOuterShore)
                      ShoreBackdrop(
                        key: const ValueKey('auth-shore-backdrop'),
                        palette: widget.appState.palette.palette,
                        isPlaying: false,
                        hasTrack: true,
                        reducedMotion: reducedMotion,
                        child: const SizedBox.expand(),
                      ),
                    if (mountShell)
                      IgnorePointer(
                        key: const ValueKey('signed-in-shell'),
                        ignoring: !_hasAccount || t < 0.99,
                        child: Opacity(
                          opacity: shellFade,
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - shellFade) * 14.0),
                            child: AppShell(appState: widget.appState),
                          ),
                        ),
                      ),
                    if (mountSignIn)
                      IgnorePointer(
                        ignoring: _hasAccount,
                        child: Opacity(
                          opacity: signInFade,
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - signInFade) * 18.0),
                            child: SignInScreen(
                              appState: widget.appState,
                              strings: strings,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          if (_splashMounted)
            AnimatedBuilder(
              animation: Listenable.merge([
                widget.appState.home,
                widget.appState.settings,
              ]),
              builder: (context, _) {
                final homeSnap = widget.appState.home.snapshot;
                final ready =
                    settings.accounts.isEmpty ||
                    !homeSnap.loading ||
                    homeSnap.feed != null ||
                    homeSnap.error != null;

                return DawnIntro(
                  isReady: ready,
                  reducedMotion: settings.reduceVisualMotion,
                  onFinished: _onSplashFinished,
                );
              },
            ),
        ],
      ),
    );
  }
}
