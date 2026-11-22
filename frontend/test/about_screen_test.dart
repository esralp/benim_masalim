import 'dart:io';

import 'package:benim_masalim/presentation/screens/about_screen.dart';
import 'package:benim_masalim/presentation/widgets/parental_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

const _policy = 'https://example.com/gizlilik';

Future<void> _pumpAbout(
  WidgetTester tester, {
  String url = '',
  String email = '',
  Future<bool> Function(Uri)? open,
}) async {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: AboutScreen(privacyPolicyUrl: url, contactEmail: email, openUrl: open ?? (_) async => true),
  ));
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await tester.pump();
}

/// Backend'deki sabitin değerini okur (ör. REPORT_TTL_DAYS). Metinler bunlarla aynı kalmalı.
int _backendDays(String name) {
  final source = File('../backend/functions/index.js').readAsStringSync();
  final m = RegExp('const $name = (\\d+);').firstMatch(source);
  expect(m, isNotNull, reason: 'backend/functions/index.js içinde $name bulunamadı; bu test güncellenmeli');
  return int.parse(m!.group(1)!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    GoogleFonts.berkshireSwash();
    GoogleFonts.fredoka(fontWeight: FontWeight.w600);
    await GoogleFonts.pendingFonts();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('gizlilik politikası bağlantısı', () {
    testWidgets('adres boşken, https değilken ya da bozukken HİÇBİR bağlantı gösterilmez', (tester) async {
      for (final url in ['', 'http://example.com/gizlilik', 'ftp://example.com', 'example.com/gizlilik', 'https://', 'javascript:alert(1)']) {
        await _pumpAbout(tester, url: url);
        expect(find.text('Gizlilik politikası'), findsNothing, reason: '"$url" bağlantı olarak sunulmamalı');
        expect(find.text('Gizlilik politikasını aç'), findsNothing, reason: '"$url"');
      }
    });

    testWidgets('geçerli https adresi: bölüm ve düğme görünür', (tester) async {
      await _pumpAbout(tester, url: _policy);
      await _scrollTo(tester, find.text('Gizlilik politikasını aç'));
      expect(find.text('Gizlilik politikası'), findsOneWidget);
      expect(find.textContaining(_policy), findsOneWidget);
    });

    testWidgets('düğme tarayıcıyı HEMEN açmaz: önce yetişkin kapısı; doğru cevaptan sonra açar', (tester) async {
      final opened = <Uri>[];
      await _pumpAbout(tester, url: _policy, open: (u) async {
        opened.add(u);
        return true;
      });
      await _scrollTo(tester, find.text('Gizlilik politikasını aç'));

      await tester.tap(find.text('Gizlilik politikasını aç'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Yetişkin Kapısı'), findsOneWidget);
      expect(opened, isEmpty, reason: 'kapı geçilmeden bağlantı açılmamalı');

      await solveParentalGate(tester);
      expect(opened, [Uri.parse(_policy)]);
    });

    testWidgets('kapıdan Vazgeç ya da yanlış cevap bağlantıyı AÇMAZ', (tester) async {
      final opened = <Uri>[];
      await _pumpAbout(tester, url: _policy, open: (u) async {
        opened.add(u);
        return true;
      });
      await _scrollTo(tester, find.text('Gizlilik politikasını aç'));

      await tester.tap(find.text('Gizlilik politikasını aç'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byType(TextField), '${parentalGateAnswer(tester) + 1}');
      await tester.tap(find.text('Devam'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened, isEmpty, reason: 'yanlış cevap');

      await tester.tap(find.text('Vazgeç'));
      await tester.pump(); // kapanış animasyonu bu karede başlar
      await tester.pump(const Duration(milliseconds: 400));
      expect(opened, isEmpty, reason: 'vazgeçildi');
      expect(find.text('Yetişkin Kapısı'), findsNothing);
    });

    testWidgets('bağlantı açılamazsa (false ya da hata) anlaşılır bir mesaj gösterilir, uygulama çökmez', (tester) async {
      for (final failure in <Future<bool> Function(Uri)>[(_) async => false, (_) async => throw Exception('platform hatası')]) {
        await _pumpAbout(tester, url: _policy, open: failure);
        await _scrollTo(tester, find.text('Gizlilik politikasını aç'));
        await tester.tap(find.text('Gizlilik politikasını aç'));
        await tester.pump(const Duration(milliseconds: 400));
        await solveParentalGate(tester);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('Bağlantı açılamadı'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 6));
      }
    });
  });

  group('iletişim ve silme', () {
    testWidgets('iletişim adresi yokken bölüm gösterilmez; varken hem "İletişim" hem "Silmek için" içinde görünür', (tester) async {
      await _pumpAbout(tester);
      expect(find.text('İletişim'), findsNothing);
      expect(find.textContaining('silinmesini istemek için'), findsNothing);

      await _pumpAbout(tester, email: 'destek@example.com');
      await _scrollTo(tester, find.textContaining('silinmesini istemek için'));
      expect(find.textContaining('destek@example.com'), findsWidgets);
      await _scrollTo(tester, find.text('İletişim'));
      expect(find.text('destek@example.com'), findsOneWidget);
    });

    testWidgets('silme metni gerçeği söyler: son profil silinemez, her şeyi silmek için uygulamayı kaldırmak gerekir', (tester) async {
      await _pumpAbout(tester);
      await _scrollTo(tester, find.textContaining('en az bir profil kalmak zorundadır'));
      expect(find.textContaining('uygulamayı'), findsWidgets);
    });
  });

  group('veri metinleri gerçeğe uygun', () {
    testWidgets('"Verileriniz nerede?": sağlayıcı adı, yurt dışı işleme ve saklama süreleri açıkça yazıyor', (tester) async {
      await _pumpAbout(tester);
      expect(find.textContaining('(Anthropic)'), findsOneWidget);
      expect(find.textContaining('Türkiye dışındaki'), findsOneWidget);
      expect(find.textContaining('Teknik hata kayıtlarına masal metni ve başlığı yazılmaz'), findsOneWidget);
      expect(find.textContaining('Çocuğun adı telefondan hiç çıkmaz'), findsOneWidget);
      expect(find.textContaining('çocuğun adı çıkarılarak'), findsOneWidget);
    });

    testWidgets('saklama süreleri backend sabitleriyle AYNI: değişirse bu test başarısız olur', (tester) async {
      final usageDays = _backendDays('USAGE_TTL_DAYS');
      final reportDays = _backendDays('REPORT_TTL_DAYS');

      await _pumpAbout(tester);
      expect(find.textContaining('Yaklaşık $usageDays gün sonra otomatik silinir'), findsOneWidget,
          reason: 'Hakkında metni günlük sayaç süresini ($usageDays gün) söylemeli');
      expect(find.textContaining('$reportDays gün sonra otomatik silinir'), findsOneWidget,
          reason: 'Hakkında metni bildirim süresini ($reportDays gün) söylemeli');
    });

    testWidgets('masal hakları ve satın alma kayıtlarının süreleri backend (ledger.js) ile AYNI', (tester) async {
      final ledger = File('../backend/functions/ledger.js').readAsStringSync();
      int days(String name) => int.parse(RegExp('const $name = (\\d+);').firstMatch(ledger)!.group(1)!);
      expect(days('ACCOUNT_RETENTION_DAYS'), 730, reason: 'metin "2 yıl" diyor');
      expect(days('PURCHASE_RETENTION_DAYS'), 730, reason: 'metin "2 yıl" diyor');

      await _pumpAbout(tester);
      expect(find.textContaining('2 yıl kullanılmazsa otomatik silinir'), findsOneWidget);
      expect(find.textContaining('${days('BINDING_RETENTION_DAYS')} gün sonra'), findsOneWidget);
      expect(find.textContaining('kart bilgilerinizi Google işler'), findsOneWidget);
      await _scrollTo(tester, find.textContaining('3 ücretsiz masal'));
      expect(find.textContaining('3 ücretsiz masal'), findsOneWidget);
    });

    testWidgets('ebeveyn bilgilendirmesi de bildirim süresini backend ile aynı söyler', (tester) async {
      final reportDays = _backendDays('REPORT_TTL_DAYS');
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(onPressed: () => ParentalNotice.ensureAccepted(context), child: const Text('AÇ')),
        ),
      ));
      await tester.tap(find.text('AÇ'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('$reportDays gün saklanır'), findsOneWidget);
    });
  });
}
