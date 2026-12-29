import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../theme/vyra_theme.dart';
import 'vyra_artwork_image.dart';
import 'vyra_fading_text.dart';

/// Reusable open-canvas song row matching exact Songs spec:
/// `minHeight: 62`, `48×48` rounded (`10px`) cover with subtle `0.5px` border,
/// `15px` w600 `VyraFadingText` title + `13px` muted `VyraFadingText` artist,
/// and crisp `⋮` (`40×40` tap zone) passing its global anchor offset cleanly!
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
    this.rowHeight = 54,
    this.artworkSize = 42,
    this.artworkRadius = 9,
    this.horizontalPadding = 16,
    this.fadeColor,
  });

  final Song song;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final ValueChanged<Offset>? onMoreTapAt;
  final bool isActive;
  final bool isPlaying;
  final bool isHighlighted;
  final bool showDuration;
  final double rowHeight;
  final double artworkSize;
  final double artworkRadius;
  final double horizontalPadding;
  final Color? fadeColor;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final bg = fadeColor ?? tokens.canvas;
    final hasMore = onMoreTap != null || onMoreTapAt != null;

    final activeRowBg =
        tokens.isDark ? const Color(0xFF1E1E24) : const Color(0xFFF0F0F5);
    final rowBg = isHighlighted
        ? tokens.accent.withValues(alpha: tokens.isDark ? 0.14 : 0.08)
        : (isActive ? activeRowBg : Colors.transparent);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      constraints: BoxConstraints(minHeight: rowHeight),
      margin: (isHighlighted || isActive)
          ? const EdgeInsets.symmetric(horizontal: 8)
          : EdgeInsets.zero,
      decoration: isHighlighted
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: rowBg,
              border: Border.all(
                color: tokens.accent.withValues(alpha: 0.65),
                width: 1.5,
              ),
            )
          : (isActive
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: rowBg,
                )
              : null),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: (isHighlighted || isActive)
                  ? horizontalPadding - 8
                  : horizontalPadding,
              vertical: 6,
            ),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(artworkRadius),
                    border: Border.all(
                      color: tokens.isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                      width: 0.7,
                    ),
                  ),
                  child: VyraArtworkImage.fromSong(
                    song,
                    sizePx: 160,
                    width: artworkSize,
                    height: artworkSize,
                    borderRadius: BorderRadius.circular(artworkRadius),
                    showBorder: false,
                    showPlayingEqualizer: isActive && isPlaying,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      VyraFadingText(
                        song.title,
                        fadeColor: (isHighlighted || isActive) ? rowBg : bg,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w600,
                          color: tokens.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      VyraFadingText(
                        showDuration
                            ? '${song.artist} · ${song.formattedDuration}'
                            : song.artist,
                        fadeColor: (isHighlighted || isActive) ? rowBg : bg,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: tokens.isDark
                              ? const Color(0xFF9A9AA6)
                              : const Color(0xFF7A7A84),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasMore)
                  Builder(
                    builder: (btnCtx) => SizedBox(
                      width: 40,
                      height: 40,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: tokens.isDark
                              ? tokens.textMuted
                              : const Color(0xFF6E6E78),
                        ),
                        onPressed: () {
                          if (onMoreTapAt != null) {
                            final box =
                                btnCtx.findRenderObject() as RenderBox?;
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
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
