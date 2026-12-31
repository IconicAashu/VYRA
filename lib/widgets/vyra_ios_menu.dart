import 'dart:io';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models/models.dart';
import '../ui/components/vyra_artwork_image.dart';

/// Crisp right-sized blur sigma that renders immediately on Frame 1 on
/// Android Impeller/Skia without shader hitching.
const double kVyraGlassSheetBlurSigma = 20.0;

/// Header metadata rendered at the top of a unified Apple iOS 17/18 menu sheet.
class VyraIosMenuHeader {
  const VyraIosMenuHeader({
    required this.title,
    this.subtitle,
    this.song,
    this.artworkPath,
    this.leadingIcon,
    this.circularArtwork = false,
  });

  final String title;
  final String? subtitle;
  final Song? song;
  final String? artworkPath;
  final IconData? leadingIcon;
  final bool circularArtwork;
}

/// Horizontal quick-action pill inside the top row of an iOS menu sheet.
class VyraIosQuickAction {
  const VyraIosQuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
}

/// Compact row item inside the unified Apple iOS 17/18 menu sheet.
class VyraIosMenuItem {
  const VyraIosMenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isDestructive = false,
    this.isSelected = false,
    this.enabled = true,
    this.popBeforeTap = true,
    this.subtitle,
    this.trailingWidget,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isDestructive;
  final bool isSelected;
  final bool enabled;
  final bool popBeforeTap;
  final String? subtitle;
  final Widget? trailingWidget;
}

/// Opens a **Frame-1 blurred, whole-card swipe-to-dismiss** modal sheet route
/// shared by `showVyraIosMenuSheet`, `showVyraIosCustomMenuSheet`, and
/// `showVyraAudioOutputSheet`.
///
/// Critical compositing invariant:
/// - **ZERO `FadeTransition` / `Opacity` / `ScaleTransition` wraps the card!**
/// - The card slides in with pure `SlideTransition` at full `opacity: 1.0` so
///   `BackdropFilter(sigma: 20)` blurs live pixels from the **very first frame**.
/// - Only the separate barrier scrim underneath animates opacity.
Future<T?> showVyraFrostedModalSheet<T>({
  required BuildContext context,
  required bool isDark,
  required String barrierLabel,
  required Widget Function(
    BuildContext ctx,
    ValueChanged<double> onDragProgress,
  ) sheetBuilder,
  EdgeInsets? outerMargin,
}) {
  final scrimAlpha = isDark ? (0x2E / 0xFF) : (0x1C / 0xFF);

  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    barrierLabel: barrierLabel,
    // Handled explicitly inside pageBuilder so ONLY the scrim fades (never the card!).
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, animation, _) => _VyraFrostedModalRouteBody(
      animation: animation,
      scrimAlpha: scrimAlpha,
      outerMargin: outerMargin,
      sheetBuilder: sheetBuilder,
    ),
    // Pure passthrough: card uses SlideTransition only (opacity stays 1.0 from Frame 1!).
    transitionBuilder: (_, _, _, child) => child,
  );
}

class _VyraFrostedModalRouteBody extends StatefulWidget {
  const _VyraFrostedModalRouteBody({
    required this.animation,
    required this.scrimAlpha,
    required this.sheetBuilder,
    this.outerMargin,
  });

  final Animation<double> animation;
  final double scrimAlpha;
  final EdgeInsets? outerMargin;
  final Widget Function(
    BuildContext ctx,
    ValueChanged<double> onDragProgress,
  ) sheetBuilder;

  @override
  State<_VyraFrostedModalRouteBody> createState() =>
      _VyraFrostedModalRouteBodyState();
}

