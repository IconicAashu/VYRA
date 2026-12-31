import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/models/models.dart';
import '../../data/backup/vyra_backup_service.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../root/vyra_app_root.dart';

/// Entry gate mounted inside `VyraSplashReveal`:
/// - Fresh install / reinstall (`vyra_onboarding_done_v5 == false`) ->
///   smooth 3-page minimalist [VyraWelcomeScreen].
/// - Completed setup -> live 4-tab [VyraAppRoot].
class VyraAppEntry extends ConsumerWidget {
  const VyraAppEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingDone = ref.watch(onboardingDoneProvider);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: onboardingDone
          ? const VyraAppRoot(key: ValueKey('vyra_app_root_shell'))
          : VyraWelcomeScreen(
              key: const ValueKey('vyra_welcome_flow'),
              onFinished: () {
                ref.read(splashDockRevealProvider.notifier).setRevealed(true);
              },
            ),
    );
  }
}

/// Brand-new minimalist 3-page Welcome & Setup flow for VYRA v5.0.0.
///
/// Strict Light (`#FFFFFF`) & Dark (`#0A0A0D`) monochrome aesthetic:
/// - Page 1: Welcome to VYRA (logo + headline + capability pills)
/// - Page 2: Sound, Lyrics & Style (preview card + Classic/Immersive selector)
/// - Page 3: Library Setup & Get Started (Audio/Notifications + Restore backup)
class VyraWelcomeScreen extends ConsumerStatefulWidget {
  const VyraWelcomeScreen({
    super.key,
    this.onFinished,
    this.audioPermissionChecker,
    this.notificationPermissionChecker,
    this.onRequestAudioPermission,
    this.onRequestNotificationPermission,
  });

  final VoidCallback? onFinished;

  /// Optional test hooks so widget tests never hang on platform permission channels.
  final Future<bool> Function()? audioPermissionChecker;
  final Future<bool> Function()? notificationPermissionChecker;
  final Future<bool> Function()? onRequestAudioPermission;
  final Future<bool> Function()? onRequestNotificationPermission;

  @override
  ConsumerState<VyraWelcomeScreen> createState() => _VyraWelcomeScreenState();
}

