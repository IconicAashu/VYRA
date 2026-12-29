import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/vyra_nav_icons.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';

class VyraNavTabMeta {
  const VyraNavTabMeta({
    required this.label,
    required this.tabIndex,
  });

  final String label;
  final int tabIndex;

  static const List<VyraNavTabMeta> all = [
    VyraNavTabMeta(label: 'Home', tabIndex: 0),
    VyraNavTabMeta(label: 'Songs', tabIndex: 1),
    VyraNavTabMeta(label: 'Library', tabIndex: 2),
    VyraNavTabMeta(label: 'Search', tabIndex: 3),
  ];
}

/// Strictly ICON-ONLY plumper floating pill bottom navigation bar (`height: 64`,
/// `BorderRadius.circular(32)`) with single-source-of-truth `indicatorPos` &
/// `lensLift` physics and 1:1 horizontal finger-scrubbing liquid-glass lens.
class VyraFloatingNavDock extends StatefulWidget {
  const VyraFloatingNavDock({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onActiveTabReselected,
    required this.onHaptic,
  });

  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final ValueChanged<int> onActiveTabReselected;
  final ValueChanged<String> onHaptic;

  @override
  State<VyraFloatingNavDock> createState() => _VyraFloatingNavDockState();
}

class _VyraFloatingNavDockState extends State<VyraFloatingNavDock>
    with TickerProviderStateMixin {
  late final AnimationController _posController;
  late final AnimationController _lensController;
  late final AnimationController _nudgeController;

  bool _isDragging = false;
  int _lastHoveredSlot = 0;

  @override
  void initState() {
    super.initState();
    _lastHoveredSlot = widget.selectedIndex.clamp(0, 3);
    _posController = AnimationController.unbounded(
      vsync: this,
      value: _lastHoveredSlot.toDouble(),
    );
    _lensController = AnimationController(
      vsync: this,
      lowerBound: 0.0,
      upperBound: 1.0,
      value: 0.0,
      duration: const Duration(milliseconds: 220),
    );
    _nudgeController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant VyraFloatingNavDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && oldWidget.selectedIndex != widget.selectedIndex) {
      final dir = widget.selectedIndex > oldWidget.selectedIndex ? 1.0 : -1.0;
      _triggerNudge(dir);
      _lastHoveredSlot = widget.selectedIndex.clamp(0, 3);
      _animatePosTo(_lastHoveredSlot.toDouble());
    }
  }

  void _triggerNudge(double dir) {
    final sim = SpringSimulation(
      VyraMotion.dockNudgeSpring,
      dir * 3.5,
      0.0,
      0.0,
    );
    _nudgeController.animateWith(sim);
  }

  void _animatePosTo(double target) {
    final sim = SpringSimulation(
      VyraMotion.dockPillSpring,
      _posController.value,
      target,
      0,
    );
    _posController.animateWith(sim);
  }

  void _handleTapSlot(int index) {
    widget.onHaptic('click');
    if (index == widget.selectedIndex) {
      widget.onActiveTabReselected(index);
    } else {
      _lastHoveredSlot = index;
      _animatePosTo(index.toDouble());
      widget.onTabSelected(index);
    }
  }

  double _slotFromLocalX(double localX, double trackWidth) {
    const innerPad = 7.0;
    final usable = (trackWidth - innerPad * 2).clamp(1.0, double.infinity);
    final slotWidth = usable / 4.0;
    final normalized = (localX - innerPad - slotWidth * 0.5) / slotWidth;
    return normalized.clamp(0.0, 3.0);
  }

  void _onDragStart(DragStartDetails details, double trackWidth) {
    _isDragging = true;
    final pos = _slotFromLocalX(details.localPosition.dx, trackWidth);
    _posController.stop();
    _posController.value = pos;
    _lastHoveredSlot = pos.round().clamp(0, 3);
    widget.onHaptic('tick');
    _lensController.animateTo(1.0, duration: const Duration(milliseconds: 160), curve: Curves.easeOutCubic);
  }

  void _onDragUpdate(DragUpdateDetails details, double trackWidth) {
    if (!_isDragging) return;
    final pos = _slotFromLocalX(details.localPosition.dx, trackWidth);
    _posController.value = pos;
    final hovered = pos.round().clamp(0, 3);
    if (hovered != _lastHoveredSlot) {
      _lastHoveredSlot = hovered;
      widget.onHaptic('tick');
    }
  }

  void _onDragEnd() {
    if (!_isDragging) return;
    final commitIndex = _posController.value.round().clamp(0, 3);
    _isDragging = false;
    _lastHoveredSlot = commitIndex;
    widget.onHaptic('click');
    _animatePosTo(commitIndex.toDouble());
    _lensController.animateTo(0.0, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
    if (commitIndex != widget.selectedIndex) {
      widget.onTabSelected(commitIndex);
    }
  }

  @override
  void dispose() {
    _posController.dispose();
    _lensController.dispose();
    _nudgeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trackWidth = constraints.maxWidth;
          const dockHeight = 64.0;
          const innerPad = 7.0;
          final slotWidth = (trackWidth - innerPad * 2) / 4.0;

          return AnimatedBuilder(
            animation: _nudgeController,
            builder: (context, child) => Transform.translate(
              offset: Offset(_nudgeController.value, 0),
              child: child,
            ),
            child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) => _onDragStart(d, trackWidth),
            onHorizontalDragUpdate: (d) => _onDragUpdate(d, trackWidth),
            onHorizontalDragEnd: (_) => _onDragEnd(),
            onHorizontalDragCancel: _onDragEnd,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isDark ? 0.36 : 0.14,
                    ),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: LiquidGlassSurface(
                height: dockHeight,
                borderRadius: BorderRadius.circular(32),
                blurSigma: 12,
                showShadow: false,
                tintColor: isDark
                    ? const Color(0xFF1D1D22).withValues(alpha: 0.88)
                    : const Color(0xFFFFFFFF).withValues(alpha: 0.86),
                borderColor: isDark
                    ? Colors.white.withValues(alpha: 0.22)
                    : Colors.white.withValues(alpha: 0.90),
                borderWidth: 1.0,
                child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Elevated liquid-glass magnifying lens (`lensLift: 0.0..1.0`)
                  AnimatedBuilder(
                    animation: Listenable.merge([_posController, _lensController]),
                    builder: (context, _) {
                      final pos = _posController.value.clamp(0.0, 3.0);
                      final lift = _lensController.value;
                      final scale = 1.0 + 0.15 * lift;
                      final pillX = innerPad + pos * slotWidth;
                      const pillHeight = dockHeight - innerPad * 2; // 50px

                      return Positioned(
                        left: pillX,
                        top: innerPad - 2.0 * lift,
                        width: slotWidth,
                        height: pillHeight,
                        child: Transform.scale(
                          scale: scale,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(25),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: isDark
                                    ? [
                                        Colors.white.withValues(
                                          alpha: 0.24 + 0.10 * lift,
                                        ),
                                        Colors.white.withValues(
                                          alpha: 0.10 + 0.06 * lift,
                                        ),
                                      ]
                                    : [
                                        Colors.white.withValues(
                                          alpha: 0.72 + 0.20 * lift,
                                        ),
                                        Colors.black.withValues(
                                          alpha: 0.07 + 0.04 * lift,
                                        ),
                                      ],
                              ),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(
                                        alpha: 0.20 + 0.36 * lift,
                                      )
                                    : Colors.white.withValues(
                                        alpha: 0.65 + 0.32 * lift,
                                      ),
                                width: 0.85 + 0.55 * lift,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: (isDark ? 0.26 : 0.08) +
                                        (isDark ? 0.22 : 0.10) * lift,
                                  ),
                                  blurRadius: 8 + 10 * lift,
                                  offset: Offset(0, 2 + 4 * lift),
                                ),
                              ],
                            ),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Container(
                                height: 1.5,
                                margin: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(50),
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.white.withValues(alpha: 0.0),
                                      Colors.white.withValues(
                                        alpha: (isDark ? 0.36 : 0.75) +
                                            0.20 * lift,
                                      ),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  // Strictly icon-only 4 destinations (ZERO text labels!)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: innerPad),
                    child: Row(
                      children: List.generate(4, (index) {
                        final meta = VyraNavTabMeta.all[index];
                        return Expanded(
                          child: Semantics(
                            button: true,
                            selected: index == widget.selectedIndex,
                            label: meta.label,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _handleTapSlot(index),
                              child: SizedBox(
                                height: dockHeight,
                                child: Center(
                                  child: AnimatedBuilder(
                                    animation: Listenable.merge(
                                      [_posController, _lensController],
                                    ),
                                    builder: (context, _) {
                                      final dist =
                                          (_posController.value - index).abs();
                                      final activeT =
                                          (1.0 - dist).clamp(0.0, 1.0);
                                      final lift = _lensController.value;
                                      final inactiveColor = isDark
                                          ? Colors.white.withValues(alpha: 0.72)
                                          : const Color(0xFF2C2C34)
                                              .withValues(alpha: 0.78);
                                      final color = Color.lerp(
                                        inactiveColor,
                                        isDark
                                            ? Colors.white
                                            : const Color(0xFF0F0F12),
                                        activeT,
                                      )!;
                                      final iconScale = 1.0 +
                                          (0.08 + 0.08 * lift) * activeT;
                                      return Transform.scale(
                                        scale: iconScale,
                                        child: VyraNavIcon(
                                          tabIndex: meta.tabIndex,
                                          isActive: activeT > 0.5,
                                          size: 24,
                                          color: color,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
          );
        },
      ),
    );
  }
}
