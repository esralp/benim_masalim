/// Çocuğa uygun olmayan sözcük filtresi (küfür, hakaret, cinsellik, madde, ağır şiddet).
///
/// "Kendi ... Yarat" kutusunda ve Kahraman Ekle'deki ad kutusunda, kullanıcı "Ekle"ye bastığı
/// anda kullanılır. Çocuğun adı sunucuya hiç gönderilmediği için (bkz. NamePrivacy) ad yalnızca
/// burada denetlenebilir. Sunucu da "Kendi ... Yarat" seçimlerini aynı listeyle ikinci kez denetler.
///
/// Liste sunucudaki backend/functions/blocked_words.json ile AYNIDIR; değiştirirken ikisini birlikte
/// değiştirin (test/content_filter_test.dart iki listenin aynı olduğunu ve iki filtrenin ortak
/// örneklerde aynı sonucu verdiğini denetler).
///
/// Hiçbir filtre yüzde yüz değildir: harf değiştirerek kasıtlı yazılan sözcükler kaçabilir.
library;

class ContentFilter {
  ContentFilter._();

  /// Kelimenin TAMAMI eşleşirse ("seksen", "gotik", "biraz", "rakip" engellenmez).
  static const words = [
    'seks', 'seksi', 'sex', 'sexy', 'çıplak', 'erotik', 'cinsel', 'fuhuş', 'taciz', 'istismar', 'pedofili', 'sapık',
    'uyuşturucu', 'esrar', 'kokain', 'eroin', 'sigara', 'alkol', 'bira', 'şarap', 'rakı', 'kumar', 'bahis',
    'intihar', 'tecavüz', 'işkence', 'cinayet', 'katliam', 'terör', 'terörist',
    'am', 'amk', 'amq', 'aq', 'mk', 'oç', 'sg', 'sktr', 'sik', 'sikti', 'siktim',
    'göt', 'götü', 'götün', 'götünü', 'götüne', 'götler', 'piç', 'piçi', 'piçin', 'bok', 'boktan', 'pezo',
    'shit', 'pussy',
  ];

  /// Kelime bununla BAŞLARSA: ekli ve bitişik hâller ("piçler", "orospunun", "siktirgit").
  static const prefixes = [
    'porn', 'fahişe',
    'orospu', 'orosbu', 'oruspu', 'siktir', 'hassiktir', 'siktiğ', 'sikiş', 'sikik', 'sikeyim', 'sikerim', 'sikim',
    'yarrak', 'yarak', 'dalyarak', 'amcık', 'taşak', 'taşşak', 'kahpe', 'pezevenk', 'ibne', 'puşt', 'gavat', 'yavşak', 'kaltak',
    'sürtük', 'kancık', 'lavuk', 'şerefsiz', 'namussuz', 'haysiyetsiz', 'gerizekalı', 'dangalak', 'embesil',
    'götveren', 'götlek', 'piçl', 'fuck', 'bitch',
  ];

  /// Bir kelimenin başından itibaren boşluklar atılınca bununla başlarsa ("o r o s p u", "amına koyayım").
  static const joined = [
    'orospu', 'siktir', 'pezevenk', 'amınako', 'anasınısik', 'ananısik', 'gerizekalı', 'dalyarak', 'yavşak',
  ];

  static final _words = _forms(words).toSet();
  static final _prefixes = _forms(prefixes);
  static final _joined = _forms(joined);

  static final _turkishLetters = RegExp('[çÇşŞğĞöÖüÜıİ]');
  static final _combiningMarks = RegExp('[̀-ͯ]');
  static final _tripleLetters = RegExp(r'(.)\1{2,}');
  static final _spaces = RegExp(r'\s+');
  static const _foldMap = {'ç': 'c', 'ş': 's', 'ğ': 'g', 'ö': 'o', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};

  /// Metinde çocuğa uygun olmayan bir sözcük var mı?
  static bool isBlocked(String text) => _readings(text).any(_hasBlockedWord);

  /// Türkçe küçük harf: İ→i, I→ı (Dart'ın toLowerCase'i I'yı i, İ'yi "i̇" yapar).
  static String _lowerTr(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  /// Sadeleştirme: ç/ş/ğ/ö/ü/â/î/û → c/s/g/o/u/a/i/u, birleşik işaretler atılır, art arda üç ya da
  /// daha fazla aynı harf teke iner ("siiiktir"; doğal çift harfler korunur: "book", "Ammar").
  /// ı KORUNUR: ı→i yapılsaydı "sıkıcı", "sıkıştı" gibi yaygın sözcükler küfre benzerdi.
  static String _fold(String word) {
    final buffer = StringBuffer();
    for (final rune in word.runes) {
      final c = String.fromCharCode(rune);
      buffer.write(_foldMap[c] ?? c);
    }
    return buffer
        .toString()
        .replaceAll(_combiningMarks, '')
        .replaceAllMapped(_tripleLetters, (m) => m[1]!);
  }

  /// Metnin sadeleştirilmiş kelimeleri, iki okumayla: Türkçe kuralıyla ve "I aslında i" diye.
  /// İkincisi Türkçe klavye kullanmadan büyük harfle yazılan "INTIHAR", "SIKTIR" içindir; Türkçe
  /// harf içeren kelimede ("SIKIŞTI") I, ı olarak kalır.
  static List<List<String>> _readings(String text) {
    final raw = text.trim().split(_spaces).where((w) => w.isNotEmpty).toList();
    final tr = [for (final w in raw) _fold(_lowerTr(w))];
    final en = [
      for (final w in raw)
        w.contains('I') && !w.contains(_turkishLetters) ? _fold(w.toLowerCase()) : _fold(_lowerTr(w)),
    ];
    return [tr, en];
  }

  /// Liste girdisinin sadeleştirilmiş biçimi ve ı yerine i yazılmış hâli ("gerizekali", "amcik").
  static List<String> _forms(List<String> list) {
    final out = <String>{};
    for (final entry in list) {
      final folded = _fold(_lowerTr(entry.replaceAll(_spaces, '')));
      out.add(folded);
      out.add(_fold(folded.replaceAll('ı', 'i')));
    }
    return out.toList();
  }

  static bool _hasBlockedWord(List<String> words) {
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (_words.contains(w) || _prefixes.any(w.startsWith)) return true;
      // Bu kelimeden başlayıp boşluklar atılınca: "o r o s p u", "amına koyayım".
      final rest = _fold(words.sublist(i).join());
      if (_joined.any(rest.startsWith)) return true;
    }
    return false;
  }
}
