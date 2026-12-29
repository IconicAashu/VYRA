import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/vyra_audio_output_icons.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_theme.dart';

/// Dynamically anchored Audio Output Picker popup:
/// - **ImmersivePlayerScreen** (`openUpward: true, alignLeft: true`): opens
///   cleanly directly ABOVE the bottom-left `[ 🎚 | 📱 ]` pill (`Alignment.bottomLeft`).
/// - **ClassicPlayerScreen** (`openUpward: false, alignLeft: false`): opens
///   cleanly directly BELOW the top-right `[ Output | EQ | ⋮ ]` pill (`Alignment.topRight`).
Future<String?> showAudioOutputPopup({
  required BuildContext context,
  required WidgetRef ref,
  GlobalKey? anchorKey,
  Offset? anchor,
  bool openUpward = false,
  bool alignLeft = false,
}) async {
  final bridge = ref.read(vyraPlatformBridgeProvider);
  final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
  bridge.triggerHaptic(type: 'click', enabled: haptics);

  final screenSize = MediaQuery.sizeOf(context);
  final box = anchorKey?.currentContext?.findRenderObject() as RenderBox?;
  final Rect anchorRect;
  if (box != null && box.hasSize) {
    anchorRect = box.localToGlobal(Offset.zero) & box.size;
  } else if (anchor != null) {
    anchorRect = Rect.fromCenter(center: anchor, width: 40, height: 40);
  } else {
    anchorRect = openUpward
        ? Rect.fromLTWH(22, screenSize.height - 86, 44, 44)
        : Rect.fromLTWH(screenSize.width - 140, 56, 44, 44);
  }

  final devices = await bridge.getAudioOutputDevices();
  if (!context.mounted) return null;

  String? selectedType;
  await showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Dismiss audio output picker',
    barrierColor: const Color.fromRGBO(0, 0, 0, 0.24),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, _) => _AudioOutputPopupOverlay(
      anchorRect: anchorRect,
      openUpward: openUpward,
      alignLeft: alignLeft,
      devices: devices,
      onSelect: (deviceId, name, type) async {
        selectedType = type;
        final ok = await bridge.selectAudioOutputDevice(deviceId);
        if (!ok) {
          ref.read(vyraToastProvider.notifier).show('Using $name');
        }
      },
    ),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
      child: child,
    ),
  );
  return selectedType;
}

class _AudioOutputPopupOverlay extends StatefulWidget {
  const _AudioOutputPopupOverlay({
    required this.anchorRect,
    required this.openUpward,
    required this.alignLeft,
    required this.devices,
    required this.onSelect,
  });

  final Rect anchorRect;
  final bool openUpward;
  final bool alignLeft;
  final List<Map<String, Object?>> devices;
  final Future<void> Function(int deviceId, String name, String type) onSelect;

  @override
  State<_AudioOutputPopupOverlay> createState() =>
      _AudioOutputPopupOverlayState();
}

class _AudioOutputPopupOverlayState extends State<_AudioOutputPopupOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spring;

  static const double _popupWidth = 248.0;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController.unbounded(vsync: this, value: 0.0);
    _spring.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1.0,
          stiffness: 420.0,
          ratio: 0.86,
        ),
        0.0,
        1.0,
        0.0,
      ),
    );
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  Widget _buildOutputIcon(String type, Color color) => switch (type) {
        'bluetooth' => VyraEarbudsIcon(size: 20, color: color),
        'wired' => Icon(Icons.headphones_rounded, size: 19, color: color),
        _ => VyraPhoneIcon(size: 20, color: color),
      };

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final screenH = media.size.height;
    final topPad = media.padding.top;
    final bottomPad = media.padding.bottom;

    final double? left = widget.alignLeft
        ? widget.anchorRect.left.clamp(16.0, screenW - _popupWidth - 16.0)
        : null;
    final double? right = widget.alignLeft
        ? null
        : (screenW - widget.anchorRect.right)
            .clamp(16.0, screenW - _popupWidth - 16.0);

    final double? top = widget.openUpward
        ? null
        : (widget.anchorRect.bottom + 8.0)
            .clamp(topPad + 12.0, screenH - bottomPad - 120.0);
    final double? bottom = widget.openUpward
        ? (screenH - widget.anchorRect.top + 10.0)
            .clamp(bottomPad + 12.0, screenH - topPad - 120.0)
        : null;

    final alignment = widget.openUpward
        ? (widget.alignLeft ? Alignment.bottomLeft : Alignment.bottomRight)
        : (widget.alignLeft ? Alignment.topLeft : Alignment.topRight);

    return Stack(
      children: [
        Positioned(
          left: left,
          right: right,
          top: top,
          bottom: bottom,
          child: AnimatedBuilder(
            animation: _spring,
            builder: (_, child) {
              final t = _spring.value;
              final scale = 0.84 + 0.16 * t;
              return Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: scale.clamp(0.80, 1.04),
                  alignment: alignment,
                  child: child,
                ),
              );
            },
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                key: const ValueKey('audio_output_popup_card'),
                width: _popupWidth,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E24) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.06),
                    width: 0.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.50 : 0.16,
                      ),
                      blurRadius: 26,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < widget.devices.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 0.6,
                          thickness: 0.6,
                          indent: 12,
                          endIndent: 12,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.07),
                        ),
                      Builder(
                        builder: (ctx) {
                          final dev = widget.devices[i];
                          final id = (dev['id'] as num?)?.toInt() ?? -1;
                          final name =
                              (dev['name'] as String?) ?? 'This phone';
                          final type = (dev['type'] as String?) ?? 'speaker';
                          final active = (dev['isActive'] as bool?) ?? false;

                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onSelect(id, name, type);
                            },
                            child: Container(
                              height: 48,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: active
                                  ? BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF2A2A32)
                                          : const Color(0xFFEBEBEF),
                                      borderRadius: BorderRadius.circular(14),
                                    )
                                  : null,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: tokens.textPrimary,
                                        fontSize: 14.5,
                                        fontWeight: active
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                  if (active) ...[
                                    Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: tokens.textPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  _buildOutputIcon(
                                    type,
                                    active
                                        ? tokens.textPrimary
                                        : tokens.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
