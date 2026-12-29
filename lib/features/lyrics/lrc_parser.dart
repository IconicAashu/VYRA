import '../../core/models/models.dart';

/// Pure-Dart LRC parser & binary-search active line lookup.
/// Handles:
/// - Standard LRC: `[mm:ss.xx]`, `[mm:ss.xxx]`, `[mm:ss]`
/// - Multi-timestamp lines: `[00:12.00][01:05.00] Chorus text`
/// - Extended `hh:mm:ss.xxx` LRC: `[00:01:37.290] text`
/// - Range / tilde timestamps (e.g. `00:01:37.290 ~ 00:01:39.770 lyric text`
///   or `[00:01:37.290 ~ 00:01:39.770] lyric text`) — strips the ENTIRE prefix!
/// - `[offset:ms]` shifts and `[ti:...]`/`[ar:...]`/`[al:...]`/`[by:...]` cleanup.
class LrcParser {
  const LrcParser._();

  // Matches `[hh:mm:ss.xxx]`, `[mm:ss.xx]`, `[mm:ss]` (with optional range `~ ...`).
  static final RegExp _bracketTimestampRegex = RegExp(
    r'\[(?:(\d{1,2}):)?(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?(?:\s*[~–-]\s*(?:\d{1,2}:)?\d{1,3}:\d{2}(?:[.:]\d{1,3})?)?\]',
  );
  // Matches unbracketed range/single start-of-line timestamps like `00:01:37.290 ~ 00:01:39.770 text`.
  static final RegExp _bareRangeLineRegex = RegExp(
    r'^(?:(\d{1,2}):)?(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?(?:\s*[~–-]\s*(?:\d{1,2}:)?\d{1,2}:\d{2}(?:[.:]\d{1,3})?)\s*(.+)$',
  );
  static final RegExp _offsetRegex =
      RegExp(r'^\[offset:\s*([+-]?\d+)\s*\]$', caseSensitive: false);
  static final RegExp _metadataTagRegex = RegExp(r'^\[[a-zA-Z]+:.*\]$');
  static final RegExp _inlineWordTagRegex =
      RegExp(r'<\d{1,3}:\d{2}(?:[.:]\d{1,3})?>');
  static final RegExp _strayLeadingTsRegex = RegExp(
    r'^(?:\d{1,2}:)?\d{1,2}:\d{2}(?:[.:]\d{1,3})?(?:\s*[~–-]\s*(?:\d{1,2}:)?\d{1,2}:\d{2}(?:[.:]\d{1,3})?)?\s*',
  );

  /// Binary-search lookup returning the active line index for [positionMs],
  /// or `-1` when before the first timestamp or empty.
  static int findActiveLineIndex(List<LyricLine> lines, int positionMs) {
    if (lines.isEmpty) return -1;
    var lo = 0;
    var hi = lines.length - 1;
    var ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final ts = lines[mid].timestampMs;
      if (ts == null) {
        var current = -1;
        for (var i = 0; i < lines.length; i++) {
          final t = lines[i].timestampMs;
          if (t == null) continue;
          if (t <= positionMs) {
            current = i;
          } else {
            break;
          }
        }
        return current;
      }
      if (ts <= positionMs) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }

