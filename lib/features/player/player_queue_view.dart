import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_artwork_image.dart';
import '../../ui/components/vyra_press_scale.dart';

/// Shared Up Next reorderable queue rendered inside Classic & Immersive Players:
/// - Exact header row: `"Up next"` (`16px` SemiBold White) left + strictly TWO `34×34`
///   translucent circular buttons right (`∞` Autoplay toggle & `🕒` History toggle).
/// - Reorderable rows (`44×44` rounded `10px` cover, bold `14.5px` title,
///   `12.5px` muted artist, minimalist `=` two-line drag handle on right).
class PlayerQueueView extends ConsumerStatefulWidget {
  const PlayerQueueView({
    super.key,
    required this.onJumpToIndex,
    required this.bottomPadding,
  });

  final ValueChanged<int> onJumpToIndex;
  final double bottomPadding;

  @override
  ConsumerState<PlayerQueueView> createState() => _PlayerQueueViewState();
}

class _PlayerQueueViewState extends ConsumerState<PlayerQueueView> {
  bool _showHistory = false;

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.queue ?? const []),
    );
    final currentIdx = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentIndex ?? -1),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final autoplay = ref.watch(
      vyraSettingsProvider.select((s) => s.autoplayEnabled),
    );
    final audio = ref.read(vyraAudioHandlerProvider);
    final recentSongs = ref.watch(recentSongsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Exact Header row: "Up next" left + strictly TWO 34x34 buttons (∞ & 🕒) right
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _showHistory ? 'Recently played' : 'Up next',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              _QueueModePill(
                key: const ValueKey('queue_autoplay_btn'),
                icon: Icons.all_inclusive_rounded,
                active: autoplay,
                onTap: () {
                  final s = ref.read(vyraSettingsProvider);
                  ref
                      .read(vyraSettingsProvider.notifier)
                      .update(s.copyWith(autoplayEnabled: !s.autoplayEnabled));
                },
              ),
              const SizedBox(width: 8),
              _QueueModePill(
                key: const ValueKey('queue_history_btn'),
                icon: Icons.history_rounded,
                active: _showHistory,
                onTap: () => setState(() => _showHistory = !_showHistory),
              ),
            ],
          ),
        ),

        Expanded(
          child: ShaderMask(
            key: const ValueKey('queue_vertical_fade_mask'),
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.04, 0.85, 1.0],
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
            ).createShader(rect),
            child: _showHistory
              ? (recentSongs.isEmpty
                  ? Center(
                      child: Text(
                        'No recently played songs yet',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.60),
                          fontSize: 14.5,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        6,
                        12,
                        widget.bottomPadding < 38 ? 38 : widget.bottomPadding,
                      ),
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      itemCount: recentSongs.length,
                      itemBuilder: (context, index) {
                        final song = recentSongs[index];
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => audio.playQueue(
                            recentSongs,
                            startIndex: index,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            child: Row(
                              children: [
                                VyraArtworkImage.fromSong(
                                  song,
                                  sizePx: 160,
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        song.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.65),
                                          fontSize: 12.5,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ))
              : (queue.isEmpty
                  ? Center(
                      child: Text(
                        'Queue is empty',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.60),
                          fontSize: 15,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    )
                  : ReorderableListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        6,
                        12,
                        widget.bottomPadding < 38 ? 38 : widget.bottomPadding,
                      ),
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      buildDefaultDragHandles: false,
                      proxyDecorator: (child, index, anim) => Material(
                        color: Colors.transparent,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: child,
                        ),
                      ),
                      itemCount: queue.length,
                      onReorderItem: (oldIndex, newIndex) {
                        audio.reorderQueue(oldIndex, newIndex);
                      },
                      itemBuilder: (context, index) {
                        final song = queue[index];
                        final active = index == currentIdx;
                        return InkWell(
                          key: ValueKey('q_${song.id}_$index'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => widget.onJumpToIndex(index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            child: Row(
                              children: [
                                VyraArtworkImage.fromSong(
                                  song,
                                  sizePx: 160,
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(10),
                                  showPlayingEqualizer: active && isPlaying,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        song.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14.5,
                                          fontWeight: active
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        song.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.65),
                                          fontSize: 12.5,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: index,
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: SizedBox(
                                      width: 18,
                                      height: 12,
                                      child: CustomPaint(
                                        painter: _TwoLineDragHandlePainter(
                                          color: Colors.white.withValues(alpha: 0.56),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )),
          ),
        ),
      ],
    );
  }
}

class _QueueModePill extends StatelessWidget {
  const _QueueModePill({
    super.key,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return VyraPressScale(
      pressedScale: 0.88,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? Colors.white.withValues(alpha: 0.92)
              : Colors.white.withValues(alpha: 0.14),
        ),
        child: Icon(
          icon,
          size: 18,
          color: active ? const Color(0xFF121216) : Colors.white,
        ),
      ),
    );
  }
}

/// Minimalist `=` two-line drag handle matching the reference Queue screen.
class _TwoLineDragHandlePainter extends CustomPainter {
  const _TwoLineDragHandlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, size.height * 0.28), Offset(size.width, size.height * 0.28), p);
    canvas.drawLine(Offset(0, size.height * 0.72), Offset(size.width, size.height * 0.72), p);
  }

  @override
  bool shouldRepaint(covariant _TwoLineDragHandlePainter old) =>
      old.color != color;
}
