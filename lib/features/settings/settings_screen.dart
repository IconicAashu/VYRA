import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../data/backup/vyra_backup_service.dart';
import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import '../equalizer/equalizer_controller.dart';
import '../equalizer/unified_equalizer_content.dart';
import '../lyrics/lyrics_repository.dart';
import 'about_developer_screen.dart';
import 'about_screen.dart';

/// Cohesive plush Settings hub matching Home, Library, and Songs in both
/// Light (`#FFFFFF`) and Dark (`#0A0A0D`) modes.
///
/// NOTE: `AboutScreen` and `AboutDeveloperScreen` are intentionally kept 100% untouched.
class SettingsScreen extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final eqEnabled = ref.watch(equalizerProvider.select((e) => e.masterEnabled));
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final haptics = settings.hapticFeedbackEnabled;

    void open(Widget page) {
      bridge.triggerHaptic(type: 'click', enabled: haptics);
      _push(context, page);
    }

    return _SettingsPageScaffold(
      title: 'Settings',
      titleSize: 30,
      children: [
        const _SettingsEyebrow('LOOK & EXPERIENCE'),
        _SettingsGroupCard(
          children: [
            _SettingsBadgeRow(
              icon: Icons.palette_rounded,
              badgeColor: const Color(0xFF6366F1),
              title: 'Appearance & Theme',
              subtitle: 'Theme, accent colors & app icon',
              trailingChip: _SettingsPillChip(label: _themeLabel(settings.themeMode)),
              onTap: () => open(const _AppearanceSettingsPage()),
            ),
            const _SettingsCardDivider(),
            _SettingsBadgeRow(
              icon: Icons.home_rounded,
              badgeColor: const Color(0xFFF97316),
              title: 'Home',
              subtitle: 'Customize sections & banners',
              onTap: () => open(const _HomeSettingsPage()),
            ),
          ],
        ),

        const _SettingsEyebrow('AUDIO & PLAYBACK'),
        _SettingsGroupCard(
          children: [
            _SettingsBadgeRow(
              icon: Icons.play_circle_rounded,
              badgeColor: const Color(0xFFEC4899),
              title: 'Player',
              subtitle: 'Player style, duration & haptics',
              trailingChip: _SettingsPillChip(label: _playerLabel(settings.playerUiStyle)),
              onTap: () => open(const _PlayerSettingsPage()),
            ),
            const _SettingsCardDivider(),
            _SettingsBadgeRow(
              icon: Icons.equalizer_rounded,
              badgeColor: const Color(0xFF8B5CF6),
              title: 'Equalizer',
              subtitle: '9-band EQ, effects, reverb & 8D audio',
              trailingChip: _SettingsStatusDotChip(enabled: eqEnabled),
              onTap: () => open(const _EqualizerSettingsPage()),
            ),
            const _SettingsCardDivider(),
            _SettingsBadgeRow(
              icon: Icons.lyrics_rounded,
              badgeColor: const Color(0xFF06B6D4),
              title: 'Lyrics',
              subtitle: 'Auto-sync, online & .lrc cache',
              onTap: () => open(const _LyricsSettingsPage()),
            ),
          ],
        ),

        const _SettingsEyebrow('LIBRARY & DATA'),
        _SettingsGroupCard(
          children: [
            _SettingsBadgeRow(
              icon: Icons.library_music_rounded,
              badgeColor: const Color(0xFF10B981),
              title: 'Library',
              subtitle: 'Scan, duration filter & recordings',
              onTap: () => open(const _LibrarySettingsPage()),
            ),
            const _SettingsCardDivider(),
            _SettingsBadgeRow(
              icon: Icons.backup_rounded,
              badgeColor: const Color(0xFFF59E0B),
              title: 'Backup and restore',
              subtitle: 'Export or import JSON backups',
              onTap: () => open(const _BackupRestoreSettingsPage()),
            ),
          ],
        ),

        const _SettingsEyebrow('ABOUT'),
        _SettingsGroupCard(
          children: [
            _SettingsBadgeRow(
              icon: Icons.info_rounded,
              badgeColor: const Color(0xFF64748B),
              title: 'About',
              subtitle: 'VYRA by Aashu & updates',
              onTap: () => open(const AboutScreen()),
            ),
            const _SettingsCardDivider(startIndent: 72),
            // Exact untouched About Developer destination with circular developer avatar
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                onTap: () => open(const AboutDeveloperScreen()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: tokens.isDark
                                ? Colors.white.withValues(alpha: 0.16)
                                : Colors.black.withValues(alpha: 0.08),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: tokens.isDark ? 0.36 : 0.10,
                              ),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/developer_avatar.jpg',
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'About Developer',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Aashu Kumar · GitHub & Contact',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.textMuted,
                                fontSize: 12.5,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: tokens.textMuted,
                        size: 21,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static void _push(BuildContext context, Widget page) {
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, anim, _, child) {
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.08, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 240),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Shared Plush Settings Design System
// -----------------------------------------------------------------------------

class _SettingsPageScaffold extends StatefulWidget {
  const _SettingsPageScaffold({
    required this.title,
    this.titleSize = 28,
    this.children,
    this.body,
  });

  final String title;
  final double titleSize;
  final List<Widget>? children;
  final Widget? body;

  @override
  State<_SettingsPageScaffold> createState() => _SettingsPageScaffoldState();
}

class _SettingsPageScaffoldState extends State<_SettingsPageScaffold> {
  final _scrollController = ScrollController();
  final _isScrolledNotifier = ValueNotifier<bool>(false);
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final s = _scrollController.offset > 10;
    if (s != _isScrolled) {
      _isScrolled = s;
      _isScrolledNotifier.value = s;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _isScrolledNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          if (widget.body != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(18, topPad + 64, 18, 16),
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: widget.titleSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      height: 1.15,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                Expanded(child: widget.body!),
              ],
            )
          else
            Scrollbar(
              controller: _scrollController,
              thickness: 3,
              radius: const Radius.circular(2),
              child: ListView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  0,
                  topPad + 64,
                  0,
                  bottomPad + 48,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: widget.titleSize,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        height: 1.15,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ...?widget.children,
                ],
              ),
            ),

          // Soft top gradient scrim fading in cleanly on scroll > 10px
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topPad + 62,
            child: IgnorePointer(
              child: ValueListenableBuilder<bool>(
                valueListenable: _isScrolledNotifier,
                builder: (_, scrolled, child) => AnimatedOpacity(
                  opacity: scrolled ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: child,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.72, 1.0],
                      colors: [
                        tokens.canvas.withValues(alpha: 0.98),
                        tokens.canvas.withValues(alpha: 0.92),
                        tokens.canvas.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Scroll-adaptive 42×42 frosted circular < Back pill
          Positioned(
            top: topPad + 10,
            left: 16,
            child: ValueListenableBuilder<bool>(
              valueListenable: _isScrolledNotifier,
              builder: (_, scrolled, _) => VyraPressScale(
                pressedScale: 0.90,
                onTap: () => Navigator.maybePop(context),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scrolled
                        ? (isDark
                            ? const Color(0xFF1E1E24).withValues(alpha: 0.94)
                            : Colors.white.withValues(alpha: 0.94))
                        : (isDark
                            ? const Color(0xFF1A1A21).withValues(alpha: 0.72)
                            : const Color(0xFFF3F3F7).withValues(alpha: 0.92)),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: scrolled ? 0.16 : 0.08)
                          : Colors.black.withValues(alpha: scrolled ? 0.08 : 0.04),
                      width: 0.75,
                    ),
                    boxShadow: scrolled
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.34 : 0.10,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 27,
                    color: isDark
                        ? const Color(0xFFF2F2F5)
                        : const Color(0xFF1A1A1E),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsEyebrow extends StatelessWidget {
  const _SettingsEyebrow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 8),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tokens.textMuted,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
          height: 1.2,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16161C) : const Color(0xFFF3F3F7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.045),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _SettingsCardDivider extends StatelessWidget {
  const _SettingsCardDivider({this.startIndent = 66});
  final double startIndent;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    return Padding(
      padding: EdgeInsets.only(left: startIndent, right: 16),
      child: Container(
        height: 0.5,
        color: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.07),
      ),
    );
  }
}

/// Minimalist strictly-monochrome Black & White Settings icon badge.
class _SettingsIconBadge extends StatelessWidget {
  const _SettingsIconBadge({
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF24242C) : const Color(0xFFE6E6EC),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFDDDDE5),
          width: 0.6,
        ),
      ),
      child: Icon(
        icon,
        size: 19,
        color: isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111114),
      ),
    );
  }
}