  static LyricsData? parse({
    required String songId,
    String? syncedLyrics,
    String? plainLyrics,
    String provider = 'Local',
  }) {
    if (syncedLyrics != null && syncedLyrics.trim().isNotEmpty) {
      var offsetMs = 0;
      final parsed = <LyricLine>[];

      for (final rawLine in syncedLyrics.split(RegExp(r'\r?\n'))) {
        final trimmed = rawLine.trim();
        if (trimmed.isEmpty) continue;

        final offsetMatch = _offsetRegex.firstMatch(trimmed);
        if (offsetMatch != null) {
          offsetMs = (int.tryParse(offsetMatch.group(1)!) ?? 0)
              .clamp(-15000, 15000);
          continue;
        }

        final bracketMatches = _bracketTimestampRegex.allMatches(trimmed).toList();
        if (bracketMatches.isNotEmpty) {
          final afterTags = trimmed.replaceAll(_bracketTimestampRegex, '');
          final cleaned = _cleanLyricText(afterTags);
          if (cleaned.isEmpty) continue;

          for (final match in bracketMatches) {
            final ts = _timestampMsFromGroups(
              hoursRaw: match.group(1),
              minsRaw: match.group(2)!,
              secsRaw: match.group(3)!,
              fracRaw: match.group(4) ?? '',
              offsetMs: offsetMs,
            );
            if (ts != null) {
              parsed.add(LyricLine(timestampMs: ts, text: cleaned));
            }
          }
          continue;
        }

        final bareRangeMatch = _bareRangeLineRegex.firstMatch(trimmed);
        if (bareRangeMatch != null) {
          final cleaned = _cleanLyricText(bareRangeMatch.group(5) ?? '');
          if (cleaned.isEmpty) continue;
          final ts = _timestampMsFromGroups(
            hoursRaw: bareRangeMatch.group(1),
            minsRaw: bareRangeMatch.group(2)!,
            secsRaw: bareRangeMatch.group(3)!,
            fracRaw: bareRangeMatch.group(4) ?? '',
            offsetMs: offsetMs,
          );
          if (ts != null) {
            parsed.add(LyricLine(timestampMs: ts, text: cleaned));
          }
          continue;
        }

        if (_metadataTagRegex.hasMatch(trimmed)) continue;
      }

      if (parsed.isNotEmpty) {
        parsed.sort((a, b) => (a.timestampMs ?? 0).compareTo(b.timestampMs ?? 0));
        return LyricsData(
          songId: songId,
          isSynced: parsed.length >= 2,
          lines: parsed,
          provider: provider,
        );
      }
    }

    if (plainLyrics != null && plainLyrics.trim().isNotEmpty) {
      // Check whether plainLyrics actually contains embedded range/LRC timestamps!
      final hasRangeTs = _bareRangeLineRegex.hasMatch(plainLyrics) ||
          _bracketTimestampRegex.hasMatch(plainLyrics);
      if (hasRangeTs && (syncedLyrics == null || syncedLyrics.trim().isEmpty)) {
        final reparsed = parse(
          songId: songId,
          syncedLyrics: plainLyrics,
          plainLyrics: null,
          provider: provider,
        );
        if (reparsed != null) return reparsed;
      }
      final lines = plainLyrics
          .split(RegExp(r'\r?\n'))
          .map(_cleanLyricText)
          .where((l) => l.isNotEmpty && !_metadataTagRegex.hasMatch(l))
          .map((l) => LyricLine(text: l))
          .toList(growable: false);
      if (lines.isNotEmpty) {
        return LyricsData(
          songId: songId,
          isSynced: false,
          lines: lines,
          provider: provider,
        );
      }
    }

    return null;
  }

  static String _cleanLyricText(String raw) {
    var s = raw
        .replaceAll(_bracketTimestampRegex, '')
        .replaceAll(_inlineWordTagRegex, '')
        .trim();
    // Strip any lingering bare range timestamp prefix.
    if (s.contains('~') || RegExp(r'^\d{1,2}:\d{2}').hasMatch(s)) {
      s = s.replaceFirst(_strayLeadingTsRegex, '').trim();
    }
    // Strip trailing `/` artifacts.
    if (s.endsWith('/')) {
      s = s.replaceAll(RegExp(r'\s*/+\s*$'), '').trim();
    }
    return s;
  }

  static int? _timestampMsFromGroups({
    required String? hoursRaw,
    required String minsRaw,
    required String secsRaw,
    required String fracRaw,
    required int offsetMs,
  }) {
    final hours = hoursRaw != null ? (int.tryParse(hoursRaw) ?? 0) : 0;
    final minutes = int.tryParse(minsRaw) ?? -1;
    final seconds = int.tryParse(secsRaw) ?? -1;
    if (hours < 0 || minutes < 0 || seconds < 0 || seconds >= 60) return null;
    final millis = _parseMillis(fracRaw);
    return (((hours * 3600) + (minutes * 60) + seconds) * 1000 +
            millis -
            offsetMs)
        .clamp(0, 1 << 30);
  }

  static int _parseMillis(String raw) {
    if (raw.isEmpty) return 0;
    if (raw.length == 1) return (int.tryParse(raw) ?? 0) * 100;
    if (raw.length == 2) return (int.tryParse(raw) ?? 0) * 10;
    return int.tryParse(raw.substring(0, 3)) ?? 0;
  }
}
