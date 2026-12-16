import 'dart:convert';
import 'dart:io';

import 'package:senin_masalin/main.dart';
import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/loading_animation_screen.dart';
import 'package:senin_masalin/presentation/screens/profile_screen.dart';
import 'package:senin_masalin/presentation/screens/saved_stories.dart';
import 'package:senin_masalin/presentation/screens/splash_screen.dart';
import 'package:senin_masalin/services/flutter_story_service.dart';
import 'package:senin_masalin/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dosya G/Ç gerçek zamanlıdır (sahte saatle ilerlemez). Bekleyen okuma/yazma
/// işlemlerinin bitmesine izin verip sonra ekranı tazeler.
Future<void> _settleIo(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Dosya G/Ç zincirleri birkaç adımda biter (her adım gerçek zaman ister).
/// Koşul sağlanana kadar bekler (en çok ~8 sn).
Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 25 && !done(); i++) {
    await _settleIo(tester);
  }
}

late Directory _root;

SavedStory _story(String id, String childId) => SavedStory(
      id: id,
      childId: childId,
      childName: childId,
      title: 'Masal $id',
      pages: [SavedStoryPage(page: 1, text: 'Metin', imagePath: '')],
      createdAt: DateTime(2026, 11, 18, 12),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SoundHelper.enabled = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GlobalState.profiles.clear();
    GlobalState.activeProfileIndex = 0;

    final root = _root = Directory.systemTemp.createTempSync('masal_flow_');
    SavedStoriesStore.useDirectory(root);
    StoryImages.debugSetDirectory(Directory('${root.path}/images')..createSync());
    addTearDown(() {
      SavedStoriesStore.useDirectory(null);
      StoryImages.debugSetDirectory(null);
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
  });

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  group('ilk kurulum', () {
    testWidgets('form gönderilince yığından kalkar: geri tuşu forma dönmez, tek profil oluşur', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(const SeninMasalinApp(hasExistingProfile: false));
      expect(find.byType(SplashScreen), findsOneWidget);

      // Küçük harfle yazılan ad baş harfi büyük kaydedilir (masala da öyle girer).
      await tester.enterText(find.byType(TextFormField), ' ela ');
      // Art arda iki kez basış: ikinci basış yok sayılmalı.
      await tester.tap(find.text('Kahraman Ekle'));
      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));

      expect(GlobalState.profiles.length, 1, reason: 'çift basış iki profil oluşturmamalı');
      expect(GlobalState.profiles.single.name, 'Ela');
      expect(find.byType(LoadingAnimationScreen), findsOneWidget);
      expect(find.byType(SplashScreen, skipOffstage: false), findsNothing, reason: 'kayıt formu yığında kalmamalı');

      // Android geri tuşu forma DÖNMEMELİ (menü kök sayfa).
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(SplashScreen, skipOffstage: false), findsNothing);
    });

    testWidgets('isim boşken profil eklenmez; ilk kurulumda vazgeç oku görünmez', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(const SeninMasalinApp(hasExistingProfile: false));

      expect(find.byTooltip('Vazgeç'), findsNothing);

      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pump();

      expect(GlobalState.profiles, isEmpty);
      expect(find.text('Lütfen tüm bilgileri doldurun'), findsOneWidget);
      expect(find.byType(SplashScreen), findsOneWidget);
    });

    testWidgets('uygunsuz isim (küfür) eklenmez, uyarı çıkar; düzeltilince eklenir', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(const SeninMasalinApp(hasExistingProfile: false));

      await tester.enterText(find.byType(TextFormField), 'Piçler');
      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pump();
      expect(GlobalState.profiles, isEmpty, reason: 'ad sunucuya gitmez; yalnızca burada engellenebilir');
      expect(find.text('Bu isim kullanılamaz. Lütfen başka bir isim yazın.'), findsOneWidget);
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Sıla');
      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(GlobalState.profiles.single.name, 'Sıla');
    });
  });

  group('profil ekleme / silme', () {
    Future<void> openProfile(WidgetTester tester) async {
      GlobalState.profiles.add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);
    }

    testWidgets('"Kahraman Ekle"den vazgeçilebilir; profil sayısı değişmez', (tester) async {
      phoneSize(tester);
      await openProfile(tester);

      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pumpAndSettleSafe();
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byTooltip('Vazgeç'), findsOneWidget);

      await tester.tap(find.byTooltip('Vazgeç'));
      await tester.pumpAndSettleSafe();

      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(GlobalState.profiles.length, 1);
    });

    testWidgets('yeni çocuk eklenince Profil ekranına dönülür ve yeni çocuk listede görünür', (tester) async {
      phoneSize(tester);
      await openProfile(tester);

      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pumpAndSettleSafe();
      await tester.enterText(find.byType(TextFormField), 'Can');
      await tester.tap(find.text('Kahraman Ekle'));
      await tester.pump();
      await _settleIo(tester);
      await tester.pumpAndSettleSafe();

      expect(GlobalState.profiles.map((p) => p.name), ['Ela', 'Can']);
      expect(GlobalState.activeProfile.name, 'Can');
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Can'), findsOneWidget, reason: 'yeni çocuk avatar listesinde görünmeli');
    });

    testWidgets('aktif çocuk silinince "Toplam masal" yeni aktif çocuğun sayısını gösterir', (tester) async {
      phoneSize(tester);
      GlobalState.profiles
        ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'))
        ..add(ChildProfile(id: 'can', name: 'Can', age: 7, gender: 'erkek'));
      GlobalState.activeProfileIndex = 0;
      await tester.runAsync(() async {
        await SavedStoriesStore.save(_story('1', 'ela'));
        await SavedStoriesStore.save(_story('2', 'ela'));
        await SavedStoriesStore.save(_story('3', 'can'));
      });

      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _pumpUntil(tester, () => find.text('2').evaluate().isNotEmpty);
      expect(find.text('2'), findsOneWidget, reason: 'Ela\'nın 2 masalı var');

      // Aktif çocuk Ela'yı sil: uzun bas → seçenekler (Düzenle / Sil) → Sil → onay.
      await tester.longPress(find.text('Ela'));
      await tester.pumpAndSettleSafe();
      expect(find.text('Düzenle'), findsOneWidget);
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettleSafe();
      expect(find.text('Profili Sil'), findsOneWidget, reason: 'silmeden önce onay sorulmalı');
      await tester.tap(find.text('Sil'));
      await tester.pump();
      await _pumpUntil(tester, () => find.text('2').evaluate().isEmpty);

      expect(GlobalState.profiles.map((p) => p.name), ['Can']);
      expect(find.text('2'), findsNothing, reason: 'silinen çocuğun sayısı kalmamalı');
      expect(find.text('1'), findsOneWidget, reason: 'artık aktif olan Can\'ın 1 masalı var');
      // Silinen çocuğun masalları da gitti, Can'ınki durdu. Dosyayı senkron okuyoruz:
      // testte gerçek ve sahte zaman bölgelerini aynı kayıt kilidinde karıştırmamak için.
      final saved = jsonDecode(File('${_root.path}/saved_stories.json').readAsStringSync()) as List;
      expect(saved.map((e) => (e as Map)['id']), ['3']);
    });
  });

  group('profil düzenleme', () {
    testWidgets('uzun bas → Düzenle: form mevcut bilgilerle dolu; kaydedince profil güncellenir, kimlik/başarım/okuma korunur',
        (tester) async {
      phoneSize(tester);
      GlobalState.profiles
        ..add(ChildProfile(
          id: 'ela',
          name: 'Ela',
          age: 6,
          gender: 'kız',
          readCount: 3,
          usedThemes: ['Orman'],
          achievements: {'first_story'},
        ))
        ..add(ChildProfile(id: 'can', name: 'Can', age: 7, gender: 'erkek'));
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);

      await tester.longPress(find.text('Ela'));
      await tester.pumpAndSettleSafe();
      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);
      await tester.tap(find.text('Düzenle'));
      await tester.pumpAndSettleSafe();

      // Bilgiler aynen aktarıldı.
      expect(find.text('Kahramanı Düzenle'), findsOneWidget);
      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, 'Ela');
      expect(find.text('6'), findsOneWidget);
      expect(find.text('Kaydet'), findsOneWidget);

      // Kullanıcı değiştiriyor: ad, yaş, cinsiyet.
      await tester.enterText(find.byType(TextFormField), 'Elif');
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      await tester.tap(find.text('Erkek'));
      await tester.pump();
      await tester.tap(find.text('Kaydet'));
      await tester.pump();
      await _settleIo(tester);
      await tester.pumpAndSettleSafe();

      final ela = GlobalState.profiles.first;
      expect((ela.id, ela.name, ela.age, ela.gender), ('ela', 'Elif', 7, 'erkek'));
      expect(ela.readCount, 3, reason: 'okuma sayısı korunmalı');
      expect(ela.achievements, {'first_story'}, reason: 'başarımlar korunmalı');
      expect(ela.usedThemes, ['Orman']);
      expect(GlobalState.profiles.map((p) => p.name), ['Elif', 'Can'], reason: 'sıra değişmemeli');
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Elif'), findsOneWidget);
      expect(find.text('Profil güncellendi ✨'), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('child_profiles')!.first, contains('"name":"Elif"'), reason: 'cihaza kaydedilmeli');
    });

    testWidgets('tek profil varken Sil seçeneği yok; değiştirmeden Kaydet ve Vazgeç profili değiştirmez', (tester) async {
      phoneSize(tester);
      GlobalState.profiles.add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);
      expect(find.text('Düzenlemek ya da silmek için profilin üzerine uzun basın.'), findsOneWidget);

      await tester.longPress(find.text('Ela'));
      await tester.pumpAndSettleSafe();
      expect(find.text('Sil'), findsNothing);
      expect(find.textContaining('silinemez'), findsOneWidget);

      // Değiştirmeden kaydet: "güncellendi" denmez.
      await tester.tap(find.text('Düzenle'));
      await tester.pumpAndSettleSafe();
      await tester.tap(find.text('Kaydet'));
      await tester.pump();
      await _settleIo(tester);
      await tester.pumpAndSettleSafe();
      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Profil güncellendi ✨'), findsNothing);

      // Yazıp vazgeç: kaydedilmez.
      await tester.longPress(find.text('Ela'));
      await tester.pumpAndSettleSafe();
      await tester.tap(find.text('Düzenle'));
      await tester.pumpAndSettleSafe();
      await tester.enterText(find.byType(TextFormField), 'Zeynep');
      await tester.tap(find.byTooltip('Vazgeç'));
      await tester.pumpAndSettleSafe();
      expect(GlobalState.profiles.single.name, 'Ela');
      expect(find.text('Ela'), findsOneWidget);
    });
  });
}

extension on WidgetTester {
  /// Sonsuz animasyonu olan sayfalarda (kayıt formundaki ayıcık) pumpAndSettle
  /// zaman aşımına uğrar; sabit süreli birkaç pump yeterli.
  Future<void> pumpAndSettleSafe() async {
    await pump();
    await pump(const Duration(milliseconds: 700));
    await pump(const Duration(milliseconds: 700));
  }
}
