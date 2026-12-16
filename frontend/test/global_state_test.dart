import 'dart:convert';

import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _profileJson(Map<String, dynamic> m) => jsonEncode(m);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GlobalState.profiles.clear();
    GlobalState.activeProfileIndex = 0;
  });

  test('eski sürümde küçük harfle kaydedilmiş ad açılışta düzgün yazıma çevrilir (kimlik ve sayaçlar aynı kalır)', () async {
    SharedPreferences.setMockInitialValues({
      'child_profiles': [
        _profileJson({'id': '1700000000000_alperen', 'name': 'alperen', 'age': 5, 'gender': 'erkek', 'readCount': 2}),
        _profileJson({'id': 'ela', 'name': 'Ela', 'age': 6, 'gender': 'kız'}),
      ],
    });
    await GlobalState.loadProfiles();
    expect(GlobalState.profiles.map((p) => p.name), ['Alperen', 'Ela']);
    expect(GlobalState.profiles.first.id, '1700000000000_alperen');
    expect(GlobalState.profiles.first.readCount, 2);

    // Kalıcı olarak kaydedildi: yeniden açılışta da düzgün.
    GlobalState.profiles.clear();
    await GlobalState.loadProfiles();
    expect(GlobalState.profiles.first.name, 'Alperen');
  });

  group('başarımlar profil bazlı', () {
    test('bir çocuğun kazandığı başarım diğerinde görünmez', () async {
      SharedPreferences.setMockInitialValues({});
      final ela = ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız');
      final can = ChildProfile(id: 'can', name: 'Can', age: 7, gender: 'erkek');
      GlobalState.profiles.addAll([ela, can]);

      expect(await GlobalState.unlockAchievement('first_story', profileId: 'ela'), isTrue);
      expect(ela.achievements, {'first_story'});
      expect(can.achievements, isEmpty);

      // Aynı başarım ikinci kez "yeni" sayılmaz; ama diğer çocuk için yeni.
      expect(await GlobalState.unlockAchievement('first_story', profileId: 'ela'), isFalse);
      expect(await GlobalState.unlockAchievement('first_story', profileId: 'can'), isTrue);
    });

    test('başarımlar cihaza yazılır ve yeniden açılışta geri gelir', () async {
      SharedPreferences.setMockInitialValues({});
      GlobalState.profiles.add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
      await GlobalState.unlockAchievement('night_owl', profileId: 'ela');

      GlobalState.profiles.clear();
      await GlobalState.loadProfiles();

      expect(GlobalState.profiles.single.achievements, {'night_owl'});
    });

    test('kimlik verilmezse aktif çocuğa yazılır', () async {
      SharedPreferences.setMockInitialValues({});
      final a = ChildProfile(id: 'a', name: 'A', age: 5, gender: 'kız');
      final b = ChildProfile(id: 'b', name: 'B', age: 5, gender: 'erkek');
      GlobalState.profiles.addAll([a, b]);
      GlobalState.activeProfileIndex = 1;

      await GlobalState.unlockAchievement('collector');
      expect(b.achievements, {'collector'});
      expect(a.achievements, isEmpty);
    });
  });

  group('eski sürümden taşıma', () {
    test('ortak başarım listesi mevcut her çocuğa kayıpsız taşınır ve eski anahtar silinir', () async {
      SharedPreferences.setMockInitialValues({
        'child_profiles': [
          _profileJson({'id': 'ela', 'name': 'Ela', 'age': 6, 'gender': 'kız'}),
          _profileJson({'id': 'can', 'name': 'Can', 'age': 7, 'gender': 'erkek'}),
        ],
        'unlocked_achievements': ['first_story', 'night_owl'],
      });

      await GlobalState.loadProfiles();

      for (final p in GlobalState.profiles) {
        expect(p.achievements, {'first_story', 'night_owl'}, reason: p.name);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('unlocked_achievements'), isFalse);

      // Taşıma kalıcı olmalı: yeniden yüklenince de aynı durumda.
      GlobalState.profiles.clear();
      await GlobalState.loadProfiles();
      expect(GlobalState.profiles.first.achievements, {'first_story', 'night_owl'});
    });

    test('hiç profil yokken eski başarım listesi silinmez (veri kaybı olmasın)', () async {
      SharedPreferences.setMockInitialValues({
        'unlocked_achievements': ['first_story'],
      });
      await GlobalState.loadProfiles();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('unlocked_achievements'), ['first_story']);
    });

    test('kimliği olmayan eski profile çocuğun adı kimlik olur (her açılışta değişmez)', () async {
      SharedPreferences.setMockInitialValues({
        'child_profiles': [_profileJson({'name': 'Elif', 'age': 5, 'gender': 'kız'})],
      });
      await GlobalState.loadProfiles();
      final first = GlobalState.profiles.single.id;
      expect(first, 'Elif'); // Eski masalların childId'si (childName) ile eşleşir.

      GlobalState.profiles.clear();
      await GlobalState.loadProfiles();
      expect(GlobalState.profiles.single.id, first);
    });
  });

  group('dayanıklılık', () {
    test('tek bir bozuk profil kaydı diğerlerini ve uygulamanın açılmasını engellemez', () async {
      SharedPreferences.setMockInitialValues({
        'child_profiles': [
          _profileJson({'id': 'ela', 'name': 'Ela', 'age': 6, 'gender': 'kız'}),
          '{bozuk json',
          _profileJson({'id': 'x', 'name': 'Eksik'}), // yaş ve cinsiyet yok
          _profileJson({'id': 'can', 'name': 'Can', 'age': 7, 'gender': 'erkek'}),
        ],
      });

      await GlobalState.loadProfiles();

      expect(GlobalState.profiles.map((p) => p.name), ['Ela', 'Can']);
    });

    test('kayıtlı aktif dizin taşmışsa 0\'a düşer; activeProfile çökmez', () async {
      SharedPreferences.setMockInitialValues({
        'child_profiles': [_profileJson({'id': 'ela', 'name': 'Ela', 'age': 6, 'gender': 'kız'})],
        'active_profile_index': 5,
      });
      await GlobalState.loadProfiles();
      expect(GlobalState.activeProfileIndex, 0);

      GlobalState.activeProfileIndex = 9; // bir şekilde taşarsa
      expect(GlobalState.activeProfile.name, 'Ela');
    });

    test('profil yokken activeProfile yedek profili döner', () {
      expect(GlobalState.activeProfile.id, 'fallback_id');
    });

    test('profileFor: bilinmeyen kimlikte aktif çocuğa düşer', () {
      final a = ChildProfile(id: 'a', name: 'A', age: 5, gender: 'kız');
      GlobalState.profiles.add(a);
      expect(GlobalState.profileFor('yok'), same(a));
      expect(GlobalState.profileFor(null), same(a));
      expect(GlobalState.profileFor('a'), same(a));
    });
  });
}
