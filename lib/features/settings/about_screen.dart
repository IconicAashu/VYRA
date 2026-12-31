import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../seasonal/new_year_2027_surprise.dart';
import '../update/github_update_checker.dart';
import '../update/update_available_dialog.dart';
import '../wrapped/your_year_replayed_screen.dart';
import 'vyra_developer_info.dart';
import 'vyra_ios_grouped.dart';

/// Authentic **Apple iOS Inset Grouped** `About VYRA` screen.
///
/// Strict zero-duplication ownership: owns **app-only** items (app identity,
/// version, software update checker, VYRA GitHub repository, Soundprint 2026,
/// open-source licenses, and crash log if present). `About Developer` lives
/// directly on the main `SettingsScreen` root `ABOUT` card.
class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key, this.versionOverride});

  final String? versionOverride;

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  final _scrollController = ScrollController();
  final _scrolled = ValueNotifier<bool>(false);

  String _versionName = '5.1.0';
  String _buildNumber = '19';
  bool _checking = false;
  String? _updateStatusLabel;
  String? _lastCrashLog;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.versionOverride != null) {
      _versionName = widget.versionOverride!;
    } else {
      PackageInfo.fromPlatform().then((info) {
        if (!mounted) return;
        setState(() {
          if (info.version.isNotEmpty) _versionName = info.version;
          if (info.buildNumber.isNotEmpty) _buildNumber = info.buildNumber;
        });
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final log = await ref.read(vyraPlatformBridgeProvider).getLastCrashLog();
      if (mounted && log != null && log.trim().isNotEmpty) {
        setState(() => _lastCrashLog = log);
      }
    });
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

  void _showCrashLogDialog() {
    final log = _lastCrashLog;
    if (log == null) return;
    final palette = VyraIosPalette.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        title: Text(
          'Last crash log',
          style: TextStyle(color: palette.textPrimary),
        ),
        content: SizedBox(
          width: 300,
          height: 260,
          child: SingleChildScrollView(
            child: SelectableText(
              log,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: palette.textSecondary,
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
    setState(() {
      _checking = true;
      _updateStatusLabel = 'Checking…';
    });
    final toast = ref.read(vyraToastProvider.notifier);
    try {
      final checker = GithubUpdateChecker();
      final result = await checker.checkLatest(
        currentVersion: _versionName,
        preferArm64: true,
      );
      if (!mounted) return;
      switch (result.status) {
        case GithubUpdateStatus.updateAvailable:
          setState(() => _updateStatusLabel = 'v${result.version} available');
          _showUpdateDialog(
            result.version,
            result.releaseNotes,
            result.targetUrl,
          );
        case GithubUpdateStatus.upToDate:
          setState(() => _updateStatusLabel = 'Up to date');
          toast.show(result.message);
        case GithubUpdateStatus.noReleases:
          setState(() => _updateStatusLabel = 'No releases');
          toast.show(result.message);
        case GithubUpdateStatus.rateLimited:
          setState(() => _updateStatusLabel = 'Rate limited');
          toast.show(result.message);
        case GithubUpdateStatus.offline:
          setState(() => _updateStatusLabel = 'Offline');
          toast.show(result.message);
        case GithubUpdateStatus.error:
          setState(() => _updateStatusLabel = 'Unavailable');
          toast.show(result.message);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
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
    final palette = VyraIosPalette.of(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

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
              // 1. Unboxed Centered iOS Hero (icon squircle, name, single version line)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                child: Column(
                  children: [
                    Container(
                      key: const ValueKey('about_ios_app_icon'),
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(19),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: palette.isDark ? 0.45 : 0.12,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(19),
                        child: Image.asset(
                          'assets/images/vyra_logo_default.png',
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'VYRA',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        height: 1.1,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Invisible long-press previews New Year 2027 surprise!
                    GestureDetector(
                      onLongPress: () => NewYear2027Surprise.showPopup(
                        context,
                        forcePreview: true,
                      ),
                      child: Text(
                        'Version $_versionName ($_buildNumber)',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                          fontFeatures: VyraTheme.tabularFigures,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Offline music, thoughtfully crafted.',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Group 1 — Software Update
              VyraIosGroupedCard(
                key: const ValueKey('about_ios_update_group'),
                palette: palette,
                children: [
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFF0A84FF),
                      icon: Icons.system_update_rounded,
                    ),
                    title: 'Software Update',
                    trailing: _checking
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: palette.textSecondary,
                            ),
                          )
                        : (_updateStatusLabel != null
                            ? Text(
                                _updateStatusLabel!,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 14.5,
                                  decoration: TextDecoration.none,
                                ),
                              )
                            : null),
                    showChevron: !_checking,
                    onTap: _checking ? null : _checkForUpdates,
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 3. Group 2 — APP (app-only links & tools; zero developer personal links!)
              VyraIosSectionHeader('App', palette: palette),
              VyraIosGroupedCard(
                palette: palette,
                children: [
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFF48484A),
                      icon: Icons.code_rounded,
                    ),
                    title: 'Project Repository',
                    subtitle: 'IconicAashu/VYRA',
                    isExternal: true,
                    onTap: () => _openUrl(VyraDeveloperInfo.projectRepoUrl),
                  ),
                  VyraIosDivider(palette: palette),
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFFFF453A),
                      icon: Icons.auto_awesome_rounded,
                    ),
                    title: 'Soundprint 2026',
                    onTap: () {
                      Navigator.push(
                        context,
                        vyraPushRoute<void>(const YourYearReplayedScreen()),
                      );
                    },
                  ),
                  VyraIosDivider(palette: palette),
                  VyraIosRow(
                    palette: palette,
                    leading: const VyraIosIconBadge(
                      color: Color(0xFF636366),
                      icon: Icons.description_outlined,
                    ),
                    title: 'Open Source Licenses',
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'VYRA',
                      applicationVersion: 'Version $_versionName',
                    ),
                  ),
                  if (_lastCrashLog != null) ...[
                    VyraIosDivider(palette: palette),
                    VyraIosRow(
                      palette: palette,
                      leading: const VyraIosIconBadge(
                        color: Color(0xFFFF9F0A),
                        icon: Icons.bug_report_outlined,
                      ),
                      title: 'Last Crash Log',
                      onTap: _showCrashLogDialog,
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 28),

              // 4. Quiet understated single-line footer (no repeated version/author!)
              Center(
                child: Text(
                  'Offline · Zero Ads',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),

          VyraIosNavBar(
            palette: palette,
            title: 'About',
            scrolledListenable: _scrolled,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
