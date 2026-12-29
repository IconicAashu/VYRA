import 'package:material_ui/material_ui.dart';

import '../../ui/components/vyra_markdown_text.dart';
import '../../ui/components/vyra_press_scale.dart';

/// Launches the redesigned centered floating In-App Update modal dialog
/// (NO top banner image / NO screenshot!) with a recessed rounded scrollable
/// changelog rendered cleanly by [VyraMarkdownText] and twin pill buttons.
Future<void> showUpdateAvailableDialog({
  required BuildContext context,
  required String version,
  required String releaseNotes,
  required VoidCallback onUpdate,
  ValueNotifier<double?>? downloadProgress,
}) {
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Dismiss update dialog',
    barrierColor: const Color.fromRGBO(0, 0, 0, 0.38),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => UpdateAvailableDialog(
      version: version,
      releaseNotes: releaseNotes,
      downloadProgress: downloadProgress,
      onLater: () => Navigator.of(ctx, rootNavigator: true).pop(),
      onUpdate: () {
        Navigator.of(ctx, rootNavigator: true).pop();
        onUpdate();
      },
    ),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class UpdateAvailableDialog extends StatelessWidget {
  const UpdateAvailableDialog({
    super.key,
    required this.version,
    required this.releaseNotes,
    required this.onLater,
    required this.onUpdate,
    this.downloadProgress,
  });

  final String version;
  final String releaseNotes;
  final VoidCallback onLater;
  final VoidCallback onUpdate;
  final ValueNotifier<double?>? downloadProgress;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cleanVersion = version.trim().replaceFirst(RegExp(r'^v', caseSensitive: false), '');
    final screenH = MediaQuery.sizeOf(context).height;
    final maxNotesH = (screenH * 0.36).clamp(220.0, 310.0);

    final cardBg = isDark ? const Color(0xFF18181F) : const Color(0xFFFFFFFF);
    final boxBg = isDark ? const Color(0xFF23232C) : const Color(0xFFEFEFF4);
    final titleFg = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111114);
    final subFg = isDark ? const Color(0xFFA6A6B4) : const Color(0xFF52525E);
    final laterBg = isDark ? const Color(0xFF282832) : const Color(0xFFF1F1F5);
    final laterBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE2E2E9);
    final laterFg = isDark ? const Color(0xFFF0F0F5) : const Color(0xFF1A1A20);
    final updateBg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111114);
    final updateFg = isDark ? const Color(0xFF0E0E12) : const Color(0xFFFFFFFF);

    final resolvedNotes = releaseNotes.trim().isNotEmpty
        ? releaseNotes.trim()
        : 'A new version of VYRA is available with improvements and bug fixes.';

    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          key: const ValueKey('update_available_dialog_card'),
          margin: const EdgeInsets.symmetric(horizontal: 24),
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(28),
            border: isDark
                ? Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 0.8,
                  )
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 26),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Text(
                  'Update available!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: titleFg,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Text(
                  "What's new in v$cleanVersion?",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: subFg,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Recessed rounded scrollable changelog box with top/bottom fade mask
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: boxBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: 110,
                      maxHeight: maxNotesH,
                    ),
                    child: ShaderMask(
                      key: const ValueKey('update_changelog_fade_mask'),
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) {
                        final h = rect.height.clamp(60.0, 2000.0);
                        final topStop = (14.0 / h).clamp(0.02, 0.12);
                        final botStop = (1.0 - 18.0 / h).clamp(0.84, 0.96);
                        return LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.0, topStop, botStop, 1.0],
                          colors: const [
                            Colors.transparent,
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                        ).createShader(rect);
                      },
                      child: Scrollbar(
                        thickness: 3,
                        radius: const Radius.circular(2),
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: VyraMarkdownText(markdown: resolvedNotes),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              if (downloadProgress != null)
                ValueListenableBuilder<double?>(
                  valueListenable: downloadProgress!,
                  builder: (_, p, _) {
                    if (p == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(50),
                        child: LinearProgressIndicator(
                          value: p > 0 ? p.clamp(0.0, 1.0) : null,
                          minHeight: 5,
                          backgroundColor: boxBg,
                          color: updateBg,
                        ),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 18),

              // Twin equal-width pill buttons (`Later` | `Update`)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: VyraPressScale(
                        pressedScale: 0.96,
                        onTap: onLater,
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: laterBg,
                            borderRadius: BorderRadius.circular(25),
                            border: Border.all(
                              color: laterBorder,
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            'Later',
                            maxLines: 1,
                            style: TextStyle(
                              color: laterFg,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: VyraPressScale(
                        pressedScale: 0.96,
                        onTap: onUpdate,
                        child: Container(
                          height: 50,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: updateBg,
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: isDark ? 0.25 : 0.16),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            'Update',
                            maxLines: 1,
                            style: TextStyle(
                              color: updateFg,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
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
    );
  }
}
