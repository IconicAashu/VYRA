import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_providers.dart';
import '../../ui/components/vyra_pill_toast.dart';
import '../../ui/components/vyra_press_scale.dart';
import '../../ui/theme/vyra_theme.dart';
import '../../widgets/vyra_ios_menu.dart';
import 'online_photo_search_service.dart';

/// Unified 2-option Apple iOS frosted sheet for adding or changing an
/// **Artist photo** or **Album cover**:
/// - `Search online` ("Find photos on the web")
/// - `From gallery` ("Choose from your device")
/// - Optional destructive `Remove custom photo` ONLY when [hasCustomPhoto] is true.
Future<void> showVyraCustomPhotoSourceSheet({
  required BuildContext context,
  required WidgetRef ref,
  required OnlinePhotoTargetKind kind,
  required String entityKey,
  required String title,
  required String initialSearchQuery,
  required bool hasCustomPhoto,
  required Future<void> Function(String? path) onPathSelected,
  OnlinePhotoSearchService? searchService,
}) async {
  final isArtist = kind == OnlinePhotoTargetKind.artist;
  final galleryPrefix = isArtist ? 'artist_pic' : 'album_cover';
  final toastUpdated = isArtist ? 'Artist photo updated' : 'Album cover updated';
  final toastRemoved = isArtist ? 'Artist photo removed' : 'Album cover removed';
  final bridge = ref.read(vyraPlatformBridgeProvider);
  final haptics = ref.read(vyraSettingsProvider).hapticFeedbackEnabled;

  await showVyraIosMenuSheet(
    context: context,
    header: VyraIosMenuHeader(
      title: title,
      subtitle: isArtist ? 'Artist photo' : 'Album cover',
      leadingIcon: isArtist ? Icons.person_outline_rounded : Icons.album_outlined,
      circularArtwork: isArtist,
    ),
    items: [
      VyraIosMenuItem(
        label: 'Search online',
        subtitle: 'Find photos on the web',
        icon: Icons.travel_explore_rounded,
        onTap: () {
          bridge.triggerHaptic(type: 'click', enabled: haptics);
          if (!context.mounted) return;
          unawaited(
            showVyraOnlinePhotoSearchSheet(
              context: context,
              kind: kind,
              entityKey: entityKey,
              initialQuery: initialSearchQuery,
              searchService: searchService,
              onPhotoSaved: (path) async {
                await onPathSelected(path);
                ref.read(vyraToastProvider.notifier).show(toastUpdated);
              },
            ),
          );
        },
      ),
      VyraIosMenuItem(
        label: 'From gallery',
        subtitle: 'Choose from your device',
        icon: Icons.photo_library_outlined,
        onTap: () async {
          bridge.triggerHaptic(type: 'click', enabled: haptics);
          final picked = await bridge.pickImageFile(prefix: galleryPrefix);
          if (picked != null && picked.isNotEmpty) {
            await onPathSelected(picked);
            ref.read(vyraToastProvider.notifier).show(toastUpdated);
          }
        },
      ),
      if (hasCustomPhoto)
        VyraIosMenuItem(
          label: 'Remove custom photo',
          icon: Icons.delete_outline_rounded,
          isDestructive: true,
          onTap: () async {
            bridge.triggerHaptic(type: 'click', enabled: haptics);
            await onPathSelected(null);
            ref.read(vyraToastProvider.notifier).show(toastRemoved);
          },
        ),
    ],
  );
}

