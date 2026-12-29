import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../theme/vyra_theme.dart';
import 'vyra_artwork_image.dart';
import 'vyra_fading_text.dart';

/// Multi-select "+ Add songs" bottom sheet used by Favorites and Custom Playlists.
Future<List<String>?> showVyraAddSongsSheet({
  required BuildContext context,
  required String title,
  required List<Song> allSongs,
  Set<String> alreadyIncludedIds = const {},
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (ctx) => _AddSongsSheetBody(
      title: title,
      allSongs: allSongs,
      alreadyIncludedIds: alreadyIncludedIds,
    ),
  );
}

class _AddSongsSheetBody extends StatefulWidget {
  const _AddSongsSheetBody({
    required this.title,
    required this.allSongs,
    required this.alreadyIncludedIds,
  });

  final String title;
  final List<Song> allSongs;
  final Set<String> alreadyIncludedIds;

  @override
  State<_AddSongsSheetBody> createState() => _AddSongsSheetBodyState();
}

class _AddSongsSheetBodyState extends State<_AddSongsSheetBody> {
  final Set<String> _selected = {};
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = VyraTheme.of(context);
    final available = widget.allSongs
        .where((s) => !widget.alreadyIncludedIds.contains(s.id))
        .where((s) {
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return s.title.toLowerCase().contains(q) ||
              s.artist.toLowerCase().contains(q) ||
              s.album.toLowerCase().contains(q);
        })
        .toList(growable: false);

    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.78,
        decoration: BoxDecoration(
          color: tokens.isDark ? const Color(0xFF16161B) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.textDisabled.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.accent,
                      foregroundColor: tokens.onAccent,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.pop(
                              context,
                              _selected.toList(growable: false),
                            ),
                    child: Text(
                      _selected.isEmpty ? 'Add' : 'Add (${_selected.length})',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v.trim()),
                style: TextStyle(color: tokens.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Filter songs...',
                  hintStyle: TextStyle(color: tokens.textMuted),
                  prefixIcon:
                      Icon(Icons.search_rounded, color: tokens.textMuted, size: 20),
                  filled: true,
                  fillColor: tokens.softPill,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(50),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: available.isEmpty
                  ? Center(
                      child: Text(
                        'No songs available to add',
                        style: TextStyle(color: tokens.textMuted),
                      ),
                    )
                  : ListView.builder(
                      itemCount: available.length,
                      itemExtent: 60,
                      itemBuilder: (context, index) {
                        final song = available[index];
                        final checked = _selected.contains(song.id);
                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (checked) {
                                _selected.remove(song.id);
                              } else {
                                _selected.add(song.id);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                VyraArtworkImage.fromSong(
                                  song,
                                  sizePx: 160,
                                  width: 44,
                                  height: 44,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      VyraFadingText(
                                        song.title,
                                        fadeColor: tokens.isDark
                                            ? const Color(0xFF16161B)
                                            : Colors.white,
                                        style: TextStyle(
                                          color: tokens.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      VyraFadingText(
                                        song.artist,
                                        fadeColor: tokens.isDark
                                            ? const Color(0xFF16161B)
                                            : Colors.white,
                                        style: TextStyle(
                                          color: tokens.textMuted,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  checked
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: checked
                                      ? tokens.accent
                                      : tokens.textDisabled,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
