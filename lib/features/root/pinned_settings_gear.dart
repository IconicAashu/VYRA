import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';

/// Shared top vertical posture constants ensuring all 4 root tabs (`Home`,
/// `Songs`, `Library`, `Search`) sit cleanly below the single pinned frosted
/// `Settings` gear lane with identical breathing room.
class VyraTabLayout {
  const VyraTabLayout._();

  static const double pinnedGearTopOffset = 10.0;
  static const double pinnedGearSize = 38.0;
  static const double tabHeaderTopOffset = 64.0;
  /// Exact bottom clearance for merged floating dock (`9` margin + `62` bar + `27` gap).
  static const double scrollBottomClearance = 98.0;
  /// Slim bottom fade overlay extending slightly past the merged bar edge.
  static const double bottomFadeHeight = 84.0;
}

/// Single shared frosted-glass Settings gear pinned top-right above all 4 tabs.
/// Uses genuine `BackdropFilter(sigma: 22)` blur so artwork & cards visibly
/// soften beneath it while scrolling.
class PinnedSettingsGear extends StatelessWidget {
  const PinnedSettingsGear({
    super.key,
    required this.isScrolled,
    required this.visible,
    required this.onTap,
    this.topOffset = VyraTabLayout.pinnedGearTopOffset,
  });

  final bool isScrolled;
  final bool visible;
  final VoidCallback onTap;
  final double topOffset;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final topPad = MediaQuery.paddingOf(context).top;
    final gearColor =
        isDark ? const Color(0xFFF3F3F7) : const Color(0xFF141416);

    return Positioned(
      top: topPad + topOffset,
      right: 14,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 180),
          child: VyraPressScale(
            pressedScale: 0.92,
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? const Color(0x3D000000)
                        : const Color(0x12141416),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    key: const ValueKey('pinned_settings_gear'),
                    width: VyraTabLayout.pinnedGearSize,
                    height: VyraTabLayout.pinnedGearSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? const Color(0xCC1C1C1E)
                          : const Color(0xD9FFFFFF),
                      border: Border.all(
                        color: isDark
                            ? const Color(0x26FFFFFF)
                            : const Color(0x22000000),
                        width: 0.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.settings_outlined,
                        size: 19,
                        color: gearColor,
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
  }
}
