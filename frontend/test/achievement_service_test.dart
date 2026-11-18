import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/services/achievement_service.dart';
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

StoryRequest _request({String childId = 'ela', String tema = 'Orman', String ton = 'Komik', bool custom = false}) =>
    StoryRequest(childId: childId, name: 'Ela', age: 6, gender: 'kız', tema: tema, ton: ton, usedCustomInput: custom);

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
  });
}
