import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/theme/vyra_theme.dart';

/// Authentic Apple iOS 17/18 Inset Grouped palette tokens
/// (OLED `#000000` Dark & crisp `#F2F2F7` Light).
class VyraIosPalette {
  const VyraIosPalette({
    required this.isDark,
    required this.canvas,
    required this.card,
    required this.divider,
    required this.pressed,
    required this.cardEdge,
    required this.textPrimary,
    required this.textSecondary,
    required this.chevron,
    required this.navBarBg,
  });

  final bool isDark;
  final Color canvas;
  final Color card;
  final Color divider;
  final Color pressed;
  final Color cardEdge;
  final Color textPrimary;
  final Color textSecondary;
  final Color chevron;
  final Color navBarBg;

  static VyraIosPalette of(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    if (isDark) {
      return const VyraIosPalette(
        isDark: true,
        canvas: Color(0xFF000000),
        card: Color(0xFF161618),
        divider: Color(0xFF2C2C2E),
        pressed: Color(0xFF2C2C2E),
        cardEdge: Color(0x14FFFFFF),
        textPrimary: Color(0xFFFFFFFF),
        textSecondary: Color(0xFF8E8E93),
        chevron: Color(0xFF636366),
        navBarBg: Color(0xCC0B0B0D),
      );
    }
    return const VyraIosPalette(
      isDark: false,
      canvas: Color(0xFFF2F2F7),
      card: Color(0xFFFFFFFF),
      divider: Color(0xFFC6C6C8),
      pressed: Color(0xFFE5E5EA),
      cardEdge: Colors.transparent,
      textPrimary: Color(0xFF000000),
      textSecondary: Color(0xFF6E6E73),
      chevron: Color(0xFFC7C7CC),
      navBarBg: Color(0xCCF2F2F7),
    );
  }
}

/// Sticky iOS-style navigation bar (`topInset + 46px`).
/// Smoothly reveals frosted translucent backing + `0.5px` bottom hairline only
/// when scrolled past hero, driven via [ValueNotifier<bool>] (zero `setState`!).
class VyraIosNavBar extends StatelessWidget {
  const VyraIosNavBar({
    super.key,
    required this.palette,
    required this.title,
    required this.scrolledListenable,
    required this.onBack,
  });

  final VyraIosPalette palette;
  final String title;
  final ValueNotifier<bool> scrolledListenable;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: ValueListenableBuilder<bool>(
        valueListenable: scrolledListenable,
        builder: (_, scrolled, _) {
          final barContent = Container(
            height: topPad + 46,
            padding: EdgeInsets.only(top: topPad, left: 6, right: 6),
            decoration: BoxDecoration(
              color: scrolled ? palette.navBarBg : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: scrolled
                      ? palette.divider.withValues(
                          alpha: palette.isDark ? 0.72 : 0.65,
                        )
                      : Colors.transparent,
                  width: 0.5,
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onBack();
                    },
                    child: Center(
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 19,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      opacity: scrolled ? 1.0 : 0.92,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
          );

          if (!scrolled) return barContent;
          return ClipRect(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: barContent,
            ),
          );
        },
      ),
    );
  }
}

/// Quiet uppercase iOS inset section label aligned at `left: 32px`.
class VyraIosSectionHeader extends StatelessWidget {
  const VyraIosSectionHeader(
    this.text, {
    super.key,
    required this.palette,
  });

  final String text;
  final VyraIosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 20, 7),
      child: Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.25,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

/// Flat Apple iOS Inset Grouped card (`16px` outer horizontal margin, `14px`
/// corner radius, zero bulky shadows/glow, clean clipped row highlights).
class VyraIosGroupedCard extends StatelessWidget {
  const VyraIosGroupedCard({
    super.key,
    required this.palette,
    required this.children,
  });

  final VyraIosPalette palette;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: radius,
          border: palette.isDark
              ? Border.all(color: palette.cardEdge, width: 0.5)
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// `0.5px` iOS inset hairline divider indented cleanly past `28×28` icon badges.
class VyraIosDivider extends StatelessWidget {
  const VyraIosDivider({
    super.key,
    required this.palette,
    this.indent = 56.0,
  });

  final VyraIosPalette palette;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Container(
        height: 0.5,
        color: palette.divider,
      ),
    );
  }
}

/// Crisp `28×28` rounded-square (`7px` radius) iOS Settings icon tile.
class VyraIosIconBadge extends StatelessWidget {
  const VyraIosIconBadge({
    super.key,
    required this.color,
    required this.icon,
    this.iconSize = 16.5,
  });

  final Color color;
  final IconData icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Center(
        child: Icon(icon, size: iconSize, color: Colors.white),
      ),
    );
  }
}

