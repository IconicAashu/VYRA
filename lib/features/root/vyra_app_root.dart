import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../providers/vyra_ui_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/theme/vyra_motion.dart';
import '../../ui/theme/vyra_theme.dart';
import '../albums/album_detail_screen.dart';
import '../artists/artist_detail_screen.dart';
import '../equalizer/equalizer_controller.dart';
import '../folders/folders_screen.dart';
import '../home/home_screen.dart';
import '../home_widget/vyra_widget_sync_service.dart';
import '../library/library_screen.dart';
import '../player/player_sheet_host.dart';
import '../search/search_screen.dart';
import '../seasonal/new_year_2027_surprise.dart';
import '../settings/settings_screen.dart';
import '../songs/songs_screen.dart';
import 'floating_mini_player.dart';
import 'pinned_settings_gear.dart';

/// Root shell hosting all 4 kept-alive tabs (`Home`, `Songs`, `Library`, `Search`)
/// inside a `RepaintBoundary`-isolated `IndexedStack` where EACH tab owns its own
/// nested [Navigator] underneath ONE SINGLE persistent Floating Mini-Player +
/// Icon-Only 4-icon Nav Dock!
///
/// Guarantees:
/// - ZERO duplicate mini-players or nav docks during sub-screen pushes/pops.
/// - ZERO horizontal full-screen swipe switching between tabs.
/// - 3-Island right `🔍` circle switches cleanly to root Search tab (`3`).
/// - Proper Android hardware Back handling via [PopScope].
class VyraAppRoot extends ConsumerStatefulWidget {
  const VyraAppRoot({super.key});

  @override
  ConsumerState<VyraAppRoot> createState() => _VyraAppRootState();
}

