import '../../core/platform/vyra_platform_bridge.dart';

/// Offline Romanization helper: uses Android API 29+ ICU `Any-Latin; Latin-ASCII`
/// via [VyraPlatformBridge] with a pure-Dart fallback for Devanagari, Cyrillic,
/// Japanese Kana, Korean Hangul, Arabic, and Greek.
class LyricRomanizer {
  const LyricRomanizer._();

  static bool hasNonLatinScript(String text) {
    if (text.trim().isEmpty) return false;
    for (final rune in text.runes) {
      if ((rune >= 0x0370 && rune <= 0x03FF) || // Greek
          (rune >= 0x0400 && rune <= 0x04FF) || // Cyrillic
          (rune >= 0x0590 && rune <= 0x05FF) || // Hebrew
          (rune >= 0x0600 && rune <= 0x06FF) || // Arabic
          (rune >= 0x0900 && rune <= 0x097F) || // Devanagari
          (rune >= 0x0980 && rune <= 0x09FF) || // Bengali
          (rune >= 0x0E00 && rune <= 0x0E7F) || // Thai
          (rune >= 0x1100 && rune <= 0x11FF) || // Hangul Jamo
          (rune >= 0x3040 && rune <= 0x30FF) || // Kana
          (rune >= 0x3400 && rune <= 0x9FFF) || // CJK
          (rune >= 0xAC00 && rune <= 0xD7A3)) {
        // Hangul
        return true;
      }
    }
    return false;
  }

  static Future<List<String>> romanizeLines(
    List<String> lines,
    VyraPlatformBridge bridge,
  ) async {
    if (lines.isEmpty) return lines;
    final joined = lines.join('\n');
    final nativeOut = await bridge.transliterateToLatin(joined);
    if (nativeOut != null && nativeOut.isNotEmpty) {
      final split = nativeOut.split('\n');
      if (split.length == lines.length) {
        return split;
      }
    }
    return lines.map(transliterateFallback).toList(growable: false);
  }

