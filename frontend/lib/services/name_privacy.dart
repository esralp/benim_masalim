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
    final preferred = girl ? options.girl : options.boy;
    final other = girl ? options.boy : options.girl;
    final real = turkishLower(realName.trim());
    for (final candidate in [...preferred, ...other]) {
      // Gerçek adın kendisi yer tutucu olamaz: yoksa ad yine gönderilmiş olurdu.
      if (turkishLower(candidate) == real) continue;
      if (avoid.any((text) => _pattern(candidate, caseSensitive: false).hasMatch(text))) continue;
      return candidate;
    }
    // Her sınıfta en az iki seçenek var; buraya ancak hepsi seçimlerde geçerse düşülür.
    return [...preferred, ...other].firstWhere((c) => turkishLower(c) != real, orElse: () => preferred.first);
  }

  /// Ada doğrudan (kesme işaretsiz) eklenebilen yaygın ekler. Uygulamadaki metin kutuları kesme
  /// işaretine izin vermediği için ebeveyn "Elanın doğum günü" gibi yazabilir.
  static const _suffixes = 'nın|nin|nun|nün|ın|in|un|ün|ya|ye|yı|yi|yu|yü|nı|ni|nu|nü|na|ne|'
      'da|de|ta|te|dan|den|tan|ten|nda|nde|ndan|nden|yla|yle|la|le|lar|ler|ları|leri|'
      'cık|cik|cuk|cük|çık|çik|çuk|çük|cığım|ciğim|cuğum|cüğüm|a|e|ı|i|u|ü';

  /// Adı, tek başına ya da (kesme işaretli veya işaretsiz) bir ekle birlikte yakalar; başka bir kelimenin
  /// parçası olarak geçtiğinde ("Can" → "Canavar") yakalamaz. Yalnızca adın kendisi eşleşir, ek kalır.
  static RegExp _pattern(String name, {required bool caseSensitive}) => RegExp(
        r'(?<!\p{L})' + RegExp.escape(name) + r"(?=(?:" + _suffixes + r")?(?!\p{L}))",
        unicode: true,
        caseSensitive: caseSensitive,
      );

  /// Ebeveynin yazdığı masal seçimlerinde gerçek ad geçiyorsa yer tutucuyla değiştirir.
  static String hide(String text, String realName, String standIn) {
    final name = realName.trim();
    if (name.isEmpty || text.isEmpty) return text;
    return text.replaceAll(_pattern(name, caseSensitive: false), standIn);
  }

  /// Gelen masal metnindeki yer tutucu adı gerçek adla değiştirir (ekler aynen kalır).
  static String restore(String text, String standIn, String realName) {
    final name = realName.trim();
    if (name.isEmpty || text.isEmpty || standIn == name) return text;
    return text.replaceAll(_pattern(standIn, caseSensitive: true), name);
  }

  /// Bildirim gibi sunucuya gidecek metinlerden çocuğun adını çıkarır.
  static String redact(String text, String realName) {
    final name = realName.trim();
    if (name.isEmpty || text.isEmpty) return text;
    return text.replaceAll(_pattern(name, caseSensitive: false), '[ad]');
  }
}