class _VyraWelcomeScreenState extends ConsumerState<VyraWelcomeScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  bool _audioAllowed = false;
  bool _notifAllowed = false;
  bool _showNotifCard = true;
  bool _finishing = false;
  bool _busyRestore = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshPermissions());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_refreshPermissions());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _refreshPermissions() async {
    try {
      final audioOk = widget.audioPermissionChecker != null
          ? await widget.audioPermissionChecker!()
          : await ref.read(vyraPlatformBridgeProvider).hasAudioPermission();
      var notifOk = false;
      var showNotif = true;
      if (widget.notificationPermissionChecker != null) {
        notifOk = await widget.notificationPermissionChecker!();
      } else {
        final sdk =
            await ref.read(vyraPlatformBridgeProvider).getDeviceSdkInt();
        if (sdk > 0 && sdk < 33) {
          showNotif = false;
          notifOk = true;
        } else {
          final status = await Permission.notification.status;
          notifOk = status.isGranted || status.isProvisional;
        }
      }
      if (mounted) {
        setState(() {
          _audioAllowed = audioOk;
          _notifAllowed = notifOk;
          _showNotifCard = showNotif;
        });
      }
    } catch (_) {}
  }

  Future<bool> _requestAudio() async {
    bool granted;
    if (widget.onRequestAudioPermission != null) {
      granted = await widget.onRequestAudioPermission!();
    } else {
      granted =
          await ref.read(libraryProvider.notifier).requestPermissionAndScan();
    }
    if (mounted) {
      setState(() => _audioAllowed = granted);
    }
    return granted;
  }

  Future<bool> _requestNotifications() async {
    bool granted;
    if (widget.onRequestNotificationPermission != null) {
      granted = await widget.onRequestNotificationPermission!();
    } else {
      try {
        final status = await Permission.notification.request();
        granted = status.isGranted || status.isProvisional;
      } catch (_) {
        granted = false;
      }
    }
    if (mounted) {
      setState(() => _notifAllowed = granted);
    }
    return granted;
  }

  void _haptic() {
    final enabled = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;
    unawaited(
      ref
          .read(vyraPlatformBridgeProvider)
          .triggerHaptic(type: 'click', enabled: enabled),
    );
  }

  void _goToPage(int target) {
    final clamped = target.clamp(0, 2);
    _haptic();
    _pageController.animateToPage(
      clamped,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _handleRestoreBackup() async {
    if (_busyRestore || _finishing) return;
    _haptic();
    setState(() => _busyRestore = true);
    try {
      await VyraBackupService.runInteractiveImportFlow(context, ref);
    } finally {
      if (mounted) setState(() => _busyRestore = false);
    }
  }

  Future<void> _handleGetStarted() async {
    if (_finishing) return;
    _haptic();
    setState(() => _finishing = true);
    try {
      if (!_audioAllowed) {
        await _requestAudio();
      } else if (widget.onRequestAudioPermission == null) {
        unawaited(ref.read(libraryProvider.notifier).scanLibrary());
      }
      await ref.read(onboardingDoneProvider.notifier).markCompleted();
      widget.onFinished?.call();
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF000000) : const Color(0xFFF6F6F8);
    final surface = isDark ? const Color(0xFF0B0B0E) : const Color(0xFFFFFFFF);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);
    final fg = isDark ? const Color(0xFFF2F2F6) : const Color(0xFF1A1A20);
    final secondary =
        isDark ? const Color(0xFF8F8F9B) : const Color(0xFF6E6E78);
    final primaryBg = isDark ? const Color(0xFFF2F2F6) : const Color(0xFF1A1A20);
    final primaryFg = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: const TextStyle(decoration: TextDecoration.none),
          child: Stack(
            children: [
              Column(
                children: [
                  // Top utility bar (Skip appears on pages 0 & 1 only -> jumps to page 2)
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, pad.top + 12, 20, 4),
                    child: SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          Text(
                            'VYRA',
                            style: TextStyle(
                              color: fg.withValues(alpha: 0.48),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.4,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const Spacer(),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: _pageIndex < 2 ? 1.0 : 0.0,
                            child: IgnorePointer(
                              ignoring: _pageIndex >= 2,
                              child: VyraPressScale(
                                pressedScale: 0.94,
                                onTap: () => _goToPage(2),
                                child: Container(
                                  key: const ValueKey('welcome_skip_btn'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: border,
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    'Skip',
                                    style: TextStyle(
                                      color: secondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3-page smooth PageView
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: (i) => setState(() => _pageIndex = i),
                      children: [
                        _WelcomeHeroPage(
                          isDark: isDark,
                          surface: surface,
                          border: border,
                          fg: fg,
                          secondary: secondary,
                        ),
                        _WelcomeStylePage(
                          surface: surface,
                          border: border,
                          fg: fg,
                          secondary: secondary,
                          selectedStyle: ref.watch(
                            vyraSettingsProvider
                                .select((s) => s.playerUiStyle),
                          ),
                          onSelectStyle: (style) {
                            _haptic();
                            final cur = ref.read(vyraSettingsProvider);
                            unawaited(
                              ref
                                  .read(vyraSettingsProvider.notifier)
                                  .update(cur.copyWith(playerUiStyle: style)),
                            );
                          },
                        ),
                        _WelcomeSetupPage(
                          surface: surface,
                          border: border,
                          fg: fg,
                          secondary: secondary,
                          primaryBg: primaryBg,
                          primaryFg: primaryFg,
                          audioAllowed: _audioAllowed,
                          notifAllowed: _notifAllowed,
                          showNotifCard: _showNotifCard,
                          busyRestore: _busyRestore,
                          onAllowAudio: _requestAudio,
                          onAllowNotif: _requestNotifications,
                          onRestoreBackup: _handleRestoreBackup,
                        ),
                      ],
                    ),
                  ),

                  // Bottom dots + Back / Continue / Get Started controls
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 10, 20, pad.bottom + 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Elongated pill dot indicator
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(3, (i) {
                            final active = i == _pageIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 6,
                              width: active ? 24 : 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? fg
                                    : fg.withValues(alpha: isDark ? 0.22 : 0.16),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            if (_pageIndex > 0) ...[
                              VyraPressScale(
                                pressedScale: 0.94,
                                onTap: () => _goToPage(_pageIndex - 1),
                                child: Container(
                                  key: const ValueKey('welcome_back_btn'),
                                  width: 54,
                                  height: 54,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: border,
                                      width: 0.9,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.arrow_back_rounded,
                                    color: fg,
                                    size: 22,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: VyraPressScale(
                                pressedScale: 0.97,
                                onTap: _pageIndex < 2
                                    ? () => _goToPage(_pageIndex + 1)
                                    : (_finishing ? null : _handleGetStarted),
                                child: Container(
                                  key: ValueKey(
                                    _pageIndex < 2
                                        ? 'welcome_continue_btn'
                                        : 'welcome_get_started_btn',
                                  ),
                                  height: 54,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: primaryBg,
                                    borderRadius: BorderRadius.circular(27),
                                  ),
                                  child: _finishing
                                      ? SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.3,
                                            color: primaryFg,
                                          ),
                                        )
                                      : Text(
                                          _pageIndex < 2
                                              ? 'Continue'
                                              : 'Get Started',
                                          style: TextStyle(
                                            color: primaryFg,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.1,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Toast host so Backup restore feedback appears cleanly on setup too!
              VyraPillToastHost(bottomOffset: pad.bottom + 108),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Page 1 — Welcome to VYRA
// -----------------------------------------------------------------------------

class _WelcomeHeroPage extends StatelessWidget {
  const _WelcomeHeroPage({
    required this.isDark,
    required this.surface,
    required this.border,
    required this.fg,
    required this.secondary,
  });

  final bool isDark;
  final Color surface;
  final Color border;
  final Color fg;
  final Color secondary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Crisp Noir Hi-Fi razor-line shutter mark
              SizedBox(
                width: 210,
                height: 112,
                child: CustomPaint(
                  painter: _WelcomeShutterMarkPainter(
                    lineColor: fg,
                    accentColor: isDark
                        ? const Color(0xFFFF453A)
                        : const Color(0xFFE11D48),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'VYRA',
                          style: TextStyle(
                            color: fg,
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 7.4,
                            height: 1.0,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'HI-FI OFFLINE',
                          style: TextStyle(
                            color: secondary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2.2,
                            height: 1.0,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              Text(
                'Welcome to VYRA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fg,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  height: 1.15,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  'Your offline music player—built for clean visuals, pure sound, and zero clutter.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: secondary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CapabilityChip(
                    label: 'Lossless Audio',
                    surface: surface,
                    border: border,
                    fg: fg,
                  ),
                  _CapabilityChip(
                    label: 'Offline First',
                    surface: surface,
                    border: border,
                    fg: fg,
                  ),
                  _CapabilityChip(
                    label: 'No Ads',
                    surface: surface,
                    border: border,
                    fg: fg,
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

class _CapabilityChip extends StatelessWidget {
  const _CapabilityChip({
    required this.label,
    required this.surface,
    required this.border,
    required this.fg,
  });

  final String label;
  final Color surface;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Page 2 — Sound, Lyrics & Style
// -----------------------------------------------------------------------------

class _WelcomeStylePage extends StatelessWidget {
  const _WelcomeStylePage({
    required this.surface,
    required this.border,
    required this.fg,
    required this.secondary,
    required this.selectedStyle,
    required this.onSelectStyle,
  });

  final Color surface;
  final Color border;
  final Color fg;
  final Color secondary;
  final VyraPlayerUiStyle selectedStyle;
  final ValueChanged<VyraPlayerUiStyle> onSelectStyle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tailored to how you listen',
                style: TextStyle(
                  color: fg,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.16,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Fine-tuned acoustics, synchronized lyrics, and a player layout you can switch anytime.',
                style: TextStyle(
                  color: secondary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 22),

              // Clean stacked monochrome feature preview card
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border, width: 1.0),
                ),
                child: Column(
                  children: [
                    _PreviewFeatureRow(
                      icon: Icons.subtitles_rounded,
                      title: 'Synced Lyrics',
                      subtitle: 'Synced · Romanize · Translate',
                      fg: fg,
                      secondary: secondary,
                      isDark: isDark,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      indent: 62,
                      color: border,
                    ),
                    _PreviewFeatureRow(
                      icon: Icons.equalizer_rounded,
                      title: '9-Band EQ',
                      subtitle: 'Real DSP · Bass · Reverb · Spatial',
                      fg: fg,
                      secondary: secondary,
                      isDark: isDark,
                    ),
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      indent: 62,
                      color: border,
                    ),
                    _PreviewFeatureRow(
                      icon: Icons.bar_chart_rounded,
                      title: 'Listening Insights',
                      subtitle: 'Streaks, weekly stats & history',
                      fg: fg,
                      secondary: secondary,
                      isDark: isDark,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              Text(
                'PLAYER STYLE',
                style: TextStyle(
                  color: secondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 10),

              // Interactive 2-card Player Style selector (persists immediately!)
              Row(
                children: [
                  Expanded(
                    child: _StyleOptionCard(
                      key: const ValueKey('welcome_style_classic'),
                      title: 'Minimal',
                      subtitle: 'Pure matte cover focus',
                      selected: selectedStyle == VyraPlayerUiStyle.classic,
                      isImmersive: false,
                      surface: surface,
                      border: border,
                      fg: fg,
                      secondary: secondary,
                      isDark: isDark,
                      onTap: () => onSelectStyle(VyraPlayerUiStyle.classic),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StyleOptionCard(
                      key: const ValueKey('welcome_style_immersive'),
                      title: 'Ambient',
                      subtitle: 'Subtle tinted upper wash',
                      selected: selectedStyle == VyraPlayerUiStyle.immersive,
                      isImmersive: true,
                      surface: surface,
                      border: border,
                      fg: fg,
                      secondary: secondary,
                      isDark: isDark,
                      onTap: () => onSelectStyle(VyraPlayerUiStyle.immersive),
                    ),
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

class _PreviewFeatureRow extends StatelessWidget {
  const _PreviewFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.fg,
    required this.secondary,
    required this.isDark,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color fg;
  final Color secondary;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: fg, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: secondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StyleOptionCard extends StatelessWidget {
  const _StyleOptionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isImmersive,
    required this.surface,
    required this.border,
    required this.fg,
    required this.secondary,
    required this.isDark,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool isImmersive;
  final Color surface;
  final Color border;
  final Color fg;
  final Color secondary;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBorder = fg;
    return VyraPressScale(
      pressedScale: 0.96,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeBorder : border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Minimal monochrome mini wireframe
                Container(
                  width: 34,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0A0A0D)
                        : const Color(0xFFFFFFFF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: border, width: 0.8),
                  ),
                  child: isImmersive
                      ? Column(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: fg.withValues(alpha: 0.22),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(7),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 1,
                              child: Center(
                                child: Container(
                                  width: 18,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: fg.withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Padding(
                          padding: const EdgeInsets.all(5),
                          child: Column(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: fg.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                width: double.infinity,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: fg.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                const Spacer(),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? fg : Colors.transparent,
                    border: Border.all(
                      color: selected ? fg : secondary.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: isDark ? const Color(0xFF0E0E12) : Colors.white,
                        )
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: secondary,
                fontSize: 11.8,
                fontWeight: FontWeight.w500,
                height: 1.25,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Page 3 — Library Setup & Get Started
// -----------------------------------------------------------------------------

class _WelcomeSetupPage extends StatelessWidget {
  const _WelcomeSetupPage({
    required this.surface,
    required this.border,
    required this.fg,
    required this.secondary,
    required this.primaryBg,
    required this.primaryFg,
    required this.audioAllowed,
    required this.notifAllowed,
    required this.showNotifCard,
    required this.busyRestore,
    required this.onAllowAudio,
    required this.onAllowNotif,
    required this.onRestoreBackup,
  });

  final Color surface;
  final Color border;
  final Color fg;
  final Color secondary;
  final Color primaryBg;
  final Color primaryFg;
  final bool audioAllowed;
  final bool notifAllowed;
  final bool showNotifCard;
  final bool busyRestore;
  final VoidCallback onAllowAudio;
  final VoidCallback onAllowNotif;
  final VoidCallback onRestoreBackup;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ready to play your library',
                style: TextStyle(
                  color: fg,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.16,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Grant access once so VYRA can scan local tracks and show playback controls on your lock screen.',
                style: TextStyle(
                  color: secondary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 24),
              _PermissionSetupCard(
                key: const ValueKey('welcome_audio_perm_card'),
                icon: Icons.library_music_rounded,
                title: 'Music & Audio Access',
                subtitle: 'Required to discover songs stored on your device',
                allowed: audioAllowed,
                surface: surface,
                border: border,
                fg: fg,
                secondary: secondary,
                primaryBg: primaryBg,
                primaryFg: primaryFg,
                isDark: isDark,
                onTapAllow: onAllowAudio,
              ),
              if (showNotifCard) ...[
                const SizedBox(height: 12),
                _PermissionSetupCard(
                  key: const ValueKey('welcome_notif_perm_card'),
                  icon: Icons.notifications_none_rounded,
                  title: 'Notifications',
                  subtitle: 'Optional · Lock-screen & media playback controls',
                  allowed: notifAllowed,
                  surface: surface,
                  border: border,
                  fg: fg,
                  secondary: secondary,
                  primaryBg: primaryBg,
                  primaryFg: primaryFg,
                  isDark: isDark,
                  onTapAllow: onAllowNotif,
                ),
              ],
              const SizedBox(height: 22),
              Center(
                child: VyraPressScale(
                  pressedScale: 0.96,
                  onTap: busyRestore ? null : onRestoreBackup,
                  child: Container(
                    key: const ValueKey('welcome_restore_backup_btn'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: border, width: 0.9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (busyRestore)
                          SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: fg,
                            ),
                          )
                        else
                          Icon(
                            Icons.restore_rounded,
                            size: 17,
                            color: fg,
                          ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Restore from a backup file',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionSetupCard extends StatelessWidget {
  const _PermissionSetupCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.allowed,
    required this.surface,
    required this.border,
    required this.fg,
    required this.secondary,
    required this.primaryBg,
    required this.primaryFg,
    required this.isDark,
    required this.onTapAllow,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool allowed;
  final Color surface;
  final Color border;
  final Color fg;
  final Color secondary;
  final Color primaryBg;
  final Color primaryFg;
  final bool isDark;
  final VoidCallback onTapAllow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 0.9),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: fg, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: secondary,
                    fontSize: 12.2,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          VyraPressScale(
            pressedScale: 0.94,
            onTap: allowed ? null : onTapAllow,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: allowed
                    ? (isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.08))
                    : primaryBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (allowed) ...[
                    Icon(Icons.check_rounded, size: 15, color: fg),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    allowed ? 'Allowed' : 'Allow',
                    style: TextStyle(
                      color: allowed ? fg : primaryFg,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Razor-thin monolith shutter bracket painter for Welcome hero.
class _WelcomeShutterMarkPainter extends CustomPainter {
  const _WelcomeShutterMarkPainter({
    required this.lineColor,
    required this.accentColor,
  });

  final Color lineColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor.withValues(alpha: 0.72)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    const len = 12.0;
    final w = size.width;
    final h = size.height;
    // Left vertical bracket
    canvas.drawLine(const Offset(0, 12), Offset(0, h - 12), paint);
    canvas.drawLine(const Offset(0, 12), const Offset(len, 12), paint);
    canvas.drawLine(Offset(0, h - 12), Offset(len, h - 12), paint);
    // Right vertical bracket
    canvas.drawLine(Offset(w, 12), Offset(w, h - 12), paint);
    canvas.drawLine(Offset(w, 12), Offset(w - len, 12), paint);
    canvas.drawLine(Offset(w, h - 12), Offset(w - len, h - 12), paint);
    // Minimal red accent bar below center
    canvas.drawLine(
      Offset(w / 2 - 14, h - 12),
      Offset(w / 2 + 14, h - 12),
      Paint()
        ..color = accentColor
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.square,
    );
  }

  @override
  bool shouldRepaint(covariant _WelcomeShutterMarkPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor;
}
