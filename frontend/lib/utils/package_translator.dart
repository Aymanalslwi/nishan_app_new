class PackageTranslator {
  static String translate(String originalName, bool isArabic) {
    String result = originalName.trim();
    if (result.isEmpty) return '';

    // 1. Remove spaces between digits (e.g. "1 000" -> "1000") to avoid BiDi flipping layout errors
    final digitSpaceReg = RegExp(r'(\d+)\s+(?=\d)');
    while (digitSpaceReg.hasMatch(result)) {
      result = result.replaceAllMapped(digitSpaceReg, (m) => '${m.group(1)}');
    }

    // 2. Translate/Normalize words based on the locale
    if (isArabic) {
      // English terms to Arabic translation map for package names
      final translations = {
        'kio': 'كيو',
        'Kio': 'كيو',
        'KIYO': 'كيو',
        'kiyo': 'كيو',
        'live': 'لايف',
        'Live': 'لايف',
        'LIVE': 'لايف',
        'chat': 'شات',
        'Chat': 'شات',
        'CHAT': 'شات',
        'likee': 'لايكي',
        'Likee': 'لايكي',
        'LIKEE': 'لايكي',
        'bigo': 'بيجو',
        'Bigo': 'بيجو',
        'BIGO': 'بيجو',
        'tango': 'تانجو',
        'Tango': 'تانجو',
        'TANGO': 'تانجو',
        'mico': 'ميكو',
        'Mico': 'ميكو',
        'MICO': 'ميكو',
        'imo': 'ايمو',
        'Imo': 'ايمو',
        'IMO': 'ايمو',
        'yalla': 'يلا',
        'Yalla': 'يلا',
        'YALLA': 'يلا',
        'poppo': 'بوبو',
        'Poppo': 'بوبو',
        'POPPO': 'بوبو',
        'azal': 'أزال',
        'Azal': 'أزال',
        'AZAL': 'أزال',
        'xena': 'زينا',
        'Xena': 'زينا',
        'XENA': 'زينا',
        'fancy': 'فانسي',
        'Fancy': 'فانسي',
        'FANCY': 'فانسي',
        'cocco': 'كوكو',
        'Cocco': 'كوكو',
        'COCCO': 'كوكو',
        'wego': 'ويجو',
        'Wego': 'ويجو',
        'WEGO': 'ويجو',
        'ligo': 'ليجو',
        'Ligo': 'ليجو',
        'LIGO': 'ليجو',
        'roka': 'روكا',
        'Roka': 'روكا',
        'ROKA': 'روكا',
        'dika': 'ديكا',
        'Dika': 'ديكا',
        'DIKA': 'ديكا',
        'nawa': 'ناوا',
        'Nawa': 'ناوا',
        'NAWA': 'ناوا',
        'asha': 'آشا',
        'Asha': 'آشا',
        'ASHA': 'آشا',
        'zaffa': 'زفة',
        'Zaffa': 'زفة',
        'ZAFFA': 'زفة',
        'nahki': 'نحكي',
        'Nahki': 'نحكي',
        'NAHKI': 'نحكي',
        'super': 'سوبر',
        'Super': 'سوبر',
        'diamond': 'ماسة',
        'diamonds': 'ماسة',
        'Diamond': 'ماسة',
        'Diamonds': 'ماسة',
        'coin': 'عملة',
        'coins': 'عملة',
        'Coin': 'عملة',
        'Coins': 'عملة',
        'gold': 'ذهب',
        'Gold': 'ذهب',
        'uc': 'شدة',
        'UC': 'شدة',
        'gem': 'جوهرة',
        'gems': 'جوهرة',
        'Gem': 'جوهرة',
        'Gems': 'جوهرة',
        'pubg': 'ببجي',
        'Pubg': 'ببجي',
        'PUBG': 'ببجي',
        'mobile': 'موبايل',
        'Mobile': 'موبايل',
        'MOBILE': 'موبايل',
        'free': 'فري',
        'Free': 'فري',
        'FREE': 'فري',
        'fire': 'فاير',
        'Fire': 'فاير',
        'FIRE': 'فاير',
      };

      translations.forEach((eng, ara) {
        result = result.replaceAll(RegExp('\\b$eng\\b', caseSensitive: false), ara);
      });
    } else {
      // If English, translate Arabic words to English
      final translations = {
        'كيو': 'Kio',
        'لايف': 'Live',
        'شات': 'Chat',
        'لايكي': 'Likee',
        'بيجو': 'Bigo',
        'تانجو': 'Tango',
        'ميكو': 'Mico',
        'ايمو': 'Imo',
        'يلا': 'Yalla',
        'بوبو': 'Poppo',
        'أزال': 'Azal',
        'زينا': 'Xena',
        'فانسي': 'Fancy',
        'كوكو': 'Cocco',
        'ويجو': 'Wego',
        'ليجو': 'Ligo',
        'روكا': 'Roka',
        'ديكا': 'Dika',
        'ناوا': 'Nawa',
        'آشا': 'Asha',
        'زفة': 'Zaffa',
        'نحكي': 'Nahki',
        'سوبر': 'Super',
        'ماسة': 'Diamonds',
        'ماس': 'Diamonds',
        'عملة': 'Coins',
        'عملات': 'Coins',
        'ذهب': 'Gold',
        'شدة': 'UC',
        'شدات': 'UC',
        'جوهرة': 'Gems',
        'مجوهرات': 'Gems',
        'ببجي': 'PUBG',
        'موبايل': 'Mobile',
        'فري': 'Free',
        'فاير': 'Fire',
      };

      translations.forEach((ara, eng) {
        result = result.replaceAll(ara, eng);
      });
    }

    // Remove duplicate spaces and clean up
    result = result.trim().replaceAll(RegExp(r'\s+'), ' ');
    
    return result;
  }
}
