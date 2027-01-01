import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';
import 'package:ytmusic_client/state/app_state.dart';
import 'package:ytmusic_client/state/models/models.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/screens/library_screen.dart';
import 'package:ytmusic_client/ui/theme/app_theme.dart';
import 'package:ytmusic_client/ui/widgets/file_drop_zone.dart';

import '../helpers/fake_audio_engine.dart';
import '../helpers/signed_in_credential_store.dart';

Uint8List _minimalWavBytes() {
  final out = BytesBuilder()
    ..add(ascii.encode('RIFF'))
    ..add([0x64, 0x1F, 0x00, 0x00])
    ..add(ascii.encode('WAVEfmt '))
    ..add([
      16,
      0,
      0,
      0,
      1,
      0,
      1,
      0,
      0x40,
      0x1F,
      0,
      0,
      0x40,
      0x1F,
      0,
      0,
      1,
      0,
      8,
      0,
    ])
    ..add(ascii.encode('data'))
    ..add([0x40, 0x1F, 0x00, 0x00])
    ..add(Uint8List(8000));
  return out.toBytes();
}

void main() {
  group('Library filter & view controls simplification', () {
    test(
      'legacy persisted view modes migrate cleanly to largeCards / list',
      () {
        expect(
          LibraryViewMode.fromStorage('mediumCards'),
          LibraryViewMode.largeCards,
        );
        expect(
          LibraryViewMode.fromStorage('smallCards'),
          LibraryViewMode.largeCards,
        );
        expect(
          LibraryViewMode.fromStorage('compactList'),
          LibraryViewMode.list,
        );
        expect(
          LibraryViewMode.fromStorage('largeCards'),
          LibraryViewMode.largeCards,
        );
        expect(LibraryViewMode.fromStorage('list'), LibraryViewMode.list);

        final prefs = LibraryCategoryViewPrefs.fromJson(const {
          'viewMode': 'smallCards',
          'cardWidth': 126.0,
          'sortMode': 'alphaAsc',
        }, LibraryCategory.playlists);
        expect(prefs.viewMode, LibraryViewMode.largeCards);
        expect(prefs.cardWidth, LibraryViewMode.largeCards.defaultCardWidth);
      },
    );

    testWidgets(
      'removes Pinned sub-filter from Playlists, Albums, and Artists and keeps only Large Cards + List view buttons with no Card Size slider',
      (tester) async {
        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          audioEngine: FakeAudioEngine(),
          httpClient: client,
          database: db,
        );
        await tester.runAsync(app.init);
        addTearDown(() => tester.runAsync(app.dispose));

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: LibraryScreen(
                appState: app,
                strings: AppStrings.ofCode('tr'),
                filterQuery: '',
                onOpenPlaylist: (_) {},
                onCreatePlaylist: () {},
                onOpenSettings: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final cat in const [
          LibraryCategory.playlists,
          LibraryCategory.albums,
          LibraryCategory.artists,
          LibraryCategory.songs,
          LibraryCategory.local,
        ]) {
          final tab = find.byKey(Key('library_cat_${cat.name}'));
          await tester.ensureVisible(tab);
          await tester.tap(tab);
          await tester.pumpAndSettle();

          // Pinned filter pill must not appear in any Library category
          expect(find.text('Sabitlenenler'), findsNothing);
          // Card size slider and removed view modes must not appear
          expect(
            find.byKey(const Key('library_card_size_slider')),
            findsNothing,
          );
          expect(find.text('Kart boyutu'), findsNothing);
          expect(
            find.byKey(const Key('library_view_mediumCards')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('library_view_smallCards')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('library_view_compactList')),
            findsNothing,
          );
          // Large cards and List remain available
          expect(
            find.byKey(const Key('library_view_largeCards')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('library_view_list')), findsOneWidget);
        }
      },
    );
  });

  group('Local Music drag-and-drop (all supported audio files & folders)', () {
    test('isSupportedLocalAudioDropCandidate accepts all 9 audio extensions + existing folders and rejects unsupported files', () {
      final tempDir = Directory.systemTemp.createTempSync('sona_drop_ext_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      for (final ext in kSupportedLocalAudioExtensions) {
        expect(
          isSupportedLocalAudioDropCandidate(p.join(tempDir.path, 'track$ext')),
          isTrue,
          reason: 'Expected $ext to be accepted',
        );
        expect(
          isSupportedLocalAudioDropCandidate(
            p.join(tempDir.path, 'TRACK${ext.toUpperCase()}'),
          ),
          isTrue,
          reason: 'Expected uppercase $ext to be accepted',
        );
      }
      expect(isSupportedLocalAudioDropCandidate(tempDir.path), isTrue);
      expect(
        isSupportedLocalAudioDropCandidate(p.join(tempDir.path, 'notes.txt')),
        isFalse,
      );
      expect(
        isSupportedLocalAudioDropCandidate(p.join(tempDir.path, 'cover.png')),
        isFalse,
      );
    });

    testWidgets(
      'supports drag hover overlay, dropping standalone audio files, dropping folders, skipping unsupported files, and re-dropping hidden files',
      (tester) async {
        final rootDir = await tester.runAsync(
          () => Directory.systemTemp.createTemp('sona_local_drop_ui_'),
        );
        final looseDir = Directory(p.join(rootDir!.path, 'LooseFiles'));
        final albumDir = Directory(p.join(rootDir.path, 'DroppedAlbumFolder'));
        late File looseWav;
        late File ignoredOtherWav;
        late File folderWav;
        late File txtFile;

        await tester.runAsync(() async {
          looseDir.createSync(recursive: true);
          albumDir.createSync(recursive: true);
          final wav = _minimalWavBytes();
          looseWav = File(
            p.join(looseDir.path, 'Solo Artist - Single Drop.wav'),
          )..writeAsBytesSync(wav);
          // Another file in the same directory that was NOT dropped — must NOT be imported!
          ignoredOtherWav = File(
            p.join(looseDir.path, 'Other Artist - Do Not Import.wav'),
          )..writeAsBytesSync(wav);
          folderWav = File(p.join(albumDir.path, 'Band - Folder Track.wav'))
            ..writeAsBytesSync(wav);
          txtFile = File(p.join(looseDir.path, 'readme.txt'))
            ..writeAsStringSync('not audio');
        });
        addTearDown(() async {
          await tester.runAsync(() async {
            if (rootDir.existsSync()) rootDir.deleteSync(recursive: true);
          });
        });

        final db = await tester.runAsync(AppDatabase.openInMemory);
        addTearDown(() => tester.runAsync(db!.close));
        final client = MockClient((_) async => http.Response('{}', 200));
        addTearDown(client.close);
        final app = AppState(
          uiMode: UiMode.real,
          credentialStore: signedInCredentialStore(),
          settingsStore: InMemorySettingsStore(),
          audioEngine: FakeAudioEngine(),
          httpClient: client,
          database: db,
        );
        await tester.runAsync(app.init);
        addTearDown(() => tester.runAsync(app.dispose));

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(1440, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildDarkTheme(app.palette.palette),
            home: Scaffold(
              body: LibraryScreen(
                appState: app,
                strings: AppStrings.ofCode('tr'),
                filterQuery: '',
                onOpenPlaylist: (_) {},
                onCreatePlaylist: () {},
                onOpenSettings: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Local Music tab
        final localTab = find.byKey(const Key('library_cat_local'));
        await tester.ensureVisible(localTab);
        await tester.tap(localTab);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('library_local_drop_zone')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('library_local_drop_card')),
          findsOneWidget,
        );

        final zoneCenter = tester.getCenter(
          find.byKey(const Key('library_local_drop_zone')),
        );

        // 1. Drag enter with supported audio file shows drop overlay
        NativeFileDropDispatcher.debugDispatchDragEnter(zoneCenter, [
          looseWav.path,
        ]);
        await tester.pump();
        expect(
          find.byKey(const Key('library_local_drop_overlay')),
          findsOneWidget,
        );

        // 2. Drop a single audio file + an unsupported .txt -> ONLY dropped audio file is imported!
        await tester.runAsync(() async {
          NativeFileDropDispatcher.debugDispatchDrop(zoneCenter, [
            looseWav.path,
            txtFile.path,
          ]);
          // Wait briefly for Isolate scan & SQLite write
          for (var i = 0; i < 40; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            if (app.localMusic.tracks.isNotEmpty && !app.localMusic.scanning) {
              break;
            }
          }
        });
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('library_local_drop_overlay')),
          findsNothing,
        );
        expect(app.localMusic.tracks, hasLength(1));
        expect(app.localMusic.tracks.first.title, 'Single Drop');
        expect(app.localMusic.folders, isEmpty);
        expect(app.localMusic.standaloneFiles, hasLength(1));
        // Unrelated sibling file in LooseFiles was NOT dragged and must NOT be scanned!
        expect(
          app.localMusic.tracks.any((t) => t.filePath == ignoredOtherWav.path),
          isFalse,
        );
        expect(find.text('Single Drop'), findsOneWidget);

        // 3. Drop an entire folder onto the populated Local Music view
        await tester.runAsync(() async {
          NativeFileDropDispatcher.debugDispatchDrop(zoneCenter, [
            albumDir.path,
          ]);
          for (var i = 0; i < 40; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            if (app.localMusic.tracks.length >= 2 && !app.localMusic.scanning) {
              break;
            }
          }
        });
        await tester.pumpAndSettle();

        expect(app.localMusic.folders, hasLength(1));
        expect(app.localMusic.tracks, hasLength(2));
        expect(find.text('Folder Track'), findsOneWidget);
        expect(
          app.localMusic.tracks.any((t) => t.filePath == folderWav.path),
          isTrue,
        );

        // 4. Removing standalone track hides it, and re-dropping brings it back!
        final singleId = app.localMusic.tracks
            .firstWhere((t) => t.title == 'Single Drop')
            .videoId;
        await tester.runAsync(
          () => app.localMusic.removeTrackFromLibraryOnly(singleId),
        );
        await tester.pumpAndSettle();
        expect(app.localMusic.tracks, hasLength(1));
        expect(await tester.runAsync(looseWav.exists), isTrue);

        await tester.runAsync(() async {
          NativeFileDropDispatcher.debugDispatchDrop(zoneCenter, [
            looseWav.path,
          ]);
          for (var i = 0; i < 40; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            if (app.localMusic.tracks.length >= 2 && !app.localMusic.scanning) {
              break;
            }
          }
        });
        await tester.pumpAndSettle();
        expect(app.localMusic.tracks, hasLength(2));
        expect(find.text('Single Drop'), findsOneWidget);

        // 5. Reset library layout preserves both localMusicFolders and localMusicFiles
        await tester.runAsync(app.settings.resetLibraryLayout);
        expect(app.localMusic.folders, hasLength(1));
        expect(app.localMusic.standaloneFiles, hasLength(1));
      },
    );
  });
}
