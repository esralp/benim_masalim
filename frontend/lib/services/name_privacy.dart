/// Çocuğun adının telefondan hiç çıkmaması için yardımcılar.
///
/// Masal yazdırılırken yapay zekâya (Türkiye dışındaki sunucular) çocuğun gerçek adı yerine bir
/// **yer tutucu ad** gönderilir. Masal gelince uygulama yer tutucuyu telefonda gerçek adla değiştirir.
/// Türkçede ekler adın son ünlüsüne ve son harfine göre değiştiği için ("Ela'nın", "Defne'nin",
/// "Burak'ta", "Kerem'de") yer tutucu ad, gerçek adla AYNI ses sınıfından seçilir: böylece yapay zekânın
/// yer tutucuya getirdiği ekler gerçek ada da birebir uyar ve basit bir değiştirme yeterli olur.
///
/// Yapay zekâya yalnızca yaş, cinsiyet ve masal seçimleri gider; kimliği belirleyen bir bilgi gitmez.
library;

/// Son ünlüye göre ünlü uyumu sınıfı.
enum NameHarmony { backUnrounded, backRounded, frontUnrounded, frontRounded }

/// Adın son harfi: ünlü, yumuşak (sesli) ünsüz ya da sert (sessiz) ünsüz.
/// Sert ünsüzle bitince ekler sertleşir: "Burak'ta" ama "Kerem'de".
enum NameEnding { vowel, voiced, voiceless }

typedef NameSound = ({NameHarmony harmony, NameEnding ending});

class NamePrivacy {
  NamePrivacy._();

  static const _vowels = 'aeıioöuüâîû';
  static const _voiceless = 'çfhkpsşt';

  /// İnce "l" ile biten birkaç yaygın ad: son ünlü "a" olsa da ekler ince gelir ("Kemal'in").
  static const _softL = {'kemal', 'cemal', 'celal', 'hilal', 'bilal', 'nihal', 'helal'};

  /// Her ses sınıfı için yer tutucu adlar (kız, erkek). Hepsi gerçek Türkçe adlardır ve
  /// tablodaki sınıflarına uyar (testle denetlenir). Birden fazla seçenek, masal seçimlerinde aynı ad
  /// geçerse çakışmayı önlemek içindir.
  static const Map<NameHarmony, Map<NameEnding, ({List<String> girl, List<String> boy})>> _standIns = {
    NameHarmony.backUnrounded: {
      NameEnding.vowel: (girl: ['Nisa', 'Derya'], boy: ['Arda', 'Musa']),
      NameEnding.voiced: (girl: ['Nazan', 'Hazal'], boy: ['Kaan', 'Ozan']),
      NameEnding.voiceless: (girl: ['Mehtap', 'Nurşah'], boy: ['Burak', 'Murat']),
    },
    NameHarmony.backRounded: {
      NameEnding.vowel: (girl: ['Duru', 'Mavisu'], boy: ['Kutlu']),
      NameEnding.voiced: (girl: ['Sudenur', 'Nur'], boy: ['Oğuz', 'Onur']),
      NameEnding.voiceless: (girl: ['Yakut'], boy: ['Doruk']),
    },
    NameHarmony.frontUnrounded: {
      NameEnding.vowel: (girl: ['Defne', 'Ece'], boy: ['Ege', 'Emre']),
      NameEnding.voiced: (girl: ['Selin', 'Ceren'], boy: ['Kerem', 'Selim']),
      NameEnding.voiceless: (girl: ['Elif', 'İpek'], boy: ['Mert', 'Berk']),
    },
    NameHarmony.frontRounded: {
      NameEnding.vowel: (girl: ['Öykü', 'Övgü'], boy: ['Rüştü', 'Ülkü']),
      NameEnding.voiced: (girl: ['Gülsüm', 'Ömür'], boy: ['Gürbüz', 'Tüzün']),
      NameEnding.voiceless: (girl: ['Gülüş'], boy: ['Özgüç']),
    },
  };

