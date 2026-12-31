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

/// Apple iOS frosted floating icon-only capsule 4-tab bottom navigation bar
/// (`height: 60`, `borderRadius: 999`) with custom VYRA icons, Apple-red
/// active highlight (`#FF3B30` Light / `#FF453A` Dark), sliding oval capsule
/// pill, and 1:1 horizontal finger-scrubbing lens physics.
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
    const innerPad = 4.5;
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
    _lensController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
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
    _lensController.animateTo(
      0.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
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
    final isDark = VyraTheme.of(context).isDark;
    final activeRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final inactiveInk =
        isDark ? const Color(0xFFA1A1A6) : const Color(0xFF48484A);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trackWidth = constraints.maxWidth;
          const dockHeight = 60.0;
          const innerPad = 4.5;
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
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.42 : 0.11,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: LiquidGlassSurface(
                  height: dockHeight,
                  borderRadius: BorderRadius.circular(999),
                  blurSigma: 18,
                  showShadow: false,
                  tintColor: isDark
                      ? const Color(0xCC1C1C1E)
                      : const Color(0xD9FFFFFF),
                  borderColor: isDark
                      ? const Color(0x26FFFFFF)
                      : const Color(0x22000000),
                  borderWidth: 0.5,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Smooth sliding oval active pill
                      AnimatedBuilder(
                        animation:
                            Listenable.merge([_posController, _lensController]),
                        builder: (context, _) {
                          final pos = _posController.value.clamp(0.0, 3.0);
                          final lift = _lensController.value;
                          final scale = 1.0 + 0.08 * lift;
                          final pillX = innerPad + pos * slotWidth;
                          const pillHeight = dockHeight - innerPad * 2;

                          return Positioned(
                            left: pillX,
                            top: innerPad - 1.5 * lift,
                            width: slotWidth,
                            height: pillHeight,
                            child: Transform.scale(
                              scale: scale,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: isDark
                                      ? Color.lerp(
                                          const Color(0x20FFFFFF),
                                          const Color(0x2EFFFFFF),
                                          lift,
                                        )
                                      : Color.lerp(
                                          const Color(0x14000000),
                                          const Color(0x1E000000),
                                          lift,
                                        ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                      // 4 Apple iOS icon-only tabs (labels retained in Semantics only)
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: innerPad),
                        child: Row(
                          children: List.generate(4, (index) {
                            final meta = VyraNavTabMeta.all[index];
                            return Expanded(
                              child: Semantics(
                                button: true,
                                selected: index == widget.selectedIndex,
                                label: meta.label,
                                excludeSemantics: true,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _handleTapSlot(index),
                                  child: SizedBox(
                                    height: dockHeight,
                                    child: Center(
                                      child: AnimatedBuilder(
                                        animation: Listenable.merge([
                                          _posController,
                                          _lensController,
                                        ]),
                                        builder: (context, _) {
                                          final dist =
                                              (_posController.value - index)
                                                  .abs();
                                          final activeT =
                                              (1.0 - dist).clamp(0.0, 1.0);
                                          final isActive = activeT > 0.5;
                                          final lift = _lensController.value;
                                          final color = Color.lerp(
                                            inactiveInk,
                                            activeRed,
                                            activeT,
                                          )!;
                                          final itemScale = 1.0 +
                                              (0.04 + 0.06 * lift) * activeT;
                                          return Transform.scale(
                                            scale: itemScale,
                                            child: VyraNavIcon(
                                              tabIndex: meta.tabIndex,
                                              isActive: isActive,
                                              size: 23,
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
