/// Composition root for `ytmusic_client`.
///
/// Selects `DebugApp` (`--dart-define=UI=debug`, default through Phase 6) or
/// `RealApp` (`--dart-define=UI=real`, Phase 7+). Initializes `MediaKit`, constructs
/// `AppState` once outside widget trees, and attaches the OS media-controls bridge.
library;

import 'dart:async';
import 'dart:io';

import 'package:ytmusic_client/ui/widgets/dawn_intro.dart';
import 'package:ytmusic_client/ui/widgets/sound_canvas.dart';
import 'package:ytmusic_client/ui/widgets/startup_gate.dart';

import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/core/update/update_config.dart';
import 'package:ytmusic_client/core/playback/mpv_audio_engine.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/core/storage/sqlite_settings_store.dart';
import 'package:ytmusic_client/platform/android_audio_handler.dart';
import 'package:ytmusic_client/platform/app_paths.dart';
import 'package:ytmusic_client/platform/file_settings_store.dart';
import 'package:ytmusic_client/platform/media_controls_bridge.dart';
import 'package:ytmusic_client/platform/secure_credential_store.dart';
import 'package:ytmusic_client/platform/secure_scrobble_secret_store.dart';
import 'package:ytmusic_client/platform/windows_discord_rpc_transport.dart';
import 'package:ytmusic_client/platform/windows_global_hotkeys_bridge.dart';
import 'package:ytmusic_client/platform/windows_google_sign_in_launcher.dart';
import 'package:ytmusic_client/platform/windows_smtc_bridge.dart';
import 'package:ytmusic_client/platform/windows_taskbar_controls_bridge.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/production_app.dart';
import 'package:ytmusic_client/ui_debug/debug_app.dart';

const String _uiDefine = String.fromEnvironment(
  'UI',
  defaultValue: 'production',
);
const String _watchtimeDefine = String.fromEnvironment(
  'WATCHTIME',
  defaultValue: 'off',
);

MediaControlsBridge? _activeMediaControls;
WindowsTaskbarControlsBridge? _activeTaskbarControls;
VoidCallback? _pendingPostSplashWarmup;
bool _postSplashWarmupTriggered = false;

void _runPostSplashWarmup() {
  if (_postSplashWarmupTriggered) return;
  final cb = _pendingPostSplashWarmup;
  if (cb == null) return;
  _postSplashWarmupTriggered = true;
  _pendingPostSplashWarmup = null;
  cb();
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  bool simple = false;
  bool startupAnimationEnabled = true;
  // Run fast local startup (SQLite + settings + cached Home & sidebar playlists)
  // in parallel with offscreen GPU shader warm-up (DawnIntro + ShoreBackdrop)
  // BEFORE showing the first Win32 frame so zero DB, credential, or cold HLSL
  // compilation interrupts DawnIntro.
  Widget? preloadedRoot;
  Future<Widget> rootFuture;
  try {
    final results = await Future.wait<Object?>([
      DawnIntro.warmUpShader(),
      SoundCanvas.warmUpShoreShader(),
      _initialize(
        (value) => simple = value,
        onStartupAnimationLoaded: (enabled) =>
            startupAnimationEnabled = enabled,
        launchArgs: args,
      ),
    ]);
    preloadedRoot = results[2]! as Widget;
    rootFuture = Future<Widget>.value(preloadedRoot);
  } catch (error, stackTrace) {
    rootFuture = Future<Widget>.error(error, stackTrace);
  }
  runApp(
    StartupGate(
      startup: rootFuture,
      initialRoot: preloadedRoot,
      skipIntro: !startupAnimationEnabled,
      reducedMotion: () => simple || !startupAnimationEnabled,
      onRevealComplete: _runPostSplashWarmup,
    ),
  );
}

