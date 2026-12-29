import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_ui_providers.dart';
import '../theme/vyra_theme.dart';

/// Shared raised spring-sliding 3-mode view switcher matching reference order:
/// `[ 2×2 Large Grid | 3×3 Compact Grid | List ]`.
class VyraViewModeSwitcher extends StatelessWidget {
  const VyraViewModeSwitcher({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final VyraViewMode mode;
  final ValueChanged<VyraViewMode> onChanged;

  static const double _slotW = 36.0;
  static const double _height = 40.0;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final idx = mode.index.clamp(0, 2);

    return Semantics(
      label: 'View mode switcher',
      child: Container(
        height: _height,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E24) : Colors.white,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.6,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: SizedBox(
          width: _slotW * 3,
          height: _height - 6,
          child: Stack(
            children: [
              // Smooth spring-sliding active pill capsule
              AnimatedAlign(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutBack,
                alignment: Alignment(-1.0 + idx * 1.0, 0.0),
                child: Container(
                  width: _slotW,
                  height: _height - 6,
                  decoration: BoxDecoration(
                    color: tokens.isDark ? Colors.white : const Color(0xFF0F0F12),
                    borderRadius: BorderRadius.circular(50),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: tokens.isDark ? 0.30 : 0.12,
                        ),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  _ModeSlot(
                    width: _slotW,
                    icon: Icons.grid_view_rounded,
                    tooltip: '2-column grid',
                    active: mode == VyraViewMode.grid2,
                    onTap: () => onChanged(VyraViewMode.grid2),
                  ),
                  _ModeSlot(
                    width: _slotW,
                    icon: Icons.apps_rounded,
                    tooltip: '3-column grid',
                    active: mode == VyraViewMode.grid3,
                    onTap: () => onChanged(VyraViewMode.grid3),
                  ),
                  _ModeSlot(
                    width: _slotW,
                    icon: Icons.format_list_bulleted_rounded,
                    tooltip: 'List view',
                    active: mode == VyraViewMode.list,
                    onTap: () => onChanged(VyraViewMode.list),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeSlot extends StatelessWidget {
  const _ModeSlot({
    required this.width,
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Semantics(
      button: true,
      selected: active,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: double.infinity,
          child: Center(
            child: Icon(
              icon,
              size: 17,
              color: active
                  ? (tokens.isDark ? const Color(0xFF0F0F12) : Colors.white)
                  : tokens.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