  static String transliterateFallback(String input) {
    final out = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0xAC00 && rune <= 0xD7A3) {
        final sIndex = rune - 0xAC00;
        final l = sIndex ~/ (21 * 28);
        final v = (sIndex % (21 * 28)) ~/ 28;
        final t = sIndex % 28;
        out
          ..write(_hangulL[l])
          ..write(_hangulV[v])
          ..write(_hangulT[t]);
        continue;
      }
      final ch = String.fromCharCode(rune);
      final lower = ch.toLowerCase();
      final mapped = _devanagari[ch] ??
          _cyrillic[lower] ??
          _kana[ch] ??
          _greek[lower] ??
          _arabic[ch];
      out.write(mapped ?? ch);
    }
    return out.toString();
  }

  static const _hangulL = [
    'g', 'kk', 'n', 'd', 'tt', 'r', 'm', 'b', 'pp', 's', 'ss', '',
    'j', 'jj', 'ch', 'k', 't', 'p', 'h',
  ];
  static const _hangulV = [
    'a', 'ae', 'ya', 'yae', 'eo', 'e', 'yeo', 'ye', 'o', 'wa', 'wae', 'oe',
    'yo', 'u', 'wo', 'we', 'wi', 'yu', 'eu', 'ui', 'i',
  ];
  static const _hangulT = [
    '', 'k', 'k', 'ks', 'n', 'nj', 'nh', 't', 'l', 'lk', 'lm', 'lb', 'ls',
    'lt', 'lp', 'lh', 'm', 'p', 'ps', 't', 't', 'ng', 't', 't', 'k', 't', 'p', 't',
  ];

  static const _cyrillic = {
    'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'yo',
    'ж': 'zh', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
    'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
    'ф': 'f', 'х': 'kh', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'shch',
    'ъ': '', 'ы': 'y', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya',
  };

  static const _greek = {
    'α': 'a', 'β': 'v', 'γ': 'g', 'δ': 'd', 'ε': 'e', 'ζ': 'z', 'η': 'i',
    'θ': 'th', 'ι': 'i', 'κ': 'k', 'λ': 'l', 'μ': 'm', 'ν': 'n', 'ξ': 'x',
    'ο': 'o', 'π': 'p', 'ρ': 'r', 'σ': 's', 'ς': 's', 'τ': 't', 'υ': 'y',
    'φ': 'f', 'χ': 'ch', 'ψ': 'ps', 'ω': 'o',
    'ά': 'a', 'έ': 'e', 'ή': 'i', 'ί': 'i', 'ό': 'o', 'ύ': 'y', 'ώ': 'o',
  };

  static const _devanagari = {
    'अ': 'a', 'आ': 'aa', 'इ': 'i', 'ई': 'ee', 'उ': 'u', 'ऊ': 'oo',
    'ऋ': 'ri', 'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au',
    'ा': 'aa', 'ि': 'i', 'ी': 'ee', 'ु': 'u', 'ू': 'oo', 'ृ': 'ri',
    'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au', 'ं': 'n', 'ँ': 'n', 'ः': 'h', '्': '',
    'क': 'k', 'ख': 'kh', 'ग': 'g', 'घ': 'gh', 'ङ': 'ng',
    'च': 'ch', 'छ': 'chh', 'ज': 'j', 'झ': 'jh', 'ञ': 'ny',
    'ट': 't', 'ठ': 'th', 'ड': 'd', 'ढ': 'dh', 'ण': 'n',
    'त': 't', 'थ': 'th', 'द': 'd', 'ध': 'dh', 'न': 'n',
    'प': 'p', 'फ': 'ph', 'ब': 'b', 'भ': 'bh', 'म': 'm',
    'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v',
    'श': 'sh', 'ष': 'sh', 'स': 's', 'ह': 'h',
    '\u093C': '', '।': '.', '॥': '.',
  };

  static const _arabic = {
    'ا': 'a', 'أ': 'a', 'إ': 'i', 'آ': 'aa', 'ب': 'b', 'ت': 't', 'ث': 'th',
    'ج': 'j', 'ح': 'h', 'خ': 'kh', 'د': 'd', 'ذ': 'dh', 'ر': 'r', 'ز': 'z',
    'س': 's', 'ش': 'sh', 'ص': 's', 'ض': 'd', 'ط': 't', 'ظ': 'z', 'ع': 'a',
    'غ': 'gh', 'ف': 'f', 'ق': 'q', 'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n',
    'ه': 'h', 'و': 'w', 'ي': 'y', 'ى': 'a', 'ة': 'a', 'ء': "'",
  };

  static const _kana = {
    'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
    'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
    'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
    'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
    'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
    'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
    'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
    'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
    'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
    'わ': 'wa', 'を': 'wo', 'ん': 'n',
    'ア': 'a', 'イ': 'i', 'ウ': 'u', 'エ': 'e', 'オ': 'o',
    'カ': 'ka', 'キ': 'ki', 'ク': 'ku', 'ケ': 'ke', 'コ': 'ko',
    'サ': 'sa', 'シ': 'shi', 'ス': 'su', 'セ': 'se', 'ソ': 'so',
    'タ': 'ta', 'チ': 'chi', 'ツ': 'tsu', 'テ': 'te', 'ト': 'to',
    'ナ': 'na', 'ニ': 'ni', 'ヌ': 'nu', 'ネ': 'ne', 'ノ': 'no',
    'ハ': 'ha', 'ヒ': 'hi', 'フ': 'fu', 'ヘ': 'he', 'ホ': 'ho',
    'マ': 'ma', 'ミ': 'mi', 'ム': 'mu', 'メ': 'me', 'モ': 'mo',
    'ヤ': 'ya', 'ユ': 'yu', 'ヨ': 'yo',
    'ラ': 'ra', 'リ': 'ri', 'ル': 'ru', 'レ': 're', 'ロ': 'ro',
    'ワ': 'wa', 'ヲ': 'wo', 'ン': 'n', 'ー': '-',
  };
}