Future<Widget> _initialize(
  ValueChanged<bool> loaded, {
  ValueChanged<bool>? onStartupAnimationLoaded,
  List<String> launchArgs = const [],
}) async {
  // Resolve paths in parallel before loading native DLLs so the Win32 window
  // paints its first frame immediately without stalling on libmpv DLL load.
  final paths = await Future.wait<String>([
    AppPaths.resolveDatabasePath(),
    AppPaths.resolveDownloadsDirectory(),
  ]);
  final dbPath = paths[0];
  final downloadsDir = paths[1];

  final uiMode = UiMode.fromDefine(_uiDefine);
  final watchtimeBuildFlagEnabled =
      _watchtimeDefine.trim().toLowerCase() == 'on';

  final database = await AppDatabase.openFile(dbPath);
  final settingsStore = SqliteSettingsStore(
    database: database,
    legacyFallbackStore: FileSettingsStore(),
  );

  late final AppState appState;
  appState = AppState(
    uiMode: uiMode,
    watchtimeBuildFlagEnabled: watchtimeBuildFlagEnabled,
    database: database,
    downloadsDirectory: downloadsDir,
    credentialStore: SecureCredentialStore(),
    googleSignInLauncher: Platform.isWindows
        ? const WindowsGoogleSignInLauncher()
        : null,
    discordRpcTransport: Platform.isWindows
        ? const WindowsDiscordRpcTransport()
        : null,
    scrobbleSecretStore: SecureScrobbleSecretStore(),
    globalHotkeysBridge: Platform.isWindows
        ? WindowsGlobalHotkeysBridge()
        : null,
    settingsStore: settingsStore,
    audioEngine: MpvAudioEngine(),
    launchArgs: launchArgs,
    beforeUpdateExit: () async {
      _activeTaskbarControls?.dispose();
      _activeTaskbarControls = null;
      try {
        await _activeMediaControls?.dispose();
      } finally {
        try {
          await appState.dispose();
        } finally {
          await database.close();
        }
      }
    },
  );
  await appState.init(deferBackgroundWarmup: true);

  final MediaControlsBridge mediaControls = Platform.isWindows
      ? WindowsSmtcBridge(appState: appState)
      : Platform.isAndroid
      ? AndroidAudioServiceBridge(appState: appState)
      : const NoopMediaControlsBridge();
  _activeMediaControls = mediaControls;

  final WindowsTaskbarControlsBridge? taskbarControls = Platform.isWindows
      ? WindowsTaskbarControlsBridge(appState: appState)
      : null;
  _activeTaskbarControls = taskbarControls;
  taskbarControls?.attach();

  // Defer live background sync and update checks until the startup splash
  // reveal finishes (cached Home feed + cached sidebar playlists are already
  // rendered on Frame 0). Windows SMTC stays lazy until first track playback
  // so neither smtc_windows.dll nor libmpv-2.dll ever freezes the UI thread.
  _pendingPostSplashWarmup = () {
    appState.triggerDeferredWarmup();
    if (identical(_activeMediaControls, mediaControls)) {
      if (mediaControls is WindowsSmtcBridge) {
        mediaControls.attachLazy();
      } else {
        unawaited(mediaControls.initialize());
      }
    }
    if (Platform.isWindows && uiMode == UiMode.real && kUpdateRepo.isNotEmpty) {
      appState.updates.scheduleStartupCheck();
    }
  };
  if (_postSplashWarmupTriggered) {
    _postSplashWarmupTriggered = false;
    _runPostSplashWarmup();
  } else {
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 3500),
        _runPostSplashWarmup,
      ),
    );
  }

  // Keep Startup animation independent from Performance Mode.
  onStartupAnimationLoaded?.call(appState.settings.startupAnimationEnabled);
  loaded(appState.settings.reducedMotion);
  return uiMode == UiMode.real
      ? ProductionApp(appState: appState, enableStartupSplash: false)
      : buildRootApp(appState);
}

Widget buildRootApp(AppState appState) {
  return switch (appState.bootstrapInfo.uiMode) {
    UiMode.real => ProductionApp(appState: appState),
    UiMode.debug => DebugApp(appState: appState),
  };
}