  /// Tablodaki bütün yer tutucu adlar (testler için).
  static Iterable<({String name, NameSound sound, bool girl})> get allStandIns sync* {
    for (final h in _standIns.entries) {
      for (final e in h.value.entries) {
        for (final n in e.value.girl) {
          yield (name: n, sound: (harmony: h.key, ending: e.key), girl: true);
        }
        for (final n in e.value.boy) {
          yield (name: n, sound: (harmony: h.key, ending: e.key), girl: false);
        }
      }
    }
  }

  /// Türkçe küçük harf: I → ı, İ → i (Dart'ın toLowerCase'i bunu yapmaz).
  static String turkishLower(String s) => s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

  /// Türkçe büyük harf: i → İ, ı → I (Dart'ın toUpperCase'i bunu yapmaz).
  static String turkishUpper(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

  /// Özel ad yazımı: her kelimenin ilk harfi büyük, kalanı küçük (Türkçe kurallarıyla).
  /// "alperen" → "Alperen", "ayşe nur" → "Ayşe Nur", "ALİ" → "Ali", "ılgaz" → "Ilgaz",
  /// "ayşe-nur" → "Ayşe-Nur". Fazla boşluklar teke iner. Ad masala da bu yazımla girer.
  static String properName(String name) {
    final single = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    return single.replaceAllMapped(RegExp(r'\p{L}+', unicode: true), (m) {
      final word = m.group(0)!;
      final first = String.fromCharCode(word.runes.first);
      return turkishUpper(first) + turkishLower(word.substring(first.length));
    });
  }

  /// Adın ses sınıfı (ekleri belirleyen son kelimesine göre).
  static NameSound soundOf(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final last = turkishLower(words.isEmpty ? '' : words.last);
    if (_softL.contains(last)) {
      return (harmony: NameHarmony.frontUnrounded, ending: NameEnding.voiced);
    }
    String? lastVowel;
    for (var i = last.length - 1; i >= 0; i--) {
      if (_vowels.contains(last[i])) {
        lastVowel = last[i];
        break;
      }
    }
    final harmony = switch (lastVowel) {
      'a' || 'ı' || 'â' => NameHarmony.backUnrounded,
      'o' || 'u' || 'û' => NameHarmony.backRounded,
      'ö' || 'ü' => NameHarmony.frontRounded,
      _ => NameHarmony.frontUnrounded, // e, i, î ve hiç ünlüsü olmayanlar
    };
    final lastChar = last.isEmpty ? '' : last[last.length - 1];
    final ending = _vowels.contains(lastChar) && lastChar.isNotEmpty
        ? NameEnding.vowel
        : (_voiceless.contains(lastChar) && lastChar.isNotEmpty ? NameEnding.voiceless : NameEnding.voiced);
    return (harmony: harmony, ending: ending);
  }

  /// Gerçek adla aynı ses sınıfından, cinsiyete uygun bir yer tutucu ad seçer. [avoid] içindeki
  /// metinlerde (ör. masal seçimleri) geçen adlar seçilmez; yoksa geri koyarken o kelime de gerçek
  /// adla değişirdi.
  static String standInFor(String realName, String gender, {Iterable<String> avoid = const []}) {
    final sound = soundOf(realName);
    final options = _standIns[sound.harmony]![sound.ending]!;
    final girl = turkishLower(gender.trim()) == 'kız';
    final candidates = girl ? [...options.girl, ...options.boy] : [...options.boy, ...options.girl];
    // Çocuğun adlarından HİÇBİRİ yer tutucu olamaz ("Nisa Ela" için "Nisa" seçilirse ad yine gider).
    bool isRealName(String candidate) => _findName(realName, candidate).isNotEmpty;
    for (final candidate in candidates) {
      if (isRealName(candidate)) continue;
      if (avoid.any((text) => _findName(text, candidate).isNotEmpty)) continue;
      return candidate;
    }
    // Buraya ancak bütün adaylar elenirse düşülür. Gizlilik ek uyumundan önce gelir: gerekirse
    // başka ses sınıfından bir ad alınır.
    return [...candidates, ...allStandIns.map((s) => s.name)].firstWhere((c) => !isRealName(c));
  }

  // ─── GİZLEME (geniş) ───
  // Ebeveynin yazdığı seçimlerde ve bildirimlerde ad HİÇBİR yaygın biçimde dışarı çıkmamalı: iki
  // isimli çocuğun tek adı, birleşik ekler ("Elalarda", "Elanınkiler"), Türkçe büyük/küçük harf
  // ("İpek" → "ipek") ve Türkçe karaktersiz yazım ("Ayşe" → "ayse") da yakalanır.
  // Yakalanamayanlar: takma adlar ve yanlış yazımlar; bunlar için kutuda "Kişisel bilgi yazma" uyarısı var.

  /// Bundan kısa adlarda ("Su") Türkçe harfler gevşetilmez: "şu" kelimesi ad sanılmasın.
  static const _minLooseLength = 3;

  /// Karşılaştırma için sadeleştirme: Türkçe küçük harf ve Türkçe karaktersiz biçim. Her harf yine
  /// TEK harfe dönüşür; sadeleşmiş metindeki konumlar özgün metindekilerle aynıdır.
  static String _loose(String s) => turkishLower(s)
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ı', 'i')
      .replaceAll('ö', 'o')
      .replaceAll('ş', 's')
      .replaceAll('ü', 'u')
      .replaceAll('â', 'a')
      .replaceAll('î', 'i')
      .replaceAll('û', 'u');

  // Ada bitişik yazılabilen ekler, Türkçedeki sırasıyla ve sadeleşmiş biçimde (bkz. [_loose]):
  // küçültme + "-gil" + çoğul + iyelik + hâl + "-ki" (+ çoğul + hâl) + ek fiil. Her biri isteğe bağlı.
  // "-lı", "-siz", "-lik" gibi yapım ekleri BİLEREK yok: "canlı", "mertlik" gibi kelimeler bozulmasın.
  static const _plural = '(?:lar|ler)';
  static const _case = '(?:ndan|nden|nin|nun|nda|nde|dan|den|tan|ten|yla|yle|'
      'in|un|ya|ye|yi|yu|na|ne|ni|nu|da|de|ta|te|la|le|ca|ce|a|e|i|u)';
  static const _suffixChain = '(?:cik|cuk|cig|cug|cagiz|cegiz)?'
      '(?:gil)?'
      '$_plural?'
      '(?:imiz|umuz|iniz|unuz|miz|muz|niz|nuz|lari|leri|im|um|si|su|m|i|u)?'
      '$_case?'
      '(?:ki$_plural?$_case?)?'
      '(?:ydi|ydu|ymis|ymus|dir|dur|tir|tur)?';

  /// [text] içinde [name]'in (tamamı, bitişik yazımı ya da adlardan biri) geçtiği aralıklar. Ek aralığa
  /// dahil değildir. Başka bir kelimenin parçası ("Can" → "Canavar") sayılmaz.
  static List<({int start, int end})> _findName(String text, String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty || text.isEmpty) return const [];

    // Her yazım için (aranan kalıp, harfi harfine karşılaştırma biçimi).
    final spellings = <List<String>>[
      parts,
      if (parts.length > 1) [parts.join()],
      if (parts.length > 1)
        for (final p in parts)
          if (p.length >= 2) [p],
    ]..sort((a, b) => b.join(' ').length.compareTo(a.join(' ').length)); // en uzunu önce dene

    final alternatives = spellings.map((s) => s.map((p) => RegExp.escape(_loose(p))).join(r'\s+')).join('|');
    final pattern = RegExp(
      r'(?<!\p{L})(?:' + alternatives + r')(?=' + _suffixChain + r'(?!\p{L}))',
      unicode: true,
    );
    final exact = {for (final s in spellings) turkishLower(s.join(' '))};

    return [
      for (final m in pattern.allMatches(_loose(text)))
        if (m.end - m.start >= _minLooseLength || exact.contains(turkishLower(text.substring(m.start, m.end))))
          (start: m.start, end: m.end),
    ];
  }

