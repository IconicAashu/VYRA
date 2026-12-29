import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/audio/vyra_audio_handler.dart';
import 'package:vyra/core/models/library_aggregator.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/features/folders/folders_screen.dart';
import 'package:vyra/features/wrapped/wrapped_analytics_calculator.dart';
import 'package:vyra/features/wrapped/your_year_replayed_screen.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/components/vyra_artwork_image.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _NoopAudioHandler implements VyraAudioHandler {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeFavorites extends FavoritesNotifier {
  @override
  Set<String> build() => const {};
}

class _FakeRecents extends RecentPlaysNotifier {
  @override
  List<String> build() => const [];
}

class _FakeLibrary extends LibraryNotifier {
  _FakeLibrary(this._songs);
  final List<Song> _songs;

  @override
  LibraryState build() => LibraryState(songs: _songs, hasPermission: true);
}

Future<String> _writeSolidPng(
  Directory dir,
  String name, {
  required int width,
  required int height,
  required Color color,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = color,
  );
  final picture = recorder.endRecording();
  final img = await picture.toImage(width, height);
  final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(byteData!.buffer.asUint8List(), flush: true);
  return file.path;
}

const _fourSongs = [
  Song(id: 's1', title: 'Track 1', artist: 'A1', album: 'Alb 1', albumId: 'a1', durationMs: 180000, folderName: 'Flow', folderPath: '/music/Flow'),
  Song(id: 's2', title: 'Track 2', artist: 'A2', album: 'Alb 2', albumId: 'a2', durationMs: 190000, folderName: 'Flow', folderPath: '/music/Flow'),
  Song(id: 's3', title: 'Track 3', artist: 'A3', album: 'Alb 3', albumId: 'a3', durationMs: 200000, folderName: 'Flow', folderPath: '/music/Flow'),
  Song(id: 's4', title: 'Track 4', artist: 'A4', album: 'Alb 4', albumId: 'a4', durationMs: 210000, folderName: 'Flow', folderPath: '/music/Flow'),
];

