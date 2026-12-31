import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_theme.dart';
import '../../widgets/vyra_ios_menu.dart';

/// Shared pixel-identical AirPlay/broadcast-wave icon used by BOTH
/// **Immersive Player** and **Classic Player**.
const IconData vyraAudioOutputIcon = Icons.podcasts_rounded;

/// Opens the ultra-minimal **Frame-1 frosted, whole-card swipe-to-dismiss**
/// Apple AirPlay-style **Audio Output** sheet matching the caller's brightness.
Future<void> showVyraAudioOutputSheet({
  required BuildContext context,
  required WidgetRef ref,
  required bool isDark,
  Color? tintColor,
}) {
  HapticFeedback.selectionClick();
  return showVyraFrostedModalSheet<void>(
    context: context,
    isDark: isDark,
    barrierLabel: 'Dismiss audio output',
    sheetBuilder: (_, onDragProgress) => VyraAudioOutputSheet(
      isDark: isDark,
      tintColor: tintColor,
      onDragProgress: onDragProgress,
    ),
  );
}

/// Ultra-minimal translucent frosted Apple AirPlay-style connected audio
/// output devices sheet backed by `VyraPlatformBridge.getAudioOutputDevices()`.
class VyraAudioOutputSheet extends ConsumerStatefulWidget {
  const VyraAudioOutputSheet({
    super.key,
    required this.isDark,
    this.tintColor,
    this.onDragProgress,
  });

  final bool isDark;
  final Color? tintColor;
  final ValueChanged<double>? onDragProgress;

  @override
  ConsumerState<VyraAudioOutputSheet> createState() =>
      _VyraAudioOutputSheetState();
}

