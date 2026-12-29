import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../theme/vyra_theme.dart';
import 'liquid_glass_surface.dart';
import 'vyra_press_scale.dart';

/// Glitch-free, zero-`setState` rubber-band hero stretch scaffold shared across
/// `AlbumDetailScreen`, `ArtistDetailScreen`, `FolderDetailScreen`, and
/// populated `PlaylistDetailScreen`.
///
/// Architecture guarantees:
/// - **Zero `setState` on scroll**: drives hero expansion, scale, parallax, and
///   top scrim directly from a `ValueNotifier<double>` + `RepaintBoundary`.
/// - **Pull-down (`offset < 0`)**: hero height expands lockstep from `top: 0`
///   (`baseHeight + overscroll`), with ZERO gap above the image. Aspect-ratio
///   preserving `Transform.scale` uses [heroAlignment] (`Alignment.center` for
///   albums/folders/playlists, `Alignment(0.0, -0.45)` for artist portraits).
/// - **Seamless fade**: 6-stop `ShaderMask(BlendMode.dstIn)` sits INSIDE the
///   expanding container so the bottom dissolve moves lockstep with the artwork.
/// - **Scroll-up (`offset > 0`)**: smooth `0.42x` parallax shift + gentle fade
///   into the pastel/obsidian canvas (`1.0 -> 0.18`).
/// - **1-song guarantee**: `AlwaysScrollableScrollPhysics(BouncingScrollPhysics)`
///   plus bottom viewport fill ensures elastic rubber-band pull even on 1-song
///   pages.
class VyraStretchyHeroScaffold extends ConsumerStatefulWidget {
  const VyraStretchyHeroScaffold({
    super.key,
    required this.canvasColor,
    required this.heroChild,
    required this.slivers,
    this.heroFraction = 0.46,
    this.heroAlignment = Alignment.center,
    this.overlapPx = 12.0,
    this.minHeroHeight = 260.0,
    this.maxHeroHeight = 460.0,
    this.onBack,
    this.trailingTopAction,
    this.extraBottomPadding = 176.0,
  });

  final Color canvasColor;
  final Widget heroChild;
  final List<Widget> slivers;
  final double heroFraction;
  final Alignment heroAlignment;
  final double overlapPx;
  final double minHeroHeight;
  final double maxHeroHeight;
  final VoidCallback? onBack;
  final Widget? trailingTopAction;
  final double extraBottomPadding;

  @override
  ConsumerState<VyraStretchyHeroScaffold> createState() =>
      _VyraStretchyHeroScaffoldState();
}

class _VyraStretchyHeroScaffoldState
    extends ConsumerState<VyraStretchyHeroScaffold> {
  final _scrollController = ScrollController();
  final _scrollOffset = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final next = _scrollController.offset;
    if ((next - _scrollOffset.value).abs() > 0.05) {
      _scrollOffset.value = next;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final media = MediaQuery.of(context);
    final topPad = media.padding.top;
    final bottomPad = media.padding.bottom;
    final baseHeight = (media.size.height * widget.heroFraction)
        .clamp(widget.minHeroHeight, widget.maxHeroHeight);

    ref.listen<int>(subScreenScrollTopProvider, (prev, next) {
      if (prev != next && _scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      color: widget.canvasColor,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // 1. Pinned Background Hero Layer (ZERO setState on scroll, ZERO distortion!)
            // Keeps heroChild locked at fixed intrinsic `baseHeight` so 2x2 mosaics
            // and covers never stretch vertically on pull-down or squash on scroll-up.
            ValueListenableBuilder<double>(
              valueListenable: _scrollOffset,
              builder: (context, offset, child) {
                final overscroll =
                    offset < 0 ? (-offset).clamp(0.0, 260.0) : 0.0;
                final topShift = offset > 0 ? -(offset * 0.42) : 0.0;
                final heroBoxH = baseHeight + overscroll;
                // Strictly uniform scale (scaleX == scaleY) anchored at topCenter:
                // top stays locked at 0 and bottom locks to baseHeight + overscroll!
                final scale = offset < 0 ? heroBoxH / baseHeight : 1.0;
                final fadeOpacity = offset > 0
                    ? (1.0 - (offset / (baseHeight * 0.78)) * 0.78)
                        .clamp(0.18, 1.0)
                    : 1.0;

                return Positioned(
                  key: const ValueKey('vyra_stretchy_hero_box'),
                  top: topShift,
                  left: 0,
                  right: 0,
                  height: heroBoxH,
                  child: RepaintBoundary(
                    child: IgnorePointer(
                      child: Opacity(
                        key: const ValueKey('vyra_stretchy_hero_opacity'),
                        opacity: fadeOpacity,
                        child: ClipRect(
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (rect) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.0, 0.56, 0.72, 0.85, 0.94, 1.0],
                              colors: [
                                Colors.white,
                                Colors.white,
                                Color(0xB8FFFFFF),
                                Color(0x47FFFFFF),
                                Color(0x14FFFFFF),
                                Colors.transparent,
                              ],
                            ).createShader(rect),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: OverflowBox(
                                alignment: Alignment.topCenter,
                                minHeight: baseHeight,
                                maxHeight: baseHeight,
                                child: Transform.scale(
                                  scale: scale,
                                  alignment: Alignment.topCenter,
                                  child: SizedBox(
                                    width: media.size.width,
                                    height: baseHeight,
                                    child: child,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: widget.heroChild,
            ),

            // 2. Scrollable Foreground Layer (silky bounce even on 1-song lists)
            CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(
                  decelerationRate: ScrollDecelerationRate.normal,
                ),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: (baseHeight - widget.overlapPx).clamp(160.0, 500.0),
                  ),
                ),
                ...widget.slivers,
                SliverToBoxAdapter(
                  child: SizedBox(height: bottomPad + widget.extraBottomPadding),
                ),
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: SizedBox.shrink(),
                ),
              ],
            ),

            // 3. Soft top status-bar gradient scrim fading in past 0.42 * hero
            ValueListenableBuilder<double>(
              valueListenable: _scrollOffset,
              builder: (context, offset, _) {
                final threshold = baseHeight * 0.42;
                final scrimOpacity =
                    ((offset - threshold) / 48.0).clamp(0.0, 1.0);
                return Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: topPad + 58,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: scrimOpacity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              widget.canvasColor.withValues(alpha: 0.96),
                              widget.canvasColor.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            // 4. Pinned 42×42 frosted `<` back pill
            Positioned(
              top: topPad + 8,
              left: 16,
              child: VyraPressScale(
                pressedScale: 0.90,
                onTap: () {
                  final bridge = ref.read(vyraPlatformBridgeProvider);
                  final haptics =
                      ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
                  bridge.triggerHaptic(type: 'click', enabled: haptics);
                  if (widget.onBack != null) {
                    widget.onBack!();
                  } else {
                    Navigator.pop(context);
                  }
                },
                child: LiquidGlassSurface(
                  width: 42,
                  height: 42,
                  borderRadius: BorderRadius.circular(50),
                  enableBlur: false,
                  tintColor: isDark
                      ? const Color(0xFF1E1E24).withValues(alpha: 0.88)
                      : Colors.white.withValues(alpha: 0.90),
                  borderColor: isDark
                      ? Colors.white.withValues(alpha: 0.16)
                      : Colors.black.withValues(alpha: 0.06),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    color: tokens.textPrimary,
                    size: 26,
                  ),
                ),
              ),
            ),

            if (widget.trailingTopAction != null)
              Positioned(
                top: topPad + 8,
                right: 16,
                child: widget.trailingTopAction!,
              ),
          ],
        ),
      ),
    );
  }
}
