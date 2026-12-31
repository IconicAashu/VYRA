import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_theme.dart';
import 'vyra_developer_info.dart';
import 'vyra_ios_grouped.dart';

/// Authentic **Apple iOS Inset Grouped** `Developer` profile screen.
///
/// Strict zero-duplication ownership: owns **creator-only** items (photo,
/// name, handle, single merged bio, GitHub profile URL, Email, Telegram
/// Community, and Support UPI). Zero app repo row, zero version badge, zero
/// duplicate quick-action icons.
class AboutDeveloperScreen extends ConsumerStatefulWidget {
  const AboutDeveloperScreen({super.key});

  @override
  ConsumerState<AboutDeveloperScreen> createState() =>
      _AboutDeveloperScreenState();
}

class _AboutDeveloperScreenState extends ConsumerState<AboutDeveloperScreen> {
  final _scrollController = ScrollController();
  final _scrolled = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final next = _scrollController.offset > 36;
    if (next != _scrolled.value) _scrolled.value = next;
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final palette = VyraIosPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final toast = ref.read(vyraToastProvider.notifier);

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ListView(
            controller: _scrollController,
            physics: vyraScrollPhysics,
            padding: EdgeInsets.fromLTRB(0, topPad + 62, 0, bottomPad + 44),
            children: [
              // 1. Unboxed Centered iOS Contacts-style Hero (no pills, no quick-actions!)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                child: Column(
                  children: [
                    Container(
                      key: const ValueKey('dev_ios_avatar'),
                      width: 94,
                      height: 94,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.isDark
                              ? const Color(0x22FFFFFF)
                              : const Color(0x14000000),
                          width: 0.5,
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/developer_avatar.jpg',
                          width: 94,
                          height: 94,
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      VyraDeveloperInfo.developerName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        height: 1.15,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '@IconicAashu',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w400,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Group 1 — ABOUT (single merged bio paragraph, zero 3D/VFX mentions!)
              VyraIosSectionHeader('About', palette: palette),
              VyraIosGroupedCard(
                key: const ValueKey('dev_ios_bio_card'),
                palette: palette,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      VyraDeveloperInfo.noteParagraph2,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w400,
                        height: 1.45,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 3. Group 2 — CONNECT (every unique creator link, EXACTLY ONCE!)
              VyraIosSectionHeader('Connect', palette: palette),
              VyraIosGroupedCard(
                key: const ValueKey('dev_ios_connect_group'),
                palette: palette,
                children: [
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFF48484A),
                      icon: Icons.code_rounded,
                    ),
                    title: 'GitHub',
                    subtitle: '@IconicAashu',
                    isExternal: true,
                    onTap: () => _openUrl(VyraDeveloperInfo.githubProfileUrl),
                  ),
                  VyraIosDivider(palette: palette),
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFFFF9F0A),
                      icon: Icons.email_outlined,
                    ),
                    title: 'Email',
                    subtitle: VyraDeveloperInfo.developerEmail,
                    isExternal: true,
                    onTap: () => _openUrl(
                      'mailto:${VyraDeveloperInfo.developerEmail}?subject=VYRA%20Feedback',
                    ),
                  ),
                  VyraIosDivider(palette: palette),
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFF30B0C7),
                      icon: Icons.send_rounded,
                    ),
                    title: 'Telegram',
                    subtitle: 't.me/VCDevlopement',
                    isExternal: true,
                    onTap: () => _openUrl(VyraDeveloperInfo.telegramUrl),
                  ),
                  VyraIosDivider(palette: palette),
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFF30D158),
                      icon: Icons.favorite_rounded,
                      iconSize: 15.5,
                    ),
                    title: 'Support UPI',
                    subtitle: VyraDeveloperInfo.upiId,
                    trailing: Icon(
                      Icons.content_copy_rounded,
                      size: 16,
                      color: palette.chevron,
                    ),
                    showChevron: false,
                    onTap: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: VyraDeveloperInfo.upiId),
                      );
                      toast.show('UPI ID copied: ${VyraDeveloperInfo.upiId}');
                    },
                  ),
                ],
              ),
            ],
          ),

          VyraIosNavBar(
            palette: palette,
            title: 'Developer',
            scrolledListenable: _scrolled,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
