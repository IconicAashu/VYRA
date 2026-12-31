import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../player/player_ambient_backdrop.dart';
import 'lyrics_repository.dart';

/// Clean floating dark "Search Lyrics" card rendered identically inside
/// ClassicPlayerScreen and ImmersivePlayerScreen:
/// - High-opacity `Color(0xF515151A)` (~96% opacity) with ALL 4 corners softly
///   rounded (`BorderRadius.circular(24)`), crisp `1.0px` `White 14%` rim, and
///   soft drop shadow (ZERO side dark strip bleeding beyond the card!).
/// - `clipBehavior: Clip.antiAlias` + inner `ShaderMask(BlendMode.dstIn)` bottom
///   fade so scrolled results tuck gracefully inside the rounded bottom border!
class LyricsSearchOverlayCard extends ConsumerStatefulWidget {
  const LyricsSearchOverlayCard({
    super.key,
    required this.song,
    required this.onResultSelected,
    required this.onDismiss,
  });

  final Song song;
  final ValueChanged<OnlineLyricsResult> onResultSelected;
  final VoidCallback onDismiss;

  @override
  ConsumerState<LyricsSearchOverlayCard> createState() =>
      _LyricsSearchOverlayCardState();
}

class _LyricsSearchOverlayCardState
    extends ConsumerState<LyricsSearchOverlayCard> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _artistCtrl;
  bool _loading = false;
  String? _error;
  List<OnlineLyricsResult> _results = const [];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(
      text: LyricsMatcher.cleanQueryTitle(widget.song.title),
    );
    _artistCtrl = TextEditingController(
      text: widget.song.artist.toLowerCase() == 'unknown artist'
          ? ''
          : widget.song.artist,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _search();
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(lyricsRepositoryProvider).searchOnline(
            title: _titleCtrl.text,
            artist: _artistCtrl.text,
            songDurationMs: widget.song.durationMs,
          );
      if (!mounted) return;
      setState(() {
        _results = list;
        _loading = false;
        if (list.isEmpty) _error = 'No matching lyrics found.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to reach lyrics service (offline or timeout).';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final durationLabel = formatPlayerTimeMs(widget.song.durationMs);

    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.42),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: 20,
              sigmaY: 20,
              tileMode: TileMode.clamp,
            ),
            child: Container(
              key: const ValueKey('lyrics_search_overlay_surface'),
              decoration: BoxDecoration(
                color: const Color(0x9E141418),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0x2EFFFFFF),
                  width: 0.85,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        color: Colors.white.withValues(alpha: 0.92),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Search Lyrics',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                      if (widget.song.durationMs > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(50),
                            color: const Color(0x24FFFFFF),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 12.5,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Playing: $durationLabel',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      GestureDetector(
                        onTap: widget.onDismiss,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0x24FFFFFF),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DarkGlassField(
                      controller: _titleCtrl,
                      hint: 'Song title',
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DarkGlassField(
                      controller: _artistCtrl,
                      hint: 'Artist',
                      onSubmitted: (_) => _search(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _loading ? null : _search,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                      child: const Icon(
                        Icons.search_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              if (_loading) ...[
                const SizedBox(height: 22),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Finding best duration-matched lyrics...',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
              ] else if (_error != null) ...[
                const SizedBox(height: 18),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 13,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 18),
              ] else if (_results.isNotEmpty) ...[
                const SizedBox(height: 10),
                Flexible(
                  child: ShaderMask(
                    key: const ValueKey('lyrics_search_results_fade_mask'),
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.88, 1.0],
                      colors: [Colors.white, Colors.white, Colors.transparent],
                    ).createShader(rect),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: _results.length,
                      separatorBuilder: (_, _) => Container(
                        height: 0.5,
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                      itemBuilder: (context, index) {
                        final res = _results[index];
                        final diff = LyricsMatcher.durationDiffSec(
                          res.durationSec,
                          widget.song.durationMs,
                        );
                        final subtitleParts = [
                          res.artistName,
                          if (res.albumName != null && res.albumName!.isNotEmpty)
                            res.albumName!,
                        ].join(' · ');

                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => widget.onResultSelected(res),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        res.trackName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitleParts,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.72),
                                          fontSize: 12,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2.5,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(50),
                                              color: res.hasSynced
                                                  ? const Color(0xFF22C55E)
                                                      .withValues(alpha: 0.22)
                                                  : Colors.white
                                                      .withValues(alpha: 0.12),
                                            ),
                                            child: Text(
                                              res.hasSynced
                                                  ? 'Synced LRC'
                                                  : 'Plain',
                                              style: TextStyle(
                                                color: res.hasSynced
                                                    ? const Color(0xFF4ADE80)
                                                    : Colors.white
                                                        .withValues(alpha: 0.80),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                          ),
                                          if (res.durationSec != null &&
                                              res.durationSec! > 0)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2.5,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(50),
                                                color: Colors.white
                                                    .withValues(alpha: 0.12),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.schedule_rounded,
                                                    size: 11,
                                                    color: Colors.white
                                                        .withValues(alpha: 0.82),
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    LyricsMatcher
                                                        .formatDurationSec(
                                                      res.durationSec,
                                                    ),
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                        alpha: 0.90,
                                                      ),
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontFeatures: const [
                                                        FontFeature
                                                            .tabularFigures(),
                                                      ],
                                                      decoration:
                                                          TextDecoration.none,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (diff != null)
                                            _DurationMatchBadge(diffSec: diff),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.white.withValues(alpha: 0.56),
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 14),
            ],
          ),
        ),
          ),
        ),
      ),
    );
  }
}

class _DurationMatchBadge extends StatelessWidget {
  const _DurationMatchBadge({required this.diffSec});

  final int diffSec;

  @override
  Widget build(BuildContext context) {
    final (String label, Color bg, Color fg) = switch (diffSec) {
      <= 3 => (
          '✓ Exact match',
          const Color(0xFF22C55E).withValues(alpha: 0.24),
          const Color(0xFF4ADE80),
        ),
      <= 8 => (
          '~${diffSec}s',
          const Color(0xFFF59E0B).withValues(alpha: 0.22),
          const Color(0xFFFBBF24),
        ),
      _ => (
          '${diffSec}s diff',
          Colors.white.withValues(alpha: 0.10),
          Colors.white.withValues(alpha: 0.64),
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        color: bg,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _DarkGlassField extends StatelessWidget {
  const _DarkGlassField({
    required this.controller,
    required this.hint,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    // Isolate from global Light-Mode InputDecorationTheme so white inner bars
    // NEVER leak inside dark frosted Search Lyrics capsules!
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x1EFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0x24FFFFFF),
          width: 0.6,
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: Colors.transparent,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
        child: TextField(
          controller: controller,
          onSubmitted: onSubmitted,
          textInputAction: TextInputAction.search,
          cursorColor: const Color(0xFFFF453A),
          style: const TextStyle(
            color: Color(0xFFFFFFFF),
            fontSize: 14,
            fontWeight: FontWeight.w500,
            decoration: TextDecoration.none,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.transparent,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0x8AFFFFFF),
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
