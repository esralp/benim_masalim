import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('turkishGenitive (ünlü uyumu)', () {
    const cases = {
      // ünsüzle biten: -ın/-in/-un/-ün
      'Elif': "Elif'in",
      'Uğur': "Uğur'un",
      'Gül': "Gül'ün",
      'Ayşen': "Ayşen'in",
      'Can': "Can'ın",
      'Ömer': "Ömer'in",
      'Mert': "Mert'in",
      'Bora': "Bora'nın", // ünlüyle biten: araya "n"
      // ünlüyle biten: -nın/-nin/-nun/-nün
      'Ela': "Ela'nın",
      'Ali': "Ali'nin",
      'Ayşe': "Ayşe'nin",
      'Zeynep': "Zeynep'in",
      'Kemal': "Kemal'in",
      'Okan': "Okan'ın",
      'Pelin': "Pelin'in",
      'Su': "Su'nun",
      // Türkçe büyük I / İ
      'Irmak': "Irmak'ın",
      'İpek': "İpek'in",
      'Işıl': "Işıl'ın",
      // birden çok sözcük: son sözcüğe göre
      'Ali Can': "Ali Can'ın",
      '  Ela  ': "Ela'nın",
    };
    cases.forEach((name, expected) {
      test('"$name" → $expected', () => expect(turkishGenitive(name), expected));
    });

    test('boş isim boş döner', () {
      expect(turkishGenitive(''), '');
      expect(turkishGenitive('   '), '');
    });
  });

  group('StoryRequest', () {
    const base = StoryRequest(childId: 'c', name: 'Ela', age: 6, gender: 'kız');

    test('başlık mekândan gelir', () {
      expect(base.copyWith(mekan: 'Büyük Şato').title, 'Büyük Şato Macerası');
    });

    test('mekan yoksa başlık çocuğun adının doğru ekiyle yazılır', () {
      expect(base.title, "Ela'nın Masalı");
      expect(const StoryRequest(childId: 'c', name: 'Elif', age: 6, gender: 'kız').title, "Elif'in Masalı");
    });

    test('clean: satır sonlarını ve baştaki/sondaki boşlukları temizler', () {
      expect(StoryRequest.clean('  Büyük\nŞato '), 'Büyük Şato');
      expect(StoryRequest.clean(null), '');
    });
  });
}