/// Standard `50–56px` iOS Inset Grouped interactive row with native pressed
/// highlight clipped cleanly to the card bounds (no Material circular splash).
class VyraIosRow extends StatelessWidget {
  const VyraIosRow({
    super.key,
    required this.palette,
    required this.title,
    this.leading,
    this.subtitle,
    this.trailing,
    this.showChevron = true,
    this.isExternal = false,
    this.onTap,
  });

  final VyraIosPalette palette;
  final String title;
  final Widget? leading;
  final String? subtitle;
  final Widget? trailing;
  final bool showChevron;
  final bool isExternal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      splashColor: Colors.transparent,
      highlightColor: palette.pressed,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: subtitle != null ? 56.0 : 50.0,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.2,
                        height: 1.2,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 1.5),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          height: 1.2,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
              if (showChevron) ...[
                const SizedBox(width: 6),
                Icon(
                  isExternal
                      ? Icons.north_east_rounded
                      : Icons.chevron_right_rounded,
                  size: isExternal ? 15 : 20,
                  color: palette.chevron,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Quiet explanatory footer aligned directly beneath a [VyraIosGroupedCard].
class VyraIosFooterNote extends StatelessWidget {
  const VyraIosFooterNote(
    this.text, {
    super.key,
    required this.palette,
  });

  final String text;
  final VyraIosPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 7, 24, 0),
      child: Text(
        text,
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          height: 1.35,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

/// Muted right-aligned trailing value text shown before a chevron in iOS rows.
class VyraIosValueText extends StatelessWidget {
  const VyraIosValueText(
    this.text, {
    super.key,
    required this.palette,
    this.tabular = false,
  });

  final String text;
  final VyraIosPalette palette;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: palette.textSecondary,
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.2,
        fontFeatures: tabular ? VyraTheme.tabularFigures : null,
        decoration: TextDecoration.none,
      ),
    );
  }
}

/// Native-feeling iOS pill switch (`50×30`) implemented in pure Flutter
/// (avoids deprecated `package:flutter/cupertino.dart` imports).
class VyraIosSwitch extends StatelessWidget {
  const VyraIosSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor = const Color(0xFF34C759),
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    final inactiveTrack =
        isDark ? const Color(0xFF39393D) : const Color(0xFFE9E9EB);
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!value);
              },
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: onChanged == null ? 0.5 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: 50,
            height: 30,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: value ? activeColor : inactiveTrack,
              borderRadius: BorderRadius.circular(999),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x28000000),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Standard `50–56px` iOS Inset Grouped toggle row with [VyraIosSwitch].
class VyraIosToggleRow extends StatelessWidget {
  const VyraIosToggleRow({
    super.key,
    required this.palette,
    required this.title,
    required this.value,
    required this.onChanged,
    this.leading,
    this.subtitle,
  });

  final VyraIosPalette palette;
  final String title;
  final Widget? leading;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      splashColor: Colors.transparent,
      highlightColor: palette.pressed,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: subtitle != null ? 56.0 : 50.0,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.2,
                        height: 1.2,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 1.5),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          height: 1.2,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              VyraIosSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Crisp native-feeling iOS rounded alert dialog (`#1E1E21` Dark / `#F9F9FB`
/// Light) with `0.5px` dividers above side-by-side action buttons.
Future<bool?> showVyraIosAlertDialog({
  required BuildContext context,
  required String title,
  required String message,
  String cancelLabel = 'Cancel',
  required String confirmLabel,
  bool isDestructive = false,
}) {
  final isDark = VyraTheme.of(context).isDark;
  final surface = isDark ? const Color(0xFF1E1E21) : const Color(0xFFF9F9FB);
  final divider = isDark ? const Color(0xFF38383A) : const Color(0xFFC6C6C8);
  final primaryInk = isDark ? Colors.white : Colors.black;
  final secondaryInk =
      isDark ? const Color(0xFFEBEBF5).withValues(alpha: 0.72) : const Color(0xFF3C3C43).withValues(alpha: 0.78);
  final actionInk = isDestructive
      ? (isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30))
      : (isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF));
  final pressed = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);

  return showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.58 : 0.34),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogCtx, _, _) => Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: 278,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: isDark
                ? Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  )
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: primaryInk,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          height: 1.25,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: secondaryInk,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          height: 1.35,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 0.5, color: divider),
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          splashColor: Colors.transparent,
                          highlightColor: pressed,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(dialogCtx).pop(false);
                          },
                          child: Center(
                            child: Text(
                              cancelLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF0A84FF)
                                    : const Color(0xFF007AFF),
                                fontSize: 16.5,
                                fontWeight: FontWeight.w400,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(width: 0.5, color: divider),
                      Expanded(
                        child: InkWell(
                          splashColor: Colors.transparent,
                          highlightColor: pressed,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(dialogCtx).pop(true);
                          },
                          child: Center(
                            child: Text(
                              confirmLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: actionInk,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 1.05, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
