import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../features/player/player_sheet_host.dart';

/// Impeller-accelerated translucent frosted glass container with a crisp 0.75px
/// specular rim border and soft diffused shadow.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(50)),
    this.blurSigma = 22,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 0.75,
    this.showShadow = true,
    this.enableBlur = true,
    this.padding,
    this.width,
    this.height,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double blurSigma;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final bool showShadow;
  final bool enableBlur;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedTint = tintColor ??
        (isDark
            ? const Color(0xFF1F1F25).withValues(alpha: 0.78)
            : const Color(0xFFFFFFFF).withValues(alpha: 0.84));
    final resolvedBorder = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.20)
            : Colors.black.withValues(alpha: 0.08));

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
                  blurRadius: isDark ? 24 : 20,
                  offset: const Offset(0, 8),
                  spreadRadius: -4,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: enableBlur
            ? ValueListenableBuilder<bool>(
                valueListenable: vyraPlayerTransitioning,
                builder: (_, transitioning, child) => transitioning
                    ? child!
                    : BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: blurSigma,
                          sigmaY: blurSigma,
                        ),
                        child: child,
                      ),
                child: _buildBody(isDark, resolvedTint, resolvedBorder),
              )
            : _buildBody(isDark, resolvedTint, resolvedBorder),
      ),
    );
  }

  Widget _buildBody(bool isDark, Color resolvedTint, Color resolvedBorder) {
    return Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        color: resolvedTint,
        border: Border.all(
          color: resolvedBorder,
          width: borderWidth,
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.10 : 0.45),
            Colors.transparent,
          ],
        ),
      ),
      child: child,
    );
  }
}
