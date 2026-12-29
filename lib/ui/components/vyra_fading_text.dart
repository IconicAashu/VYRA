import 'package:material_ui/material_ui.dart';

/// Single-line text widget that fades out smoothly across the trailing
/// [fadeWidth] pixels instead of hard `"..."` ellipsis truncation.
/// Set [useShaderFade] to `true` when sitting over translucent frosted glass
/// so underlying blur shines through cleanly with zero solid color patch.
class VyraFadingText extends StatelessWidget {
  const VyraFadingText(
    this.text, {
    super.key,
    required this.style,
    this.fadeColor,
    this.fadeWidth = 24,
    this.textAlign = TextAlign.left,
    this.useShaderFade = false,
  });

  final String text;
  final TextStyle style;
  final Color? fadeColor;
  final double fadeWidth;
  final TextAlign textAlign;
  final bool useShaderFade;

  @override
  Widget build(BuildContext context) {
    final bg = fadeColor ?? Theme.of(context).scaffoldBackgroundColor;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final textPainter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: double.infinity);

        final overflows =
            maxWidth.isFinite && textPainter.width > maxWidth - 0.5;
        textPainter.dispose();

        final resolvedStyle = style.copyWith(decoration: TextDecoration.none);
        final textWidget = Text(
          text,
          style: resolvedStyle,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          textAlign: textAlign,
        );

        if (!overflows) return textWidget;

        if (useShaderFade) {
          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) {
              final stop = rect.width > 0
                  ? ((rect.width - fadeWidth) / rect.width).clamp(0.0, 0.95)
                  : 0.8;
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                stops: [0.0, stop, 1.0],
                colors: const [
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
              ).createShader(rect);
            },
            child: Align(
              alignment: Alignment.centerLeft,
              child: textWidget,
            ),
          );
        }

        return Stack(
          alignment: Alignment.centerRight,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: textWidget,
            ),
            IgnorePointer(
              child: Container(
                width: fadeWidth,
                height: (style.fontSize ?? 14) * (style.height ?? 1.4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      bg.withValues(alpha: 0.0),
                      bg,
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