class _VyraFrostedModalRouteBodyState
    extends State<_VyraFrostedModalRouteBody> {
  final ValueNotifier<double> _dragProgress = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _dragProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slideAnim = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return Stack(
      children: [
        // Separate fading barrier scrim (never wraps the BackdropFilter card!)
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('vyra_glass_sheet_barrier'),
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: AnimatedBuilder(
              animation: Listenable.merge([slideAnim, _dragProgress]),
              builder: (_, _) {
                final openFactor = slideAnim.value.clamp(0.0, 1.0);
                final dragKeep = (1.0 - _dragProgress.value).clamp(0.0, 1.0);
                return ColoredBox(
                  color: Colors.black.withValues(
                    alpha: widget.scrimAlpha * openFactor * dragKeep,
                  ),
                );
              },
            ),
          ),
        ),
        // Pure SlideTransition at full opacity: 1.0 from Frame 1 -> instant GPU blur!
        Align(
          alignment: Alignment.bottomCenter,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1.0),
              end: Offset.zero,
            ).animate(slideAnim),
            child: Padding(
              padding: widget.outerMargin ?? EdgeInsets.zero,
              child: widget.sheetBuilder(
                context,
                (p) => _dragProgress.value = p.clamp(0.0, 1.0),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shared whole-card drag-to-dismiss shell for frosted glass modal sheets:
/// - Grabber pill & [header] are **pinned OUTSIDE** the scrollable body.
/// - Inner list uses **`ClampingScrollPhysics()`** (NEVER `AlwaysScrollableScrollPhysics`).
/// - Dragging down on the header OR on the body when at scroll `offset <= 0`
///   moves the **entire outer rounded glass card** downward as one solid object!
/// - Release past `88px` OR downward fling `> 550 px/s` dismisses smoothly;
///   shorter drags spring cleanly back to `0`.
class VyraDraggableGlassSheet extends StatefulWidget {
  const VyraDraggableGlassSheet({
    super.key,
    required this.isDark,
    required this.body,
    required this.cardKey,
    this.header,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.tintColor,
    this.maxHeightFactor = 0.86,
    this.maxWidth = 500,
    this.onDragProgress,
    this.footer,
  });

  final bool isDark;
  final Key cardKey;
  final Widget? header;
  final Widget body;
  final Widget? footer;
  final BorderRadius borderRadius;
  final Color? tintColor;
  final double maxHeightFactor;
  final double maxWidth;
  final ValueChanged<double>? onDragProgress;

  @override
  State<VyraDraggableGlassSheet> createState() =>
      _VyraDraggableGlassSheetState();
}

class _VyraDraggableGlassSheetState extends State<VyraDraggableGlassSheet>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollCtrl = ScrollController();
  late final AnimationController _settleCtrl;
  Animation<double>? _settleAnim;
  final VelocityTracker _velocityTracker =
      VelocityTracker.withKind(PointerDeviceKind.touch);

  double _dragOffset = 0.0;
  bool _bodyDragActive = false;
  bool _bodyDragDecided = false;
  double _pointerDownY = 0.0;
  double _lastPointerY = 0.0;
  bool _dismissing = false;

  static const double _dismissThresholdPx = 88.0;
  static const double _dismissVelocityPxPerSec = 550.0;

  @override
  void initState() {
    super.initState();
    _settleCtrl = AnimationController(vsync: this)
      ..addListener(() {
        if (!mounted || _settleAnim == null) return;
        setState(() => _dragOffset = _settleAnim!.value);
        _reportProgress();
      });
  }

  @override
  void dispose() {
    _settleCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _reportProgress() {
    widget.onDragProgress?.call((_dragOffset / 260.0).clamp(0.0, 1.0));
  }

  void _stopSettle() {
    if (_settleCtrl.isAnimating) {
      _settleCtrl.stop();
    }
  }

  void _applyDelta(double dy) {
    if (_dismissing) return;
    _stopSettle();
    setState(() {
      final next = _dragOffset + dy;
      if (next >= 0) {
        _dragOffset = next;
      } else {
        // Subtle crisp upward clamp so no ugly blank bottom gap appears.
        _dragOffset = (next * 0.14).clamp(-10.0, 0.0);
      }
    });
    _reportProgress();
  }

  void _finishDrag(double velocityY) {
    if (_dismissing) return;
    final shouldDismiss = _dragOffset > _dismissThresholdPx ||
        (velocityY > _dismissVelocityPxPerSec && _dragOffset > 12.0);
    if (shouldDismiss) {
      _dismissing = true;
      final screenH = MediaQuery.sizeOf(context).height;
      final target = screenH * 0.72;
      _settleAnim = Tween<double>(begin: _dragOffset, end: target).animate(
        CurvedAnimation(parent: _settleCtrl, curve: Curves.easeInCubic),
      );
      _settleCtrl.duration = const Duration(milliseconds: 190);
      _settleCtrl.forward(from: 0.0).whenComplete(() {
        if (!mounted) return;
        final route = ModalRoute.of(context);
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        } else {
          Navigator.of(context).pop();
        }
      });
      return;
    }

    _settleAnim = Tween<double>(begin: _dragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _settleCtrl, curve: Curves.easeOutCubic),
    );
    _settleCtrl.duration = const Duration(milliseconds: 240);
    _settleCtrl.forward(from: 0.0);
  }

  bool _isAtScrollTop() {
    if (!_scrollCtrl.hasClients) return true;
    return _scrollCtrl.offset <= 0.5;
  }

  bool _canScrollInner() {
    if (!_scrollCtrl.hasClients) return false;
    return _scrollCtrl.position.maxScrollExtent > 0.5;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final maxH = (media.size.height - media.padding.top - 24.0)
        .clamp(220.0, media.size.height * widget.maxHeightFactor);

    final grabberColor =
        widget.isDark ? const Color(0x59FFFFFF) : const Color(0x33000000);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH, maxWidth: widget.maxWidth),
      child: Transform.translate(
        key: const ValueKey('vyra_draggable_glass_sheet_transform'),
        offset: Offset(0, _dragOffset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: VyraIosFrostedMenuCard(
                cardKey: widget.cardKey,
                isDark: widget.isDark,
                tintColor: widget.tintColor,
                borderRadius: widget.borderRadius,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Pinned NON-SCROLLABLE Grabber + Header (whole-card drag!)
                    GestureDetector(
                      key: const ValueKey('vyra_glass_sheet_drag_header'),
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragStart: (d) {
                        _stopSettle();
                        _velocityTracker.addPosition(
                          Duration.zero,
                          d.globalPosition,
                        );
                      },
                      onVerticalDragUpdate: (d) {
                        _applyDelta(d.primaryDelta ?? 0.0);
                      },
                      onVerticalDragEnd: (d) {
                        _finishDrag(d.primaryVelocity ?? 0.0);
                      },
                      onVerticalDragCancel: () => _finishDrag(0.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          Center(
                            child: Container(
                              width: 36,
                              height: 4,
                              decoration: BoxDecoration(
                                color: grabberColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          if (widget.header != null) widget.header!,
                        ],
                      ),
                    ),

                    // 2. Flexible body — ClampingScrollPhysics ONLY when overflowing;
                    //    hands downward drag straight to the whole card when at top!
                    Flexible(
                      child: Listener(
                        key: const ValueKey('vyra_glass_sheet_body_listener'),
                        behavior: HitTestBehavior.translucent,
                        onPointerDown: (e) {
                          _pointerDownY = e.position.dy;
                          _lastPointerY = e.position.dy;
                          _bodyDragActive = false;
                          _bodyDragDecided = false;
                          _velocityTracker.addPosition(e.timeStamp, e.position);
                        },
                        onPointerMove: (e) {
                          _velocityTracker.addPosition(e.timeStamp, e.position);
                          final dy = e.position.dy - _lastPointerY;
                          final totalDy = e.position.dy - _pointerDownY;
                          _lastPointerY = e.position.dy;

                          if (!_bodyDragDecided) {
                            if (totalDy.abs() > 6.0) {
                              if (totalDy > 0 && _isAtScrollTop()) {
                                _bodyDragActive = true;
                                _bodyDragDecided = true;
                              } else if (totalDy < 0 && _canScrollInner()) {
                                _bodyDragActive = false;
                                _bodyDragDecided = true;
                              }
                            }
                          } else if (!_bodyDragActive &&
                              dy > 0 &&
                              _isAtScrollTop()) {
                            _bodyDragActive = true;
                          }

                          if (_bodyDragActive) {
                            _applyDelta(dy);
                          }
                        },
                        onPointerUp: (e) {
                          if (_bodyDragActive) {
                            _velocityTracker.addPosition(
                              e.timeStamp,
                              e.position,
                            );
                            final vy = _velocityTracker
                                .getVelocity()
                                .pixelsPerSecond
                                .dy;
                            _bodyDragActive = false;
                            _bodyDragDecided = false;
                            _finishDrag(vy);
                          }
                        },
                        onPointerCancel: (_) {
                          if (_bodyDragActive) {
                            _bodyDragActive = false;
                            _bodyDragDecided = false;
                            _finishDrag(0.0);
                          }
                        },
                        child: SingleChildScrollView(
                          key: const ValueKey('vyra_glass_sheet_scroll_view'),
                          controller: _scrollCtrl,
                          physics: const ClampingScrollPhysics(),
                          child: widget.body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.footer != null) widget.footer!,
          ],
        ),
      ),
    );
  }
}

/// Opens the unified translucent frosted Apple iOS 17/18 Context/Action Menu
/// sheet used everywhere a three-dot (`⋯` / `⋮`) or sort menu exists in VYRA.
Future<T?> showVyraIosMenuSheet<T>({
  required BuildContext context,
  VyraIosMenuHeader? header,
  List<VyraIosQuickAction> quickActions = const [],
  List<VyraIosMenuItem> items = const [],
  List<VyraIosMenuItem> destructiveItems = const [],
  bool? forceDark,
  Color? tintColor,
  bool showCancelButton = false,
}) {
  HapticFeedback.selectionClick();
  final resolvedDark =
      forceDark ?? (Theme.of(context).brightness == Brightness.dark);
  final bottomInset = MediaQuery.paddingOf(context).bottom;

  return showVyraFrostedModalSheet<T>(
    context: context,
    isDark: resolvedDark,
    barrierLabel: 'Dismiss menu',
    outerMargin: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
    sheetBuilder: (ctx, onDragProgress) => _VyraIosMenuSheetContent(
      isDark: resolvedDark,
      tintColor: tintColor,
      header: header,
      quickActions: quickActions,
      items: items,
      destructiveItems: destructiveItems,
      showCancelButton: showCancelButton,
      onDragProgress: onDragProgress,
    ),
  );
}

/// Opens a custom body inside the exact same floating translucent frosted Apple
/// iOS 17/18 menu sheet container (used for inline `Add to playlist`, etc.).
Future<T?> showVyraIosCustomMenuSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool? forceDark,
  Color? tintColor,
}) {
  HapticFeedback.selectionClick();
  final resolvedDark =
      forceDark ?? (Theme.of(context).brightness == Brightness.dark);
  final bottomInset = MediaQuery.paddingOf(context).bottom;

  return showVyraFrostedModalSheet<T>(
    context: context,
    isDark: resolvedDark,
    barrierLabel: 'Dismiss menu',
    outerMargin: EdgeInsets.fromLTRB(10, 0, 10, bottomInset + 10),
    sheetBuilder: (ctx, onDragProgress) => VyraDraggableGlassSheet(
      cardKey: const ValueKey('vyra_ios_menu_sheet'),
      isDark: resolvedDark,
      tintColor: tintColor,
      onDragProgress: onDragProgress,
      body: builder(ctx),
    ),
  );
}

