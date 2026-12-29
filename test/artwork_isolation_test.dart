import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/ui/components/vyra_artwork_image.dart';

Future<String> _writeTinyPng(Directory dir, String name, Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, 64, 64), Paint()..color = color);
  final img = await recorder.endRecording().toImage(64, 64);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
  return file.path;
}

void main() {
  late VyraSettingsRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repo = VyraSettingsRepository(prefs);
  });

  group('Per-song artwork isolation', () {
    const sharedAlbumId = '999';
    const songA = Song(
      id: '101',
      title: 'Downloaded Track A',
      artist: 'Artist A',
      album: 'SnapTube Audio',
      albumId: sharedAlbumId,
      filePath: '/storage/emulated/0/SnapTube Audio/track_a.mp3',
      sizeBytes: 4000000,
      dateModified: 1700000001,
    );
    const songB = Song(
      id: '102',
      title: 'Downloaded Track B',
      artist: 'Artist B',
      album: 'SnapTube Audio',
      albumId: sharedAlbumId,
      filePath: '/storage/emulated/0/SnapTube Audio/track_b.mp3',
      sizeBytes: 5000000,
      dateModified: 1700000002,
    );

    test('distinct downloaded songs sharing albumId produce distinct cache & dedup keys', () {
      final reqA = ArtworkRequest.fromSong(songA, sizePx: 160);
      final reqB = ArtworkRequest.fromSong(songB, sizePx: 160);
      expect(reqA, isNot(equals(reqB)));
      expect(reqA.cacheKey, isNot(equals(reqB.cacheKey)));
      expect(
        ArtworkRequest.dedupKeyForSong(songA),
        isNot(equals(ArtworkRequest.dedupKeyForSong(songB))),
      );
      expect(reqA.isAlbumEntity, isFalse);
      expect(reqB.isAlbumEntity, isFalse);
    });

    test('changing fileSize or dateModified invalidates the cache key', () {
      final base = ArtworkRequest.fromSong(songA, sizePx: 160);
      final modifiedSize = ArtworkRequest.fromSong(
        songA.copyWith(sizeBytes: 4123456),
        sizePx: 160,
      );
      final modifiedTime = ArtworkRequest.fromSong(
        songA.copyWith(dateModified: 1799999999),
        sizePx: 160,
      );
      expect(base.cacheKey, isNot(equals(modifiedSize.cacheKey)));
      expect(base.cacheKey, isNot(equals(modifiedTime.cacheKey)));
    });

    test('generic/unknown album names are blocked from shared albumart fallback', () {
      for (final name in const [
        '',
        '<unknown>',
        'Unknown Album',
        'Download',
        'Downloads',
        'SnapTube Audio',
        'VidMate',
        'Music',
        'Audio',
        'Telegram',
        'WhatsApp Audio',
      ]) {
        expect(
          ArtworkRequest.isGenericAlbumName(name),
          isTrue,
          reason: '"$name" should be treated as generic',
        );
      }
      expect(ArtworkRequest.isGenericAlbumName('Night Drive'), isFalse);
      expect(ArtworkRequest.isGenericAlbumName('Random Access Memories'), isFalse);
    });

    testWidgets('switching Song A (with art) -> Song B (no art, same albumId) immediately clears Song A image', (tester) async {
      late Directory tempDir;
      late String pathA;
      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('vyra_art_iso_');
        pathA = await _writeTinyPng(tempDir, 'a.png', const Color(0xFFDD3344));
      });
      addTearDown(() async {
        await tester.runAsync(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });
      });

      final container = ProviderContainer(
        overrides: [
          vyraSettingsRepoProvider.overrideWithValue(repo),
          vyraArtworkSizedProvider.overrideWith((ref, req) async {
            if (req.songId == '101') return pathA;
            return null;
          }),
        ],
      );
      addTearDown(container.dispose);

      Widget buildFor(Song s) => UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox.square(
                    dimension: 120,
                    child: VyraArtworkImage.fromSong(s, sizePx: 160),
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(buildFor(songA));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byType(Image), findsOneWidget);

      // Switch to Song B (same albumId, genuinely no artwork!)
      await tester.pumpWidget(buildFor(songB));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
