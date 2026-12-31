import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyra/core/models/library_aggregator.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/album_bio_service.dart';
import 'package:vyra/features/artists/artist_detail_screen.dart';
import 'package:vyra/features/root/floating_nav_dock.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/components/vyra_nav_icons.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _FakeArtistCustomizationsNotifier
    extends ArtistCustomizationsNotifier {
  @override
  Map<String, ArtistCustomization> build() => const {};
}

class _FakeLibraryNotifier extends LibraryNotifier {
  _FakeLibraryNotifier(this._songs);
  final List<Song> _songs;

  @override
  LibraryState build() => LibraryState(songs: _songs, hasPermission: true);
}

void main() {
  group('VyraFloatingNavDock', () {
    testWidgets('renders 4 Apple iOS labeled tabs with red active highlight and responds to tap & scrub', (tester) async {
      var selected = 0;
      final haptics = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: VyraTheme.buildTheme(brightness: Brightness.dark),
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  return SizedBox(
                    width: 360,
                    child: VyraFloatingNavDock(
                      selectedIndex: selected,
                      onTabSelected: (idx) => setState(() => selected = idx),
                      onActiveTabReselected: (_) {},
                      onHaptic: haptics.add,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // 4 restored custom rounded icons (icon-only — zero visible text labels!)
      expect(find.byType(VyraNavIcon), findsNWidgets(4));
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(find.bySemanticsLabel('Home'), findsOneWidget);
      expect(find.bySemanticsLabel('Songs'), findsOneWidget);
      expect(find.bySemanticsLabel('Library'), findsOneWidget);
      expect(find.bySemanticsLabel('Search'), findsOneWidget);
      expect(
        tester.widget<VyraNavIcon>(find.byType(VyraNavIcon).first).color,
        const Color(0xFFFF453A),
      );

      // Tap Search (index 3)
      await tester.tap(find.bySemanticsLabel('Search'));
      await tester.pumpAndSettle();
      expect(selected, 3);
      expect(haptics, contains('click'));

      // Horizontal drag-scrub across 4-icon dock
      haptics.clear();
      final rect = tester.getRect(find.byType(VyraFloatingNavDock));
      final gesture = await tester.startGesture(Offset(rect.left + 44, rect.center.dy));
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(180, 0));
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(haptics, contains('tick'));
      expect(haptics.last, 'click');
      expect(selected, inInclusiveRange(1, 3));
    });
  });

  group('Search real-time filtering', () {
    const sampleSongs = [
      Song(id: '1', title: 'Midnight Echo', artist: 'Nova', album: 'Night Sky', albumId: 'a1'),
      Song(id: '2', title: 'Solar Flare', artist: 'Helios', album: 'Daybreak', albumId: 'a2'),
      Song(id: '3', title: 'Echoes of Dawn', artist: 'Nova', album: 'Horizon', albumId: 'a3'),
    ];
    final lib = LibraryAggregator.build(sampleSongs);

    test('empty query returns empty results', () {
      final res = SearchResults.filter(lib, '   ');
      expect(res.isEmpty, isTrue);
    });

    test('matches songs, albums, and artists case-insensitively', () {
      final res = SearchResults.filter(lib, 'nova');
      expect(res.songs.length, 2);
      expect(res.albums.length, 2);
      expect(res.artists.length, 1);

      final echo = SearchResults.filter(lib, 'ECHO');
      expect(echo.songs.map((s) => s.id).toSet(), {'1', '3'});
      expect(echo.albums, isEmpty);
    });
  });

  group('Artist singular/plural & multi-album arrow visibility', () {
    test('formats singular and plural album/song counts accurately', () {
      expect(
        LibraryAggregator.formatArtistCounts(albumCount: 1, songCount: 1),
        '1 album · 1 song',
      );
      expect(
        LibraryAggregator.formatArtistCounts(albumCount: 2, songCount: 3),
        '2 albums · 3 songs',
      );
      expect(
        LibraryAggregator.formatArtistCounts(albumCount: 1, songCount: 4),
        '1 album · 4 songs',
      );
    });

    testWidgets('hides ↓ album toggle when artist has 1 album and shows it when >= 2', (tester) async {
      const oneAlbumSongs = [
        Song(id: '1', title: 'A', artist: 'Solo', album: 'Only', albumId: 'alb1'),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraPlatformBridgeProvider.overrideWithValue(const StubVyraPlatformBridge()),
            libraryProvider.overrideWith(() => _FakeLibraryNotifier(oneAlbumSongs)),
            artistCustomizationsProvider.overrideWith(_FakeArtistCustomizationsNotifier.new),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.light),
            home: ArtistDetailScreen(
              artistName: 'Solo',
              onOpenAlbum: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 album · 1 song'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsNothing);

      const twoAlbumSongs = [
        Song(id: '1', title: 'A', artist: 'Duo', album: 'First', albumId: 'alb1'),
        Song(id: '2', title: 'B', artist: 'Duo', album: 'Second', albumId: 'alb2'),
      ];
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            vyraPlatformBridgeProvider.overrideWithValue(const StubVyraPlatformBridge()),
            libraryProvider.overrideWith(() => _FakeLibraryNotifier(twoAlbumSongs)),
            artistCustomizationsProvider.overrideWith(_FakeArtistCustomizationsNotifier.new),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.light),
            home: ArtistDetailScreen(
              artistName: 'Duo',
              onOpenAlbum: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 albums · 2 songs'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    });
  });
}
