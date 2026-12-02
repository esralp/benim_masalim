import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:benim_masalim/services/name_privacy.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gerçek hayattan çeşitli adlar (ad, cinsiyet): her ses sınıfı, büyük harf, iki kelime, ince "l".
const _names = [
  ('Ela', 'kız'), ('Ali', 'erkek'), ('Can', 'erkek'), ('Burak', 'erkek'), ('Defne', 'kız'),
  ('Elif', 'kız'), ('Kerem', 'erkek'), ('Uğur', 'erkek'), ('Oğuz', 'erkek'), ('Gül', 'kız'),
  ('Öykü', 'kız'), ('Kemal', 'erkek'), ('Hilal', 'kız'), ('Ayşe Nur', 'kız'), ('Mehmet Ali', 'erkek'),
  ('Işıl', 'kız'), ('İpek', 'kız'), ('Zeynep', 'kız'), ('Yusuf', 'erkek'), ('Mustafa', 'erkek'),
  ('Ömer', 'erkek'), ('Ahmet', 'erkek'), ('Su', 'kız'), ('Eylül', 'kız'), ('Doğa', 'kız'),
  ('Kuzey', 'erkek'), ('Toprak', 'erkek'), ('Ilgaz', 'erkek'), ('Göktuğ', 'erkek'), ('Yiğit', 'erkek'),
  ('Çınar', 'erkek'), ('Aras', 'erkek'), ('ELA', 'kız'), ('IŞIL', 'kız'), ('Rüzgar', 'erkek'),
  ('Duru', 'kız'), ('Nisa', 'kız'), ('Kaan', 'erkek'), ('Mert', 'erkek'), ('Selin', 'kız'),
];

/// Bulunma eki (-da/-de/-ta/-te): ünlü uyumu ve sert ünsüz benzeşmesini birlikte sınar.
String _locative(String name) {
  final s = NamePrivacy.soundOf(name);
  final back = s.harmony == NameHarmony.backUnrounded || s.harmony == NameHarmony.backRounded;
  final consonant = s.ending == NameEnding.voiceless ? 't' : 'd';
  return "$name'$consonant${back ? 'a' : 'e'}";
}