/// Frosted glass **Online Photo Search** sheet (`Search online`) with Light /
/// AMOLED Dark parity, dark-safe transparent search input, auto-prefilled query,
/// 3-column result grid (circular for artists, `12px` rounded squares for albums),
/// download spinner overlay, and graceful offline/empty `Retry` state.
Future<void> showVyraOnlinePhotoSearchSheet({
  required BuildContext context,
  required OnlinePhotoTargetKind kind,
  required String entityKey,
  required String initialQuery,
  required Future<void> Function(String savedPath) onPhotoSaved,
  OnlinePhotoSearchService? searchService,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showVyraFrostedModalSheet<void>(
    context: context,
    isDark: isDark,
    barrierLabel: 'Online photo search',
    sheetBuilder: (sheetCtx, onDragProgress) => VyraDraggableGlassSheet(
      isDark: isDark,
      cardKey: const ValueKey('online_photo_search_card'),
      onDragProgress: onDragProgress,
      maxHeightFactor: 0.82,
      body: _OnlinePhotoSearchSheetBody(
        kind: kind,
        entityKey: entityKey,
        initialQuery: initialQuery,
        searchService: searchService ?? OnlinePhotoSearchService(),
        onPhotoSaved: onPhotoSaved,
        onClose: () => Navigator.of(sheetCtx).pop(),
      ),
    ),
  );
}

class _OnlinePhotoSearchSheetBody extends StatefulWidget {
  const _OnlinePhotoSearchSheetBody({
    required this.kind,
    required this.entityKey,
    required this.initialQuery,
    required this.searchService,
    required this.onPhotoSaved,
    required this.onClose,
  });

  final OnlinePhotoTargetKind kind;
  final String entityKey;
  final String initialQuery;
  final OnlinePhotoSearchService searchService;
  final Future<void> Function(String savedPath) onPhotoSaved;
  final VoidCallback onClose;

  @override
  State<_OnlinePhotoSearchSheetBody> createState() =>
      _OnlinePhotoSearchSheetBodyState();
}

class _OnlinePhotoSearchSheetBodyState
    extends State<_OnlinePhotoSearchSheetBody> {
  late final TextEditingController _controller;
  List<OnlinePhotoResult> _results = const [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _downloadingId;
  int _searchGen = 0;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery.trim());
    if (_controller.text.isNotEmpty) {
      unawaited(_runSearch(_controller.text));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _results = const [];
        _isLoading = false;
        _errorMessage = null;
      });
      return;
    }
    final gen = ++_searchGen;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final list = await widget.searchService.search(
        kind: widget.kind,
        query: trimmed,
      );
      if (!mounted || gen != _searchGen) return;
      setState(() {
        _results = list;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || gen != _searchGen) return;
      setState(() {
        _results = const [];
        _isLoading = false;
        _errorMessage = 'Could not load online photos. Check your connection.';
      });
    }
  }

  Future<void> _selectResult(OnlinePhotoResult result) async {
    if (_downloadingId != null) return;
    setState(() => _downloadingId = result.id);
    try {
      final savedPath = await widget.searchService.downloadAndSave(
        kind: widget.kind,
        entityKey: widget.entityKey,
        imageUrl: result.fullUrl,
      );
      if (!mounted) return;
      await widget.onPhotoSaved(savedPath);
      if (!mounted) return;
      widget.onClose();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloadingId = null;
        _errorMessage = 'Could not download that photo. Try another one.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : Colors.black;
    final textMuted =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73);
    final accent = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final inputBg = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.07);
    final isArtist = widget.kind == OnlinePhotoTargetKind.artist;
    final maxH = MediaQuery.sizeOf(context).height * 0.78;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH, minHeight: 340),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sticky Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isArtist ? 'Search Artist Photo' : 'Search Album Cover',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                VyraPressScale(
                  pressedScale: 0.90,
                  onTap: widget.onClose,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: inputBg,
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Dark-safe transparent search input capsule (ZERO white strip bug!)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : Colors.black.withValues(alpha: 0.08),
                  width: 0.6,
                ),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(
                  inputDecorationTheme: const InputDecorationTheme(
                    filled: false,
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 19, color: textMuted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('online_photo_search_input'),
                        controller: _controller,
                        textInputAction: TextInputAction.search,
                        cursorColor: accent,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.none,
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          fillColor: Colors.transparent,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                          hintText: isArtist
                              ? 'Artist name...'
                              : 'Album or artist...',
                          hintStyle: TextStyle(
                            color: textMuted,
                            fontSize: 15,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        onSubmitted: _runSearch,
                      ),
                    ),
                    VyraPressScale(
                      pressedScale: 0.90,
                      onTap: () => _runSearch(_controller.text),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          'Go',
                          style: TextStyle(
                            color: accent,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Body: Loading / Error + Retry / Empty / 3-Column Results Grid
          Flexible(
            child: _isLoading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: CircularProgressIndicator.adaptive(),
                    ),
                  )
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 36,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.wifi_off_rounded,
                                size: 32,
                                color: textMuted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textMuted,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              const SizedBox(height: 14),
                              VyraPressScale(
                                pressedScale: 0.94,
                                onTap: () => _runSearch(_controller.text),
                                child: Container(
                                  key: const ValueKey('online_photo_retry_btn'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Retry',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _results.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 40,
                              ),
                              child: Text(
                                'No matching photos found',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: textMuted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
                            physics: vyraScrollPhysics,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.84,
                            ),
                            itemCount: _results.length,
                            itemBuilder: (_, i) {
                              final item = _results[i];
                              final downloading = _downloadingId == item.id;
                              final radius = isArtist
                                  ? BorderRadius.circular(999)
                                  : BorderRadius.circular(12);
                              return VyraPressScale(
                                pressedScale: 0.94,
                                onTap: () => _selectResult(item),
                                child: Column(
                                  children: [
                                    AspectRatio(
                                      aspectRatio: 1,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipRRect(
                                            borderRadius: radius,
                                            child: Image.network(
                                              item.thumbUrl,
                                              fit: BoxFit.cover,
                                              alignment: Alignment.center,
                                              cacheWidth: 320,
                                              errorBuilder: (_, _, _) =>
                                                  ColoredBox(
                                                color: inputBg,
                                                child: Icon(
                                                  isArtist
                                                      ? Icons.person_outline_rounded
                                                      : Icons.album_outlined,
                                                  color: textMuted,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (downloading)
                                            ClipRRect(
                                              borderRadius: radius,
                                              child: const ColoredBox(
                                                color: Color(0x88000000),
                                                child: Center(
                                                  child: SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2.2,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: textPrimary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
