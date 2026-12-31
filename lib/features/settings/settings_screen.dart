import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/models/models.dart';
import '../../data/backup/vyra_backup_service.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../equalizer/equalizer_controller.dart';
import '../equalizer/unified_equalizer_content.dart';
import '../lyrics/lyrics_repository.dart';
import 'about_developer_screen.dart';
import 'about_screen.dart';
import 'vyra_developer_info.dart';
import 'vyra_ios_grouped.dart';

/// Authentic **Apple iOS 17/18 Inset Grouped** Settings hub matching
/// [AboutScreen] and [AboutDeveloperScreen].
///
/// Strict zero-duplication ownership: Settings exposes the single `ABOUT` card
/// with **About VYRA** and **About Developer** gateways (no duplicate update
/// checker, repo, licenses, email, GitHub, or Telegram entries).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  static String _themeLabel(VyraThemeMode mode) => switch (mode) {
        VyraThemeMode.light => 'Light',
        VyraThemeMode.dark => 'Dark',
        VyraThemeMode.system => 'System',
      };

  static String _playerLabel(VyraPlayerUiStyle style) => switch (style) {
        VyraPlayerUiStyle.classic => 'Classic',
        VyraPlayerUiStyle.immersive => 'Immersive',
      };

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _versionName = '5.1.0';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (!mounted || info.version.isEmpty) return;
      setState(() => _versionName = info.version);
    });
  }

  void _open(BuildContext context, Widget page) {
    final settings = ref.read(vyraSettingsProvider);
    ref
        .read(vyraPlatformBridgeProvider)
        .triggerHaptic(type: 'click', enabled: settings.hapticFeedbackEnabled);
    Navigator.push(context, vyraPushRoute<void>(page));
  }

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final eqEnabled =
        ref.watch(equalizerProvider.select((e) => e.masterEnabled));

    return _IosSettingsScaffold(
      title: 'Settings',
      children: [
        VyraIosSectionHeader('Appearance', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF0A84FF),
                icon: Icons.palette_rounded,
              ),
              title: 'Appearance & Theme',
              trailing: VyraIosValueText(
                SettingsScreen._themeLabel(settings.themeMode),
                palette: palette,
              ),
              onTap: () => _open(context, const _AppearanceSettingsPage()),
            ),
            VyraIosDivider(palette: palette),
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF5E5CE6),
                icon: Icons.home_rounded,
              ),
              title: 'Home',
              onTap: () => _open(context, const _HomeSettingsPage()),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Playback', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFFFF453A),
                icon: Icons.play_arrow_rounded,
                iconSize: 19,
              ),
              title: 'Player',
              trailing: VyraIosValueText(
                SettingsScreen._playerLabel(settings.playerUiStyle),
                palette: palette,
              ),
              onTap: () => _open(context, const _PlayerSettingsPage()),
            ),
            VyraIosDivider(palette: palette),
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFFFF375F),
                icon: Icons.equalizer_rounded,
              ),
              title: 'Equalizer',
              trailing: VyraIosValueText(
                eqEnabled ? 'ON' : 'OFF',
                palette: palette,
              ),
              onTap: () => _open(context, const _EqualizerSettingsPage()),
            ),
            VyraIosDivider(palette: palette),
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF30B0C7),
                icon: Icons.subtitles_rounded,
              ),
              title: 'Lyrics',
              onTap: () => _open(context, const _LyricsSettingsPage()),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Library & Data', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFFFF9F0A),
                icon: Icons.library_music_rounded,
              ),
              title: 'Library',
              onTap: () => _open(context, const _LibrarySettingsPage()),
            ),
            VyraIosDivider(palette: palette),
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF30D158),
                icon: Icons.backup_rounded,
              ),
              title: 'Backup and restore',
              onTap: () => _open(context, const _BackupRestoreSettingsPage()),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('About', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset(
                  'assets/images/vyra_logo_default.png',
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                ),
              ),
              title: 'About VYRA',
              trailing: VyraIosValueText(
                _versionName,
                palette: palette,
                tabular: true,
              ),
              onTap: () => _open(context, const AboutScreen()),
            ),
            VyraIosDivider(palette: palette),
            VyraIosRow(
              palette: palette,
              leading: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.isDark
                        ? const Color(0x28FFFFFF)
                        : const Color(0x18000000),
                    width: 0.5,
                  ),
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/developer_avatar.jpg',
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                ),
              ),
              title: 'About Developer',
              subtitle: VyraDeveloperInfo.developerName,
              onTap: () => _open(context, const AboutDeveloperScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Shared iOS Settings Scaffold (sticky VyraIosNavBar + elastic bounce scroll)
// -----------------------------------------------------------------------------

class _IosSettingsScaffold extends StatefulWidget {
  const _IosSettingsScaffold({
    required this.title,
    this.children,
    this.body,
  });

  final String title;
  final List<Widget>? children;
  final Widget? body;

  @override
  State<_IosSettingsScaffold> createState() => _IosSettingsScaffoldState();
}

class _IosSettingsScaffoldState extends State<_IosSettingsScaffold> {
  final _scrollController = ScrollController();
  final _scrolled = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.body != null) {
      _scrolled.value = true;
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final next = _scrollController.offset > 10;
    if (next != _scrolled.value) _scrolled.value = next;
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Stack(
        children: [
          if (widget.body != null)
            Padding(
              padding: EdgeInsets.only(top: topPad + 46),
              child: widget.body!,
            )
          else
            ListView(
              controller: _scrollController,
              physics: vyraScrollPhysics,
              padding: EdgeInsets.fromLTRB(
                0,
                topPad + 62,
                0,
                bottomPad + 40,
              ),
              children: widget.children ?? const [],
            ),
          VyraIosNavBar(
            palette: palette,
            title: widget.title,
            scrolledListenable: _scrolled,
            onBack: () => Navigator.maybePop(context),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 1. Appearance & Theme (3-card Theme selector + strictly 2 App Icons)
// -----------------------------------------------------------------------------

class _AppearanceSettingsPage extends ConsumerWidget {
  const _AppearanceSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = VyraIosPalette.of(context);
    final tokens = VyraTheme.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final notifier = ref.read(vyraSettingsProvider.notifier);

    return _IosSettingsScaffold(
      title: 'Appearance & Theme',
      children: [
        VyraIosSectionHeader('Theme', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: _ThemePreviewOption(
                      label: 'Light',
                      selected: settings.themeMode == VyraThemeMode.light,
                      previewBg: const Color(0xFFF2F2F7),
                      previewCard: const Color(0xFFFFFFFF),
                      previewInk: const Color(0xFF000000),
                      palette: palette,
                      onTap: () => notifier.update(
                        settings.copyWith(themeMode: VyraThemeMode.light),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ThemePreviewOption(
                      label: 'Dark',
                      selected: settings.themeMode == VyraThemeMode.dark,
                      previewBg: const Color(0xFF000000),
                      previewCard: const Color(0xFF1C1C1E),
                      previewInk: const Color(0xFFFFFFFF),
                      palette: palette,
                      onTap: () => notifier.update(
                        settings.copyWith(themeMode: VyraThemeMode.dark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ThemePreviewOption(
                      label: 'System',
                      selected: settings.themeMode == VyraThemeMode.system,
                      isSplit: true,
                      previewBg: const Color(0xFFF2F2F7),
                      previewCard: const Color(0xFF000000),
                      previewInk: const Color(0xFF000000),
                      palette: palette,
                      onTap: () => notifier.update(
                        settings.copyWith(themeMode: VyraThemeMode.system),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('App Icon', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: _AppIconOption(
                      option: VyraAppIconOption.red,
                      assetPath: 'assets/images/vyra_logo_default.png',
                      selected: settings.appIcon == VyraAppIconOption.red,
                      palette: palette,
                      onTap: () async {
                        await ref
                            .read(vyraPlatformBridgeProvider)
                            .setAppIcon(VyraAppIconOption.red);
                        await notifier.update(
                          settings.copyWith(appIcon: VyraAppIconOption.red),
                        );
                        ref
                            .read(vyraToastProvider.notifier)
                            .show('App icon set to VYRA Red');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _AppIconOption(
                      option: VyraAppIconOption.white,
                      assetPath: 'assets/images/vyra_logo_alt1.png',
                      selected: settings.appIcon == VyraAppIconOption.white,
                      palette: palette,
                      onTap: () async {
                        await ref
                            .read(vyraPlatformBridgeProvider)
                            .setAppIcon(VyraAppIconOption.white);
                        await notifier.update(
                          settings.copyWith(appIcon: VyraAppIconOption.white),
                        );
                        ref
                            .read(vyraToastProvider.notifier)
                            .show('App icon set to VYRA White');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Display', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF5E5CE6),
                icon: Icons.fullscreen_rounded,
              ),
              title: 'Full-screen mode',
              subtitle: 'Hide status and navigation bars while listening',
              value: settings.fullScreenMode,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(fullScreenMode: v)),
            ),
            VyraIosDivider(palette: palette),
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF0A84FF),
                icon: Icons.vibration_rounded,
              ),
              title: 'Haptic feedback',
              subtitle: 'Subtle native touch ticks across controls',
              value: settings.hapticFeedbackEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(hapticFeedbackEnabled: v)),
            ),
            VyraIosDivider(palette: palette, indent: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Accent preset',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: VyraAccentPreset.values.map((preset) {
                      final sel = settings.accentPreset == preset;
                      final label = preset.name[0].toUpperCase() +
                          preset.name.substring(1);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          notifier.update(
                            settings.copyWith(accentPreset: preset),
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: sel
                                ? tokens.accent
                                : (palette.isDark
                                    ? const Color(0xFF2C2C2E)
                                    : const Color(0xFFE9E9EB)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: sel ? tokens.onAccent : palette.textPrimary,
                              fontSize: 13,
                              fontWeight:
                                  sel ? FontWeight.w600 : FontWeight.w400,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemePreviewOption extends StatelessWidget {
  const _ThemePreviewOption({
    required this.label,
    required this.selected,
    required this.previewBg,
    required this.previewCard,
    required this.previewInk,
    required this.palette,
    required this.onTap,
    this.isSplit = false,
  });

  final String label;
  final bool selected;
  final Color previewBg;
  final Color previewCard;
  final Color previewInk;
  final VyraIosPalette palette;
  final VoidCallback onTap;
  final bool isSplit;

  @override
  Widget build(BuildContext context) {
    final activeBlue =
        palette.isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 0.72,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? activeBlue : Colors.transparent,
                  width: 2,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: isSplit
                    ? Row(
                        children: [
                          Expanded(
                            child: Container(
                              color: const Color(0xFFF2F2F7),
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 5,
                                    width: 16,
                                    decoration: BoxDecoration(
                                      color: Colors.black87,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              color: const Color(0xFF000000),
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 5,
                                    width: 16,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1C1C1E),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Container(
                        decoration: BoxDecoration(
                          color: previewBg,
                          border: Border.all(
                            color: palette.divider.withValues(alpha: 0.5),
                            width: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        padding: const EdgeInsets.all(7),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 5,
                              width: 24,
                              decoration: BoxDecoration(
                                color: previewInk.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: previewCard,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              height: 9,
                              decoration: BoxDecoration(
                                color: previewCard,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              decoration: TextDecoration.none,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? activeBlue : Colors.transparent,
              border: Border.all(
                color: selected ? activeBlue : palette.chevron,
                width: 1.5,
              ),
            ),
            child: selected
                ? const Icon(
                    Icons.check_rounded,
                    size: 13.5,
                    color: Colors.white,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _AppIconOption extends StatelessWidget {
  const _AppIconOption({
    required this.option,
    required this.assetPath,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final VyraAppIconOption option;
  final String assetPath;
  final bool selected;
  final VyraIosPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBlue =
        palette.isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: palette.isDark
              ? const Color(0xFF212124)
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeBlue : Colors.transparent,
            width: 2,
          ),
        ),
        child: Stack(
          children: [
            if (selected)
              Positioned(
                top: 0,
                right: 0,
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: activeBlue,
                ),
              ),
            Center(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: palette.isDark ? 0.42 : 0.14,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.asset(
                        assetPath,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    option.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    selected ? 'Active' : 'Tap to apply',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 2. Player (2-card Style Picker + grouped playback toggles)
// -----------------------------------------------------------------------------

class _PlayerSettingsPage extends ConsumerWidget {
  const _PlayerSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = VyraIosPalette.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final notifier = ref.read(vyraSettingsProvider.notifier);

    return _IosSettingsScaffold(
      title: 'Player',
      children: [
        VyraIosSectionHeader('Now Playing Style', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: _PlayerStyleOption(
                      label: 'Classic',
                      subtitle: 'Full cover & waveform',
                      isImmersive: false,
                      selected:
                          settings.playerUiStyle == VyraPlayerUiStyle.classic,
                      palette: palette,
                      onTap: () => notifier.update(
                        settings.copyWith(
                          playerUiStyle: VyraPlayerUiStyle.classic,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PlayerStyleOption(
                      label: 'Immersive',
                      subtitle: 'Edge-to-edge aura',
                      isImmersive: true,
                      selected:
                          settings.playerUiStyle == VyraPlayerUiStyle.immersive,
                      palette: palette,
                      onTap: () => notifier.update(
                        settings.copyWith(
                          playerUiStyle: VyraPlayerUiStyle.immersive,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: settings.playerUiStyle == VyraPlayerUiStyle.immersive
              ? AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: 1.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      VyraIosSectionHeader(
                        'Immersive Controls',
                        palette: palette,
                      ),
                      VyraIosGroupedCard(
                        key: const ValueKey('immersive_wave_card'),
                        palette: palette,
                        children: [
                          VyraIosToggleRow(
                            key: const ValueKey('immersive_wave_toggle_row'),
                            palette: palette,
                            leading: const VyraIosIconBadge(
                              color: Color(0xFFFF453A),
                              icon: Icons.graphic_eq_rounded,
                            ),
                            title: 'Wave progress bar',
                            subtitle: 'Show animated sound wave on scrubber',
                            value: settings.immersiveWaveProgressEnabled,
                            onChanged: (v) => notifier.update(
                              settings.copyWith(
                                immersiveWaveProgressEnabled: v,
                              ),
                            ),
                          ),
                        ],
                      ),
                      VyraIosFooterNote(
                        'Applies to Immersive Player only. Classic Player keeps the wave bar on.',
                        palette: palette,
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Playback & Lists', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFFFF375F),
                icon: Icons.timer_outlined,
              ),
              title: 'Show song duration in lists',
              subtitle: 'Display track lengths beside artist names',
              value: settings.showSongDurationInLists,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(showSongDurationInLists: v)),
            ),
            VyraIosDivider(palette: palette),
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF5E5CE6),
                icon: Icons.bedtime_rounded,
              ),
              title: 'Fade out on sleep timer',
              subtitle: 'Smoothly lower volume before stopping',
              value: settings.sleepTimerFadeOutEnabled,
              onChanged: (v) => notifier
                  .update(settings.copyWith(sleepTimerFadeOutEnabled: v)),
            ),
            VyraIosDivider(palette: palette),
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF0A84FF),
                icon: Icons.vibration_rounded,
              ),
              title: 'Vibration / Haptic feedback',
              subtitle: 'Tactile response on buttons & scrubbers',
              value: settings.hapticFeedbackEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(hapticFeedbackEnabled: v)),
            ),
          ],
        ),
      ],
    );
  }
}

class _PlayerStyleOption extends StatelessWidget {
  const _PlayerStyleOption({
    required this.label,
    required this.subtitle,
    required this.isImmersive,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool isImmersive;
  final bool selected;
  final VyraIosPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBlue =
        palette.isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: palette.isDark
              ? const Color(0xFF212124)
              : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeBlue : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1.05,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isImmersive
                        ? const [Color(0xFF4C1D95), Color(0xFFBE185D)]
                        : (palette.isDark
                            ? const [Color(0xFF141416), Color(0xFF050507)]
                            : const [Color(0xFFE5E5EA), Color(0xFFD1D1D6)]),
                  ),
                ),
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!isImmersive) ...[
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: palette.isDark
                                ? Colors.white.withValues(alpha: 0.16)
                                : Colors.white.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Container(
                      height: 3.5,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: (isImmersive || palette.isDark)
                            ? Colors.white.withValues(alpha: 0.45)
                            : Colors.black.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (isImmersive || palette.isDark)
                            ? Colors.white
                            : const Color(0xFF1C1C1E),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: activeBlue,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 11.5,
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
// 3. Equalizer (Flat iOS chrome around untouched UnifiedEqualizerContent)
// -----------------------------------------------------------------------------

class _EqualizerSettingsPage extends StatelessWidget {
  const _EqualizerSettingsPage();

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    return _IosSettingsScaffold(
      title: 'Equalizer',
      body: ColoredBox(
        color: palette.canvas,
        child: const UnifiedEqualizerContent(
          surfaceMode: EqualizerSurfaceMode.settings,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. Lyrics (Sync/online toggles + live SQLite cache count & iOS confirm alert)
// -----------------------------------------------------------------------------

class _LyricsSettingsPage extends ConsumerStatefulWidget {
  const _LyricsSettingsPage();

  @override
  ConsumerState<_LyricsSettingsPage> createState() =>
      _LyricsSettingsPageState();
}

class _LyricsSettingsPageState extends ConsumerState<_LyricsSettingsPage> {
  int? _cachedCount;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  Future<void> _loadCount() async {
    try {
      final cnt = await ref.read(vyraDatabaseProvider).getCachedLyricsCount();
      if (mounted) setState(() => _cachedCount = cnt);
    } catch (_) {
      if (mounted) setState(() => _cachedCount = 0);
    }
  }

  Future<void> _confirmClearCache() async {
    final ok = await showVyraIosAlertDialog(
      context: context,
      title: 'Clear lyrics cache?',
      message:
          'Removes downloaded synced lyrics and translations. Embedded .lrc tags stay intact.',
      confirmLabel: 'Clear',
      isDestructive: true,
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(vyraDatabaseProvider).clearLyricsCache();
    } catch (_) {}
    ref.invalidate(activeLyricsProvider);
    await _loadCount();
    if (mounted) {
      ref.read(vyraToastProvider.notifier).show('Lyrics cache cleared');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final notifier = ref.read(vyraSettingsProvider.notifier);
    final count = _cachedCount ?? 0;

    return _IosSettingsScaffold(
      title: 'Lyrics',
      children: [
        VyraIosSectionHeader('Fetch & Sync', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF30B0C7),
                icon: Icons.cloud_download_rounded,
              ),
              title: 'Online synced lyrics search',
              subtitle: 'Auto-fetch from LRCLIB when local tags are missing',
              value: settings.onlineLyricsSearchEnabled,
              onChanged: (v) => notifier
                  .update(settings.copyWith(onlineLyricsSearchEnabled: v)),
            ),
            VyraIosDivider(palette: palette),
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF0A84FF),
                icon: Icons.sync_rounded,
              ),
              title: 'Auto-sync with playback',
              subtitle: 'Smoothly scroll active lyric line into view',
              value: settings.lyricsSyncEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(lyricsSyncEnabled: v)),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Cache', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFFFF9F0A),
                icon: Icons.inventory_2_rounded,
              ),
              title: 'Cached lyrics',
              subtitle: '$count ${count == 1 ? 'song' : 'songs'} saved offline',
              trailing: Text(
                'Clear',
                style: TextStyle(
                  color: palette.isDark
                      ? const Color(0xFFFF453A)
                      : const Color(0xFFFF3B30),
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                  decoration: TextDecoration.none,
                ),
              ),
              showChevron: false,
              onTap: _confirmClearCache,
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 5. Home (Reorder/toggle Home sections + Spotlight banners)
// -----------------------------------------------------------------------------

class _HomeSettingsPage extends ConsumerWidget {
  const _HomeSettingsPage();

  static const _sectionLabels = <String, String>{
    'listening': 'Your Listening',
    'made_for_you': 'Made for you',
    'quick_access': 'Quick Access',
    'your_library': 'Your Library',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = VyraIosPalette.of(context);
    final viewPrefs = ref.watch(vyraViewPrefsProvider);
    final order = viewPrefs.homeSectionOrder;

    void moveItem(int from, int to) {
      if (to < 0 || to >= order.length) return;
      final next = List<String>.of(order);
      final item = next.removeAt(from);
      next.insert(to, item);
      ref.read(vyraViewPrefsProvider.notifier).setHomeSectionOrder(next);
    }

    return _IosSettingsScaffold(
      title: 'Home',
      children: [
        VyraIosSectionHeader('Spotlight Banners', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFFFF9F0A),
                icon: Icons.auto_awesome_rounded,
              ),
              title: 'Show TOP SONG spotlight banner',
              subtitle: 'Artwork-tinted highlight card on Songs',
              value: viewPrefs.showTopSongBanner,
              onChanged: (v) => ref
                  .read(vyraViewPrefsProvider.notifier)
                  .setShowTopSongBanner(v),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Home Sections', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            for (var idx = 0; idx < order.length; idx++) ...[
              if (idx > 0) VyraIosDivider(palette: palette, indent: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 50),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.arrow_upward_rounded,
                          size: 18,
                          color: idx > 0
                              ? palette.textSecondary
                              : palette.chevron.withValues(alpha: 0.45),
                        ),
                        onPressed:
                            idx > 0 ? () => moveItem(idx, idx - 1) : null,
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.arrow_downward_rounded,
                          size: 18,
                          color: idx < order.length - 1
                              ? palette.textSecondary
                              : palette.chevron.withValues(alpha: 0.45),
                        ),
                        onPressed: idx < order.length - 1
                            ? () => moveItem(idx, idx + 1)
                            : null,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          _sectionLabels[order[idx]] ?? order[idx],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.2,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      VyraIosSwitch(
                        value: !viewPrefs.hiddenHomeSections
                            .contains(order[idx]),
                        onChanged: (_) => ref
                            .read(vyraViewPrefsProvider.notifier)
                            .toggleHomeSection(order[idx]),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 6. Library (Scan action + duration segment + recordings + hidden folders)
// -----------------------------------------------------------------------------

class _LibrarySettingsPage extends ConsumerStatefulWidget {
  const _LibrarySettingsPage();

  @override
  ConsumerState<_LibrarySettingsPage> createState() =>
      _LibrarySettingsPageState();
}

class _LibrarySettingsPageState extends ConsumerState<_LibrarySettingsPage> {
  double _scanTurns = 0.0;

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final library = ref.watch(libraryProvider);
    final aggregated = ref.watch(aggregatedLibraryProvider);
    final hiddenFolders = ref.watch(
      vyraViewPrefsProvider.select((p) => p.hiddenFolders),
    );
    final notifier = ref.read(vyraSettingsProvider.notifier);

    return _IosSettingsScaffold(
      title: 'Library',
      children: [
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9F0A),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: AnimatedRotation(
                  turns: _scanTurns,
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  child: const Icon(
                    Icons.refresh_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
              ),
              title: 'Scan Library Now',
              subtitle:
                  '${library.songs.length} songs · ${aggregated.albums.length} albums · ${aggregated.artists.length} artists',
              onTap: () async {
                setState(() => _scanTurns += 1.0);
                await ref.read(libraryProvider.notifier).scanLibrary();
                ref.read(vyraToastProvider.notifier).show(
                      'Scanned ${ref.read(libraryProvider).songs.length} songs',
                    );
              },
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Filters', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Minimum track duration',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: palette.isDark
                          ? const Color(0xFF2C2C2E)
                          : const Color(0xFFE9E9EB),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      children: [
                        for (final sec in const [0, 15, 30, 60])
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                notifier.update(
                                  settings.copyWith(minTrackDurationSec: sec),
                                );
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: settings.minTrackDurationSec == sec
                                      ? (palette.isDark
                                          ? const Color(0xFF636366)
                                          : Colors.white)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(7),
                                  boxShadow:
                                      settings.minTrackDurationSec == sec &&
                                              !palette.isDark
                                          ? const [
                                              BoxShadow(
                                                color: Color(0x18000000),
                                                blurRadius: 3,
                                                offset: Offset(0, 1),
                                              ),
                                            ]
                                          : null,
                                ),
                                child: Text(
                                  '${sec}s',
                                  style: TextStyle(
                                    color: palette.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight:
                                        settings.minTrackDurationSec == sec
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                    fontFeatures: VyraTheme.tabularFigures,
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
            VyraIosDivider(palette: palette, indent: 16),
            VyraIosToggleRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF30D158),
                icon: Icons.mic_off_rounded,
              ),
              title: 'Skip voice recordings & WhatsApp audio',
              value: settings.skipRecordings,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(skipRecordings: v)),
            ),
          ],
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Hidden Folders', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: hiddenFolders.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 15,
                    ),
                    child: Text(
                      'No hidden folders.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 15.5,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ]
              : [
                  for (var i = 0; i < hiddenFolders.length; i++) ...[
                    if (i > 0) VyraIosDivider(palette: palette),
                    Builder(
                      builder: (_) {
                        final path = hiddenFolders.elementAt(i);
                        final name = path
                                .split(RegExp(r'[\\/]'))
                                .where((s) => s.isNotEmpty)
                                .lastOrNull ??
                            path;
                        return VyraIosRow(
                          palette: palette,
                          leading: const VyraIosIconBadge(
                            color: Color(0xFF8E8E93),
                            icon: Icons.visibility_rounded,
                          ),
                          title: name,
                          subtitle: path,
                          trailing: Text(
                            'Show',
                            style: TextStyle(
                              color: palette.isDark
                                  ? const Color(0xFF0A84FF)
                                  : const Color(0xFF007AFF),
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          showChevron: false,
                          onTap: () => ref
                              .read(vyraViewPrefsProvider.notifier)
                              .toggleHiddenFolder(path),
                        );
                      },
                    ),
                  ],
                ],
        ),
        if (hiddenFolders.isEmpty)
          VyraIosFooterNote(
            'Hide folders from Library → Folders to keep them out of your song list.',
            palette: palette,
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 7. Backup & Restore (v2 summary + native Save-As / Open actions preserved)
// -----------------------------------------------------------------------------

class _BackupRestoreSettingsPage extends ConsumerStatefulWidget {
  const _BackupRestoreSettingsPage();

  @override
  ConsumerState<_BackupRestoreSettingsPage> createState() =>
      _BackupRestoreSettingsPageState();
}

class _BackupRestoreSettingsPageState
    extends ConsumerState<_BackupRestoreSettingsPage> {
  bool _busy = false;

  Future<void> _exportBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await VyraBackupService.runInteractiveExportFlow(context, ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await VyraBackupService.runInteractiveImportFlow(context, ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    final playlists = ref.watch(playlistsProvider);
    final favs = ref.watch(favoriteIdsProvider);
    final historyCount = ref.watch(
      listeningHistoryProvider.select((h) => h.value?.length ?? 0),
    );
    final eqPresets = ref.watch(
      equalizerProvider.select((e) => e.savedCustomPresets.length),
    );
    final customCovers =
        playlists.where((p) => p.customCoverPath != null).length;

    Widget statCell(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  fontFeatures: VyraTheme.tabularFigures,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        );

    return _IosSettingsScaffold(
      title: 'Backup and restore',
      children: [
        VyraIosSectionHeader('Backup Summary', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              child: Row(
                children: [
                  statCell('${playlists.length}', 'Playlists'),
                  statCell('${favs.length}', 'Favorites'),
                  statCell('$historyCount', 'History'),
                  statCell('$eqPresets', 'EQ presets'),
                ],
              ),
            ),
          ],
        ),
        VyraIosFooterNote(
          customCovers > 0
              ? 'Saves playlists, $customCovers custom cover${customCovers == 1 ? '' : 's'}, favorites, history, stats, EQ & settings as a self-contained VYRA v2 JSON file.'
              : 'Saves playlists, custom covers, favorites, history, stats, EQ & settings as a self-contained VYRA v2 JSON file (v1 compatible).',
          palette: palette,
        ),

        const SizedBox(height: 24),
        VyraIosSectionHeader('Actions', palette: palette),
        VyraIosGroupedCard(
          palette: palette,
          children: [
            VyraIosRow(
              palette: palette,
              leading: _busy
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: Padding(
                        padding: EdgeInsets.all(4),
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    )
                  : const VyraIosIconBadge(
                      color: Color(0xFF30D158),
                      icon: Icons.save_alt_rounded,
                    ),
              title: 'Export Backup',
              onTap: _busy ? null : _exportBackup,
            ),
            VyraIosDivider(palette: palette),
            VyraIosRow(
              palette: palette,
              leading: const VyraIosIconBadge(
                color: Color(0xFF0A84FF),
                icon: Icons.folder_open_rounded,
              ),
              title: 'Import Backup',
              onTap: _busy ? null : _restoreBackup,
            ),
          ],
        ),
      ],
    );
  }
}
