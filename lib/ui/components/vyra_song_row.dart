import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../theme/vyra_theme.dart';
import 'vyra_artwork_image.dart';

/// Reusable open-canvas song row matching exact locked Songs spec:
/// `rowHeight: 60`, `46×46` rounded (`10px`) cover, `TextOverflow.ellipsis`
/// title/artist, whisper-blush flat active pill with coral-rose title &
/// compact 3-bar equalizer indicator beside the duration.
class VyraSongRow extends StatelessWidget {
  const VyraSongRow({
    super.key,
    required this.song,
    required this.onTap,
    this.onMoreTap,
    this.onMoreTapAt,
    this.isActive = false,
    this.isPlaying = false,
    this.isHighlighted = false,
    this.showDuration = false,
    this.trailingMeta,
    this.rowHeight = 60,
    this.artworkSize = 46,
    this.artworkRadius = 10,
    this.horizontalPadding = 16,
    this.fadeColor,
    this.showBottomDivider = false,
    this.useHorizontalMoreIcon = false,
    this.dividerColor,
    this.accentColor,
    this.activeRowColor,
    this.showMoreOnActive = false,
    this.animateEqualizer = false,
    this.activeBorderRadius = 14,
  });

  final Song song;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final ValueChanged<Offset>? onMoreTapAt;
  final bool isActive;
  final bool isPlaying;
  final bool isHighlighted;
  final bool showDuration;
  final String? trailingMeta;
  final double rowHeight;
  final double artworkSize;
  final double artworkRadius;
  final double horizontalPadding;
  final Color? fadeColor;
  final bool showBottomDivider;
  final bool useHorizontalMoreIcon;
  final Color? dividerColor;
  final Color? accentColor;
  final Color? activeRowColor;
  final bool showMoreOnActive;
  final bool animateEqualizer;
  final double activeBorderRadius;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final hasMore = onMoreTap != null || onMoreTapAt != null;

