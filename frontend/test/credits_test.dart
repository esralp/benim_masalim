import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:senin_masalin/presentation/screens/credits_screen.dart';
import 'package:senin_masalin/presentation/screens/loading_animation_screen.dart';
import 'package:senin_masalin/presentation/widgets/credits_badge.dart';
import 'package:senin_masalin/presentation/widgets/credits_paywall.dart';
import 'package:senin_masalin/presentation/widgets/parental_gate.dart';
import 'package:senin_masalin/services/billing_service.dart';
import 'package:senin_masalin/services/credits_service.dart';
import 'package:senin_masalin/services/device_identity.dart';
import 'package:senin_masalin/utils/turkish_date.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

const _three = CreditsState(total: 3, welcomeLeft: 3, paidCredits: 0, monthlyAvailable: false);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// [action] bir düğmeye bağlanır; sonucu [results]'a yazılır.
Future<List<bool>> _host(WidgetTester tester, Future<bool> Function(BuildContext) action) async {
  final results = <bool>[];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(onPressed: () async => results.add(await action(context)), child: const Text('AÇ')),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('AÇ'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    GoogleFonts.berkshireSwash();
    GoogleFonts.fredoka(fontWeight: FontWeight.w600);
    await GoogleFonts.pendingFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CreditsService.instance.debugReset();
    DeviceIdentity.debugReset();
  });
  tearDown(() => CreditsService.instance.debugReset());

  group('satın alma akışı (mağaza → doğrulama)', () {
    testWidgets('satın alma doğrudan Google Play\'e gider (yetişkin sorusu YOK) → hak eklendi bildirimi; true döner', (tester) async {
      _phone(tester);
      final billing = FakeBilling();
      final results = await _host(tester, (c) => CreditsPaywall.buyPack(c, kStoryProductId, billing: billing));
      await tester.pumpAndSettle();
      expect(find.text('Yetişkin Kapısı'), findsNothing);
      expect(billing.bought, [kStoryProductId]);
      expect(find.text('Masal hakkınız eklendi ✨'), findsOneWidget);
      expect(results, [true]);
    });

    testWidgets('mağaza kullanılamıyorsa anlaşılır pencere; satın alma denenmez', (tester) async {
      _phone(tester);
      final billing = FakeBilling(products: const []);
      final results = await _host(tester, (c) => CreditsPaywall.buyPack(c, kStoryProductId, billing: billing));
      await tester.pumpAndSettle();
      expect(find.text('Satın alma kullanılamıyor'), findsOneWidget);
      expect(billing.bought, isEmpty);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(results, [false]);
    });

    testWidgets('bekleyen ödeme: hak henüz eklenmedi, otomatik ekleneceği söylenir', (tester) async {
      _phone(tester);
      final billing = FakeBilling(result: const PurchaseResult(PurchaseOutcome.pending));
      final results = await _host(tester, (c) => CreditsPaywall.buyPack(c, kStoryProductId, billing: billing));
      await tester.pumpAndSettle();
      expect(find.text('Ödemeniz onay bekliyor'), findsOneWidget);
      expect(find.textContaining('otomatik eklenecek'), findsOneWidget);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(results, [false]);
    });

    testWidgets('hata: mağazanın/sunucunun mesajı gösterilir; vazgeçme sessizdir', (tester) async {
      _phone(tester);
      final billing = FakeBilling(result: const PurchaseResult(PurchaseOutcome.failed, 'Google Play\'e şu an ulaşılamıyor.'));
      await _host(tester, (c) => CreditsPaywall.buyPack(c, kStoryProductId, billing: billing));
      await tester.pumpAndSettle();
      expect(find.text('Satın alma tamamlanamadı'), findsOneWidget);
      expect(find.text('Google Play\'e şu an ulaşılamıyor.'), findsOneWidget);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();

      billing.result = const PurchaseResult(PurchaseOutcome.canceled);
      await tester.tap(find.text('AÇ'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing, reason: 'vazgeçen kullanıcıya pencere gösterilmez');
    });

    testWidgets('hak alma penceresi: 4 paket ve fiyatları mağazadan; "Şimdi değil" satın almaz', (tester) async {
      _phone(tester);
      final billing = FakeBilling();
      final results = await _host(tester, (c) => CreditsPaywall.offer(c, credits: _three, billing: billing));
      for (final id in ['masal_1', 'masal_5', 'masal_10', 'masal_30']) {
        expect(packTile(id), findsOneWidget, reason: id);
      }
      expect(find.text('1 masal'), findsOneWidget);
      expect(find.text('30 masal'), findsOneWidget);
      expect(find.text('₺24,99'), findsOneWidget);
      expect(find.text('₺499,99'), findsOneWidget);
      expect(find.text('tanesi ₺20,00'), findsOneWidget, reason: '5 masal: 99,99 / 5');
      expect(find.text('tanesi ₺18,00'), findsOneWidget, reason: '10 masal: 179,99 / 10');
      expect(find.text('tanesi ₺16,67'), findsOneWidget, reason: '30 masal: 499,99 / 30');
      expect(find.textContaining('tanesi ₺24'), findsNothing, reason: 'tek masalda "tanesi" yazılmaz');
      expect(find.textContaining('Google Play ile güvenle'), findsOneWidget);
      expect(find.textContaining('yetişkin sorusu'), findsNothing);
      expect(find.textContaining('popüler'), findsNothing, reason: 'yönlendirici ifade yok (Aileler politikası)');
      await tester.tap(find.text('Şimdi değil'));
      await tester.pumpAndSettle();
      expect(results, [false]);
      expect(billing.bought, isEmpty);
    });

    testWidgets('seçilen paket satın alınır: 10 masallık paket → masal_10 ve "10 masal hakkınız eklendi" bildirimi', (tester) async {
      _phone(tester);
      final billing = FakeBilling();
      final results = await _host(tester, (c) => CreditsPaywall.offer(c, credits: _three, billing: billing));
      await tester.tap(packTile('masal_10'));
      await tester.pumpAndSettle();
      expect(billing.bought, ['masal_10']);
      expect(find.text('10 masal hakkınız eklendi ✨'), findsOneWidget);
      expect(results, [true]);
    });

    testWidgets('mağazada etkin olmayan paket gösterilmez (ör. 30 masallık paket sonradan açılabilir)', (tester) async {
      _phone(tester);
      final billing = FakeBilling(products: fakeStorePacks.sublist(0, 3));
      await _host(tester, (c) => CreditsPaywall.offer(c, credits: _three, billing: billing));
      expect(packTile('masal_10'), findsOneWidget);
      expect(packTile('masal_30'), findsNothing);
      expect(find.text('Masal hakkı al'), findsNothing, reason: 'paketler varken tek düğme çıkmaz');
    });

    testWidgets('mağaza yoksa paket listesi yerine tek "Masal hakkı al" düğmesi; basınca anlaşılır mesaj', (tester) async {
      _phone(tester);
      final noStore = FakeBilling(products: const []);
      final results = await _host(tester, (c) => CreditsPaywall.offer(c, billing: noStore));
      expect(packTile('masal_1'), findsNothing);
      expect(find.textContaining('tarihinde hazır'), findsNothing, reason: 'tarih bilinmiyorsa yazılmaz');
      await tester.tap(find.text('Masal hakkı al'));
      await tester.pumpAndSettle();
      expect(find.text('Satın alma kullanılamıyor'), findsOneWidget);
      expect(noStore.bought, isEmpty);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(results, [false]);
    });
  });

  group('masal paketleri', () {
    test('paketler ve masal sayıları: 1, 5, 10, 30; kimlikteki sayı verilen hakka eşit', () {
      expect([for (final p in kStoryPacks) p.stories], [1, 5, 10, 30]);
      for (final p in kStoryPacks) {
        expect(p.id, 'masal_${p.stories}');
        expect(isStoryPackId(p.id), isTrue);
        expect(storiesInPack(p.id), p.stories);
      }
      expect(isStoryPackId('bedava_100'), isFalse);
      expect(storiesInPack('bedava_100'), isNull);
    });

    test('masal başı fiyat: mağazadan gelen sayıdan hesaplanır, Türkçe virgülle yazılır', () {
      expect(fakeStorePacks[1].perStoryPrice(5), '₺20,00');
      expect(fakeStorePacks[2].perStoryPrice(10), '₺18,00');
      expect(fakeStorePacks[3].perStoryPrice(30), '₺16,67');
      expect(const StoreProduct(id: 'masal_5', price: '₺99,99').perStoryPrice(5), isNull, reason: 'sayı yoksa uydurulmaz');
      expect(fakeStorePacks[1].perStoryPrice(0), isNull);
    });
  });

  group('Masal Haklarım ekranı', () {
    testWidgets('toplam, hoş geldin hediyesi, aylık masal tarihi ve satın alınanlar görünür', (tester) async {
      _phone(tester);
      final next = DateTime(DateTime.now().year, 12, 22);
      CreditsService.instance.state.value = CreditsState(
        total: 3,
        welcomeLeft: 2,
        paidCredits: 1,
        monthlyAvailable: false,
        nextMonthlyAt: next,
      );
      await tester.pumpWidget(MaterialApp(
        home: CreditsScreen(billing: FakeBilling(), loadCredits: () async => CreditsService.instance.state.value),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Masal Haklarım'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('masal yazabilirsiniz'), findsOneWidget);
      expect(find.text("3'ten 2 kaldı"), findsOneWidget);
      expect(find.text(formatTurkishDate(next)), findsOneWidget);
      expect(packTile('masal_1'), findsOneWidget);
      expect(packTile('masal_30'), findsOneWidget);
      expect(find.text('₺99,99'), findsOneWidget);
      expect(find.text('tanesi ₺20,00'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('silip yeniden yükleseniz de korunur'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('3 ücretsiz masal hediye'), findsOneWidget);
    });

    testWidgets('satın alma kartında "Kullanım koşulları" bağlantısı var ve açılır', (tester) async {
      _phone(tester);
      CreditsService.instance.state.value = _three;
      final opened = <Uri>[];
      await tester.pumpWidget(MaterialApp(
        home: CreditsScreen(
          billing: FakeBilling(),
          loadCredits: () async => CreditsService.instance.state.value,
          termsUrl: 'https://example.com/kosullar',
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
        ),
      ));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Kullanım koşulları'), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Kullanım koşulları')); // kart uzun: bağlantı ekranın kenarında kalabilir
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kullanım koşulları'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://example.com/kosullar')]);
    });

    testWidgets('aylık masal hazırsa "Hazır!"; hak yoksa "masal hakkınız kalmadı"', (tester) async {
      _phone(tester);
      CreditsService.instance.state.value = const CreditsState(total: 1, welcomeLeft: 0, paidCredits: 0, monthlyAvailable: true);
      await tester.pumpWidget(MaterialApp(
        home: CreditsScreen(billing: FakeBilling(), loadCredits: () async => CreditsService.instance.state.value),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Hazır!'), findsOneWidget);
      expect(find.text('Kullanıldı'), findsOneWidget);

      CreditsService.instance.state.value = const CreditsState(total: 0, welcomeLeft: 0, paidCredits: 0, monthlyAvailable: false);
      await tester.pump();
      expect(find.text('masal hakkınız kalmadı'), findsOneWidget);
    });

    testWidgets('paket satırı mağazayı açar; yarım kalanı tamamla düğmesi mağazaya sorar', (tester) async {
      _phone(tester);
      CreditsService.instance.state.value = _three;
      final billing = FakeBilling(restoreCredited: 1);
      await tester.pumpWidget(MaterialApp(
        home: CreditsScreen(billing: billing, loadCredits: () async => CreditsService.instance.state.value),
      ));
      await tester.pumpAndSettle();

      await tester.tap(packTile('masal_5'));
      await tester.pumpAndSettle();
      expect(find.text('Yetişkin Kapısı'), findsNothing);
      expect(billing.bought, ['masal_5']);

      await tester.pump(const Duration(seconds: 5)); // bildirim kapansın
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yarım kalan satın almayı tamamla'));
      await tester.pumpAndSettle();
      expect(billing.restoreCalls, 1);
      expect(find.text('Yarım kalan satın almanız tamamlandı ✨'), findsOneWidget);
    });

    testWidgets('haklar yüklenemezse anlaşılır mesaj ve Tekrar dene', (tester) async {
      _phone(tester);
      var calls = 0;
      await tester.pumpWidget(MaterialApp(
        home: CreditsScreen(
          billing: FakeBilling(),
          loadCredits: () async {
            calls++;
            if (calls > 1) CreditsService.instance.state.value = _three;
            return CreditsService.instance.state.value;
          },
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('şu an yüklenemedi'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('masal yazabilirsiniz'), findsOneWidget);
    });
  });

  group('menü rozeti', () {
    testWidgets('haklar bilinmiyorken görünmez; bilinince "3 masal hakkı"; hak yoksa "Masal hakkı al"', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: CreditsBadge(onTap: () {})))));
      expect(find.textContaining('masal hakkı'), findsNothing);
      CreditsService.instance.state.value = _three;
      await tester.pump();
      expect(find.text('3 masal hakkı'), findsOneWidget);
      CreditsService.instance.state.value = const CreditsState(total: 0, welcomeLeft: 0, paidCredits: 0, monthlyAvailable: false);
      await tester.pump();
      expect(find.text('Masal hakkı al'), findsOneWidget);
    });

    testWidgets('hiç değer yokken sunucuya sorulurken yerinde yükleniyor simgesi; cevap gelince sayı', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: CreditsBadge(onTap: () {})))));
      CreditsService.instance.loading.value = true;
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Masal haklarım yükleniyor'), findsOneWidget);
      CreditsService.instance.state.value = _three;
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing, reason: 'kayıtlı ya da gelen değer varsa beklenmez');
      expect(find.text('3 masal hakkı'), findsOneWidget);
      CreditsService.instance.state.value = null;
      CreditsService.instance.loading.value = false;
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing, reason: 'öğrenilemediyse rozet görünmez');
      expect(find.textContaining('masal hakkı'), findsNothing);
    });

    testWidgets('ana menüde rozet var; dokununca Masal Haklarım açılır', (tester) async {
      _phone(tester);
      CreditsService.instance.state.value = _three;
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('3 masal hakkı'), findsOneWidget);
      await tester.tap(find.text('3 masal hakkı'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(CreditsScreen), findsOneWidget);
    });
  });

  group('kayıtlı haklar (açılışta rozet sunucuyu beklemez)', () {
    test('sunucudan gelen değer telefona yazılır; uygulama yeniden açılınca aynen geri okunur', () async {
      final next = DateTime.utc(2026, 12, 23, 9, 30).toLocal();
      await CreditsService.instance.loadCached();
      expect(CreditsService.instance.state.value, isNull, reason: 'ilk açılışta kayıt yok');
      CreditsService.instance.debugCall = (name, data, {limitedUse = false}) async => {
            'accountTag': 'abc123',
            'credits': {
              'total': 2,
              'welcomeLeft': 1,
              'paidCredits': 1,
              'monthlyAvailable': false,
              'nextMonthlyAt': next.toUtc().toIso8601String(),
            },
          };
      await CreditsService.instance.refresh();
      await pumpEventQueue();
      final saved = CreditsService.instance.state.value;
      expect(saved?.total, 2);

      CreditsService.instance.debugReset(); // uygulama kapandı
      await CreditsService.instance.loadCached(); // yeniden açıldı
      expect(CreditsService.instance.state.value, saved);
      expect(CreditsService.instance.state.value?.nextMonthlyAt, next);
      expect(CreditsService.instance.accountTag, isNull, reason: 'hesap etiketi saklanmaz; satın almada sunucudan alınır');
    });

    test('masal yazınca ya da hak bitince gelen yeni değer de kaydedilir', () async {
      await CreditsService.instance.loadCached();
      CreditsService.instance.state.value = _three;
      CreditsService.instance.state.value = const CreditsState(total: 0, welcomeLeft: 0, paidCredits: 0, monthlyAvailable: false);
      await pumpEventQueue();
      CreditsService.instance.debugReset();
      await CreditsService.instance.loadCached();
      expect(CreditsService.instance.state.value?.total, 0);
    });

    test('kayıtlı değer, sunucudan gelmiş daha yeni değerin üstüne yazılmaz', () async {
      SharedPreferences.setMockInitialValues({'credits_cache_v1': jsonEncode(_three.toMap())});
      const fresh = CreditsState(total: 1, welcomeLeft: 0, paidCredits: 1, monthlyAvailable: false);
      CreditsService.instance.state.value = fresh;
      await CreditsService.instance.loadCached();
      expect(CreditsService.instance.state.value, fresh);
    });

    test('bozuk kayıt uygulamayı bozmaz: değer bilinmiyor sayılır', () async {
      SharedPreferences.setMockInitialValues({'credits_cache_v1': '{bozuk'});
      await CreditsService.instance.loadCached();
      expect(CreditsService.instance.state.value, isNull);
    });

    test('yükleniyor bilgisi: istek sürerken true, bitince (hata olsa da) false', () async {
      final gate = Completer<Map<String, dynamic>>();
      CreditsService.instance.debugCall = (name, data, {limitedUse = false}) => gate.future;
      final pending = CreditsService.instance.refresh();
      expect(CreditsService.instance.loading.value, isFalse, reason: 'ekran çizilirken bildirim gitmez');
      await pumpEventQueue();
      expect(CreditsService.instance.loading.value, isTrue);
      gate.completeError(Exception('internet yok'));
      expect(await pending, isNull);
      expect(CreditsService.instance.loading.value, isFalse);
    });
  });

  group('CreditsService (sunucu cevapları)', () {
    test('refresh: hak durumu ve hesap etiketi okunur; aynı anda gelen çağrılar tek isteğe birleşir', () async {
      var calls = 0;
      CreditsService.instance.debugCall = (name, data, {limitedUse = false}) async {
        calls++;
        expect(name, 'getCredits');
        expect(limitedUse, isFalse);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return {
          'accountTag': 'abc123',
          'credits': {'total': 3, 'welcomeLeft': 3, 'paidCredits': 0, 'monthlyAvailable': false},
        };
      };
      final results = await Future.wait([CreditsService.instance.refresh(), CreditsService.instance.refresh()]);
      expect(calls, 1);
      expect(results.first?.total, 3);
      expect(CreditsService.instance.accountTag, 'abc123');
      expect(CreditsService.instance.state.value?.welcomeLeft, 3);
    });

    test('refresh hata verirse null döner ve önceki değer korunur', () async {
      CreditsService.instance.state.value = _three;
      CreditsService.instance.debugCall = (name, data, {limitedUse = false}) async => throw FirebaseFunctionsException(code: 'unavailable', message: 'x');
      expect(await CreditsService.instance.refresh(), isNull);
      expect(CreditsService.instance.state.value, _three);
    });

    test('redeem: tek kullanımlık jetonla çağrılır; sonuçlar doğru sınıflandırılır', () async {
      Map<String, dynamic> reply = {};
      Object? error;
      CreditsService.instance.debugCall = (name, data, {limitedUse = false}) async {
        expect(name, 'redeemPurchase');
        expect(limitedUse, isTrue, reason: 'hak ekleyen çağrı tek kullanımlık App Check jetonu kullanmalı');
        expect(data, {'productId': kStoryProductId, 'purchaseToken': 'tok'});
        final e = error;
        if (e != null) throw e;
        return reply;
      };
      Future<RedeemResult> redeem() => CreditsService.instance.redeem(productId: kStoryProductId, purchaseToken: 'tok');

      reply = {'status': 'credited', 'consumed': true, 'credits': {'total': 4, 'paidCredits': 1}};
      var r = await redeem();
      expect(r.status, RedeemStatus.credited);
      expect(r.consumed, isTrue);
      expect(CreditsService.instance.state.value?.total, 4);

      reply = {'status': 'already', 'consumed': false};
      r = await redeem();
      expect(r.status, RedeemStatus.credited);
      expect(r.consumed, isFalse, reason: 'sunucu tüketemediyse uygulama tüketmeli');

      reply = {'status': 'pending'};
      expect((await redeem()).status, RedeemStatus.pending);

      for (final code in ['not-found', 'failed-precondition', 'permission-denied', 'invalid-argument']) {
        error = FirebaseFunctionsException(code: code, message: 'x');
        expect((await redeem()).status, RedeemStatus.rejected, reason: code);
      }
      error = FirebaseFunctionsException(code: 'permission-denied', message: 'x', details: {'reason': 'wrong-account'});
      expect((await redeem()).message, contains('başka bir cihazda'));

      for (final code in ['unavailable', 'internal', 'deadline-exceeded']) {
        error = FirebaseFunctionsException(code: code, message: 'x');
        expect((await redeem()).status, RedeemStatus.retryLater, reason: '$code: ödeme kaybolmamalı, sonra tekrar denenmeli');
      }
    });
  });

  group('iPhone (App Store)', () {
    final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

    tearDown(() {
      ParentalGate.debugRequiredOverride = null;
      ParentalGate.random = Random();
    });

    test('redeemAppStore: tek kullanımlık jetonla, yalnızca işlem numarası gönderilir; iade sebebi korunur', () async {
      Object? error;
      CreditsService.instance.debugCall = (name, data, {limitedUse = false}) async {
        expect(name, 'redeemAppStorePurchase');
        expect(limitedUse, isTrue);
        expect(data, {'productId': 'masal_5', 'transactionId': '2000000123'});
        final e = error;
        if (e != null) throw e;
        return {'status': 'credited', 'consumed': false, 'credits': {'total': 8, 'paidCredits': 5}};
      };
      Future<RedeemResult> redeem() => CreditsService.instance.redeemAppStore(productId: 'masal_5', transactionId: '2000000123');

      final r = await redeem();
      expect(r.status, RedeemStatus.credited);
      expect(r.consumed, isFalse, reason: 'App Store\'da işlemi uygulama bitirir');
      expect(CreditsService.instance.state.value?.paidCredits, 5);

      error = FirebaseFunctionsException(code: 'failed-precondition', message: 'x', details: {'reason': 'canceled'});
      final rejected = await redeem();
      expect(rejected.status, RedeemStatus.rejected);
      expect(rejected.reason, 'canceled');
      error = FirebaseFunctionsException(code: 'unavailable', message: 'x');
      expect((await redeem()).status, RedeemStatus.retryLater, reason: 'Apple\'a ulaşılamazsa ödeme kaybolmaz');
    });

    testWidgets('cihaz kimliği iPhone\'da iOS kimliğidir ve sunucuya platform "ios" olarak gider', (tester) async {
      expect(DeviceIdentity.platform, 'ios');
      DeviceIdentity.debugOverride = '0123456789abcdef0123456789abcdef';
      expect(await DeviceIdentity.deviceId(), '0123456789abcdef0123456789abcdef');
      DeviceIdentity.debugReset();
    }, variant: ios);

    testWidgets('satın almadan önce ebeveyn sorusu: vazgeçilirse mağazaya hiç gidilmez', (tester) async {
      _phone(tester);
      final billing = FakeBilling();
      final results = await _host(tester, (c) => CreditsPaywall.buyPack(c, kStoryProductId, billing: billing));
      expect(find.text('Ebeveyn onayı'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(billing.bought, isEmpty);
      expect(results, [false]);
    }, variant: ios);

    testWidgets('satın almadan önce ebeveyn sorusu: doğru cevapla App Store ödemesine geçilir', (tester) async {
      _phone(tester);
      ParentalGate.random = _FixedRandom(0); // 12 × 3
      final billing = FakeBilling();
      final results = await _host(tester, (c) => CreditsPaywall.buyPack(c, kStoryProductId, billing: billing));
      await tester.enterText(find.byKey(const Key('parental-gate-answer')), '36');
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();
      expect(billing.bought, [kStoryProductId]);
      expect(find.text('Masal hakkınız eklendi ✨'), findsOneWidget);
      expect(results, [true]);
    }, variant: ios);

    testWidgets('ödeme penceresi ve Masal Haklarım App Store\'u ve iPhone ayarını söyler; Google Play geçmez', (tester) async {
      _phone(tester);
      CreditsService.instance.state.value = _three;
      await tester.pumpWidget(MaterialApp(
        home: CreditsScreen(billing: FakeBilling(), loadCredits: () async => CreditsService.instance.state.value),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ödeme App Store ile yapılır.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Nasıl çalışır?'), 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ekran Süresi'), findsWidgets);
      expect(find.textContaining('ebeveyn sorusu'), findsWidgets);
      expect(find.textContaining('Google Play'), findsNothing);
      expect(find.textContaining('Play Store'), findsNothing);

      await tester.pumpWidget(MaterialApp(home: PaywallDialog(credits: _three, billing: FakeBilling())));
      await tester.pumpAndSettle();
      expect(find.text('Ödeme App Store ile güvenle yapılır.'), findsOneWidget);
    }, variant: ios);
  });

  test('Türkçe tarih: bu yıl içindeyse yılsız, değilse yıllı', () {
    final now = DateTime(2026, 11, 22);
    expect(formatTurkishDate(DateTime(2026, 12, 22), now: now), '22 Aralık');
    expect(formatTurkishDate(DateTime(2027, 1, 5), now: now), '5 Ocak 2027');
    expect(formatTurkishDate(DateTime(2026, 2, 1), now: now), '1 Şubat');
  });

  test('cihaz kimliği: Android dışında alınamaz (masal hakkı gösterilmez, uygulama çökmez)', () async {
    await expectLater(DeviceIdentity.androidId(), throwsA(isA<DeviceIdentityUnavailable>()));
    DeviceIdentity.debugOverride = 'a1b2c3d4e5f60718';
    expect(await DeviceIdentity.androidId(), 'a1b2c3d4e5f60718');
  });
}

/// Her zaman aynı sayıyı veren sahte rastgele üreteç (ebeveyn sorusunu sabitlemek için).
class _FixedRandom implements Random {
  final int value;

  _FixedRandom(this.value);

  @override
  int nextInt(int max) => value % max;

  @override
  double nextDouble() => 0;

  @override
  bool nextBool() => false;
}
