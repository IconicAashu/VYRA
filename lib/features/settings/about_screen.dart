import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/liquid_glass_surface.dart';
import '../../ui/components/vyra_dividers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import '../seasonal/new_year_2027_surprise.dart';
import '../update/update_available_dialog.dart';
import 'vyra_developer_info.dart';

/// AboutScreen — 1:1 parity with Kotlin SettingsSubpages.kt:
/// - "VYRA by Aashu" hero header + original VYRA Red icon
/// - Dynamic version pill (`v5.0.0` + glowing `#22C55E` dot + `STABLE`)
/// - Pastel mint-green `Check for updates` button wired to live GitHub Releases API
/// - Exact developer note, Connect links, Email, Open-source credits
/// - NO duplicate About Developer row inside!
class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key, this.versionOverride});

  final String? versionOverride;

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  String _versionName = '5.0.0';
  bool _checking = false;
  String? _lastCrashLog;

  @override
  void initState() {
    super.initState();
    if (widget.versionOverride != null) {
      _versionName = widget.versionOverride!;
    } else {
      PackageInfo.fromPlatform().then((info) {
        if (mounted && info.version.isNotEmpty) {
          setState(() => _versionName = info.version);
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final log = await ref.read(vyraPlatformBridgeProvider).getLastCrashLog();
      if (mounted && log != null && log.trim().isNotEmpty) {
        setState(() => _lastCrashLog = log);
      }
    });
  }

  void _showCrashLogDialog() {
    final log = _lastCrashLog;
    if (log == null) return;
    final tokens = VyraTheme.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.isDark ? const Color(0xFF1F1F25) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Last crash log'),
        content: SizedBox(
          width: 300,
          height: 260,
          child: SingleChildScrollView(
            child: SelectableText(
              log,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: tokens.textSecondary,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(vyraPlatformBridgeProvider).clearLastCrashLog();
              if (mounted) setState(() => _lastCrashLog = null);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: log));
              ref.read(vyraToastProvider.notifier).show('Crash log copied');
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Copy'),
          ),
        ],
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _checkForUpdates() async {
    if (_checking) return;
    setState(() => _checking = true);
    final toast = ref.read(vyraToastProvider.notifier);
    try {
      final resp = await http
          .get(
            Uri.parse(VyraDeveloperInfo.latestReleaseApiUrl),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final tag = ((data['tag_name'] as String?) ?? '').replaceFirst(RegExp(r'^v'), '');
        final notes = (data['body'] as String?) ?? '';
        final htmlUrl =
            (data['html_url'] as String?) ?? VyraDeveloperInfo.releasesPageUrl;

        if (tag.isNotEmpty && _isNewerVersion(tag, _versionName)) {
          _showUpdateDialog(tag, notes, htmlUrl);
        } else {
          toast.show("You're on the latest version (v$_versionName)");
        }
      } else {
        toast.show("You're on the latest version (v$_versionName)");
      }
    } catch (_) {
      toast.show('Unable to check for updates (offline)');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  bool _isNewerVersion(String remote, String local) {
    final r = remote.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final l = local.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final rv = i < r.length ? r[i] : 0;
      final lv = i < l.length ? l[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }

  void _showUpdateDialog(String version, String notes, String url) {
    showUpdateAvailableDialog(
      context: context,
      version: version,
      releaseNotes: notes,
      onUpdate: () => _openUrl(url),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final isDark = tokens.isDark;
    final topPad = MediaQuery.paddingOf(context).top;
    final mintBg = isDark ? const Color(0xFF142B1E) : const Color(0xFFE6F6EC);
    final mintFg = isDark ? const Color(0xFF6EE7A8) : const Color(0xFF137A42);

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
              topPad + 64,
              0,
              MediaQuery.paddingOf(context).bottom + 48,
            ),
            children: [
              // 1. Hero Brand Header ("VYRA by Aashu")
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: isDark ? 0.42 : 0.16),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/images/vyra_logo_default.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'VYRA',
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' by ',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w300,
                                      color: tokens.textPrimary
                                          .withValues(alpha: 0.68),
                                    ),
                                  ),
                                  const TextSpan(
                                    text: 'Aashu',
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 25,
                                      color: Color(0xFFE11D48),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Dynamic Version Pill (invisible long-press previews New Year 2027 surprise!)
                    GestureDetector(
                      onLongPress: () => NewYear2027Surprise.showPopup(
                        context,
                        forcePreview: true,
                      ),
                      child: Container(
                      height: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      decoration: BoxDecoration(
                        color: tokens.softPill,
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(
                          color: tokens.divider,
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'v$_versionName',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF22C55E),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF22C55E)
                                      .withValues(alpha: 0.45),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'STABLE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.7,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                    const SizedBox(height: 16),

                    // Soft Pastel Mint-Green "Check for updates" button
                    VyraPressScale(
                      pressedScale: 0.975,
                      onTap: () {
                        ref
                            .read(vyraPlatformBridgeProvider)
                            .triggerHaptic(type: 'click');
                        _checkForUpdates();
                      },
                      child: Container(
                        width: double.infinity,
                        height: 50,
                        decoration: BoxDecoration(
                          color: mintBg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_checking)
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: mintFg,
                                ),
                              )
                            else
                              Icon(
                                Icons.cloud_download_outlined,
                                color: mintFg,
                                size: 19,
                              ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _checking
                                      ? 'Checking for updates...'
                                      : 'Check for updates',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: mintFg,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: VyraDashedDivider(),
              ),

              // 2. Exact Personal Note
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      VyraDeveloperInfo.noteHeading,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      VyraDeveloperInfo.noteParagraph1,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.52,
                        color: tokens.textPrimary.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      VyraDeveloperInfo.noteParagraph2,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.52,
                        color: tokens.textPrimary.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      VyraDeveloperInfo.noteSignOff,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: VyraDashedDivider(),
              ),

              // 3. Connect
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  'Connect',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              _LinkRow(
                icon: Icons.code_rounded,
                title: 'GitHub Profile',
                subtitle: '@IconicAashu · github.com/IconicAashu',
                onTap: () => _openUrl(VyraDeveloperInfo.githubProfileUrl),
              ),
              const VyraInsetDivider(startIndent: 70, endIndent: 20),
              _LinkRow(
                icon: Icons.code_rounded,
                title: 'VYRA Repository',
                subtitle: VyraDeveloperInfo.projectRepoUrl,
                onTap: () => _openUrl(VyraDeveloperInfo.projectRepoUrl),
              ),
              const VyraInsetDivider(startIndent: 70, endIndent: 20),
              _LinkRow(
                icon: Icons.send_rounded,
                title: 'Telegram Community',
                subtitle: VyraDeveloperInfo.telegramUrl,
                onTap: () => _openUrl(VyraDeveloperInfo.telegramUrl),
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: VyraDashedDivider(),
              ),

              // 4. Support & Feedback
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Text(
                  'Support & Feedback',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              _LinkRow(
                icon: Icons.email_outlined,
                title: 'Email support & feedback',
                subtitle: VyraDeveloperInfo.developerEmail,
                onTap: () => _openUrl(
                  'mailto:${VyraDeveloperInfo.developerEmail}?subject=VYRA%20Feedback',
                ),
              ),
              if (_lastCrashLog != null) ...[
                const VyraInsetDivider(startIndent: 70, endIndent: 20),
                _LinkRow(
                  icon: Icons.bug_report_outlined,
                  title: 'View / Copy last crash log',
                  subtitle: 'Saved locally from the last unexpected error',
                  onTap: _showCrashLogDialog,
                ),
              ],

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: VyraDashedDivider(),
              ),

              // 5. Open-source Credits
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Open-source Credits',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Flutter & Impeller · Riverpod · just_audio · audio_service · audio_session · sqflite · LRCLIB',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Pinned floating `<` back pill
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

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: tokens.softPill,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 19, color: tokens.textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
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
            Icon(
              Icons.north_east_rounded,
              size: 16,
              color: tokens.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