class _SettingsPillChip extends StatelessWidget {
  const _SettingsPillChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.09)
            : Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.6,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          color: tokens.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _SettingsStatusDotChip extends StatelessWidget {
  const _SettingsStatusDotChip({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    final activeInk =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111114);
    final inactiveInk =
        isDark ? const Color(0xFF6C6C78) : const Color(0xFF9A9AA4);
    final dotColor = enabled ? activeInk : inactiveInk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: enabled ? 0.14 : 0.07)
            : Colors.black.withValues(alpha: enabled ? 0.08 : 0.045),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
          ),
          const SizedBox(width: 5),
          Text(
            enabled ? 'ON' : 'OFF',
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: dotColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsBadgeRow extends StatelessWidget {
  const _SettingsBadgeRow({
    required this.icon,
    required this.badgeColor,
    required this.title,
    this.subtitle,
    this.trailingChip,
    required this.onTap,
  });

  final IconData icon;
  final Color badgeColor;
  final String title;
  final String? subtitle;
  final Widget? trailingChip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              _SettingsIconBadge(icon: icon, color: badgeColor),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 12.5,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingChip != null) ...[
                const SizedBox(width: 8),
                trailingChip!,
              ],
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: tokens.textMuted,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsToggleRow extends StatelessWidget {
  const _SettingsToggleRow({
    required this.icon,
    required this.badgeColor,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color badgeColor;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          _SettingsIconBadge(icon: icon, color: badgeColor),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 12,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeThumbColor:
                tokens.isDark ? const Color(0xFF0E0E12) : Colors.white,
            activeTrackColor:
                tokens.isDark ? Colors.white : const Color(0xFF111114),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 1. Appearance & Theme (Visual 3-card Theme selector + strictly 2 App Icons)
// -----------------------------------------------------------------------------

class _AppearanceSettingsPage extends ConsumerWidget {
  const _AppearanceSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final settings = ref.watch(vyraSettingsProvider);
    final notifier = ref.read(vyraSettingsProvider.notifier);

    return _SettingsPageScaffold(
      title: 'Appearance & Theme',
      children: [
        const _SettingsEyebrow('THEME'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _ThemePreviewCard(
                  label: 'Light',
                  selected: settings.themeMode == VyraThemeMode.light,
                  previewBg: const Color(0xFFFFFFFF),
                  previewCard: const Color(0xFFEEEEF3),
                  previewInk: const Color(0xFF141418),
                  onTap: () =>
                      notifier.update(settings.copyWith(themeMode: VyraThemeMode.light)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ThemePreviewCard(
                  label: 'Dark',
                  selected: settings.themeMode == VyraThemeMode.dark,
                  previewBg: const Color(0xFF0A0A0D),
                  previewCard: const Color(0xFF202028),
                  previewInk: const Color(0xFFFFFFFF),
                  onTap: () =>
                      notifier.update(settings.copyWith(themeMode: VyraThemeMode.dark)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ThemePreviewCard(
                  label: 'System',
                  selected: settings.themeMode == VyraThemeMode.system,
                  isSplit: true,
                  previewBg: const Color(0xFFFFFFFF),
                  previewCard: const Color(0xFF0A0A0D),
                  previewInk: const Color(0xFF111114),
                  onTap: () =>
                      notifier.update(settings.copyWith(themeMode: VyraThemeMode.system)),
                ),
              ),
            ],
          ),
        ),

        const _SettingsEyebrow('APP ICON'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _AppIconTile(
                  option: VyraAppIconOption.red,
                  assetPath: 'assets/images/vyra_logo_default.png',
                  selected: settings.appIcon == VyraAppIconOption.red,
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
                child: _AppIconTile(
                  option: VyraAppIconOption.white,
                  assetPath: 'assets/images/vyra_logo_alt1.png',
                  selected: settings.appIcon == VyraAppIconOption.white,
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

        const _SettingsEyebrow('DISPLAY'),
        _SettingsGroupCard(
          children: [
            _SettingsToggleRow(
              icon: Icons.fullscreen_rounded,
              badgeColor: const Color(0xFF6366F1),
              title: 'Full-screen mode',
              subtitle: 'Hide status and navigation bars while listening',
              value: settings.fullScreenMode,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(fullScreenMode: v)),
            ),
            const _SettingsCardDivider(),
            _SettingsToggleRow(
              icon: Icons.vibration_rounded,
              badgeColor: const Color(0xFF0EA5E9),
              title: 'Haptic feedback',
              subtitle: 'Subtle native touch ticks across controls',
              value: settings.hapticFeedbackEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(hapticFeedbackEnabled: v)),
            ),
            const _SettingsCardDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Accent preset',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: VyraAccentPreset.values.map((preset) {
                      final sel = settings.accentPreset == preset;
                      final label =
                          preset.name[0].toUpperCase() + preset.name.substring(1);
                      return VyraPressScale(
                        pressedScale: 0.94,
                        onTap: () => notifier
                            .update(settings.copyWith(accentPreset: preset)),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: sel
                                ? tokens.accent
                                : (tokens.isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.white),
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: sel
                                  ? Colors.transparent
                                  : (tokens.isDark
                                      ? Colors.white.withValues(alpha: 0.10)
                                      : Colors.black.withValues(alpha: 0.06)),
                              width: 0.7,
                            ),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: sel ? tokens.onAccent : tokens.textPrimary,
                              fontSize: 12.5,
                              fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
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

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.label,
    required this.selected,
    required this.previewBg,
    required this.previewCard,
    required this.previewInk,
    required this.onTap,
    this.isSplit = false,
  });

  final String label;
  final bool selected;
  final Color previewBg;
  final Color previewCard;
  final Color previewInk;
  final VoidCallback onTap;
  final bool isSplit;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    return VyraPressScale(
      pressedScale: 0.95,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF16161C) : const Color(0xFFF3F3F7),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? tokens.accent
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05)),
            width: selected ? 2.0 : 0.8,
          ),
        ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 0.92,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: isSplit
                    ? Row(
                        children: [
                          Expanded(
                            child: Container(
                              color: const Color(0xFFFFFFFF),
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 6,
                                    width: 18,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF141418),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8E8EF),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              color: const Color(0xFF0A0A0D),
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 6,
                                    width: 18,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF202028),
                                        borderRadius: BorderRadius.circular(6),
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
                        color: previewBg,
                        padding: const EdgeInsets.all(7),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 6,
                              width: 28,
                              decoration: BoxDecoration(
                                color: previewInk.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: previewCard,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: previewCard,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: tokens.accent,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AppIconTile extends StatelessWidget {
  const _AppIconTile({
    required this.option,
    required this.assetPath,
    required this.selected,
    required this.onTap,
  });

  final VyraAppIconOption option;
  final String assetPath;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    return VyraPressScale(
      pressedScale: 0.96,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF16161C) : const Color(0xFFF3F3F7),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected
                ? tokens.accent
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05)),
            width: selected ? 2.0 : 0.8,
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
                  color: tokens.accent,
                ),
              ),
            Center(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.42 : 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image.asset(
                        assetPath,
                        width: 58,
                        height: 58,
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
                      color: tokens.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    selected ? 'Active' : 'Tap to apply',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textMuted,
                      fontSize: 11.5,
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
// 2. Player (Visual 2-card Style Picker + grouped playback controls)
// -----------------------------------------------------------------------------

class _PlayerSettingsPage extends ConsumerWidget {
  const _PlayerSettingsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(vyraSettingsProvider);
    final notifier = ref.read(vyraSettingsProvider.notifier);

    return _SettingsPageScaffold(
      title: 'Player',
      children: [
        const _SettingsEyebrow('NOW PLAYING STYLE'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _PlayerStyleCard(
                  label: 'Classic',
                  subtitle: 'Full cover & waveform',
                  isImmersive: false,
                  selected: settings.playerUiStyle == VyraPlayerUiStyle.classic,
                  onTap: () => notifier.update(
                    settings.copyWith(playerUiStyle: VyraPlayerUiStyle.classic),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PlayerStyleCard(
                  label: 'Immersive',
                  subtitle: 'Edge-to-edge aura',
                  isImmersive: true,
                  selected: settings.playerUiStyle == VyraPlayerUiStyle.immersive,
                  onTap: () => notifier.update(
                    settings.copyWith(playerUiStyle: VyraPlayerUiStyle.immersive),
                  ),
                ),
              ),
            ],
          ),
        ),

        const _SettingsEyebrow('PLAYBACK & LISTS'),
        _SettingsGroupCard(
          children: [
            _SettingsToggleRow(
              icon: Icons.timer_outlined,
              badgeColor: const Color(0xFFEC4899),
              title: 'Show song duration in lists',
              subtitle: 'Display track lengths beside artist names',
              value: settings.showSongDurationInLists,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(showSongDurationInLists: v)),
            ),
            const _SettingsCardDivider(),
            _SettingsToggleRow(
              icon: Icons.bedtime_rounded,
              badgeColor: const Color(0xFF8B5CF6),
              title: 'Fade out on sleep timer',
              subtitle: 'Smoothly lower volume before stopping',
              value: settings.sleepTimerFadeOutEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(sleepTimerFadeOutEnabled: v)),
            ),
            const _SettingsCardDivider(),
            _SettingsToggleRow(
              icon: Icons.vibration_rounded,
              badgeColor: const Color(0xFF0EA5E9),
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

class _PlayerStyleCard extends StatelessWidget {
  const _PlayerStyleCard({
    required this.label,
    required this.subtitle,
    required this.isImmersive,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool isImmersive;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    return VyraPressScale(
      pressedScale: 0.96,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF16161C) : const Color(0xFFF3F3F7),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected
                ? tokens.accent
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05)),
            width: selected ? 2.0 : 0.8,
          ),
        ),
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1.05,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isImmersive
                        ? const [Color(0xFF4C1D95), Color(0xFFBE185D)]
                        : (isDark
                            ? const [Color(0xFF23232E), Color(0xFF14141A)]
                            : const [Color(0xFFE7E7EE), Color(0xFFD5D5E0)]),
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
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.16)
                                : Colors.white.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Container(
                      height: 4,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: (isImmersive || isDark)
                            ? Colors.white.withValues(alpha: 0.45)
                            : Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: (isImmersive || isDark)
                                ? Colors.white
                                : const Color(0xFF18181D),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: tokens.accent,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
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
                color: tokens.textMuted,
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
// 3. Equalizer (Plush adaptive light/dark container around UnifiedEqualizerContent)
// -----------------------------------------------------------------------------

class _EqualizerSettingsPage extends StatelessWidget {
  const _EqualizerSettingsPage();

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    return _SettingsPageScaffold(
      title: 'Equalizer',
      body: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF121218) : const Color(0xFFF6F6FA),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.05),
            width: 0.8,
          ),
        ),
        child: const ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(25)),
          child: UnifiedEqualizerContent(
            surfaceMode: EqualizerSurfaceMode.settings,
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. Lyrics (Sync/online toggles + live SQLite cache count & clear confirmation)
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
    final tokens = VyraTheme.of(context);
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1F1F25) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Clear lyrics cache?'),
        content: const Text(
          'Removes downloaded synced lyrics and translations. Embedded .lrc tags stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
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
    final settings = ref.watch(vyraSettingsProvider);
    final notifier = ref.read(vyraSettingsProvider.notifier);
    final count = _cachedCount ?? 0;

    return _SettingsPageScaffold(
      title: 'Lyrics',
      children: [
        const _SettingsEyebrow('FETCH & SYNC'),
        _SettingsGroupCard(
          children: [
            _SettingsToggleRow(
              icon: Icons.cloud_download_rounded,
              badgeColor: const Color(0xFF06B6D4),
              title: 'Online synced lyrics search',
              subtitle: 'Auto-fetch from LRCLIB when local tags are missing',
              value: settings.onlineLyricsSearchEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(onlineLyricsSearchEnabled: v)),
            ),
            const _SettingsCardDivider(),
            _SettingsToggleRow(
              icon: Icons.sync_rounded,
              badgeColor: const Color(0xFF3B82F6),
              title: 'Auto-sync with playback',
              subtitle: 'Smoothly scroll active lyric line into view',
              value: settings.lyricsSyncEnabled,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(lyricsSyncEnabled: v)),
            ),
          ],
        ),

        const _SettingsEyebrow('CACHE'),
        _SettingsGroupCard(
          children: [
            _SettingsBadgeRow(
              icon: Icons.inventory_2_rounded,
              badgeColor: const Color(0xFFF59E0B),
              title: 'Cached lyrics',
              subtitle:
                  '$count ${count == 1 ? 'song' : 'songs'} saved offline',
              trailingChip: const _SettingsPillChip(label: 'Clear'),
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
    final tokens = VyraTheme.of(context);
    final viewPrefs = ref.watch(vyraViewPrefsProvider);
    final order = viewPrefs.homeSectionOrder;

    void moveItem(int from, int to) {
      if (to < 0 || to >= order.length) return;
      final next = List<String>.of(order);
      final item = next.removeAt(from);
      next.insert(to, item);
      ref.read(vyraViewPrefsProvider.notifier).setHomeSectionOrder(next);
    }

    return _SettingsPageScaffold(
      title: 'Home',
      children: [
        const _SettingsEyebrow('SPOTLIGHT BANNERS'),
        _SettingsGroupCard(
          children: [
            _SettingsToggleRow(
              icon: Icons.auto_awesome_rounded,
              badgeColor: const Color(0xFFF97316),
              title: 'Show TOP SONG spotlight banner',
              subtitle: 'Artwork-tinted highlight card on Songs',
              value: viewPrefs.showTopSongBanner,
              onChanged: (v) => ref
                  .read(vyraViewPrefsProvider.notifier)
                  .setShowTopSongBanner(v),
            ),
          ],
        ),

        const _SettingsEyebrow('HOME SECTIONS'),
        _SettingsGroupCard(
          children: [
            for (var idx = 0; idx < order.length; idx++) ...[
              if (idx > 0) const _SettingsCardDivider(startIndent: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.arrow_upward_rounded,
                        size: 17,
                        color: idx > 0
                            ? tokens.textSecondary
                            : tokens.textDisabled,
                      ),
                      onPressed: idx > 0 ? () => moveItem(idx, idx - 1) : null,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.arrow_downward_rounded,
                        size: 17,
                        color: idx < order.length - 1
                            ? tokens.textSecondary
                            : tokens.textDisabled,
                      ),
                      onPressed: idx < order.length - 1
                          ? () => moveItem(idx, idx + 1)
                          : null,
                    ),
                    Expanded(
                      child: Text(
                        _sectionLabels[order[idx]] ?? order[idx],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    Switch(
                      value: !viewPrefs.hiddenHomeSections.contains(order[idx]),
                      activeThumbColor:
                          tokens.isDark ? const Color(0xFF0E0E12) : Colors.white,
                      activeTrackColor:
                          tokens.isDark ? Colors.white : const Color(0xFF111114),
                      onChanged: (_) => ref
                          .read(vyraViewPrefsProvider.notifier)
                          .toggleHomeSection(order[idx]),
                    ),
                  ],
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
// 6. Library (Plush Scan hero + duration pills + recordings + hidden folders)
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
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final settings = ref.watch(vyraSettingsProvider);
    final library = ref.watch(libraryProvider);
    final aggregated = ref.watch(aggregatedLibraryProvider);
    final hiddenFolders = ref.watch(
      vyraViewPrefsProvider.select((p) => p.hiddenFolders),
    );
    final notifier = ref.read(vyraSettingsProvider.notifier);

    return _SettingsPageScaffold(
      title: 'Library',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: VyraPressScale(
            pressedScale: 0.97,
            onTap: () async {
              setState(() => _scanTurns += 1.0);
              await ref.read(libraryProvider.notifier).scanLibrary();
              ref.read(vyraToastProvider.notifier).show(
                    'Scanned ${ref.read(libraryProvider).songs.length} songs',
                  );
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: isDark ? const Color(0xFF1A1A22) : const Color(0xFFEEEEF3),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : const Color(0xFFDDDDE5),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white : const Color(0xFF111114),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: AnimatedRotation(
                      turns: _scanTurns,
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.refresh_rounded,
                        color: isDark ? const Color(0xFF0E0E12) : Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scan Library Now',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${library.songs.length} songs · ${aggregated.albums.length} albums · ${aggregated.artists.length} artists',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 12.5,
                            fontFeatures: VyraTheme.tabularFigures,
                            decoration: TextDecoration.none,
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

        const _SettingsEyebrow('FILTERS'),
        _SettingsGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Minimum track duration',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final sec in const [0, 15, 30, 60]) ...[
                        if (sec > 0) const SizedBox(width: 8),
                        Expanded(
                          child: VyraPressScale(
                            pressedScale: 0.94,
                            onTap: () => notifier.update(
                              settings.copyWith(minTrackDurationSec: sec),
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: settings.minTrackDurationSec == sec
                                    ? tokens.accent
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white),
                                borderRadius: BorderRadius.circular(50),
                              ),
                              child: Text(
                                '${sec}s',
                                style: TextStyle(
                                  color: settings.minTrackDurationSec == sec
                                      ? tokens.onAccent
                                      : tokens.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: VyraTheme.tabularFigures,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const _SettingsCardDivider(startIndent: 16),
            _SettingsToggleRow(
              icon: Icons.mic_off_rounded,
              badgeColor: const Color(0xFF10B981),
              title: 'Skip voice recordings & WhatsApp audio',
              value: settings.skipRecordings,
              onChanged: (v) =>
                  notifier.update(settings.copyWith(skipRecordings: v)),
            ),
          ],
        ),

        const _SettingsEyebrow('HIDDEN FOLDERS'),
        _SettingsGroupCard(
          children: hiddenFolders.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'No hidden folders. Hide folders from Library → Folders.',
                      style: TextStyle(
                        color: tokens.textMuted,
                        fontSize: 13,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ]
              : [
                  for (var i = 0; i < hiddenFolders.length; i++) ...[
                    if (i > 0) const _SettingsCardDivider(startIndent: 16),
                    Builder(
                      builder: (_) {
                        final path = hiddenFolders.elementAt(i);
                        final name = path.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).lastOrNull ?? path;
                        return _SettingsBadgeRow(
                          icon: Icons.visibility_rounded,
                          badgeColor: const Color(0xFF64748B),
                          title: name,
                          subtitle: path,
                          trailingChip: const _SettingsPillChip(label: 'Show'),
                          onTap: () => ref
                              .read(vyraViewPrefsProvider.notifier)
                              .toggleHiddenFolder(path),
                        );
                      },
                    ),
                  ],
                ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 7. Backup & Restore (Native Save-As / Open picker + v2 summary + monochrome UI)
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
    final tokens = VyraTheme.of(context);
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

    Widget statPill(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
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
                  color: tokens.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        );

    return _SettingsPageScaffold(
      title: 'Backup and restore',
      children: [
        const _SettingsEyebrow('BACKUP SUMMARY'),
        _SettingsGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
              child: Row(
                children: [
                  statPill('${playlists.length}', 'Playlists'),
                  statPill('${favs.length}', 'Favorites'),
                  statPill('$historyCount', 'History'),
                  statPill('$eqPresets', 'EQ presets'),
                ],
              ),
            ),
            const _SettingsCardDivider(startIndent: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Text(
                customCovers > 0
                    ? 'Saves playlists, $customCovers custom cover${customCovers == 1 ? '' : 's'}, favorites, history, stats, EQ & settings as a self-contained VYRA v2 JSON file.'
                    : 'Saves playlists, custom covers, favorites, history, stats, EQ & settings as a self-contained VYRA v2 JSON file (v1 compatible).',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12.5,
                  height: 1.4,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ],
        ),

        const _SettingsEyebrow('ACTIONS'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              VyraPressScale(
                pressedScale: 0.97,
                onTap: _busy ? null : _exportBackup,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: _busy ? 0.65 : 1.0,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.accent,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_busy)
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: tokens.onAccent,
                            ),
                          )
                        else
                          Icon(
                            Icons.save_alt_rounded,
                            color: tokens.onAccent,
                            size: 21,
                          ),
                        const SizedBox(width: 8),
                        Text(
                          'Export Backup',
                          style: TextStyle(
                            color: tokens.onAccent,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              VyraPressScale(
                pressedScale: 0.97,
                onTap: _busy ? null : _restoreBackup,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: _busy ? 0.65 : 1.0,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? const Color(0xFF16161C)
                          : const Color(0xFFF3F3F7),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: tokens.isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.black.withValues(alpha: 0.08),
                        width: 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.folder_open_rounded,
                          color: tokens.textPrimary,
                          size: 21,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Import Backup',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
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
      ],
    );
  }
}
