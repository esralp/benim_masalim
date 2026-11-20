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
        expect(NamePrivacy.restore(turkishGenitive(standIn), standIn, name), turkishGenitive(name), reason: name);
        expect(NamePrivacy.restore(_locative(standIn), standIn, name), _locative(name), reason: name);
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