class _VyraAppRootState extends ConsumerState<VyraAppRoot>
    with WidgetsBindingObserver {
  static const int _tabCount = 4;
  final List<GlobalKey<NavigatorState>> _tabNavKeys = List.generate(
    _tabCount,
    (i) => GlobalKey<NavigatorState>(debugLabel: 'vyra_tab_nav_$i'),
  );
  final List<VyraCompactScrollTracker> _tabCompactTrackers = List.generate(
    _tabCount,
    (_) => VyraCompactScrollTracker(),
  );
  final List<bool> _tabCanPop = List.filled(_tabCount, false);
  bool _hasScheduledNyThisMount = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(equalizerProvider);
      ref.read(vyraAudioHandlerProvider).onStatsUpdated = () {
        if (mounted) {
          ref.read(listeningStatsVersionProvider.notifier).bump();
        }
      };
      // Catch the remount right after VyraSplashReveal completes OR right after
      // VyraWelcomeScreen finishes (when splashDockRevealProvider is ALREADY true
      // before ref.listen attaches!). Never fire while onboarding is incomplete.
      if (!_hasScheduledNyThisMount &&
          ref.read(splashDockRevealProvider) &&
          ref.read(onboardingDoneProvider)) {
        _hasScheduledNyThisMount = true;
        NewYear2027Surprise.maybeScheduleAfterSplash(
          context,
          delay: const Duration(milliseconds: 600),
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      ref.read(vyraAudioHandlerProvider).flushActiveListeningSession();
    } else if (state == AppLifecycleState.resumed && mounted) {
      if (ref.read(splashDockRevealProvider) &&
          ref.read(onboardingDoneProvider)) {
        NewYear2027Surprise.maybeShowOnResume(context);
      }
    }
  }

  @override
  void dispose() {
    NewYear2027Surprise.cancelPending();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _syncCanPopForTab(int tabIndex, bool canPop) {
    if (_tabCanPop[tabIndex] == canPop) return;
    _tabCanPop[tabIndex] = canPop;
    final selected = ref.read(selectedTabProvider);
    if (selected == tabIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(nestedCanPopProvider.notifier).setCanPop(canPop);
        if (canPop) {
          ref.read(compactDockProvider.notifier).setCompact(false);
          _tabCompactTrackers[tabIndex].reset();
        }
      });
    }
  }

  NavigatorState? _activeNav() {
    final idx = ref.read(selectedTabProvider).clamp(0, _tabCount - 1);
    return _tabNavKeys[idx].currentState;
  }

  void _openAlbum(int tabIndex, String albumId) {
    if (albumId.isEmpty) return;
    final nav = _tabNavKeys[tabIndex.clamp(0, _tabCount - 1)].currentState;
    if (nav == null) return;
    nav.push(
      vyraPushRoute<void>(
        AlbumDetailScreen(
          albumId: albumId,
          onOpenArtist: (name) => _openArtist(tabIndex, name),
        ),
      ),
    );
  }

  void _openArtist(int tabIndex, String artistName) {
    if (artistName.isEmpty) return;
    final nav = _tabNavKeys[tabIndex.clamp(0, _tabCount - 1)].currentState;
    if (nav == null) return;
    nav.push(
      vyraPushRoute<void>(
        ArtistDetailScreen(
          artistName: artistName,
          onOpenAlbum: (id) => _openAlbum(tabIndex, id),
        ),
      ),
    );
  }

  void _openFolder(int tabIndex, String folderPath) {
    if (folderPath.isEmpty) return;
    final folder = ref
        .read(aggregatedLibraryProvider)
        .folders
        .where((f) => f.path == folderPath)
        .firstOrNull;
    if (folder == null) return;
    final nav = _tabNavKeys[tabIndex.clamp(0, _tabCount - 1)].currentState;
    if (nav == null) return;
    nav.push(
      vyraPushRoute<void>(
        FolderDetailScreen(
          folder: folder,
          onOpenAlbum: (id) => _openAlbum(tabIndex, id),
          onOpenArtist: (name) => _openArtist(tabIndex, name),
        ),
      ),
    );
  }

  void _openSearchTabRoot() {
    const searchIndex = 3;
    final nav = _tabNavKeys[searchIndex].currentState;
    if (nav != null && nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
      _tabCanPop[searchIndex] = false;
    }
    _switchTab(searchIndex);
  }

  void _switchTab(int index) {
    final clamped = index.clamp(0, _tabCount - 1);
    _tabCompactTrackers[clamped].reset();
    ref.read(compactDockProvider.notifier).setCompact(false);
    ref.read(activeTabScrolledProvider.notifier).setScrolled(false);
    ref.read(nestedCanPopProvider.notifier).setCanPop(_tabCanPop[clamped]);
    ref.read(selectedTabProvider.notifier).select(clamped);
  }

  void _reselectTab(int index) {
    final clamped = index.clamp(0, _tabCount - 1);
    final nav = _tabNavKeys[clamped].currentState;
    _tabCompactTrackers[clamped].reset();
    ref.read(compactDockProvider.notifier).setCompact(false);
    if (nav != null && nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
      ref.read(nestedCanPopProvider.notifier).setCanPop(false);
    } else {
      ref.read(scrollToTopTriggerProvider.notifier).trigger(clamped);
    }
  }

  void _handleExpandAndScrollTop(int selectedTab) {
    final clamped = selectedTab.clamp(0, _tabCount - 1);
    _tabCompactTrackers[clamped].reset();
    ref.read(compactDockProvider.notifier).setCompact(false);
    if (_tabCanPop[clamped]) {
      ref.read(subScreenScrollTopProvider.notifier).trigger();
    } else {
      ref.read(scrollToTopTriggerProvider.notifier).trigger(clamped);
    }
  }

  bool _onTabScroll(int tabIndex, ScrollNotification notification) {
    if (ref.read(selectedTabProvider) != tabIndex) return false;
    if (tabIndex == 3) {
      final hasQuery = ref.read(searchQueryProvider).trim().isNotEmpty;
      final hasRecents = ref.read(recentSearchesProvider).isNotEmpty ||
          ref.read(recentArtistsProvider).isNotEmpty;
      if (!hasQuery && !hasRecents) {
        _tabCompactTrackers[tabIndex].reset();
        if (ref.read(compactDockProvider)) {
          ref.read(compactDockProvider.notifier).setCompact(false);
        }
        return false;
      }
    }
    final changed = _tabCompactTrackers[tabIndex].handleNotification(
      notification,
    );
    if (changed) {
      ref
          .read(compactDockProvider.notifier)
          .setCompact(_tabCompactTrackers[tabIndex].isCompact);
    }
    return false;
  }

  Widget _buildTabRoot(int index, List<int> scrollTriggers) {
    return switch (index) {
      0 => HomeScreen(
          scrollToTopTrigger: scrollTriggers[0],
          onScrolledChanged: (v) {
            if (ref.read(selectedTabProvider) == 0 && !_tabCanPop[0]) {
              ref.read(activeTabScrolledProvider.notifier).setScrolled(v);
            }
          },
          onCompactChanged: (_) {},
          onOpenAlbum: (id) => _openAlbum(0, id),
          onOpenArtist: (name) => _openArtist(0, name),
          onOpenSongs: () => _switchTab(1),
        ),
      1 => SongsScreen(
          scrollToTopTrigger: scrollTriggers[1],
          onScrolledChanged: (v) {
            if (ref.read(selectedTabProvider) == 1 && !_tabCanPop[1]) {
              ref.read(activeTabScrolledProvider.notifier).setScrolled(v);
            }
          },
          onCompactChanged: (_) {},
          onOpenAlbum: (id) => _openAlbum(1, id),
          onOpenArtist: (name) => _openArtist(1, name),
          onOpenLibrary: () => _switchTab(2),
        ),
      2 => LibraryScreen(
          scrollToTopTrigger: scrollTriggers[2],
          onScrolledChanged: (v) {
            if (ref.read(selectedTabProvider) == 2 && !_tabCanPop[2]) {
              ref.read(activeTabScrolledProvider.notifier).setScrolled(v);
            }
          },
          onCompactChanged: (_) {},
          onOpenAlbum: (id) => _openAlbum(2, id),
          onOpenArtist: (name) => _openArtist(2, name),
        ),
      _ => SearchScreen(
          scrollToTopTrigger: scrollTriggers[3],
          onScrolledChanged: (v) {
            if (ref.read(selectedTabProvider) == 3 && !_tabCanPop[3]) {
              ref.read(activeTabScrolledProvider.notifier).setScrolled(v);
            }
          },
          onCompactChanged: (_) {},
          onOpenAlbum: (id) => _openAlbum(3, id),
          onOpenArtist: (name) => _openArtist(3, name),
          onOpenFolder: (path) => _openFolder(3, path),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final selectedTab = ref.watch(selectedTabProvider).clamp(0, _tabCount - 1);
    final scrollTriggers = ref.watch(scrollToTopTriggerProvider);
    final activeScrolled = ref.watch(activeTabScrolledProvider);
    final nestedCanPop = ref.watch(nestedCanPopProvider);
    final isCompact = ref.watch(compactDockProvider);
    final currentSong = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.currentSong),
    );
    final isPlaying = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.isPlaying ?? false),
    );
    final durationMs = ref.watch(
      playbackSnapshotProvider.select((s) => s.value?.durationMs ?? 0),
    );
    final hapticsEnabled = ref.watch(
      vyraSettingsProvider.select((s) => s.hapticFeedbackEnabled),
    );
    final dockRevealed = ref.watch(splashDockRevealProvider);
    ref.listen<bool>(splashDockRevealProvider, (prev, next) {
      if (next && prev != true && ref.read(onboardingDoneProvider)) {
        _hasScheduledNyThisMount = true;
        NewYear2027Surprise.maybeScheduleAfterSplash(context);
      }
    });

    final bridge = ref.read(vyraPlatformBridgeProvider);
    final audio = ref.read(vyraAudioHandlerProvider);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final showCompact = isCompact && currentSong != null;

    return PopScope(
      canPop: !nestedCanPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          final nav = _activeNav();
          if (nav != null && nav.canPop()) {
            nav.pop();
          }
        }
      },
      child: VyraPlayerSheetHost(
        onOpenAlbum: (id) => _openAlbum(selectedTab, id),
        onOpenArtist: (name) => _openArtist(selectedTab, name),
        child: Scaffold(
          backgroundColor: tokens.canvas,
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              // Zero-footprint home-screen widget sync & command bridge
              const VyraWidgetSyncController(),

              // 4 kept-alive tabs isolated in a dedicated RepaintBoundary
              RepaintBoundary(
                child: IndexedStack(
                  index: selectedTab,
                  children: List.generate(_tabCount, (i) {
                    return NotificationListener<ScrollNotification>(
                      onNotification: (n) => _onTabScroll(i, n),
                      child: Navigator(
                        key: _tabNavKeys[i],
                        observers: [
                          _TabNavObserver(
                            onChanged: (canPop) => _syncCanPopForTab(i, canPop),
                          ),
                        ],
                        onGenerateRoute: (_) => MaterialPageRoute<void>(
                          builder: (_) => _buildTabRoot(i, scrollTriggers),
                        ),
                      ),
                    );
                  }),
                ),
              ),

              // Single Shared Pinned Settings Gear (hidden on Songs where Apple Music row owns Settings)
              PinnedSettingsGear(
                isScrolled: activeScrolled,
                visible: !nestedCanPop && selectedTab != 1,
                topOffset: VyraTabLayout.pinnedGearTopOffset,
                onTap: () {
                  bridge.triggerHaptic(type: 'click', enabled: hapticsEnabled);
                  Navigator.of(context, rootNavigator: true).push(
                    vyraPushRoute<void>(const SettingsScreen()),
                  );
                },
              ),

              // ONE SINGLE Persistent Apple iOS Frosted Mini-Player + Labeled 4-Tab Capsule Bar
              // Coordinated smoothly with vyraPlayerMorphProgress (`0.0 -> 1.0`) & staggered splash bounce!
              Positioned(
                left: 14,
                right: 14,
                bottom: bottomInset + 9,
                child: _SplashDockEntrance(
                  revealed: dockRevealed,
                  builder: (navT, miniT) => ValueListenableBuilder<double>(
                    valueListenable: vyraPlayerMorphProgress,
                    builder: (_, morphT, child) => IgnorePointer(
                      ignoring: morphT > 0.05,
                      child: child,
                    ),
                    child: VyraDockCompactMorph(
                    splashNavProgress: navT,
                    splashMiniProgress: miniT,
                    isCompact: showCompact,
                    activeTabIndex: selectedTab,
                    song: currentSong,
                    isPlaying: isPlaying,
                    positionStream: (() {
                      try {
                        final Stream<Duration> s = audio.positionStream;
                        return s;
                      } catch (_) {
                        return null;
                      }
                    })(),
                    durationMs: durationMs,
                    onExpandTap: () {
                      bridge.triggerHaptic(
                        type: 'click',
                        enabled: hapticsEnabled,
                      );
                      if (selectedTab == 3) {
                        _switchTab(0);
                      } else {
                        _handleExpandAndScrollTop(selectedTab);
                      }
                    },
                    onMiniPlayerTap: () =>
                        ref.read(playerExpandedProvider.notifier).expand(),
                    onPlayPause: () {
                      bridge.triggerHaptic(
                        type: 'click',
                        enabled: hapticsEnabled,
                      );
                      if (isPlaying) {
                        audio.pause();
                      } else {
                        audio.play();
                      }
                    },
                    onNext: () {
                      bridge.triggerHaptic(
                        type: 'click',
                        enabled: hapticsEnabled,
                      );
                      audio.skipToNext();
                    },
                    onPrevious: () {
                      bridge.triggerHaptic(
                        type: 'click',
                        enabled: hapticsEnabled,
                      );
                      audio.skipToPrevious();
                    },
                    onDismissMiniPlayer: () {
                      bridge.triggerHaptic(
                        type: 'click',
                        enabled: hapticsEnabled,
                      );
                      audio.stopAndDismissSession();
                    },
                    onSearchTap: () {
                      bridge.triggerHaptic(
                        type: 'click',
                        enabled: hapticsEnabled,
                      );
                      _openSearchTabRoot();
                    },
                    onTabSelected: _switchTab,
                    onActiveTabReselected: _reselectTab,
                    onHaptic: (type) => bridge.triggerHaptic(
                      type: type,
                      enabled: hapticsEnabled,
                    ),
                    ),
                  ),
                ),
              ),

              // Global Floating Pill Toast Host above plumper nav dock
              VyraPillToastHost(
                bottomOffset: bottomInset +
                    (currentSong != null && !showCompact ? 156 : 88),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabNavObserver extends NavigatorObserver {
  _TabNavObserver({required this.onChanged});

  final ValueChanged<bool> onChanged;

  void _notify() {
    onChanged(navigator?.canPop() ?? false);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _notify();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _notify();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _notify();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _notify();
  }
}

/// Staggered playful under-damped spring entrance for Nav Dock & Mini-Player:
/// - Nav Dock: `dampingRatio: 0.62, stiffness: 320.0` (~7px upward overshoot bounce)
/// - Mini-Player (`+55ms` stagger): `dampingRatio: 0.64, stiffness: 310.0`
class _SplashDockEntrance extends StatefulWidget {
  const _SplashDockEntrance({
    required this.revealed,
    required this.builder,
  });

  final bool revealed;
  final Widget Function(double navT, double miniT) builder;

  @override
  State<_SplashDockEntrance> createState() => _SplashDockEntranceState();
}

class _SplashDockEntranceState extends State<_SplashDockEntrance>
    with TickerProviderStateMixin {
  late final AnimationController _navController;
  late final AnimationController _miniController;
  Timer? _staggerTimer;

  static final SpringDescription _navSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 320.0,
    ratio: 0.62,
  );
  static final SpringDescription _miniSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 310.0,
    ratio: 0.64,
  );

  @override
  void initState() {
    super.initState();
    final initial = widget.revealed ? 1.0 : 0.0;
    _navController = AnimationController.unbounded(vsync: this, value: initial);
    _miniController = AnimationController.unbounded(vsync: this, value: initial);
  }

  @override
  void didUpdateWidget(covariant _SplashDockEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revealed != widget.revealed) {
      _staggerTimer?.cancel();
      if (widget.revealed) {
        _navController.animateWith(
          SpringSimulation(_navSpring, _navController.value, 1.0, 0.0),
        );
        _staggerTimer = Timer(const Duration(milliseconds: 55), () {
          if (mounted) {
            _miniController.animateWith(
              SpringSimulation(_miniSpring, _miniController.value, 1.0, 0.0),
            );
          }
        });
      } else {
        _navController.value = 0.0;
        _miniController.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _staggerTimer?.cancel();
    _navController.dispose();
    _miniController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_navController, _miniController]),
      builder: (context, _) => widget.builder(
        _navController.value,
        _miniController.value,
      ),
    );
  }
}
