import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/features/lyrics/lrc_parser.dart';
import 'package:vyra/features/lyrics/lyric_romanizer.dart';
import 'package:vyra/features/lyrics/lyrics_repository.dart';
import 'package:vyra/features/lyrics/lyrics_search_overlay_card.dart';
import 'package:vyra/features/lyrics/synced_lyrics_view.dart';
import 'package:vyra/features/player/classic_waveform_seekbar.dart';
import 'package:vyra/features/player/immersive_player_screen.dart';
import 'package:vyra/ui/theme/vyra_motion.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

void main() {
  group('LrcParser', () {
    test('parses timestamps, centiseconds, millis, offsets, and ignores metadata', () {
      const raw = '''
[ti:Midnight Echo]
[ar:VYRA]
[offset:500]
[00:01.00]First line
[00:05.500]Second line
[00:12.25]Third line
''';
      final parsed = LrcParser.parse(songId: 's1', syncedLyrics: raw);
      expect(parsed, isNotNull);
      expect(parsed!.isSynced, isTrue);
      expect(parsed.lines.length, 3);
      // With offset +500ms, timestamp shifts earlier by 500ms
      expect(parsed.lines[0].timestampMs, 500);
      expect(parsed.lines[0].text, 'First line');
      expect(parsed.lines[1].timestampMs, 5000);
      expect(parsed.lines[2].timestampMs, 11750);

      expect(LrcParser.findActiveLineIndex(parsed.lines, 0), -1);
      expect(LrcParser.findActiveLineIndex(parsed.lines, 500), 0);
      expect(LrcParser.findActiveLineIndex(parsed.lines, 4999), 0);
      expect(LrcParser.findActiveLineIndex(parsed.lines, 5000), 1);
      expect(LrcParser.findActiveLineIndex(parsed.lines, 15000), 2);
    });

    test('parses bare range/tilde timestamps & multi-timestamp lines cleanly', () {
      const rangeRaw = '''
00:01:37.290 ~ 00:01:39.770 Ni dell mull wangu tarsayi janni ae /
[00:12.00][01:05.00] Chorus line
''';
      final parsed = LrcParser.parse(songId: 'azul', syncedLyrics: rangeRaw);
      expect(parsed, isNotNull);
      expect(parsed!.isSynced, isTrue);
      expect(parsed.lines.length, 3);
      expect(parsed.lines[0].timestampMs, 12000);
      expect(parsed.lines[0].text, 'Chorus line');
      expect(parsed.lines[1].timestampMs, 65000);
      expect(parsed.lines[1].text, 'Chorus line');
      expect(parsed.lines[2].timestampMs, 97290);
      expect(parsed.lines[2].text, 'Ni dell mull wangu tarsayi janni ae');
      expect(parsed.lines[2].text.contains('~'), isFalse);
      expect(parsed.lines[2].text.contains('00:01:37'), isFalse);
    });
  });

  group('WaveformMath', () {
    test('smoothstep clamps cleanly and tapers both edges to zero (no cliff)', () {
      expect(WaveformMath.smoothstep(0, 28, 0), 0.0);
      expect(WaveformMath.smoothstep(0, 28, 28), 1.0);
      expect(WaveformMath.smoothstep(0, 28, 14), closeTo(0.5, 0.001));

      final (left1, left2) = WaveformMath.computeRibbonHeights(
        xPx: 0,
        activeEndXPx: 240,
        phase1: 0.4,
        phase2: 1.1,
        amplitudeScale: 1.0,
      );
      expect(left1, 0.0);
      expect(left2, 0.0);

      final (right1, right2) = WaveformMath.computeRibbonHeights(
        xPx: 240,
        activeEndXPx: 240,
        phase1: 0.4,
        phase2: 1.1,
        amplitudeScale: 1.0,
      );
      expect(right1, 0.0);
      expect(right2, 0.0);

      final (mid1, mid2) = WaveformMath.computeRibbonHeights(
        xPx: 120,
        activeEndXPx: 240,
        phase1: 0.4,
        phase2: 1.1,
        amplitudeScale: 1.0,
      );
      expect(mid1, greaterThan(0.0));
      expect(mid2, greaterThan(0.0));

      // Paused amplitude melt reaches exact zero
      final (paused1, paused2) = WaveformMath.computeRibbonHeights(
        xPx: 120,
        activeEndXPx: 240,
        phase1: 0.4,
        phase2: 1.1,
        amplitudeScale: 0.0,
      );
      expect(paused1, 0.0);
      expect(paused2, 0.0);
    });
  });

  group('LyricsBlurPolicy & Romanizer', () {
    test('keeps inactive blur steady during auto-scroll and clears only on manual drag', () {
      expect(
        LyricsBlurPolicy.blurSigmaForDistance(
          distanceFromActive: 0,
          userDragging: false,
          isSynced: true,
        ),
        0.0,
      );
      expect(
        LyricsBlurPolicy.blurSigmaForDistance(
          distanceFromActive: 1,
          userDragging: false,
          isSynced: true,
        ),
        1.8,
      );
      expect(
        LyricsBlurPolicy.blurSigmaForDistance(
          distanceFromActive: 2,
          userDragging: false,
          isSynced: true,
        ),
        3.2,
      );
      expect(
        LyricsBlurPolicy.blurSigmaForDistance(
          distanceFromActive: 4,
          userDragging: false,
          isSynced: true,
        ),
        4.8,
      );
      expect(
        LyricsBlurPolicy.blurSigmaForDistance(
          distanceFromActive: 3,
          userDragging: true,
          isSynced: true,
        ),
        0.0,
      );
    });

    test('detects non-Latin scripts accurately for ABC romanization', () {
      expect(LyricRomanizer.hasNonLatinScript('Hello world'), isFalse);
      expect(LyricRomanizer.hasNonLatinScript('तुम ही हो'), isTrue);
      expect(LyricRomanizer.hasNonLatinScript('사랑해'), isTrue);
      expect(LyricRomanizer.hasNonLatinScript('Привет'), isTrue);
    });
  });

  group('ImmersiveLyricsLeftPill', () {
    testWidgets('renders [ ABC | 文A | Search ] with 2 thin vertical dividers & zero comment icon', (tester) async {
      var romanizedToggled = false;
      var translateToggled = false;
      var searchTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: VyraTheme.buildTheme(brightness: Brightness.dark),
          home: Scaffold(
            body: Center(
              child: ImmersiveLyricsLeftPill(
                romanized: false,
                translated: false,
                onToggleRomanize: () => romanizedToggled = true,
                onToggleTranslate: () => translateToggled = true,
                onOpenSearch: () => searchTapped = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('ABC'), findsOneWidget);
      expect(find.text('文A'), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_lyrics_pill_div_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_lyrics_pill_div_2')), findsOneWidget);
      expect(find.byType(Icon), findsOneWidget);
      expect(find.byIcon(Icons.comment_outlined), findsNothing);
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);

      await tester.tap(find.text('ABC'));
      await tester.tap(find.text('文A'));
      await tester.tap(find.byIcon(Icons.search_rounded));
      expect(romanizedToggled, isTrue);
      expect(translateToggled, isTrue);
      expect(searchTapped, isTrue);
    });
  });

  group('3-Tier Smart LyricsMatcher & auto-search overlay', () {
    test('cleans noise tags and ranks Synced LRC + exact duration first', () {
      expect(
        LyricsMatcher.cleanQueryTitle('Attention (Official Video) [320kbps]'),
        'Attention',
      );
      expect(LyricsMatcher.formatDurationSec(211), '3:31');

      const wrongDurSynced = OnlineLyricsResult(
        id: '1',
        trackName: 'Attention',
        artistName: 'Charlie Puth',
        durationSec: 255,
        syncedLyrics: '[00:01.00]Wrong length',
      );
      const exactPlain = OnlineLyricsResult(
        id: '2',
        trackName: 'Attention',
        artistName: 'Charlie Puth',
        durationSec: 211,
        plainLyrics: 'Exact plain',
      );
      const exactSynced = OnlineLyricsResult(
        id: '3',
        trackName: 'Attention',
        artistName: 'Charlie Puth',
        durationSec: 212,
        syncedLyrics: '[00:01.00]Exact synced',
      );

      final sorted = LyricsMatcher.sortCandidates(
        [wrongDurSynced, exactPlain, exactSynced],
        211000,
      );
      expect(sorted.map((r) => r.id).toList(), ['3', '2', '1']);
      expect(
        LyricsMatcher.pickBestAutoMatch([wrongDurSynced], 211000),
        isNull,
      );
      expect(
        LyricsMatcher.pickBestAutoMatch([wrongDurSynced, exactSynced], 211000)?.id,
        '3',
      );
    });

    test('morph spring uses critically-damped 120fps tuning (0.94 / 320.0)', () {
      expect(VyraMotion.playerMorphDamping, 0.94);
      expect(VyraMotion.playerMorphStiffness, 320.0);
    });

    testWidgets('LyricsSearchOverlayCard auto-searches on open and shows duration & exact match badges', (tester) async {
      var searchCalls = 0;
      final song = const Song(
        id: 's_test',
        title: 'Attention (Official Video)',
        artist: 'Charlie Puth',
        album: 'Voicenotes',
        albumId: 'a1',
        durationMs: 211000,
        contentUri: '',
        filePath: '',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lyricsRepositoryProvider.overrideWithValue(
              _FakeLyricsRepo(
                onSearch: () {
                  searchCalls++;
                  return const [
                    OnlineLyricsResult(
                      id: 'exact_1',
                      trackName: 'Attention',
                      artistName: 'Charlie Puth',
                      albumName: 'Voicenotes',
                      durationSec: 211,
                      syncedLyrics: '[00:01.00]You just want attention',
                    ),
                    OnlineLyricsResult(
                      id: 'plain_2',
                      trackName: 'Attention (Alt)',
                      artistName: 'Charlie Puth',
                      durationSec: 218,
                      plainLyrics: 'You just want attention',
                    ),
                  ];
                },
              ),
            ),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: Scaffold(
              body: LyricsSearchOverlayCard(
                song: song,
                onResultSelected: (_) {},
                onDismiss: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(searchCalls, 1);
      expect(find.text('Playing: 3:31'), findsOneWidget);
      expect(find.text('Synced LRC'), findsOneWidget);
      expect(find.text('Plain'), findsOneWidget);
      expect(find.text('3:31'), findsOneWidget);
      expect(find.text('✓ Exact match'), findsOneWidget);
      expect(find.text('~7s'), findsOneWidget);
    });
  });
}

class _FakeLyricsRepo extends Fake implements LyricsRepository {
  _FakeLyricsRepo({required this.onSearch});

  final List<OnlineLyricsResult> Function() onSearch;

  @override
  Future<List<OnlineLyricsResult>> searchOnline({
    required String title,
    required String artist,
    int songDurationMs = 0,
  }) async =>
      onSearch();
}
