/// Lightweight local script and Latin-language detector for lyrics translation.
///
/// Combines Unicode script detection (Japanese Kana/Kanji, Korean Hangul, Chinese
/// Hanzi, Cyrillic, Arabic, Greek, Hebrew, Devanagari, Thai) with weighted
/// diacritic + stopword scoring across Latin languages (`en`, `tr`, `es`, `de`,
/// `pt`, `fr`, `it`, `pl`, `vi`, `ro`, `nl`, `sv`).
///
/// Ownership: `lib/core/lyrics/`. Pure Dart; never imports Flutter UI libraries.
library;

abstract final class LyricsLanguageDetector {
  static final RegExp _wordTokenRe = RegExp(
    r"[\p{L}]+(?:['’][\p{L}]+)?",
    unicode: true,
  );
  static final RegExp _hasWordCharRe = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// Normalizes BCP-47 / ISO-639 codes to lowercase base codes (e.g. `zh-CN` -> `zh`,
  /// `pt-BR` -> `pt`, `iw` -> `he`).
  static String? normalizeCode(String? raw) {
    final trimmed = raw?.trim().toLowerCase() ?? '';
    if (trimmed.isEmpty || trimmed == 'auto') return null;
    final base = trimmed.split(RegExp(r'[-_]')).first;
    return switch (base) {
      'iw' => 'he',
      'in' => 'id',
      'jw' => 'jv',
      'tl' => 'fil',
      _ => base,
    };
  }