  static String _replaceName(String text, String realName, String replacement) {
    final result = StringBuffer();
    var last = 0;
    for (final range in _findName(text, realName)) {
      result
        ..write(text.substring(last, range.start))
        ..write(replacement);
      last = range.end;
    }
    result.write(text.substring(last));
    return result.toString();
  }

  /// Ebeveynin yazdığı masal seçimlerinde gerçek ad geçiyorsa yer tutucuyla değiştirir.
  static String hide(String text, String realName, String standIn) => _replaceName(text, realName, standIn);

  /// Bildirim gibi sunucuya gidecek metinlerden çocuğun adını çıkarır.
  static String redact(String text, String realName) => _replaceName(text, realName, '[ad]');

  // ─── GERİ KOYMA (sıkı) ───
  // Burada geniş davranmak hikâyeyi bozar ("Durum", "Nisan", "Mertçe" sıradan kelimelerdir). Yapay
  // zekâ özel ada çekim ekini kesme işaretiyle yazar; kesmesiz yalnızca aşağıdakiler kabul edilir.

  /// Ada kesme işaretsiz eklenebilen yaygın tekil ekler.
  static const _storySuffixes = 'nın|nin|nun|nün|ın|in|un|ün|ya|ye|yı|yi|yu|yü|nı|ni|nu|nü|na|ne|'
      'da|de|ta|te|dan|den|tan|ten|nda|nde|ndan|nden|yla|yle|la|le|lar|ler|ları|leri|a|e|ı|i|u|ü';

