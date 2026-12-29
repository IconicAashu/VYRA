import 'package:material_ui/material_ui.dart';

import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';

/// Single shared scroll-adaptive Settings gear pinned top-right above all 4 tabs.
/// - At scroll offset 0: crisp bold filled `24px` gear icon (NO circle container).
/// - When scrolled > 24px: smoothly morphs a fast zero-blur `44×44` circular frosted pill behind it.
class PinnedSettingsGear extends StatelessWidget {
  const PinnedSettingsGear({
    super.key,
    required this.isScrolled,
    required this.visible,
    required this.onTap,
  });

  final bool isScrolled;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final topPad = MediaQuery.paddingOf(context).top;
    final gearColor =
        isDark ? const Color(0xFFF2F2F5) : const Color(0xFF1A1A1E);

    return Positioned(
      top: topPad + 10,
      right: 16,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 180),
          child: VyraPressScale(
            pressedScale: 0.92,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isScrolled
                    ? (isDark
                        ? const Color(0xFF1E1E24).withValues(alpha: 0.94)
                        : Colors.white.withValues(alpha: 0.94))
                    : Colors.transparent,
                border: Border.all(
                  color: isScrolled
                      ? (isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.black.withValues(alpha: 0.07))
                      : Colors.transparent,
                  width: 0.7,
                ),
                boxShadow: isScrolled
                    ? [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.36 : 0.10),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Icon(
                  Icons.settings_rounded,
                  size: 24,
                  color: gearColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
