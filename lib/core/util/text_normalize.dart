/// Locale-friendly case, Turkish-character, and Latin diacritic folding for
/// search and entity matching.
///
/// Ownership: `lib/core/util/`. Pure Dart; never imports Flutter UI libraries.
library;

const Map<int, String> _diacriticFoldMap = <int, String>{
  // Turkish dotted / dotless I & letters
  0x0130: 'i', // İ
  0x0131: 'i', // ı
  0x015E: 's', // Ş
  0x015F: 's', // ş
  0x011E: 'g', // Ğ
  0x011F: 'g', // ğ
  0x00C7: 'c', // Ç
  0x00E7: 'c', // ç
  0x00D6: 'o', // Ö
  0x00F6: 'o', // ö
  0x00DC: 'u', // Ü
  0x00FC: 'u', // ü
  // Common Latin diacritics
  0x00C0: 'a', // À
  0x00C1: 'a', // Á
  0x00C2: 'a', // Â
  0x00C3: 'a', // Ã
  0x00C4: 'a', // Ä
  0x00C5: 'a', // Å
  0x00E0: 'a', // à
  0x00E1: 'a', // á
  0x00E2: 'a', // â
  0x00E3: 'a', // ã
  0x00E4: 'a', // ä
  0x00E5: 'a', // å
  0x00C8: 'e', // È
  0x00C9: 'e', // É
  0x00CA: 'e', // Ê
  0x00CB: 'e', // Ë
  0x00E8: 'e', // è
  0x00E9: 'e', // é
  0x00EA: 'e', // ê
  0x00EB: 'e', // ë
  0x00CC: 'i', // Ì
  0x00CD: 'i', // Í
  0x00CE: 'i', // Î
  0x00CF: 'i', // Ï
  0x00EC: 'i', // ì
  0x00ED: 'i', // í
  0x00EE: 'i', // î
  0x00EF: 'i', // ï
  0x00D1: 'n', // Ñ
  0x00F1: 'n', // ñ
  0x00D2: 'o', // Ò
  0x00D3: 'o', // Ó
  0x00D4: 'o', // Ô
  0x00D5: 'o', // Õ
  0x00D8: 'o', // Ø
  0x00F2: 'o', // ò
  0x00F3: 'o', // ó
  0x00F4: 'o', // ô
  0x00F5: 'o', // õ
  0x00F8: 'o', // ø
  0x00D9: 'u', // Ù
  0x00DA: 'u', // Ú
  0x00DB: 'u', // Û
  0x00F9: 'u', // ù
  0x00FA: 'u', // ú
  0x00FB: 'u', // û
  0x00DD: 'y', // Ý
  0x00FD: 'y', // ý
  0x00FF: 'y', // ÿ
  0x00DF: 'ss', // ß
  0x0152: 'oe', // Œ
  0x0153: 'oe', // œ
  0x00C6: 'ae', // Æ
  0x00E6: 'ae', // æ
  0x0401: 'е', // Ё -> е
  0x0451: 'е', // ё -> е
};

/// Folds [input] into a lowercase, Turkish-safe, diacritic-insensitive string
/// for fast search matching (e.g., `"İstanbul"` matches `"istanbul"`,
/// `"Şarkı"` matches `"sarki"`, `"Café"` matches `"cafe"`).
String foldSearchText(String input) {
  if (input.isEmpty) return '';
  final buf = StringBuffer();
  for (final rune in input.runes) {
    // Strip Unicode combining diacritical marks (e.g. U+0307 after Turkish İ).
    if (rune >= 0x0300 && rune <= 0x036F) continue;
    final mapped = _diacriticFoldMap[rune];
    if (mapped != null) {
      buf.write(mapped);
    } else if (rune >= 0x41 && rune <= 0x5A) {
      buf.writeCharCode(rune + 32);
    } else {
      buf.write(String.fromCharCode(rune).toLowerCase());
    }
  }
  return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Returns `true` when every whitespace-separated token in [query] occurs in
/// the folded representation of [haystack].
bool matchesFoldedSearch(String haystack, String query) {
  final foldedQuery = foldSearchText(query);
  if (foldedQuery.isEmpty) return true;
  final foldedHaystack = foldSearchText(haystack);
  if (foldedHaystack.isEmpty) return false;
  for (final token in foldedQuery.split(' ')) {
    if (token.isNotEmpty && !foldedHaystack.contains(token)) {
      return false;
    }
  }
  return true;
}