void main() {
  group('özel ad yazımı (baş harf büyük)', () {
    test('Türkçe kurallarıyla her kelimenin ilk harfi büyük, kalanı küçük', () {
      const cases = {
        'alperen': 'Alperen',
        'ALPEREN': 'Alperen',
        'ilgaz': 'İlgaz',
        'ılgaz': 'Ilgaz',
        'IŞIL': 'Işıl',
        'İPEK': 'İpek',
        'ayşe nur': 'Ayşe Nur',
        '  mehmet   ali  ': 'Mehmet Ali',
        'ayşe-nur': 'Ayşe-Nur',
        'öykü': 'Öykü',
        'çınar': 'Çınar',
        'Ela': 'Ela',
        '': '',
      };
      cases.forEach((input, expected) => expect(NamePrivacy.properName(input), expected, reason: input));
    });

    test('masala küçük harfle yazılmış ad da düzgün yazımla girer (cümle başında da)', () {
      expect(
        NamePrivacy.restore('Nisa kamp yerindeydi. Sonra Nisa güldü.', 'Nisa', 'alperen'),
        'Alperen kamp yerindeydi. Sonra Alperen güldü.',
      );
    });
  });

  group('yer tutucu ad tablosu', () {
    test('tablodaki her yer tutucu ad, durduğu ses sınıfına gerçekten uyar', () {
      for (final s in NamePrivacy.allStandIns) {
        expect(NamePrivacy.soundOf(s.name), s.sound, reason: '${s.name} yanlış sınıfta');
      }
    });

    test('her ses sınıfında en az iki seçenek var (gerçek ad ya da seçimlerle çakışmada yedek kalsın)', () {
      for (final h in NameHarmony.values) {
        for (final e in NameEnding.values) {
          final count = NamePrivacy.allStandIns.where((s) => s.sound == (harmony: h, ending: e)).length;
          expect(count, greaterThanOrEqualTo(2), reason: '$h/$e');
        }
      }
    });
  });

  group('yer tutucu seçimi', () {
    test('yer tutucu, gerçek adla AYNI ses sınıfında, gerçek addan FARKLI ve mümkünse aynı cinsiyetten', () {
      final girls = NamePrivacy.allStandIns.where((s) => s.girl).map((s) => s.name).toSet();
      for (final (name, gender) in _names) {
        final standIn = NamePrivacy.standInFor(name, gender);
        expect(NamePrivacy.soundOf(standIn), NamePrivacy.soundOf(name), reason: '$name → $standIn');
        expect(NamePrivacy.turkishLower(standIn), isNot(NamePrivacy.turkishLower(name)), reason: '$name kendisiyle değiştirilmemeli');
        expect(girls.contains(standIn), gender == 'kız', reason: '$name ($gender) → $standIn cinsiyeti tutmuyor');
      }
    });

    test('yer tutucuya gelen ekler gerçek ada da birebir uyar (tamlayan ve bulunma ekleri)', () {
      for (final (name, gender) in _names) {
        final standIn = NamePrivacy.standInFor(name, gender);
        // Ad masala düzgün yazımla girer ("ELA" → "Ela").
        final proper = NamePrivacy.properName(name);
        expect(NamePrivacy.restore(turkishGenitive(standIn), standIn, name), turkishGenitive(proper), reason: name);
        expect(NamePrivacy.restore(_locative(standIn), standIn, name), _locative(proper), reason: name);
      }
    });

    test('masal seçimlerinde geçen bir ad yer tutucu olarak seçilmez', () {
      expect(NamePrivacy.standInFor('Ela', 'kız'), 'Nisa');
      expect(NamePrivacy.standInFor('Ela', 'kız', avoid: ['Nisa adında bir tavşan']), 'Derya');
    });
  });

  group('geri koyma, gizleme ve silme', () {
    test('restore: kesme işaretli, işaretsiz, noktalama ve tırnak içindeki adları gerçek adla değiştirir', () {
      const text = "Nisa'nın kedisi miyavladı. \"Merhaba Nisa!\" dedi tilki. Nisanın gözleri parladı; Nisa, koştu.";
      expect(
        NamePrivacy.restore(text, 'Nisa', 'Ela'),
        "Ela'nın kedisi miyavladı. \"Merhaba Ela!\" dedi tilki. Elanın gözleri parladı; Ela, koştu.",
      );
    });

    test('restore: yer tutucu başka bir kelimenin parçasıysa dokunmaz ("Nisan ayında")', () {
      expect(NamePrivacy.restore('Nisan ayında Nisa geldi.', 'Nisa', 'Ela'), 'Nisan ayında Ela geldi.');
    });

    test('hide: ebeveynin yazdığı seçimde gerçek ad geçerse yer tutucuyla değişir; başka kelimeye dokunmaz', () {
      expect(NamePrivacy.hide('Elanın doğum günü', 'Ela', 'Nisa'), 'Nisanın doğum günü');
      expect(NamePrivacy.hide('ela ile tilki', 'Ela', 'Nisa'), 'Nisa ile tilki');
      expect(NamePrivacy.hide('Canavar Mağarası', 'Can', 'Kaan'), 'Canavar Mağarası');
    });

    test('redact: bildirimden ad çıkarılır', () {
      expect(NamePrivacy.redact("Ela'nın Masalı", 'Ela'), "[ad]'nın Masalı");
      expect(NamePrivacy.redact('Elanın kedisi ve Ela', 'Ela'), '[ad]nın kedisi ve [ad]');
      expect(NamePrivacy.redact('Canavar geldi', 'Can'), 'Canavar geldi');
    });
  });

  group('gizleme: ebeveynin yazdığı her biçim yakalanır', () {
    /// [text] gizlendikten sonra beklenen sonuç.
    void expectHidden(String name, String text, String expected) {
      expect(NamePrivacy.hide(text, name, 'Nisa'), expected, reason: '$name: "$text"');
    }

    test('iki isimli çocukta adların biri tek başına da yakalanır', () {
      expectHidden('Ayşe Naz', 'Ayşe ile tilki', 'Nisa ile tilki');
      expectHidden('Ayşe Naz', 'Nazın bahçesi', 'Nisaın bahçesi');
      expectHidden('Mehmet Ali', 'Mehmetin kalesi', 'Nisain kalesi');
    });

    test('iki ismin tamamı (boşluklu, fazla boşluklu ya da bitişik) TEK yer tutucu olur', () {
      expectHidden('Ayşe Naz', 'Ayşe Nazın evi', 'Nisaın evi');
      expectHidden('Ayşe Naz', 'ayşe   naz ve kedi', 'Nisa ve kedi');
      expectHidden('Ayşe Naz', 'AyşeNaz Adası', 'Nisa Adası');
    });

    test('birleşik çekim ekleri', () {
      for (final suffix in [
        'nın', 'lar', 'larda', 'lardan', 'nınki', 'nınkiler', 'nınkinde', 'mız', 'mızın', 'm', 'ma',
        'cık', 'cığım', 'cığımın', 'cığımıza', 'gil', 'giller', 'ydı',
      ]) {
        expectHidden('Ela', 'Ela$suffix oyunu', 'Nisa$suffix oyunu');
      }
    });

    test('Türkçe büyük ve küçük harf: İ, I, ı, i', () {
      expectHidden('İpek', 'ipek şatosu', 'Nisa şatosu');
      expectHidden('İpek', 'İPEK ŞATOSU', 'Nisa ŞATOSU');
      expectHidden('Işıl', 'ışıl ormanı', 'Nisa ormanı');
      expectHidden('Işıl', 'IŞILIN ORMANI', 'NisaIN ORMANI');
      expectHidden('Ali', 'ALİNİN EVİ', 'NisaNİN EVİ');
    });

    test('Türkçe karakter kullanmadan yazılan ad (en az 3 harfli adlarda)', () {
      expectHidden('Ayşe', 'aysenin evi', 'Nisanin evi');
      expectHidden('Göktuğ', 'Goktug Kalesi', 'Nisa Kalesi');
      expectHidden('İpek', 'Ipek Adasi', 'Nisa Adasi');
    });

    test('2 harfli adda harfler gevşetilmez: "şu" kelimesi "Su" sayılmaz', () {
      expectHidden('Su', 'şu büyük kale', 'şu büyük kale');
      expectHidden('Su', 'Sunun kalesi', 'Nisanun kalesi');
    });

    test('adı yalnızca İÇEREN başka kelimelere dokunmaz', () {
      for (final (name, text) in [
        ('Can', 'Canavar Mağarası'),
        ('Can', 'Cadı Kulesi'),
        ('Can', 'canlı oyuncaklar'),
        ('Ela', 'Elazığ yolu'),
        ('Ela', 'Bela dağı'),
        ('Nil', 'Nilüfer gölü'),
        ('Mert', 'mertlik dersi'),
        ('Ayşe Naz', 'nazik ejderha'),
      ]) {
        expectHidden(name, text, text);
      }
    });

    test('yer tutucu, çocuğun adlarından HİÇBİRİ olamaz', () {
      for (final (name, gender) in [
        ('Nisa Ela', 'kız'),
        ('Derya Nisa', 'kız'),
        ('Arda Musa', 'erkek'),
        ('Ege Ali', 'erkek'),
        ('nısa', 'kız'),
      ]) {
        final standIn = NamePrivacy.standInFor(name, gender);
        for (final part in name.split(' ')) {
          expect(NamePrivacy.hide(standIn, part, '#'), standIn, reason: '$name için $standIn seçildi');
        }
      }
    });

    test('redact: iki isimli çocukta tek ad ve birleşik ek de çıkarılır', () {
      expect(NamePrivacy.redact('Ayşe güldü, Nazcığım da', 'Ayşe Naz'), '[ad] güldü, [ad]cığım da');
    });
  });

  group('geri koyma: hikâyedeki sıradan kelimeler bozulmaz', () {
    test('yer tutucuya benzeyen sıradan kelimeler değişmez', () {
      for (final (standIn, text) in [
        ('Nisa', 'Nisan ayıydı.'),
        ('Duru', 'Durum çok güzeldi.'),
        ('Mert', 'Mertçe davrandı. Mertlik güzeldir.'),
        ('Onur', 'Onurlu bir şövalyeydi.'),
        ('Ozan', 'Ozanca bir şarkı.'),
      ]) {
        expect(NamePrivacy.restore(text, standIn, 'Zeynep'), text, reason: standIn);
      }
    });

    test('küçültme ekli biçimler de geri konur (kesme işareti olmadan yazılır)', () {
      expect(NamePrivacy.restore('Nisacığımın kedisi, Nisacığa baktı.', 'Nisa', 'Ela'),
          'Elacığımın kedisi, Elacığa baktı.');
    });
  });

  group('masal servisi: ad telefondan çıkmaz', () {
    const request = StoryRequest(
      childId: 'c',
      name: 'Ela',
      age: 6,
      gender: 'kız',
      tema: 'Orman',
      mekan: 'Elanın Bahçesi', // ebeveyn kendi yazdığı seçenekte adı kullanmış
      gorev: 'Hazine Bul',
      ders: 'Paylaşmak',
      ton: 'Komik',
      mevsim: 'Kış',
      dostKarakter: 'Sevimli bir tilki',
    );

    test('istekte gerçek ad HİÇBİR alanda yok; yaş ve cinsiyet aynen gider', () {
      final prepared = StoryService.buildRequestPayload(request);
      final everything = prepared.payload.values.join(' | ');
      expect(RegExp(r'\bela', caseSensitive: false).hasMatch(everything), isFalse, reason: everything);
      expect(prepared.payload['childName'], prepared.standIn);
      expect(prepared.payload['mekan'], '${prepared.standIn}nın Bahçesi');
      expect(prepared.payload['childAge'], 6);
      expect(prepared.payload['childGender'], 'kız');
    });

    test('gelen sayfalarda yer tutucu gerçek adla değişir, diğer alanlar korunur', () {
      final prepared = StoryService.buildRequestPayload(request);
      final s = prepared.standIn;
      final pages = StoryService.restoreNames([
        {'page': 1, 'text': "$s'nın bahçesinde bir sabah...", 'imageUrl': null},
        {'page': 2, 'text': 'Tilki "Merhaba $s!" dedi.', 'imageUrl': null},
      ], s, 'Ela');
      expect(pages[0]['text'], "Ela'nın bahçesinde bir sabah...");
      expect(pages[1]['text'], 'Tilki "Merhaba Ela!" dedi.');
      expect(pages[0]['page'], 1);
      expect(pages[0].containsKey('imageUrl'), isTrue);
    });

    test('ebeveynin ekli yazdığı biçim hikâyede tekrar ederse gerçek adla geri gelir', () {
      const typed = StoryRequest(
        childId: 'c', name: 'Ela', age: 6, gender: 'kız',
        tema: 'Orman', mekan: 'Elamız Adası', gorev: 'Elalardan Kaçış', ders: 'Paylaşmak', ton: 'Komik',
      );
      final prepared = StoryService.buildRequestPayload(typed);
      final s = prepared.standIn;
      final pages = StoryService.restoreNames([
        {'page': 1, 'text': '${s}mız Adası çok güzeldi. ${s}lardan kaçtılar. ${s}mızın kıyısında.'},
      ], s, 'Ela', echoes: prepared.echoes);
      expect(pages.single['text'], 'Elamız Adası çok güzeldi. Elalardan kaçtılar. Elamızın kıyısında.');
    });

    test('uygulamanın hazır seçenekleri çocuğun adıyla aynı kelimeyi içerse de BOZULMAZ', () {
      for (final (name, mekan, gorev, ders) in [
        ('Barış', 'Kamp', 'Barış Yap', 'Sevgi'),
        ('Ada', 'Issız Ada', 'Hazine Bul', 'Sevgi'),
        ('Sevgi', 'Kamp', 'Yolu Bul', 'Sevgi'),
      ]) {
        final payload = StoryService.buildRequestPayload(StoryRequest(
          childId: 'c', name: name, age: 6, gender: 'kız',
          tema: 'Orman', mekan: mekan, gorev: gorev, ders: ders, ton: 'Komik',
        )).payload;
        expect((payload['mekan'], payload['gorev'], payload['ders']), (mekan, gorev, ders), reason: name);
      }
    });

    test('aynı çocukta ebeveynin KENDİ yazdığı seçimde ad yine gizlenir', () {
      final prepared = StoryService.buildRequestPayload(const StoryRequest(
        childId: 'c', name: 'Ada', age: 6, gender: 'kız',
        tema: 'Orman', mekan: 'Adanın Evi', gorev: 'Hazine Bul', ders: 'Sevgi', ton: 'Komik',
      ));
      expect(prepared.payload['mekan'], '${prepared.standIn}nın Evi');
    });

    test('ad yer tutucuyla uzasa da seçimler sunucunun 40 karakter sınırını aşmaz', () {
      const long = StoryRequest(
        childId: 'c', name: 'Ece', age: 6, gender: 'kız',
        tema: 'Ece Ece Ece Ece Ece Ece Ece Ec', // uygulamadaki 30 karakter sınırı
        mekan: 'Orman', gorev: 'Hazine Bul', ders: 'Sevgi', ton: 'Komik',
      );
      final payload = StoryService.buildRequestPayload(long).payload;
      for (final key in ['tema', 'mekan', 'gorev', 'ders', 'ton', 'mevsim', 'dostKarakter']) {
        final value = payload[key]! as String;
        expect(value.length, lessThanOrEqualTo(40), reason: '$key: $value');
        expect(RegExp(r'\bece\b', caseSensitive: false).hasMatch(value), isFalse, reason: value);
      }
    });

    test('bildirim verisinde gerçek ad yok (başlık, sayfalar ve ebeveynin yazdığı neden)', () {
      final payload = StoryService.buildReportPayload(
        title: "Ela'nın Masalı",
        pages: ["Ela ormana gitti.", "Ela'nın tilkisi"],
        reason: 'Ela korktu',
        childName: 'Ela',
      );
      expect(payload.toString().contains('Ela'), isFalse, reason: payload.toString());
    });
  });
}