void main() {
  late VyraSettingsRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repo = VyraSettingsRepository(prefs);
  });

  testWidgets('All 3 Wrapped Share cards display VYRA BY AASHU (never MUSIC BY VYRA) with compact badge & zero overflow', (tester) async {
    final report = WrappedAnalyticsCalculator.buildReport(
      dailyStats: const [
        ListeningDailyStat(
          dateIso: '2026-06-15',
          totalListenedMs: 3600000 * 12,
          songsPlayedCount: 40,
          morningMs: 3600000 * 4,
          afternoonMs: 3600000 * 4,
          eveningMs: 3600000 * 4,
        ),
      ],
      songDailyStats: const [
        SongDailyListeningStat(
          dateIso: '2026-06-15',
          songId: 's1',
          title: 'Midnight Echo',
          artist: 'Nova',
          album: 'Night Drive',
          albumId: 'a1',
          listenedMs: 3600000 * 6,
          playCount: 25,
          completedCount: 22,
          genre: 'Electronic',
        ),
        SongDailyListeningStat(
          dateIso: '2026-06-15',
          songId: 's2',
          title: 'Golden Hour',
          artist: 'Aashu',
          album: 'Dawn',
          albumId: 'a2',
          listenedMs: 3600000 * 3,
          playCount: 15,
          completedCount: 14,
          genre: 'Pop',
        ),
      ],
      librarySongs: _fourSongs,
      requestedYear: 2026,
    );

    for (final spec in const [
      (Size(360, 740), 1.0),
      (Size(360, 740), 1.15),
      (Size(393, 852), 1.0),
      (Size(412, 915), 1.0),
    ]) {
      tester.view.physicalSize = spec.$1;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('wrapped_${spec.$1}_${spec.$2}'),
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraPlatformBridgeProvider
                .overrideWithValue(const StubVyraPlatformBridge()),
            vyraAudioHandlerProvider.overrideWithValue(_NoopAudioHandler()),
            libraryProvider.overrideWith(() => _FakeLibrary(_fourSongs)),
            favoriteIdsProvider.overrideWith(_FakeFavorites.new),
            recentSongIdsProvider.overrideWith(_FakeRecents.new),
            wrappedReportProvider.overrideWith((ref, year) async => report),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: TextScaler.linear(spec.$2),
              ),
              child: child!,
            ),
            home: const YourYearReplayedScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Scroll down to "Share your year" carousel (no .first inside scrollUntilVisible!)
      await tester.scrollUntilVisible(
        find.byType(PageView),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 200));
      final pv = tester.widget<PageView>(find.byType(PageView).first);
      for (var p = 0; p < 3; p++) {
        pv.controller!.jumpToPage(p);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('MUSIC BY VYRA'), findsNothing);
        expect(find.text('VYRA BY AASHU'), findsNothing);
        expect(find.text('VYRA'), findsWidgets);
        expect(find.text('by Aashu'), findsWidgets);

        for (final vyraText in tester.widgetList<Text>(find.text('VYRA'))) {
          expect(vyraText.style?.letterSpacing ?? 0, lessThanOrEqualTo(0.4));
          expect(vyraText.style?.decoration, isNot(equals(TextDecoration.underline)));
        }
        for (final byText in tester.widgetList<Text>(find.text('by Aashu'))) {
          expect(byText.style?.letterSpacing ?? 0, lessThanOrEqualTo(0.4));
          expect(byText.style?.decoration, isNot(equals(TextDecoration.underline)));
        }

        final badgeFinder = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/images/vyra_logo_default.png',
        );
        expect(badgeFinder, findsWidgets);
        for (final img in tester.widgetList<Image>(badgeFinder)) {
          expect(img.width, lessThanOrEqualTo(14));
          expect(img.height, lessThanOrEqualTo(14));
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('FolderDetailScreen 4-panel mosaic locks intrinsic height & uniform scale across overscroll and collapse', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const folder = FolderGroup(
      name: 'Flow',
      path: '/music/Flow',
      songs: _fourSongs,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vyraSettingsRepoProvider.overrideWithValue(repo),
          vyraPlatformBridgeProvider
              .overrideWithValue(const StubVyraPlatformBridge()),
          vyraAudioHandlerProvider.overrideWithValue(_NoopAudioHandler()),
          libraryProvider.overrideWith(() => _FakeLibrary(_fourSongs)),
          favoriteIdsProvider.overrideWith(_FakeFavorites.new),
          recentSongIdsProvider.overrideWith(_FakeRecents.new),
          playbackSnapshotProvider.overrideWith(
            (_) => Stream.value(const VyraPlaybackSnapshot()),
          ),
        ],
        child: MaterialApp(
          theme: VyraTheme.buildTheme(brightness: Brightness.dark),
          home: FolderDetailScreen(
            folder: folder,
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final mosaicFinder = find.descendant(
      of: find.byKey(const ValueKey('vyra_stretchy_hero_box')),
      matching: find.byType(Column),
    ).first;
    final restSize = tester.getSize(mosaicFinder);

    // Pull down overscroll: outer box expands, mosaic layout height stays LOCKED, scaleX == scaleY!
    final drag = await tester.startGesture(const Offset(200, 420));
    await drag.moveBy(const Offset(0, 180));
    await tester.pump();
    final heroBoxStretched = tester.widget<Positioned>(
      find.byKey(const ValueKey('vyra_stretchy_hero_box')),
    );
    expect(heroBoxStretched.height!, greaterThan(restSize.height));
    final stretchedLayoutSize = tester.getSize(mosaicFinder);
    expect(stretchedLayoutSize.height, closeTo(restSize.height, 0.5));
    expect(stretchedLayoutSize.width, closeTo(restSize.width, 0.5));

    // Confirm uniform scaleX == scaleY on hero Transform
    final transformFinder = find.descendant(
      of: find.byKey(const ValueKey('vyra_stretchy_hero_box')),
      matching: find.byType(Transform),
    ).first;
    final m = tester.widget<Transform>(transformFinder).transform;
    expect(m.storage[0], closeTo(m.storage[5], 0.001));
    expect(m.storage[0], greaterThan(1.0));

    await drag.up();
    await tester.pump(const Duration(milliseconds: 500));

    // Scroll up collapse: mosaic stays fixed height (never squashed vertically!)
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -240));
    await tester.pump(const Duration(milliseconds: 120));
    final collapsedLayoutSize = tester.getSize(mosaicFinder);
    expect(collapsedLayoutSize.height, closeTo(restSize.height, 0.5));

    // Zero BoxFit.fill anywhere inside the mosaic
    for (final art in tester.widgetList<VyraArtworkImage>(find.byType(VyraArtworkImage))) {
      expect(art.fit, equals(BoxFit.cover));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('VyraArtworkImage preserves aspect ratio (single cacheWidth, no ResizeImagePolicy.exact) for wide 16:9 and tall 9:16 covers', (tester) async {
    late Directory tempDir;
    late String widePath;
    late String tallPath;
    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp('vyra_art_aspect_');
      widePath = await _writeSolidPng(
        tempDir,
        'wide.png',
        width: 320,
        height: 180,
        color: const Color(0xFF22AA66),
      );
      tallPath = await _writeSolidPng(
        tempDir,
        'tall.png',
        width: 180,
        height: 320,
        color: const Color(0xFF3366DD),
      );
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
    });

    // Hero decode cap stays crisp (<= 900) and thumbnails stay light (<= 360)
    expect(VyraArtworkImage.computeDecodePx(sizePx: 900, dpr: 3.0), equals(900));
    expect(VyraArtworkImage.computeDecodePx(sizePx: 160, dpr: 2.0), lessThanOrEqualTo(360));

    for (final path in [widePath, tallPath]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey('art_scope_$path'),
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraArtworkSizedProvider.overrideWith((ref, req) async => path),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 240,
                  child: VyraArtworkImage(
                    albumId: 'test',
                    sizePx: 900,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final imgs = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(imgs, isNotEmpty);
      for (final img in imgs) {
        expect(img.fit, equals(BoxFit.cover));
        expect(img.alignment, equals(Alignment.center));
        final provider = img.image;
        expect(provider, isA<ResizeImage>());
        final ri = provider as ResizeImage;
        // CRITICAL: height must be null so ResizeImage preserves exact native aspect ratio!
        expect(ri.width, isNotNull);
        expect(ri.height, isNull);
      }
      expect(tester.takeException(), isNull);
    }
  });
}
