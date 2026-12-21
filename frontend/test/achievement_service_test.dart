import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/saved_stories.dart';
import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:senin_masalin/services/achievement_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedStory _story(String id, DateTime at, {String childId = 'ela'}) => SavedStory(
      id: id,
      childId: childId,
      childName: 'Ela',
      title: 'Masal $id',
      pages: [SavedStoryPage(page: 1, text: 'Metin', imagePath: '')],
      createdAt: at,
    );

StoryRequest _request({
  String childId = 'ela',
  String tema = 'Orman',
  String ton = 'Komik',
  bool custom = false,
  String? mekan,
  String? mevsim,
  String? dost,
  String? ders,
  String? gorev,
}) =>
    StoryRequest(
      childId: childId,
      name: 'Ela',
      age: 6,
      gender: 'kız',
      tema: tema,
      ton: ton,
      usedCustomInput: custom,
      mekan: mekan,
      mevsim: mevsim,
      dostKarakter: dost,
      ders: ders,
      gorev: gorev,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ChildProfile ela;
  late ChildProfile can;
  final noon = DateTime(2026, 11, 18, 12); // gündüz: Gece Kuşu tetiklenmesin

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ela = ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız');
    can = ChildProfile(id: 'can', name: 'Can', age: 7, gender: 'erkek');
    GlobalState.profiles
      ..clear()
      ..addAll([ela, can]);
    GlobalState.activeProfileIndex = 0;
  });

  group('Seri Yazar (hasSerialStreak)', () {
    final t = DateTime(2026, 11, 18, 12);

    test('3 masal arası 2 saatten kısaysa true', () {
      expect(
        AchievementService.hasSerialStreak([t, t.subtract(const Duration(hours: 1)), t.subtract(const Duration(hours: 2))]),
        isTrue,
      );
    });

    test('aralarında 2 saatten uzun boşluk varsa false', () {
      expect(
        AchievementService.hasSerialStreak([t, t.subtract(const Duration(minutes: 30)), t.subtract(const Duration(hours: 5))]),
        isFalse,
      );
    });

    test('3\'ten az masal varsa false; sıra önemli değil', () {
      expect(AchievementService.hasSerialStreak([t, t]), isFalse);
      expect(
        AchievementService.hasSerialStreak([t.subtract(const Duration(hours: 1)), t, t.subtract(const Duration(hours: 2))]),
        isTrue,
      );
    });

    test('yalnızca en yeni 3 masala bakar (eski masallar seriyi bozmaz)', () {
      expect(
        AchievementService.hasSerialStreak([
          t,
          t.subtract(const Duration(minutes: 10)),
          t.subtract(const Duration(minutes: 20)),
          t.subtract(const Duration(days: 30)),
        ]),
        isTrue,
      );
    });
  });

  group('awardForSavedStory', () {
    test('ilk masalda yalnızca İlk İlham kazanılır', () async {
      final unlocked = await AchievementService.awardForSavedStory(
        request: _request(),
        childStories: [_story('1', noon)],
        now: noon,
      );
      expect(unlocked, ['first_story']);
      expect(ela.achievements, {'first_story'});
    });

    test('birden çok başarım aynı anda açılırsa HEPSİ döner (kazanılma sırasıyla)', () async {
      final night = DateTime(2026, 11, 18, 22); // Gece Kuşu
      final unlocked = await AchievementService.awardForSavedStory(
        request: _request(ton: 'Sakin', custom: true), // Tatlı Rüyalar + Detay Avcısı
        childStories: [_story('1', night)],
        now: night,
      );
      expect(unlocked, ['first_story', 'night_owl', 'sweet_dreams', 'detail_hunter']);
    });

    test('kazanılmış başarım ikinci kez "yeni" sayılmaz', () async {
      await AchievementService.awardForSavedStory(
          request: _request(), childStories: [_story('1', noon)], now: noon);
      final second = await AchievementService.awardForSavedStory(
          request: _request(), childStories: [_story('1', noon), _story('2', noon)], now: noon);
      expect(second, ['story_time']); // first_story tekrar gelmez; aynı gün 2 masal yeni
    });

    test('başarımlar çocuğa özeldir: Can\'ın başarımı Ela\'ya yazılmaz', () async {
      await AchievementService.awardForSavedStory(
        request: _request(childId: 'can'),
        childStories: [_story('1', noon, childId: 'can')],
        now: noon,
      );
      expect(can.achievements, {'first_story'});
      expect(ela.achievements, isEmpty);

      // Ela'nın ilk masalı Ela için de "yeni" bir başarımdır.
      final forEla = await AchievementService.awardForSavedStory(
          request: _request(), childStories: [_story('2', noon)], now: noon);
      expect(forEla, ['first_story']);
    });

    test('5 farklı temada Konsept Ustası; aynı temalar sayılmaz', () async {
      for (final tema in ['Orman', 'Uzay', 'Zaman', 'Şato', 'Orman']) {
        await AchievementService.awardForSavedStory(
            request: _request(tema: tema), childStories: [_story('x', noon)], now: noon);
      }
      expect(ela.usedThemes.toSet(), {'Orman', 'Uzay', 'Zaman', 'Şato'});
      expect(ela.achievements.contains('concept_master'), isFalse);

      final unlocked = await AchievementService.awardForSavedStory(
          request: _request(tema: 'Ejderha'), childStories: [_story('x', noon)], now: noon);
      expect(unlocked, contains('concept_master'));
    });

    test('Kahraman Büyüyor (5) ve Koleksiyoncu (7) eşikleri', () async {
      List<SavedStory> stories(int n) => [for (var i = 0; i < n; i++) _story('$i', noon.subtract(Duration(days: i)))];

      var unlocked = await AchievementService.awardForSavedStory(
          request: _request(), childStories: stories(4), now: noon);
      expect(unlocked.contains('hero_growing'), isFalse);

      unlocked = await AchievementService.awardForSavedStory(
          request: _request(), childStories: stories(5), now: noon);
      expect(unlocked, contains('hero_growing'));
      expect(unlocked.contains('collector'), isFalse);

      unlocked = await AchievementService.awardForSavedStory(
          request: _request(), childStories: stories(7), now: noon);
      expect(unlocked, contains('collector'));
    });

    test('Gece Kuşu: 20:00-05:59 arası; Masal Saati: aynı gün 2 masal', () async {
      for (final hour in [19, 6, 12]) {
        final t = DateTime(2026, 11, 18, hour);
        final r = await AchievementService.awardForSavedStory(
            request: _request(), childStories: [_story('1', t)], now: t);
        expect(r.contains('night_owl'), isFalse, reason: 'saat $hour');
      }
      for (final hour in [20, 23, 0, 5]) {
        ela.achievements.clear();
        final t = DateTime(2026, 11, 18, hour);
        final r = await AchievementService.awardForSavedStory(
            request: _request(), childStories: [_story('1', t)], now: t);
        expect(r, contains('night_owl'), reason: 'saat $hour');
      }

      ela.achievements.clear();
      final differentDays = await AchievementService.awardForSavedStory(
          request: _request(),
          childStories: [_story('1', noon), _story('2', noon.subtract(const Duration(days: 1)))],
          now: noon);
      expect(differentDays.contains('story_time'), isFalse);
    });

    test('yeni başarımlar listede: kimlikler benzersiz, adlar kısa (kartta taşmasın), toplam 43', () {
      final ids = GlobalState.allAchievements.map((a) => a.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids.length, 43);
      for (final a in GlobalState.allAchievements) {
        expect(a.title.length, lessThanOrEqualTo(16), reason: a.title);
        expect(a.description.length, lessThanOrEqualTo(42), reason: a.description);
      }
    });

    test('kitaplık büyüdükçe: 10 Masal Kâşifi, 20 Masal Hazinesi, 40 Efsane Masalcı', () async {
      List<SavedStory> stories(int n) => [for (var i = 0; i < n; i++) _story('$i', noon)];
      var r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(9), now: noon);
      expect(r.contains('story_explorer'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(10), now: noon);
      expect(r, contains('story_explorer'));
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(20), now: noon);
      expect(r, contains('story_treasure'));
      expect(r.contains('legend_teller'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(40), now: noon);
      expect(r, contains('legend_teller'));
    });

    test('çeşitlilik: 5 mekân, 4 hava, 4 ton, 5 yoldaş, 5 ders; aynı değer iki kez sayılmaz', () async {
      const places = ['Şato', 'Kamp', 'Çöl', 'Kamp', 'Şehir', 'Harabe'];
      const seasons = ['Karlı', 'Yağmurlu', 'Karlı', 'Güneşli', 'Rüzgarlı', 'Sıcak'];
      const tones = ['Komik', 'Sakin', 'Komik', 'Gizemli', 'Büyülü', 'Aksiyon'];
      const friends = ['Kedi', 'Tilki', 'Robot', 'Kedi', 'Ayı', 'Uzaylı'];
      const lessons = ['Sevgi', 'Cesaret', 'Sabır', 'Sevgi', 'Azim', 'İyilik'];
      final unlockedAt = <String, int>{};
      for (var i = 0; i < 6; i++) {
        final r = await AchievementService.awardForSavedStory(
          request: _request(mekan: places[i], mevsim: seasons[i], ton: tones[i], dost: friends[i], ders: lessons[i]),
          childStories: [_story('$i', noon)],
          now: noon,
        );
        for (final id in r) {
          unlockedAt[id] = i;
        }
      }
      // 4. tekrar eden değer sayılmadığı için eşik bir masal sonra dolar.
      expect(unlockedAt['world_traveler'], 5, reason: '5 farklı mekân 6. masalda');
      expect(unlockedAt['weather_wizard'], 4, reason: '4 farklı hava 5. masalda');
      expect(unlockedAt['emotion_explorer'], 4);
      expect(unlockedAt['friend_collector'], 5);
      expect(unlockedAt['wise_heart'], 5);
      expect(ela.usedPlaces, ['Şato', 'Kamp', 'Çöl', 'Şehir', 'Harabe']);
    });

    test('zaman: Erkenci Kuş (06-10), Tatil Keyfi (hafta sonu), Sadık Masalcı (3 gün), Masal Haftası (7 gün)', () async {
      final wednesday9 = DateTime(2026, 11, 18, 9);
      var r = await AchievementService.awardForSavedStory(request: _request(), childStories: [_story('1', wednesday9)], now: wednesday9);
      expect(r, contains('early_bird'));
      expect(r.contains('weekend_fun'), isFalse);

      final saturday = DateTime(2026, 11, 21, 15);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: [_story('2', saturday)], now: saturday);
      expect(r, contains('weekend_fun'));
      expect(r.contains('early_bird'), isFalse);

      List<SavedStory> onDays(int n) => [for (var i = 0; i < n; i++) _story('$i', noon.subtract(Duration(days: i)))];
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: onDays(2), now: noon);
      expect(r.contains('loyal_teller'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: onDays(3), now: noon);
      expect(r, contains('loyal_teller'));
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: onDays(7), now: noon);
      expect(r, contains('story_week'));
      expect(AchievementService.distinctDays([noon, noon, noon.add(const Duration(hours: 1))]), 1);
    });

    test('maceralar: Ejderha teması ya da "Ejderhayla Dost Ol" görevi; Uzay teması', () async {
      var r = await AchievementService.awardForSavedStory(
          request: _request(tema: 'Orman', gorev: 'Ejderhayla Dost Ol'), childStories: [_story('1', noon)], now: noon);
      expect(r, contains('dragon_friend'));
      r = await AchievementService.awardForSavedStory(request: _request(tema: 'Uzay'), childStories: [_story('2', noon)], now: noon);
      expect(r, contains('space_traveler'));
      ela.achievements.clear();
      r = await AchievementService.awardForSavedStory(request: _request(tema: 'Ejderha'), childStories: [_story('3', noon)], now: noon);
      expect(r, contains('dragon_friend'));
    });

    test('yeni maceralar: Deniz Kâşifi, Saray Misafiri, Zaman Yolcusu, Hazine Avcısı, Barış Elçisi', () async {
      Future<List<String>> award(StoryRequest r, String id) =>
          AchievementService.awardForSavedStory(request: r, childStories: [_story(id, noon)], now: noon);
      expect(await award(_request(tema: 'Sualtı'), '1'), contains('sea_explorer'));
      expect(await award(_request(tema: 'Şato'), '2'), contains('palace_guest'));
      expect(await award(_request(tema: 'Zaman'), '3'), contains('time_traveler'));
      expect(await award(_request(gorev: 'Hazine Bul'), '4'), contains('treasure_hunter'));
      expect(await award(_request(gorev: 'Barış Yap'), '5'), contains('peace_maker'));
      ela.achievements.clear();
      // Mekân da sayılır.
      expect(await award(_request(mekan: 'Issız Ada'), '6'), contains('sea_explorer'));
      expect(await award(_request(mekan: 'Büyük Şato'), '7'), contains('palace_guest'));
      // Alakasız seçimler bunları kazandırmaz.
      ela.achievements.clear();
      final r = await award(_request(tema: 'Orman', mekan: 'Kamp', gorev: 'Yolu Bul'), '8');
      for (final id in ['sea_explorer', 'palace_guest', 'time_traveler', 'treasure_hunter', 'peace_maker']) {
        expect(r.contains(id), isFalse, reason: id);
      }
    });

    test('açıklamalar kuralı doğru anlatır ve çocuk diliyle yazılır', () {
      String description(String id) => GlobalState.allAchievements.firstWhere((a) => a.id == id).description;
      // Kural yalnızca "Sakin" tonuna bakar: açıklama olmayan bir "uyku teması" istememeli.
      expect(description('sweet_dreams'), contains('Sakin tonda'));
      expect(description('sweet_dreams').toLowerCase(), isNot(contains('uyku')));
      // Kural, "Kendi ... Yarat" ile yazılan seçime bakar.
      expect(description('detail_hunter'), contains('kendi fikrini'));
      for (final a in GlobalState.allAchievements) {
        expect(a.description.toLowerCase(), isNot(contains('prompt')), reason: a.id);
      }
    });

    test('her başarımın bir kategorisi var; her kategoride en az 2 başarım', () {
      for (final c in AchievementCategory.values) {
        expect(GlobalState.allAchievements.where((a) => a.category == c).length, greaterThanOrEqualTo(2), reason: c.label);
      }
    });

    test('okuma: 1 İlk Okuma, 5 Kitap Kurdu, 15 Okuma Şampiyonu, 30 Okuma Ustası, 50 Okuma Efsanesi; bir kez', () async {
      ela.readCount = 0;
      expect(await AchievementService.awardForRead('ela'), isEmpty);
      ela.readCount = 1;
      expect(await AchievementService.awardForRead('ela'), ['first_read']);
      ela.readCount = 4;
      expect(await AchievementService.awardForRead('ela'), isEmpty);
      ela.readCount = 5;
      expect(await AchievementService.awardForRead('ela'), ['bookworm']);
      expect(await AchievementService.awardForRead('ela'), isEmpty, reason: 'ikinci kez yeni sayılmaz');
      ela.readCount = 15;
      expect(await AchievementService.awardForRead('ela'), ['reading_champion']);
      ela.readCount = 29;
      expect(await AchievementService.awardForRead('ela'), isEmpty);
      ela.readCount = 30;
      expect(await AchievementService.awardForRead('ela'), ['reading_master']);
      ela.readCount = 50;
      expect(await AchievementService.awardForRead('ela'), ['reading_legend']);
      expect(can.achievements, isEmpty, reason: 'başka çocuğa yazılmaz');
    });

    test('yeni kademeler: 60 ve 100 masal; 14 ve 30 farklı gün', () async {
      List<SavedStory> stories(int n) => [for (var i = 0; i < n; i++) _story('$i', noon)];
      var r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(59), now: noon);
      expect(r.contains('story_wizard'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(60), now: noon);
      expect(r, contains('story_wizard'));
      expect(r.contains('hundred_stories'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(100), now: noon);
      expect(r, contains('hundred_stories'));

      List<SavedStory> onDays(int n) => [for (var i = 0; i < n; i++) _story('$i', noon.subtract(Duration(days: i)))];
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: onDays(13), now: noon);
      expect(r.contains('story_fan'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: onDays(14), now: noon);
      expect(r, contains('story_fan'));
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: onDays(30), now: noon);
      expect(r, contains('story_month'));
    });

    test('"hepsini dene" kademesi: her türün 9 farklı seçeneği; 8 yetmez', () async {
      const themes = ['Orman', 'Uzay', 'Zaman', 'Sualtı', 'Şato', 'Bahçe', 'Ejderha', 'Kule', 'Hayvanlar'];
      const places = ['Büyük Şato', 'Kamp', 'Issız Ada', 'Yüce Dağ', 'Şehir', 'Çöl', 'Yanardağ', 'Köy Evi', 'Harabe'];
      const tones = ['Komik', 'Duygusal', 'Havalı', 'Merak Dolu', 'Heyecanlı', 'Gizemli', 'Sakin', 'Büyülü', 'Aksiyon'];
      const seasons = ['Güneşli', 'Yağmurlu', 'Karlı', 'Bulutlu', 'Fırtınalı', 'Rüzgarlı', 'İlkbahar', 'Sonbahar', 'Sıcak'];
      const friends = ['Köpek', 'Kedi', 'Tavşan', 'Tilki', 'Ayı', 'Tekboynuz', 'Robot', 'Uzaylı', 'Büyücü'];
      const lessons = ['Sevgi', 'Dostluk', 'Cesaret', 'Adalet', 'Akıl', 'Sabır', 'Yardımlaşma', 'İyilik', 'Azim'];
      const all = ['all_themes', 'all_places', 'all_tones', 'all_seasons', 'all_friends', 'all_lessons'];
      final unlockedAt = <String, int>{};
      for (var i = 0; i < 9; i++) {
        final r = await AchievementService.awardForSavedStory(
          request: StoryRequest(
            childId: 'ela', name: 'Ela', age: 6, gender: 'kız',
            tema: themes[i], mekan: places[i], ton: tones[i], mevsim: seasons[i],
            dostKarakter: friends[i], ders: lessons[i],
          ),
          childStories: [_story('$i', noon)],
          now: noon,
        );
        for (final id in r) {
          unlockedAt[id] = i;
        }
      }
      for (final id in all) {
        expect(unlockedAt[id], 8, reason: '$id ancak 9. farklı seçimde açılmalı');
      }
    });
  });

  group('ilerleme (progressFor)', () {
    test('sayılabilen başarımlarda şu anki değer ve hedef; hedefi aşınca hedefte durur', () {
      ela.readCount = 3;
      ela.usedPlaces.addAll(['Kamp', 'Çöl']);
      expect(AchievementService.progressFor('story_explorer', ela, storyCount: 7), (current: 7, target: 10));
      expect(AchievementService.progressFor('legend_teller', ela, storyCount: 55), (current: 40, target: 40));
      expect(AchievementService.progressFor('bookworm', ela), (current: 3, target: 5));
      expect(AchievementService.progressFor('world_traveler', ela), (current: 2, target: 5));
      expect(AchievementService.progressFor('loyal_teller', ela, distinctDays: 2), (current: 2, target: 3));
    });

    test('zamana ya da tek seçime bağlı başarımlarda ilerleme yok', () {
      for (final id in ['night_owl', 'early_bird', 'weekend_fun', 'serial_writer', 'story_time', 'sweet_dreams',
          'detail_hunter', 'dragon_friend', 'space_traveler', 'sea_explorer', 'peace_maker']) {
        expect(AchievementService.progressFor(id, ela, storyCount: 3), isNull, reason: id);
      }
    });

    test('profilde görünen hedef, kazanma kuralıyla aynı (Koleksiyoncu 7)', () async {
      final target = AchievementService.progressFor('collector', ela)!.target;
      List<SavedStory> stories(int n) => [for (var i = 0; i < n; i++) _story('$i', noon)];
      var r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(target - 1), now: noon);
      expect(r.contains('collector'), isFalse);
      r = await AchievementService.awardForSavedStory(request: _request(), childStories: stories(target), now: noon);
      expect(r, contains('collector'));
    });
  });

  group('profil kaydı', () {
    test('yeni çeşitlilik alanları kaydedilip geri okunur; eski kayıtlarda boş liste', () {
      final p = ChildProfile(id: 'x', name: 'Ela', age: 6, gender: 'kız', usedPlaces: ['Kamp'], usedTones: ['Komik'],
          usedSeasons: ['Karlı'], usedFriends: ['Kedi'], usedLessons: ['Sevgi']);
      final back = ChildProfile.fromJson(p.toJson());
      expect(back.usedPlaces, ['Kamp']);
      expect(back.usedTones, ['Komik']);
      expect(back.usedSeasons, ['Karlı']);
      expect(back.usedFriends, ['Kedi']);
      expect(back.usedLessons, ['Sevgi']);
      final legacy = ChildProfile.fromJson({'id': 'y', 'name': 'Can', 'age': 7, 'gender': 'erkek'});
      expect(legacy.usedPlaces, isEmpty);
      expect(legacy.usedFriends, isEmpty);
    });

    test('copyWith (düzenleme): ad/yaş/cinsiyet değişir; kimlik, okuma, başarım ve listeler korunur, kopyalanır', () {
      final p = ChildProfile(id: 'x', name: 'Ela', age: 6, gender: 'kız', readCount: 4, usedThemes: ['Orman'],
          achievements: {'first_story'});
      final q = p.copyWith(name: 'Elif', age: 8);
      expect((q.id, q.name, q.age, q.gender, q.readCount), ('x', 'Elif', 8, 'kız', 4));
      expect(q.achievements, {'first_story'});
      q.usedThemes.add('Uzay');
      expect(p.usedThemes, ['Orman'], reason: 'listeler paylaşılmamalı');
    });
  });
}