  /// Küçültme ekleri doğru yazımda da kesmesizdir ve ardından başka ek alır: "Elacığımın".
  static const _storyDiminutive = '(?:cık|cik|cuk|cük|çık|çik|çuk|çük|cığ|ciğ|cuğ|cüğ|çığ|çiğ|çuğ|çüğ)'
      '(?:ım|im|um|üm)?(?:$_storySuffixes)?';

  /// Gizlenen seçimlerde yer tutucuya bitişik kalan ekler ("Nisamız" → "mız"). Yapay zekâ ebeveynin
  /// yazdığı ifadeyi hikâyede tekrarlayabilir; [restore] bu biçimleri de gerçek ada çevirir.
  static Set<String> echoedSuffixes(Iterable<String> hiddenTexts, String standIn) {
    final pattern = RegExp(r'(?<!\p{L})' + RegExp.escape(standIn) + r'(\p{L}+)', unicode: true);
    return {
      for (final text in hiddenTexts)
        for (final m in pattern.allMatches(text)) ...[m.group(1)!, turkishLower(m.group(1)!)],
    };
  }

  /// Gelen masal metnindeki yer tutucu adı gerçek adla değiştirir (ekler aynen kalır). [echoes],
  /// [echoedSuffixes] sonucudur.
  static String restore(String text, String standIn, String realName, {Iterable<String> echoes = const []}) {
    // Eski bir taslaktan gelen küçük harfli ad da masala düzgün yazımla girer.
    final name = properName(realName);
    if (name.isEmpty || text.isEmpty || standIn == name) return text;
    final allowed = [
      _storyDiminutive,
      for (final suffix in echoes) '${RegExp.escape(suffix)}(?:$_storySuffixes)?',
      _storySuffixes,
    ].join('|');
    final pattern = RegExp(
      r'(?<!\p{L})' + RegExp.escape(standIn) + r'(?=(?:' + allowed + r')?(?!\p{L}))',
      unicode: true,
    );
    return text.replaceAll(pattern, name);
  }
}