/// Reusable true translucent frosted glass card surface (`sigma: 20`).
/// Rendered at full `opacity: 1.0` inside `SlideTransition` for instant Frame-1 blur.
class VyraIosFrostedMenuCard extends StatelessWidget {
  const VyraIosFrostedMenuCard({
    super.key,
    required this.isDark,
    this.tintColor,
    this.cardKey,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    required this.child,
  });

  final bool isDark;
  final Color? tintColor;
  final Key? cardKey;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final baseTop =
        isDark ? const Color(0x78141418) : const Color(0x88FFFFFF);
    final baseBottom =
        isDark ? const Color(0x5A0E0E12) : const Color(0x6CFFFFFF);
    final startFill = tintColor != null
        ? Color.lerp(baseTop, tintColor!.withValues(alpha: baseTop.a), 0.16)!
        : baseTop;
    final endFill = tintColor != null
        ? Color.lerp(
            baseBottom,
            tintColor!.withValues(alpha: baseBottom.a),
            0.12,
          )!
        : baseBottom;
    final rimColor =
        isDark ? const Color(0x38FFFFFF) : const Color(0xB8FFFFFF);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.10),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        key: cardKey ?? const ValueKey('vyra_ios_menu_sheet'),
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: kVyraGlassSheetBlurSigma,
            sigmaY: kVyraGlassSheetBlurSigma,
            tileMode: TileMode.clamp,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [startFill, endFill],
              ),
              border: Border.all(color: rimColor, width: 0.85),
            ),
            child: Material(
              type: MaterialType.transparency,
              elevation: 0,
              child: DefaultTextStyle.merge(
                style: const TextStyle(decoration: TextDecoration.none),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VyraIosMenuSheetContent extends StatelessWidget {
  const _VyraIosMenuSheetContent({
    required this.isDark,
    this.tintColor,
    this.header,
    required this.quickActions,
    required this.items,
    required this.destructiveItems,
    required this.showCancelButton,
    required this.onDragProgress,
  });

  final bool isDark;
  final Color? tintColor;
  final VyraIosMenuHeader? header;
  final List<VyraIosQuickAction> quickActions;
  final List<VyraIosMenuItem> items;
  final List<VyraIosMenuItem> destructiveItems;
  final bool showCancelButton;
  final ValueChanged<double> onDragProgress;

  @override
  Widget build(BuildContext context) {
    final primaryInk =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final secondaryInk =
        isDark ? const Color(0xB8FFFFFF) : const Color(0x99000000);
    final divider =
        isDark ? const Color(0x24FFFFFF) : const Color(0x1F000000);
    final groupGap =
        isDark ? const Color(0x1F000000) : const Color(0x12000000);
    final appleRed =
        isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final pressedColor =
        isDark ? const Color(0x24FFFFFF) : const Color(0x18000000);
    final tileBg =
        isDark ? const Color(0x22FFFFFF) : const Color(0x52FFFFFF);
    final tileRim =
        isDark ? const Color(0x24FFFFFF) : const Color(0x88FFFFFF);

    final hasMainContent =
        header != null || quickActions.isNotEmpty || items.isNotEmpty;

    final headerWidget = header == null
        ? const SizedBox(height: 6)
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                child: Row(
                  children: [
                    _HeaderThumb(
                      header: header!,
                      isDark: isDark,
                      tileBg: tileBg,
                      secondaryInk: secondaryInk,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            header!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: primaryInk,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.25,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          if (header!.subtitle != null &&
                              header!.subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              header!.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: secondaryInk,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tileBg,
                          border: Border.all(color: tileRim, width: 0.5),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: secondaryInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (quickActions.isNotEmpty || items.isNotEmpty)
                Container(height: 0.5, color: divider),
            ],
          );

    final bodyWidget = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact 3-button Horizontal Translucent Quick-Action Pill Row
        if (quickActions.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                for (var i = 0; i < quickActions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _QuickActionTile(
                      action: quickActions[i],
                      isDark: isDark,
                      bg: quickActions[i].active
                          ? appleRed.withValues(alpha: isDark ? 0.28 : 0.18)
                          : tileBg,
                      rim: quickActions[i].active
                          ? appleRed.withValues(alpha: 0.36)
                          : tileRim,
                      fg: quickActions[i].active ? appleRed : primaryInk,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop();
                        quickActions[i].onTap();
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (items.isNotEmpty) Container(height: 0.5, color: divider),
        ],

        // Grouped Secondary Compact Action Rows
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Container(height: 0.5, color: divider),
            ),
          _IosMenuRow(
            item: items[i],
            primaryInk: primaryInk,
            secondaryInk: secondaryInk,
            appleRed: appleRed,
            pressedColor: pressedColor,
          ),
        ],

        // Isolated Destructive Group (e.g., Delete)
        if (destructiveItems.isNotEmpty) ...[
          if (hasMainContent)
            Container(
              key: const ValueKey('vyra_ios_menu_destructive_gap'),
              height: 7,
              color: groupGap,
            ),
          for (var i = 0; i < destructiveItems.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Container(height: 0.5, color: divider),
              ),
            _IosMenuRow(
              item: destructiveItems[i],
              primaryInk: primaryInk,
              secondaryInk: secondaryInk,
              appleRed: appleRed,
              pressedColor: pressedColor,
            ),
          ],
        ],
        const SizedBox(height: 6),
      ],
    );

    return VyraDraggableGlassSheet(
      cardKey: const ValueKey('vyra_ios_menu_sheet'),
      isDark: isDark,
      tintColor: tintColor,
      header: headerWidget,
      body: bodyWidget,
      onDragProgress: onDragProgress,
      footer: !showCancelButton
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: VyraIosFrostedMenuCard(
                cardKey: const ValueKey('vyra_ios_menu_cancel_card'),
                isDark: isDark,
                tintColor: tintColor,
                child: InkWell(
                  splashColor: Colors.transparent,
                  highlightColor: pressedColor,
                  onTap: () => Navigator.of(context).pop(),
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: appleRed,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _HeaderThumb extends StatelessWidget {
  const _HeaderThumb({
    required this.header,
    required this.isDark,
    required this.tileBg,
    required this.secondaryInk,
  });

  final VyraIosMenuHeader header;
  final bool isDark;
  final Color tileBg;
  final Color secondaryInk;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(header.circularArtwork ? 21 : 8);
    if (header.song != null) {
      return VyraArtworkImage.fromSong(
        header.song!,
        sizePx: 140,
        width: 42,
        height: 42,
        borderRadius: radius,
        fit: BoxFit.cover,
        alignment: Alignment.center,
      );
    }
    if (header.artworkPath != null && header.artworkPath!.isNotEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.file(
          File(header.artworkPath!),
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (_, _, _) => Container(
            width: 42,
            height: 42,
            color: tileBg,
            child: Center(
              child: Icon(
                header.leadingIcon ?? Icons.music_note_rounded,
                size: 20,
                color: secondaryInk,
              ),
            ),
          ),
        ),
      );
    }
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: radius,
      ),
      child: Center(
        child: Icon(
          header.leadingIcon ?? Icons.music_note_rounded,
          size: 20,
          color: secondaryInk,
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.action,
    required this.isDark,
    required this.bg,
    required this.rim,
    required this.fg,
    required this.onTap,
  });

  final VyraIosQuickAction action;
  final bool isDark;
  final Color bg;
  final Color rim;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: rim, width: 0.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          splashColor: Colors.transparent,
          highlightColor: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.black.withValues(alpha: 0.08),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(action.icon, size: 20, color: fg),
                const SizedBox(height: 4),
                Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IosMenuRow extends StatelessWidget {
  const _IosMenuRow({
    required this.item,
    required this.primaryInk,
    required this.secondaryInk,
    required this.appleRed,
    required this.pressedColor,
  });

  final VyraIosMenuItem item;
  final Color primaryInk;
  final Color secondaryInk;
  final Color appleRed;
  final Color pressedColor;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = !item.enabled
        ? secondaryInk.withValues(alpha: 0.45)
        : (item.isDestructive
            ? appleRed
            : (item.isSelected ? appleRed : primaryInk));
    final iconColor = !item.enabled
        ? secondaryInk.withValues(alpha: 0.45)
        : (item.isDestructive || item.isSelected ? appleRed : secondaryInk);

    return InkWell(
      splashColor: Colors.transparent,
      highlightColor: pressedColor,
      onTap: !item.enabled
          ? null
          : () {
              HapticFeedback.selectionClick();
              if (item.popBeforeTap) {
                Navigator.of(context).pop();
              }
              item.onTap();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 45),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: effectiveColor,
                        fontSize: 15,
                        fontWeight: item.isDestructive || item.isSelected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        letterSpacing: -0.2,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    if (item.subtitle != null && item.subtitle!.isNotEmpty)
                      Text(
                        item.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: secondaryInk,
                          fontSize: 12,
                          decoration: TextDecoration.none,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (item.trailingWidget != null)
                item.trailingWidget!
              else
                Icon(
                  item.isSelected ? Icons.check_rounded : item.icon,
                  size: 19,
                  color: iconColor,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
