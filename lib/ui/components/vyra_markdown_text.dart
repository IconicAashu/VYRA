import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Pure-Dart, zero-dependency GitHub Release Markdown renderer:
/// - Strips ALL raw markdown heading markers (`#`..`######`), bold/italic
///   markers (`***`, `**`, `*`, `__`, word-boundary `_`), backticks, `~~`,
///   and link syntax `[label](url)` while keeping ordinary `#12` issue numbers
///   and `snake_case.apk` filenames intact!
/// - Renders clean bold headings, hanging-indent `•` bullet lists, numbered
///   lists, blockquotes, `0.6px` horizontal dividers, tinted inline code spans,
///   and tappable links in full Light & Dark parity.
class VyraMarkdownText extends StatefulWidget {
  const VyraMarkdownText({
    super.key,
    required this.markdown,
    this.baseStyle,
    this.linkColor,
    this.onLinkTap,
  });

  final String markdown;
  final TextStyle? baseStyle;
  final Color? linkColor;
  final ValueChanged<String>? onLinkTap;

  @override
  State<VyraMarkdownText> createState() => _VyraMarkdownTextState();
}

class _VyraMarkdownTextState extends State<VyraMarkdownText> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  Future<void> _openLink(String url) async {
    if (widget.onLinkTap != null) {
      widget.onLinkTap!(url);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  List<InlineSpan> _parseInline(
    String input,
    TextStyle base, {
    required bool isDark,
    required Color linkColor,
  }) {
    final spans = <InlineSpan>[];
    final codeBg =
        isDark ? const Color(0xFF32323D) : const Color(0xFFE2E2E9);
    final codeFg =
        isDark ? const Color(0xFFF2F2F7) : const Color(0xFF18181D);

    final pattern = RegExp(
      r'\[([^\]]+)\]\((https?://[^)\s]+)\)' // 1: link label, 2: url
      r'|`([^`]+)`' // 3: inline code
      r'|\*\*\*([^*]+)\*\*\*' // 4: bold italic ***
      r'|\*\*([^*]+)\*\*' // 5: bold **
      r'|__([^_]+)__' // 6: bold __
      r'|~~([^~]+)~~' // 7: strikethrough
      r'|\*([^*\n]+)\*' // 8: italic *
      r'|(?<![A-Za-z0-9])_([^_\n]+)_(?![A-Za-z0-9])', // 9: word-boundary italic _
    );

    var cursor = 0;
    for (final match in pattern.allMatches(input)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(text: input.substring(cursor, match.start), style: base),
        );
      }

      if (match.group(1) != null && match.group(2) != null) {
        final label = match.group(1)!;
        final url = match.group(2)!;
        final rec = TapGestureRecognizer()..onTap = () => _openLink(url);
        _recognizers.add(rec);
        spans.add(
          TextSpan(
            text: label,
            style: base.copyWith(
              color: linkColor,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: linkColor.withValues(alpha: 0.65),
            ),
            recognizer: rec,
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: ' ${match.group(3)!} ',
            style: base.copyWith(
              fontFamily: 'monospace',
              fontSize: (base.fontSize ?? 13.5) - 1.0,
              color: codeFg,
              backgroundColor: codeBg,
              decoration: TextDecoration.none,
            ),
          ),
        );
      } else if (match.group(4) != null) {
        spans.addAll(
          _parseInline(
            match.group(4)!,
            base.copyWith(
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
            ),
            isDark: isDark,
            linkColor: linkColor,
          ),
        );
      } else if (match.group(5) != null || match.group(6) != null) {
        final inner = match.group(5) ?? match.group(6)!;
        spans.addAll(
          _parseInline(
            inner,
            base.copyWith(fontWeight: FontWeight.w700),
            isDark: isDark,
            linkColor: linkColor,
          ),
        );
      } else if (match.group(7) != null) {
        spans.addAll(
          _parseInline(
            match.group(7)!,
            base.copyWith(decoration: TextDecoration.lineThrough),
            isDark: isDark,
            linkColor: linkColor,
          ),
        );
      } else if (match.group(8) != null || match.group(9) != null) {
        final inner = match.group(8) ?? match.group(9)!;
        spans.addAll(
          _parseInline(
            inner,
            base.copyWith(fontStyle: FontStyle.italic),
            isDark: isDark,
            linkColor: linkColor,
          ),
        );
      }

      cursor = match.end;
    }