class _VyraAudioOutputSheetState extends ConsumerState<VyraAudioOutputSheet> {
  List<Map<String, Object?>> _devices = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refreshDevices();
  }

  Future<void> _refreshDevices() async {
    try {
      final list =
          await ref.read(vyraPlatformBridgeProvider).getAudioOutputDevices();
      if (!mounted) return;
      setState(() {
        _devices = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _devices = const [
          {
            'id': -1,
            'name': 'Phone Speaker',
            'type': 'speaker',
            'isActive': true,
            'status': 'Built-in · Active',
          },
        ];
        _loading = false;
      });
    }
  }

  IconData _iconForType(String type) => switch (type) {
        'bluetooth' => Icons.bluetooth_audio_rounded,
        'earbuds' => Icons.earbuds_rounded,
        'wired' => Icons.headphones_rounded,
        'usb' => Icons.usb_rounded,
        'hearing_aid' => Icons.hearing_rounded,
        _ => Icons.phone_android_rounded,
      };

  String _statusForDevice(Map<String, Object?> d, bool isActive) {
    final explicit = d['status'] as String?;
    if (explicit != null && explicit.isNotEmpty) {
      return explicit.replaceAll('Built-in · Active', 'Active');
    }
    final type = (d['type'] as String?) ?? 'speaker';
    if (type == 'speaker') return isActive ? 'Active' : 'Built-in';
    return isActive ? 'Active' : 'Connected';
  }

  Future<void> _handleSelectDevice(Map<String, Object?> d) async {
    HapticFeedback.selectionClick();
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final toast = ref.read(vyraToastProvider.notifier);
    final id = (d['id'] as num?)?.toInt() ?? -1;
    final name = (d['name'] as String?) ?? 'Phone Speaker';
    final ok = await bridge.selectAudioOutputDevice(id);
    if (!mounted) return;
    if (!ok) {
      toast.show('Using $name');
    }
    await _refreshDevices();
  }

  Future<void> _openSystemSwitcher() async {
    HapticFeedback.selectionClick();
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final ok = await bridge.openOutputDevicePicker();
    if (!ok && mounted) {
      await bridge.openBluetoothSettings();
    }
  }

  Future<void> _openBluetooth() async {
    HapticFeedback.selectionClick();
    final ok =
        await ref.read(vyraPlatformBridgeProvider).openBluetoothSettings();
    if (!ok && mounted) {
      ref
          .read(vyraToastProvider.notifier)
          .show('Unable to open Bluetooth settings');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final cardBg = isDark ? const Color(0x22FFFFFF) : const Color(0x5CFFFFFF);
    final cardRim = isDark ? const Color(0x24FFFFFF) : const Color(0x99FFFFFF);
    final divider = isDark ? const Color(0x24FFFFFF) : const Color(0x1F000000);
    final primaryInk =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final secondaryInk =
        isDark ? const Color(0xB8FFFFFF) : const Color(0x99000000);
    final appleRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final pillFill =
        isDark ? const Color(0x20FFFFFF) : const Color(0x50FFFFFF);
    final pillRim = isDark ? const Color(0x26FFFFFF) : const Color(0x99FFFFFF);
    final pressed =
        isDark ? const Color(0x24FFFFFF) : const Color(0x1A000000);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final activeDevice =
        _devices.where((d) => d['isActive'] == true).firstOrNull;
    final activeName = activeDevice?['name'] as String?;
    final hasExternal = _devices.any(
      (d) => ((d['type'] as String?) ?? 'speaker') != 'speaker',
    );

    final headerWidget = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Audio Output',
                    style: TextStyle(
                      color: primaryInk,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.25,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  if (!_loading && activeName != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      activeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: secondaryInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              right: 0,
              child: IconButton(
                key: const ValueKey('audio_output_refresh_btn'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: secondaryInk,
                ),
                onPressed: _refreshDevices,
              ),
            ),
          ],
        ),
      ),
    );

    final bodyWidget = Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Translucent frosted glass devices group card
          Container(
            key: const ValueKey('audio_output_devices_card'),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardRim, width: 0.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15.5),
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            color: appleRed,
                          ),
                        ),
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < _devices.length; i++) ...[
                          if (i > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 48),
                              child: Container(height: 0.5, color: divider),
                            ),
                          Builder(
                            builder: (_) {
                              final d = _devices[i];
                              final name =
                                  (d['name'] as String?) ?? 'Audio Device';
                              final type = (d['type'] as String?) ?? 'speaker';
                              final isActive = d['isActive'] == true;
                              final battery = (d['battery'] as num?)?.toInt();
                              final status = _statusForDevice(d, isActive);
                              final statusLine = (battery != null &&
                                      battery >= 0 &&
                                      battery <= 100)
                                  ? '$status · $battery%'
                                  : status;
                              return InkWell(
                                splashColor: Colors.transparent,
                                highlightColor: pressed,
                                onTap: () => _handleSelectDevice(d),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 54),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          _iconForType(type),
                                          size: 20,
                                          color: isActive
                                              ? appleRed
                                              : secondaryInk,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: primaryInk,
                                                  fontSize: 15.5,
                                                  fontWeight: isActive
                                                      ? FontWeight.w600
                                                      : FontWeight.w500,
                                                  letterSpacing: -0.2,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                statusLine,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: isActive
                                                      ? appleRed
                                                      : secondaryInk,
                                                  fontSize: 12,
                                                  fontFeatures:
                                                      VyraTheme.tabularFigures,
                                                  decoration:
                                                      TextDecoration.none,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isActive) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: appleRed,
                                            ),
                                            child: const Icon(
                                              Icons.check_rounded,
                                              size: 13.5,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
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

          if (!_loading && !hasExternal) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: Text(
                'Connect headphones or a speaker to switch output.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: secondaryInk,
                  fontSize: 12,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Ultra-minimal translucent frosted 2-button capsule row
          Row(
            children: [
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: Ink(
                    decoration: BoxDecoration(
                      color: pillFill,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: pillRim, width: 0.5),
                    ),
                    child: InkWell(
                      key: const ValueKey('audio_output_system_switcher_row'),
                      borderRadius: BorderRadius.circular(999),
                      splashColor: Colors.transparent,
                      highlightColor: pressed,
                      onTap: _openSystemSwitcher,
                      child: SizedBox(
                        height: 40,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.speaker_group_rounded,
                              size: 16,
                              color: primaryInk,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'System Output',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: primaryInk,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: Ink(
                    decoration: BoxDecoration(
                      color: pillFill,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: pillRim, width: 0.5),
                    ),
                    child: InkWell(
                      key: const ValueKey('audio_output_bluetooth_row'),
                      borderRadius: BorderRadius.circular(999),
                      splashColor: Colors.transparent,
                      highlightColor: pressed,
                      onTap: _openBluetooth,
                      child: SizedBox(
                        height: 40,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.bluetooth_rounded,
                              size: 16,
                              color: primaryInk,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Bluetooth',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: primaryInk,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return VyraDraggableGlassSheet(
      cardKey: const ValueKey('vyra_audio_output_sheet'),
      isDark: isDark,
      tintColor: widget.tintColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      maxHeightFactor: 0.68,
      header: headerWidget,
      body: bodyWidget,
      onDragProgress: widget.onDragProgress,
    );
  }
}
