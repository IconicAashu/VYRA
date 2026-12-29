import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/vyra_theme.dart';
import 'vyra_artwork_image.dart';

/// Circular artist avatar with exact VYRA missing-photo neutral circle
/// (`#E9E9ED` light / `#202026` dark) and slender outlined person silhouette.
class VyraArtistAvatar extends ConsumerWidget {
  const VyraArtistAvatar({
    super.key,
    required this.size,
    this.albumId = '',
    this.contentUri = '',
    this.filePath = '',
    this.showBorder = true,
  });

  final double size;
  final String albumId;
  final String contentUri;
  final String filePath;
  final bool showBorder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = VyraTheme.of(context);
    final req = ArtworkRequest(
      albumId: albumId,
      sizePx: size >= 120 ? 380 : 160,
      contentUri: contentUri,
      filePath: filePath,
    );
    final pathAsync = ref.watch(vyraArtworkSizedProvider(req));

    final placeholder = ColoredBox(
      color: tokens.artistPlaceholderBg,
      child: Center(
        child: Icon(
          Icons.person_outline_rounded,
          color: tokens.artistPlaceholderIcon,
          size: (size * 0.48).clamp(18.0, 56.0),
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(
                color: tokens.isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.10),
                width: 0.8,
              )
            : null,
      ),
      child: ClipOval(
        child: pathAsync.when(
          data: (path) {
            if (path == null || path.isEmpty) return placeholder;
            return Stack(
              fit: StackFit.expand,
              children: [
                placeholder,
                Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ],
            );
          },
          loading: () => placeholder,
          error: (_, _) => placeholder,
        ),
      ),
    );
  }
}
