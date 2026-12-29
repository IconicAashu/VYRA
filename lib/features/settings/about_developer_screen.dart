import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import 'vyra_developer_info.dart';

/// Dedicated stylish editorial `AboutDeveloperScreen` accessed directly from
/// the `About Developer` row right below `About` on Settings Root.
class AboutDeveloperScreen extends ConsumerWidget {
  const AboutDeveloperScreen({super.key});

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final topPad = MediaQuery.paddingOf(context).top;
    final bridge = ref.read(vyraPlatformBridgeProvider);
    final toast = ref.read(vyraToastProvider.notifier);

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              0,
              topPad + 60,
              0,
              MediaQuery.paddingOf(context).bottom + 48,
            ),
            children: [
              // 1. Luminous Hero Identity Banner Card (radius 26)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 26,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0xFF1D1824), Color(0xFF14141A)]
                          : const [Color(0xFFFFF4F6), Color(0xFFF3F4F8)],
                    ),
                    border: Border.all(
                      color: tokens.divider,
                      width: 0.75,
                    ),
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 118,
                            height: 118,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  const Color(0xFFE11D48)
                                      .withValues(alpha: isDark ? 0.30 : 0.20),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(2.5),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFFE11D48), Color(0xFFFB923C)],
                              ),
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/images/developer_avatar.jpg',
                                width: 92,
                                height: 92,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        VyraDeveloperInfo.developerName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          Container(
                            height: 26,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: tokens.surface,
                              borderRadius: BorderRadius.circular(50),
                              border: Border.all(color: tokens.divider, width: 0.6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.auto_awesome_outlined,
                                  size: 13,
                                  color: Color(0xFFE11D48),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Creator of VYRA',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            height: 26,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: tokens.surface,
                              borderRadius: BorderRadius.circular(50),
                              border: Border.all(color: tokens.divider, width: 0.6),
                            ),
                            child: Center(
                              widthFactor: 1,
                              child: Text(
                                'Independent Developer',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 2. Editorial Bio Quote Card (radius 22)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF141419)
                        : const Color(0xFFF8F8FB),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: tokens.divider, width: 0.75),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '\u201C',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontWeight: FontWeight.w700,
                          fontSize: 36,
                          height: 0.85,
                          color: Color(0xFFE11D48),
                        ),
                      ),
                      Text(
                        VyraDeveloperInfo.noteParagraph2,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.52,
                          color: tokens.textPrimary.withValues(alpha: 0.88),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '\u2014 Aashu',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: VyraDashedDivider(),
              ),

              // 3. Connect & Socials Interactive Cards
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Connect & Socials',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _SocialCard(
                      icon: Icons.code_rounded,
                      badgeBg: isDark
                          ? const Color(0xFF282830)
                          : const Color(0xFF18181D),
                      badgeTint: Colors.white,
                      title: 'GitHub Profile',
                      subtitle: '@IconicAashu · github.com/IconicAashu',
                      onTap: () {
                        bridge.triggerHaptic(type: 'tick');
                        _openUrl(VyraDeveloperInfo.githubProfileUrl);
                      },
                    ),
                    const SizedBox(height: 10),
                    _SocialCard(
                      icon: Icons.code_rounded,
                      badgeBg: isDark
                          ? const Color(0xFF3A1822)
                          : const Color(0xFFFFE6EA),
                      badgeTint: isDark
                          ? const Color(0xFFFF6B81)
                          : const Color(0xFFD91E36),
                      title: 'Project Repository',
                      subtitle: 'github.com/IconicAashu/VYRA',
                      onTap: () {
                        bridge.triggerHaptic(type: 'tick');
                        _openUrl(VyraDeveloperInfo.projectRepoUrl);
                      },
                    ),
                    const SizedBox(height: 10),
                    _SocialCard(
                      icon: Icons.email_outlined,
                      badgeBg: isDark
                          ? const Color(0xFF352014)
                          : const Color(0xFFFFEFE3),
                      badgeTint: isDark
                          ? const Color(0xFFFB923C)
                          : const Color(0xFFEA580C),
                      title: 'Email',
                      subtitle: VyraDeveloperInfo.developerEmail,
                      onTap: () {
                        bridge.triggerHaptic(type: 'tick');
                        _openUrl(
                          'mailto:${VyraDeveloperInfo.developerEmail}?subject=VYRA%20Feedback',
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _SocialCard(
                      icon: Icons.send_rounded,
                      badgeBg: isDark
                          ? const Color(0xFF12283A)
                          : const Color(0xFFE0F2FE),
                      badgeTint: isDark
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFF0284C7),
                      title: 'Telegram Community',
                      subtitle: 't.me/VCDevlopement',
                      onTap: () {
                        bridge.triggerHaptic(type: 'tick');
                        _openUrl(VyraDeveloperInfo.telegramUrl);
                      },
                    ),
                    const SizedBox(height: 10),
                    _SocialCard(
                      icon: Icons.favorite_border_rounded,
                      badgeBg: isDark
                          ? const Color(0xFF112A20)
                          : const Color(0xFFE4F8EE),
                      badgeTint: isDark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF059669),
                      title: 'Support UPI',
                      subtitle: '${VyraDeveloperInfo.upiId} · Tap to copy',
                      trailingIcon: Icons.content_copy_rounded,
                      onTap: () async {
                        bridge.triggerHaptic(type: 'tick');
                        await Clipboard.setData(
                          const ClipboardData(text: VyraDeveloperInfo.upiId),
                        );
                        toast.show('UPI ID copied: ${VyraDeveloperInfo.upiId}');
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Crafted with passion for music lovers • VYRA v5.0.0',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.textSecondary.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ),
            ],
          ),

          Positioned(
            top: topPad + 8,
            left: 16,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: LiquidGlassSurface(
                width: 42,
                height: 42,
                borderRadius: BorderRadius.circular(50),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: tokens.textPrimary,
                  size: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialCard extends StatelessWidget {
  const _SocialCard({
    required this.icon,
    required this.badgeBg,
    required this.badgeTint,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingIcon = Icons.north_east_rounded,
  });

  final IconData icon;
  final Color badgeBg;
  final Color badgeTint;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData trailingIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return VyraPressScale(
      pressedScale: 0.975,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.divider, width: 0.75),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: badgeTint, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.textMuted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Icon(trailingIcon, size: 17, color: tokens.textMuted),
          ],
        ),
      ),
    );
  }
}