    if (cursor < input.length) {
      spans.add(TextSpan(text: input.substring(cursor), style: base));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultColor =
        isDark ? const Color(0xFFE6E6EE) : const Color(0xFF23232A);
    final mutedColor =
        isDark ? const Color(0xFFA6A6B4) : const Color(0xFF5A5A66);
    final linkColor = widget.linkColor ??
        (isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB));
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.10);

    final base = (widget.baseStyle ??
            TextStyle(
              color: defaultColor,
              fontSize: 13.5,
              height: 1.44,
              fontWeight: FontWeight.w400,
            ))
        .copyWith(decoration: TextDecoration.none);

    final cleaned = widget.markdown
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '')
        .trim();

    if (cleaned.isEmpty) return const SizedBox.shrink();

    final lines = cleaned.split('\n');
    final widgets = <Widget>[];
    final headingRegex = RegExp(r'^\s{0,3}(#{1,6})\s+(.+?)\s*#*\s*$');
    final tightHeadingRegex = RegExp(r'^\s{0,3}(#{1,6})([^\s#\d].*?)\s*#*\s*$');
    final hrRegex = RegExp(r'^\s*(?:[-*_]\s*){3,}$');
    final ulRegex = RegExp(r'^(\s*)[-*+•]\s+(.+)$');
    final olRegex = RegExp(r'^(\s*)(\d+)\.\s+(.+)$');
    final quoteRegex = RegExp(r'^\s*>\s?(.*)$');

    for (final rawLine in lines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        if (widgets.isNotEmpty) {
          widgets.add(const SizedBox(height: 6));
        }
        continue;
      }

      if (hrRegex.hasMatch(trimmed)) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Container(height: 0.6, color: dividerColor),
          ),
        );
        continue;
      }

      final headingMatch =
          headingRegex.firstMatch(rawLine) ?? tightHeadingRegex.firstMatch(rawLine);
      if (headingMatch != null) {
        final level = headingMatch.group(1)!.length;
        final text = headingMatch.group(2)!.trim();
        final (fontSize, weight) = switch (level) {
          1 => (15.5, FontWeight.w800),
          2 => (14.5, FontWeight.w700),
          _ => (13.5, FontWeight.w700),
        };
        final style = base.copyWith(
          fontSize: fontSize,
          fontWeight: weight,
          color: isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111114),
          height: 1.30,
        );
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 0 : 10,
              bottom: 4,
            ),
            child: Text.rich(
              TextSpan(
                children: _parseInline(
                  text,
                  style,
                  isDark: isDark,
                  linkColor: linkColor,
                ),
              ),
            ),
          ),
        );
        continue;
      }

      final quoteMatch = quoteRegex.firstMatch(rawLine);
      if (quoteMatch != null) {
        final quoteText = quoteMatch.group(1)!.trim();
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 2.5,
                  height: 18,
                  margin: const EdgeInsets.only(right: 10, top: 2),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: _parseInline(
                        quoteText,
                        base.copyWith(color: mutedColor),
                        isDark: isDark,
                        linkColor: linkColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final ulMatch = ulRegex.firstMatch(rawLine);
      if (ulMatch != null) {
        final indentSpaces = ulMatch.group(1)!.length;
        final leftIndent = (indentSpaces ~/ 2) * 14.0;
        final text = ulMatch.group(2)!.trim();
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: leftIndent, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 14,
                  child: Text(
                    indentSpaces >= 2 ? '◦' : '•',
                    style: base.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFFD4D4DF)
                          : const Color(0xFF32323A),
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: _parseInline(
                        text,
                        base,
                        isDark: isDark,
                        linkColor: linkColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final olMatch = olRegex.firstMatch(rawLine);
      if (olMatch != null) {
        final indentSpaces = olMatch.group(1)!.length;
        final leftIndent = (indentSpaces ~/ 2) * 14.0;
        final numLabel = '${olMatch.group(2)!}.';
        final text = olMatch.group(3)!.trim();
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: leftIndent, top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    numLabel,
                    style: base.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: _parseInline(
                        text,
                        base,
                        isDark: isDark,
                        linkColor: linkColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text.rich(
            TextSpan(
              children: _parseInline(
                trimmed,
                base,
                isDark: isDark,
                linkColor: linkColor,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
}