    final activeAccent = accentColor ?? tokens.microAccent;
    final rowBg = isHighlighted
        ? tokens.accent.withValues(alpha: tokens.isDark ? 0.12 : 0.06)
        : (isActive
            ? (activeRowColor ?? tokens.activeRowBlush)
            : Colors.transparent);
    final iosSecondaryInk = tokens.isDark
        ? const Color(0xFF8E8E93)
        : const Color(0xFF6E6E73);
    final rowPressed = tokens.isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFE5E5EA);
    final rowRadius = BorderRadius.circular(activeBorderRadius);

    final rowContent = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      constraints: BoxConstraints(minHeight: rowHeight),
      margin: (isHighlighted || isActive)
          ? EdgeInsets.symmetric(horizontal: useHorizontalMoreIcon ? 8 : 10)
          : EdgeInsets.zero,
      decoration: isHighlighted
          ? BoxDecoration(
              borderRadius: rowRadius,
              color: rowBg,
              border: Border.all(
                color: activeAccent.withValues(alpha: 0.65),
                width: 1.0,
              ),
            )
          : (isActive
              ? BoxDecoration(
                  borderRadius: rowRadius,
                  color: rowBg,
                )
              : null),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: rowRadius,
          splashColor: useHorizontalMoreIcon ? Colors.transparent : null,
          highlightColor: useHorizontalMoreIcon ? rowPressed : null,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: (isHighlighted || isActive)
                  ? horizontalPadding - (useHorizontalMoreIcon ? 8 : 10)
                  : horizontalPadding,
              vertical: 7,
            ),
            child: Row(
              children: [
                VyraArtworkImage.fromSong(
                  song,
                  sizePx: 160,
                  width: artworkSize,
                  height: artworkSize,
                  borderRadius: BorderRadius.circular(artworkRadius),
                  showBorder: false,
                  showPlayingEqualizer: false,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: useHorizontalMoreIcon ? 15.5 : 15.0,
                          fontWeight: FontWeight.w600,
                          letterSpacing: useHorizontalMoreIcon ? -0.2 : -0.15,
                          color: isActive
                              ? activeAccent
                              : (tokens.isDark
                                  ? const Color(0xFFFFFFFF)
                                  : const Color(0xFF000000)),
                          height: 1.2,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        song.artist,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: useHorizontalMoreIcon ? 13.0 : 12.5,
                          fontWeight: FontWeight.w400,
                          color: iosSecondaryInk,
                          height: 1.2,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailingMeta != null && trailingMeta!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    trailingMeta!,
                    style: TextStyle(
                      fontSize: useHorizontalMoreIcon ? 12.5 : 12,
                      fontWeight: FontWeight.w400,
                      color: iosSecondaryInk,
                      fontFeatures: VyraTheme.tabularFigures,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ] else if (showDuration && song.durationMs > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    song.formattedDuration,
                    style: TextStyle(
                      fontSize: useHorizontalMoreIcon ? 13 : 12,
                      fontWeight: FontWeight.w400,
                      color: iosSecondaryInk,
                      fontFeatures: VyraTheme.tabularFigures,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
                if (isActive) ...[
                  const SizedBox(width: 6),
                  RepaintBoundary(
                    child: _ActiveEqualizerBars(
                      key: const ValueKey('active_song_eq_bars'),
                      color: activeAccent,
                      isPlaying: isPlaying,
                      animate: animateEqualizer,
                    ),
                  ),
                  if (hasMore && showMoreOnActive) ...[
                    const SizedBox(width: 2),
                    _buildMoreButton(
                      hasMore: hasMore,
                      iosSecondaryInk: iosSecondaryInk,
                      tokens: tokens,
                      size: 32,
                    ),
                  ] else if (hasMore)
                    const SizedBox(width: 6),
                ] else if (hasMore)
                  _buildMoreButton(
                    hasMore: hasMore,
                    iosSecondaryInk: iosSecondaryInk,
                    tokens: tokens,
                    size: 36,
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!showBottomDivider) return rowContent;

    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: rowContent),
        Positioned(
          left: horizontalPadding + artworkSize + 12,
          right: horizontalPadding,
          bottom: 0,
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('ios_song_row_divider'),
              height: 0.5,
              color: dividerColor ??
                  (tokens.isDark
                      ? const Color(0xFF2C2C2E)
                      : const Color(0xFFC6C6C8)),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildMoreButton({
    required bool hasMore,
    required Color iosSecondaryInk,
    required VyraColors tokens,
    required double size,
  }) {
    return Builder(
      builder: (btnCtx) => SizedBox(
        width: size,
        height: 36,
        child: IconButton(
          padding: EdgeInsets.zero,
          icon: Icon(
            useHorizontalMoreIcon
                ? Icons.more_horiz_rounded
                : Icons.more_vert_rounded,
            size: useHorizontalMoreIcon ? 20 : 19,
            color: useHorizontalMoreIcon ? iosSecondaryInk : tokens.textMuted,
          ),
          onPressed: () {
            if (onMoreTapAt != null) {
              final box = btnCtx.findRenderObject() as RenderBox?;
              final pos = box != null
                  ? box.localToGlobal(
                      Offset(box.size.width, box.size.height),
                    )
                  : Offset.zero;
              onMoreTapAt!(pos);
            } else {
              onMoreTap?.call();
            }
          },
        ),
      ),
    );
  }
}

class _ActiveEqualizerBars extends StatefulWidget {
  const _ActiveEqualizerBars({
    super.key,
    required this.color,
    required this.isPlaying,
    this.animate = false,
  });

  final Color color;
  final bool isPlaying;
  final bool animate;

  @override
  State<_ActiveEqualizerBars> createState() => _ActiveEqualizerBarsState();
}

class _ActiveEqualizerBarsState extends State<_ActiveEqualizerBars>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  bool get _shouldRun =>
      widget.animate &&
      widget.isPlaying &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
      TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant _ActiveEqualizerBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying ||
        oldWidget.animate != widget.animate) {
      _syncController();
    }
  }

  void _syncController() {
    if (_shouldRun) {
      _ctrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      );
      if (!_ctrl!.isAnimating) _ctrl!.repeat(reverse: true);
    } else {
      _ctrl?.stop();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    if (ctrl == null || !_shouldRun) {
      final heights =
          widget.isPlaying ? const [8.0, 14.0, 10.0] : const [5.0, 8.0, 6.0];
      return _bars(heights);
    }
    return AnimatedBuilder(
      animation: ctrl,
      builder: (_, _) {
        final t = ctrl.value;
        final h1 = 5.0 + 9.0 * ((t + 0.15) % 1.0);
        final h2 = 6.0 + 9.0 * ((1.0 - t + 0.30) % 1.0);
        final h3 = 5.0 + 8.0 * ((t + 0.65) % 1.0);
        return _bars([
          h1 > 14 ? 28 - h1 : h1,
          h2 > 14.5 ? 29 - h2 : h2,
          h3 > 13 ? 26 - h3 : h3,
        ]);
      },
    );
  }

  Widget _bars(List<double> heights) {
    return SizedBox(
      width: 16,
      height: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < heights.length; i++) ...[
            if (i > 0) const SizedBox(width: 2.0),
            Container(
              width: 2.6,
              height: heights[i].clamp(4.0, 15.0),
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