  /// Returns `true` when [line] contains meaningful lyric characters rather than
  /// blank space or instrumental markers like `• • •`, `...`, or `♪`.
  static bool isTranslatableLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return false;
    return _hasWordCharRe.hasMatch(trimmed);
  }

  /// Compares normalized source and target language codes.
  static bool isDifferentLanguage({
    required String? detectedLang,
    required String targetLocale,
  }) {
    final src = normalizeCode(detectedLang);
    final dst = normalizeCode(targetLocale);
    if (src == null || dst == null) return false;
    return src != dst;
  }

  /// Detects the dominant language code of [lines], or `null` if the lines have
  /// no meaningful linguistic signal (e.g. instrumental-only or vocalizations).
  static String? detect(Iterable<String> lines) {
    final buffer = StringBuffer();
    for (final raw in lines) {
      final cleaned = raw.trim();
      if (!isTranslatableLine(cleaned)) continue;
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(cleaned);
      if (buffer.length >= 4000) break;
    }

    final text = buffer.toString();
    if (text.isEmpty) return null;

    var kana = 0;
    var hangul = 0;
    var cjk = 0;
    var cyrillic = 0;
    var ukrainianSpecific = 0;
    var greek = 0;
    var arabic = 0;
    var hebrew = 0;
    var devanagari = 0;
    var thai = 0;
    var latin = 0;

    for (final rune in text.runes) {
      if ((rune >= 0x3040 && rune <= 0x309F) ||
          (rune >= 0x30A0 && rune <= 0x30FF) ||
          (rune >= 0x31F0 && rune <= 0x31FF)) {
        kana++;
      } else if ((rune >= 0xAC00 && rune <= 0xD7AF) ||
          (rune >= 0x1100 && rune <= 0x11FF) ||
          (rune >= 0x3130 && rune <= 0x318F)) {
        hangul++;
      } else if ((rune >= 0x4E00 && rune <= 0x9FFF) ||
          (rune >= 0x3400 && rune <= 0x4DBF)) {
        cjk++;
      } else if (rune >= 0x0400 && rune <= 0x04FF) {
        cyrillic++;
        if (rune == 0x0404 ||
            rune == 0x0454 || // Є є
            rune == 0x0406 ||
            rune == 0x0456 || // І і
            rune == 0x0407 ||
            rune == 0x0457 || // Ї ї
            rune == 0x0490 ||
            rune == 0x0491) {
          // Ґ ґ
          ukrainianSpecific++;
        }
      } else if (rune >= 0x0370 && rune <= 0x03FF) {
        greek++;
      } else if (rune >= 0x0600 && rune <= 0x06FF) {
        arabic++;
      } else if (rune >= 0x0590 && rune <= 0x05FF) {
        hebrew++;
      } else if (rune >= 0x0900 && rune <= 0x097F) {
        devanagari++;
      } else if (rune >= 0x0E00 && rune <= 0x0E7F) {
        thai++;
      } else if ((rune >= 0x0041 && rune <= 0x005A) ||
          (rune >= 0x0061 && rune <= 0x007A) ||
          (rune >= 0x00C0 && rune <= 0x024F) ||
          (rune >= 0x1E00 && rune <= 0x1EFF)) {
        latin++;
      }
    }

    final totalLetters =
        kana +
        hangul +
        cjk +
        cyrillic +
        greek +
        arabic +
        hebrew +
        devanagari +
        thai +
        latin;
    if (totalLetters == 0) return null;

    // 1. Non-Latin scripts: decisive even when mixed with English chorus hooks.
    if (kana >= 3 || (kana > 0 && (kana + cjk) / totalLetters >= 0.12)) {
      return 'ja';
    }
    if (hangul >= 3 || (hangul > 0 && hangul / totalLetters >= 0.12)) {
      return 'ko';
    }
    if (cjk >= 4 && kana == 0 && hangul == 0) {
      return 'zh';
    }
    if (cyrillic >= 4 || (cyrillic > 0 && cyrillic / totalLetters >= 0.20)) {
      return ukrainianSpecific >= 2 ? 'uk' : 'ru';
    }
    if (arabic >= 4 || (arabic > 0 && arabic / totalLetters >= 0.20)) {
      return 'ar';
    }
    if (greek >= 4 || (greek > 0 && greek / totalLetters >= 0.20)) {
      return 'el';
    }
    if (hebrew >= 4 || (hebrew > 0 && hebrew / totalLetters >= 0.20)) {
      return 'he';
    }
    if (devanagari >= 4 ||
        (devanagari > 0 && devanagari / totalLetters >= 0.20)) {
      return 'hi';
    }
    if (thai >= 4 || (thai > 0 && thai / totalLetters >= 0.20)) {
      return 'th';
    }

    if (latin < 3) return null;

    // 2. Latin-script language identification via diacritics + stopword lexicon.
    return _detectLatinLanguage(text);
  }

  static String? _detectLatinLanguage(String text) {
    final scores = <String, double>{
      'en': 0,
      'tr': 0,
      'es': 0,
      'de': 0,
      'pt': 0,
      'fr': 0,
      'it': 0,
      'pl': 0,
      'vi': 0,
      'ro': 0,
      'nl': 0,
      'sv': 0,
    };

    // High-signal diacritics.
    for (final rune in text.runes) {
      switch (rune) {
        // Turkish-distinctive letters: ğ Ğ ş Ş ı İ
        case 0x011F || 0x011E || 0x015F || 0x015E || 0x0131 || 0x0130:
          scores['tr'] = scores['tr']! + 4.0;
        // German ß
        case 0x00DF:
          scores['de'] = scores['de']! + 5.0;
        // Spanish ñ Ñ ¿ ¡
        case 0x00F1 || 0x00D1 || 0x00BF || 0x00A1:
          scores['es'] = scores['es']! + 4.5;
        // Portuguese ã Ã õ Õ
        case 0x00E3 || 0x00C3 || 0x00F5 || 0x00D5:
          scores['pt'] = scores['pt']! + 4.5;
        // French œ Œ
        case 0x0153 || 0x0152:
          scores['fr'] = scores['fr']! + 4.5;
        // Shared umlauts
        case 0x00E4 || 0x00C4:
          scores['de'] = scores['de']! + 1.8;
          scores['sv'] = scores['sv']! + 1.4;
        case 0x00F6 || 0x00D6:
          scores['de'] = scores['de']! + 1.2;
          scores['tr'] = scores['tr']! + 1.2;
          scores['sv'] = scores['sv']! + 1.0;
        case 0x00FC || 0x00DC:
          scores['de'] = scores['de']! + 1.2;
          scores['tr'] = scores['tr']! + 1.2;
        // Shared ç Ç
        case 0x00E7 || 0x00C7:
          scores['tr'] = scores['tr']! + 1.0;
          scores['pt'] = scores['pt']! + 1.0;
          scores['fr'] = scores['fr']! + 1.0;
        // French / Italian / Portuguese / Spanish accents
        case 0x00E8 || 0x00C8 || 0x00E0 || 0x00C0 || 0x00F9 || 0x00D9:
          scores['fr'] = scores['fr']! + 1.3;
          scores['it'] = scores['it']! + 1.0;
        case 0x00EA || 0x00CA || 0x00F4 || 0x00D4:
          scores['fr'] = scores['fr']! + 1.1;
          scores['pt'] = scores['pt']! + 1.1;
        case 0x00E9 || 0x00C9:
          scores['fr'] = scores['fr']! + 0.8;
          scores['es'] = scores['es']! + 0.7;
          scores['pt'] = scores['pt']! + 0.7;
        case 0x00E1 || 0x00C1 || 0x00ED || 0x00CD || 0x00F3 || 0x00D3:
          scores['es'] = scores['es']! + 0.9;
          scores['pt'] = scores['pt']! + 0.8;
        // Polish-distinctive letters: ł Ł ą Ą ę Ę ś Ś ź Ź ż Ż ć Ć ń Ń
        case 0x0142 ||
            0x0141 ||
            0x0105 ||
            0x0104 ||
            0x0119 ||
            0x0118 ||
            0x015B ||
            0x015A ||
            0x017A ||
            0x0179 ||
            0x017C ||
            0x017B ||
            0x0107 ||
            0x0106 ||
            0x0144 ||
            0x0143:
          scores['pl'] = scores['pl']! + 3.5;
        // Romanian ș Ș ț Ț
        case 0x0219 || 0x0218 || 0x021B || 0x021A:
          scores['ro'] = scores['ro']! + 4.0;
        // Swedish å Å
        case 0x00E5 || 0x00C5:
          scores['sv'] = scores['sv']! + 4.0;
        // Vietnamese đ Đ ơ Ơ ư Ư and extended Vietnamese vowels
        case 0x0111 || 0x0110 || 0x01A1 || 0x01A0 || 0x01B0 || 0x01AF:
          scores['vi'] = scores['vi']! + 4.5;
        default:
          if (rune >= 0x1EA0 && rune <= 0x1EF9) {
            scores['vi'] = scores['vi']! + 4.0;
          }
      }
    }

    final words = <String>[];
    for (final match in _wordTokenRe.allMatches(text)) {
      final token = _lowercaseUnicode(match.group(0)!);
      if (token.isNotEmpty) words.add(token);
    }
    if (words.isEmpty) return null;

    var matchedAny = 0;
    for (final word in words) {
      var matchedThis = false;
      for (final entry in _stopwordLexicons.entries) {
        if (entry.value.contains(word)) {
          scores[entry.key] = scores[entry.key]! + 2.0;
          matchedThis = true;
        }
      }
      if (matchedThis) matchedAny++;
    }

    String? bestLang;
    var bestScore = 0.0;
    var secondScore = 0.0;
    for (final entry in scores.entries) {
      if (entry.value > bestScore) {
        secondScore = bestScore;
        bestScore = entry.value;
        bestLang = entry.key;
      } else if (entry.value > secondScore) {
        secondScore = entry.value;
      }
    }

    if (bestLang != null && bestScore >= 2.0) {
      // Avoid misclassifying pure vocalizations with weak tie scores.
      if (bestScore >= 3.5 || bestScore > secondScore) {
        return bestLang;
      }
      return bestLang;
    }

    // Long Latin lyrics that match none of the known languages (e.g. Indonesian,
    // Finnish, Latin, Swahili): mark as undetermined foreign language so the
    // translate control remains available.
    if (words.length >= 6 && matchedAny == 0) {
      return 'und';
    }

    return null;
  }

  /// Turkish-safe lowercase (`İ` -> `i`, `I` -> `i`) for token comparison while
  /// preserving `ı`.
  static String _lowercaseUnicode(String raw) {
    return raw
        .replaceAll('İ', 'i')
        .replaceAll('\u0307', '')
        .replaceAll('’', "'")
        .toLowerCase();
  }

  static const Map<String, Set<String>> _stopwordLexicons = {
    'en': {
      'the',
      'and',
      'you',
      'your',
      'that',
      'this',
      'with',
      'for',
      'from',
      'have',
      'has',
      'had',
      'they',
      'them',
      'their',
      'what',
      'when',
      'where',
      'why',
      'who',
      'will',
      'would',
      'could',
      'should',
      'just',
      'know',
      'like',
      'love',
      'never',
      'always',
      'night',
      'heart',
      'baby',
      'yeah',
      'she',
      'her',
      'his',
      'our',
      'out',
      'down',
      'into',
      'over',
      'through',
      'under',
      'about',
      'before',
      'after',
      'again',
      'still',
      'feel',
      'feeling',
      'want',
      'need',
      'make',
      'take',
      'give',
      'come',
      'back',
      'away',
      'here',
      'there',
      'nothing',
      'everything',
      'something',
      'someone',
      'because',
      'been',
      'were',
      'was',
      'are',
      'not',
      'but',
      'all',
      'can',
      'my',
      'we',
      'it',
      'of',
      'to',
      "i'm",
      "it's",
      "don't",
      "can't",
      "won't",
      "you're",
      "we're",
      "that's",
      "i'll",
      "i've",
      "ain't",
      'wanna',
      'gonna',
    },
    'tr': {
      'bir',
      've',
      'bu',
      'da',
      'de',
      'için',
      'ile',
      'ben',
      'sen',
      'biz',
      'siz',
      'ama',
      'gibi',
      'daha',
      'çok',
      'her',
      'var',
      'yok',
      'değil',
      'ne',
      'nasıl',
      'neden',
      'niye',
      'beni',
      'seni',
      'bana',
      'sana',
      'benim',
      'senin',
      'bizim',
      'olan',
      'kadar',
      'sonra',
      'önce',
      'şimdi',
      'zaman',
      'gece',
      'gün',
      'kalbim',
      'kalp',
      'aşk',
      'hayat',
      'gözlerin',
      'gözlerim',
      'yol',
      'hep',
      'hiç',
      'artık',
      'belki',
      'sadece',
      'bile',
      'mi',
      'mı',
      'mu',
      'mü',
      'gel',
      'git',
      'kal',
      'olur',
      'olmaz',
      'biliyorum',
      'istiyorum',
      'seviyorum',
      'söyle',
      'bak',
      'yalnız',
      'dünya',
      'içinde',
      'üstünde',
      'sensiz',
      'bensiz',
      'yine',
      'kimse',
      'hiçbir',
    },
    'es': {
      'que',
      'los',
      'las',
      'una',
      'por',
      'con',
      'para',
      'como',
      'pero',
      'más',
      'sin',
      'todo',
      'toda',
      'esta',
      'este',
      'estoy',
      'eres',
      'soy',
      'quiero',
      'puedo',
      'tengo',
      'cuando',
      'donde',
      'porque',
      'siempre',
      'nunca',
      'amor',
      'vida',
      'noche',
      'corazón',
      'nada',
      'solo',
      'sólo',
      'hasta',
      'ahora',
      'aquí',
      'bien',
      'voy',
      'dime',
      'mis',
      'tus',
      'sus',
      'nos',
      'yo',
      'tú',
      'él',
      'ella',
      'ellos',
      'ellas',
      'mí',
      'ti',
      'contigo',
      'conmigo',
      'muy',
      'también',
      'aunque',
      'mientras',
      'desde',
      'entre',
      'sobre',
      'hacia',
      'quien',
      'algo',
      'alguien',
      'siento',
    },
    'de': {
      'der',
      'die',
      'das',
      'und',
      'ich',
      'du',
      'wir',
      'ihr',
      'sie',
      'nicht',
      'ein',
      'eine',
      'einen',
      'einem',
      'einer',
      'mit',
      'auf',
      'für',
      'ist',
      'sind',
      'war',
      'bin',
      'bist',
      'hast',
      'haben',
      'kann',
      'will',
      'mein',
      'meine',
      'dein',
      'deine',
      'sein',
      'mich',
      'dich',
      'sich',
      'mir',
      'dir',
      'uns',
      'euch',
      'aber',
      'oder',
      'wenn',
      'weil',
      'noch',
      'schon',
      'nur',
      'hier',
      'doch',
      'immer',
      'nie',
      'herz',
      'nacht',
      'liebe',
      'welt',
      'zeit',
      'wie',
      'was',
      'wer',
      'wo',
      'auch',
      'aus',
      'von',
      'zu',
      'bei',
      'nach',
      'über',
      'unter',
      'durch',
      'kein',
      'keine',
      'alles',
      'nichts',
      'wieder',
      'bleib',
      'geh',
    },
    'pt': {
      'não',
      'nao',
      'das',
      'dos',
      'uma',
      'para',
      'pra',
      'com',
      'por',
      'como',
      'mas',
      'mais',
      'você',
      'voce',
      'eu',
      'ele',
      'ela',
      'nós',
      'eles',
      'elas',
      'meu',
      'minha',
      'meus',
      'minhas',
      'seu',
      'sua',
      'teu',
      'tua',
      'sem',
      'tudo',
      'isso',
      'aqui',
      'agora',
      'sempre',
      'nunca',
      'amor',
      'vida',
      'noite',
      'coração',
      'quero',
      'posso',
      'tenho',
      'sou',
      'estou',
      'está',
      'foi',
      'vai',
      'vem',
      'quando',
      'onde',
      'porque',
      'assim',
      'então',
      'muito',
      'bem',
      'só',
      'até',
      'pelo',
      'pela',
      'também',
      'ainda',
      'olhos',
      'ninguém',
      'alguém',
      'comigo',
      'contigo',
      'saudade',
    },
    'fr': {
      'les',
      'des',
      'du',
      'et',
      'une',
      'je',
      'tu',
      'il',
      'elle',
      'nous',
      'vous',
      'ils',
      'elles',
      'que',
      'qui',
      'dans',
      'pour',
      'avec',
      'sur',
      'pas',
      'plus',
      'mais',
      'ou',
      'où',
      'comme',
      'tout',
      'tous',
      'toute',
      'mon',
      'ma',
      'mes',
      'ton',
      'ta',
      'tes',
      'son',
      'sa',
      'ses',
      'ce',
      'cette',
      'ces',
      'moi',
      'toi',
      'lui',
      'est',
      'suis',
      'sont',
      'être',
      'avoir',
      'fait',
      'faire',
      'bien',
      'rien',
      'jamais',
      'toujours',
      'cœur',
      'coeur',
      'nuit',
      'amour',
      'vie',
      'sans',
      'sous',
      'quand',
      'chez',
      'ici',
      'encore',
      "j'ai",
      "c'est",
      "n'est",
      "qu'on",
      "l'amour",
      "d'un",
      "d'une",
      "m'a",
      "t'aime",
      "j'suis",
      'très',
      'aussi',
    },
    'it': {
      'che',
      'gli',
      'una',
      'non',
      'per',
      'con',
      'sono',
      'sei',
      'siamo',
      'mio',
      'mia',
      'miei',
      'tuo',
      'tua',
      'suo',
      'sua',
      'questo',
      'questa',
      'come',
      'quando',
      'dove',
      'perché',
      'sempre',
      'mai',
      'cuore',
      'notte',
      'amore',
      'vita',
      'tutto',
      'tutti',
      'anche',
      'ancora',
      'senza',
      'sopra',
      'sotto',
      'ora',
      'qui',
      'voglio',
      'posso',
      'nel',
      'nella',
      'della',
      'dello',
      'degli',
      'delle',
      'più',
      'così',
      'niente',
      'nulla',
      'occhi',
    },
    'pl': {
      'nie',
      'się',
      'jest',
      'jak',
      'tak',
      'czy',
      'już',
      'tylko',
      'wszystko',
      'teraz',
      'zawsze',
      'nigdy',
      'mnie',
      'ciebie',
      'tobie',
      'serce',
      'noc',
      'miłość',
      'gdzie',
      'kiedy',
      'moje',
      'twoje',
    },
    'vi': {
      'không',
      'anh',
      'em',
      'của',
      'và',
      'là',
      'có',
      'trong',
      'cho',
      'một',
      'người',
      'yêu',
      'tôi',
      'vẫn',
      'như',
      'khi',
      'này',
      'đã',
      'sẽ',
      'với',
    },
    'ro': {
      'și',
      'nu',
      'să',
      'în',
      'cu',
      'pe',
      'de',
      'la',
      'pentru',
      'că',
      'sunt',
      'ești',
      'este',
      'meu',
      'mea',
      'tău',
      'inima',
      'noapte',
      'mereu',
      'niciodată',
    },
    'nl': {
      'het',
      'een',
      'van',
      'niet',
      'maar',
      'voor',
      'met',
      'zijn',
      'naar',
      'ook',
      'nog',
      'alles',
      'niets',
      'altijd',
      'nooit',
      'jij',
      'jou',
      'mij',
      'mijn',
      'jouw',
      'waar',
      'wanneer',
    },
    'sv': {
      'och',
      'att',
      'det',
      'som',
      'för',
      'med',
      'inte',
      'jag',
      'dig',
      'mig',
      'min',
      'din',
      'vår',
      'alltid',
      'aldrig',
      'här',
      'där',
      'när',
      'varför',
      'hjärta',
      'natt',
      'kärlek',
    },
  };
}
