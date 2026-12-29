import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class VyraToastState {
  const VyraToastState({this.message, this.token = 0});

  final String? message;
  final int token;
}

class VyraToastNotifier extends Notifier<VyraToastState> {
  Timer? _timer;

  @override
  VyraToastState build() {
    ref.onDispose(() => _timer?.cancel());
    return const VyraToastState();
  }

  void show(
    String message, {
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    _timer?.cancel();
    final nextToken = state.token + 1;
    state = VyraToastState(message: message, token: nextToken);
    _timer = Timer(duration, () {
      if (state.token == nextToken) {
        state = VyraToastState(message: null, token: nextToken);
      }
    });
  }
}

final vyraToastProvider =
    NotifierProvider<VyraToastNotifier, VyraToastState>(VyraToastNotifier.new);

/// Crisp floating white (`#FFFFFF` light) / dark (`#222228` dark) pill toast
/// positioned cleanly above the Floating Mini-Player (`radius: 24`, soft shadow,
/// `padding: 18×11`, `13.5px` SemiBold).
class VyraPillToastHost extends ConsumerWidget {
  const VyraPillToastHost({super.key, required this.bottomOffset});

  final double bottomOffset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toast = ref.watch(vyraToastProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visible = toast.message != null && toast.message!.isNotEmpty;

    return Positioned(
      left: 24,
      right: 24,
      bottom: bottomOffset,
      child: IgnorePointer(
        child: Center(
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(0, 0.35),
            duration: const Duration(milliseconds: 240),
            curve: visible ? Curves.easeOutCubic : Curves.easeIn,
            child: AnimatedOpacity(
              opacity: visible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 190),
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF222228) : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.black.withValues(alpha: 0.06),
                      width: 0.75,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.44 : 0.16),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Text(
                    toast.message ?? '',
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF141418),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
