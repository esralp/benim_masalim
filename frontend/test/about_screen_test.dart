import 'dart:io';

import 'package:senin_masalin/presentation/screens/about_screen.dart';
import 'package:senin_masalin/presentation/widgets/parental_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';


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

/// "Verileriniz nerede?" bölümünün ayrıntısını açar.
Future<void> _expandData(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Devamını oku'));
  await tester.tap(find.text('Devamını oku'));
  await tester.pump(const Duration(milliseconds: 400));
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

    testWidgets('geçerli https adresi: bölüm ve düğme görünür; ham adres ekranda yazmaz', (tester) async {
      await _pumpAbout(tester, url: _policy);
      await _scrollTo(tester, find.text('Gizlilik politikasını aç'));
      expect(find.text('Gizlilik politikası'), findsOneWidget);
      expect(find.textContaining('https://'), findsNothing, reason: 'teknik adres yerine yalnızca düğme');
      expect(find.textContaining('tarayıcıda açılır'), findsNothing);
    });

    test('bağlantılar uygulamanın içinde açılır (Custom Tabs), Chrome\'a atılmaz', () {
      expect(kLinkLaunchMode, LaunchMode.inAppBrowserView);
    });

    testWidgets('kullanım koşulları: bölüm ve düğme görünür, bağlantıyı açar; adres https değilse gösterilmez', (tester) async {
      final opened = <Uri>[];
      tester.view.physicalSize = const Size(390, 844) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: AboutScreen(
          privacyPolicyUrl: _policy,
          termsUrl: 'https://example.com/kosullar',
          contactEmail: '',
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await _scrollTo(tester, find.text('Kullanım koşullarını aç'));
      expect(find.text('Kullanım koşulları'), findsOneWidget);
      await tester.tap(find.text('Kullanım koşullarını aç'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened, [Uri.parse('https://example.com/kosullar')]);

      await tester.pumpWidget(MaterialApp(home: AboutScreen(privacyPolicyUrl: _policy, termsUrl: 'http://example.com', contactEmail: '')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Kullanım koşullarını aç'), findsNothing);
    });

    testWidgets('veri silme adımları: "Silmek için" bölümünde düğme bağlantıyı açar; adres https değilse yok', (tester) async {
      final opened = <Uri>[];
      tester.view.physicalSize = const Size(390, 844) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: AboutScreen(
          privacyPolicyUrl: '',
          termsUrl: '',
          dataDeletionUrl: 'https://example.com/veri-silme',
          contactEmail: '',
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await _scrollTo(tester, find.text('Veri silme adımlarını aç'));
      await tester.tap(find.text('Veri silme adımlarını aç'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened, [Uri.parse('https://example.com/veri-silme')]);

      await tester.pumpWidget(const MaterialApp(
        home: AboutScreen(privacyPolicyUrl: '', termsUrl: '', dataDeletionUrl: '', contactEmail: ''),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Veri silme adımlarını aç'), findsNothing);
    });

    test('uygulamadaki adresler yayınlanan metinlerle aynı: politika koşullara, koşullar politikaya bağlanır', () {
      final policy = File('../backend/hosting/gizlilik.html').readAsStringSync();
      final terms = File('../backend/hosting/kullanim-kosullari.html').readAsStringSync();
      expect(isHttpsLink(kPrivacyPolicyUrl), isTrue);
      expect(isHttpsLink(kTermsUrl), isTrue);
      expect(policy.contains(kTermsUrl), isTrue, reason: 'gizlilik politikası kullanım koşullarına bağlanmalı');
      expect(terms.contains(kPrivacyPolicyUrl), isTrue, reason: 'kullanım koşulları gizlilik politikasına bağlanmalı');
      expect(policy.contains('Esenyurt/İstanbul') && terms.contains('Esenyurt/İstanbul'), isTrue);
      expect(kProviderInfo, contains('Esenyurt/İstanbul'));
    });

    testWidgets('sesler: CC BY lisanslı metal sesin sahibi, kaynağı ve lisansı yazıyor (lisans şartı)', (tester) async {
      await _pumpAbout(tester);
      final credit = find.textContaining('"Metal Click", mobeyee');
      await _scrollTo(tester, credit);
      expect(credit, findsOneWidget);
      expect(find.textContaining('freesound.org/people/mobeyee/sounds/394500'), findsOneWidget);
      expect(find.textContaining('Creative Commons Attribution 3.0'), findsOneWidget);
    });

    testWidgets('iletişim bölümü hizmet sağlayıcının unvanını ve adresini gösterir', (tester) async {
      await _pumpAbout(tester, email: 'destek@example.com');
      await _scrollTo(tester, find.text('İletişim'));
      expect(find.textContaining('Albatix Software'), findsWidgets);
      expect(find.textContaining('Esenyurt/İstanbul'), findsOneWidget);
    });

    testWidgets('düğme bağlantıyı doğrudan tarayıcıda açar (yetişkin sorusu yok)', (tester) async {
      final opened = <Uri>[];
      await _pumpAbout(tester, url: _policy, open: (u) async {
        opened.add(u);
        return true;
      });
      await _scrollTo(tester, find.text('Gizlilik politikasını aç'));

      await tester.tap(find.text('Gizlilik politikasını aç'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(opened, [Uri.parse(_policy)]);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('bağlantı açılamazsa (false ya da hata) anlaşılır bir mesaj gösterilir, uygulama çökmez', (tester) async {
      for (final failure in <Future<bool> Function(Uri)>[(_) async => false, (_) async => throw Exception('platform hatası')]) {
        await _pumpAbout(tester, url: _policy, open: failure);
        await _scrollTo(tester, find.text('Gizlilik politikasını aç'));
        await tester.tap(find.text('Gizlilik politikasını aç'));
        await tester.pump(const Duration(milliseconds: 400));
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
      expect(find.textContaining('destek@example.com'), findsWidgets);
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
      // Özet her zaman görünür.
      expect(find.textContaining('(Anthropic)'), findsOneWidget);
      expect(find.textContaining('Türkiye dışındaki'), findsOneWidget);
      // Ayrıntı kapalı başlar, "Devamını oku" ile açılır, "Daha az göster" ile kapanır.
      expect(find.textContaining('Teknik hata kayıtlarına'), findsNothing);
      await _expandData(tester);
      expect(find.text('Daha az göster'), findsOneWidget);
      expect(find.textContaining('Teknik hata kayıtlarına masal metni ve başlığı yazılmaz'), findsOneWidget);
      expect(find.textContaining('Çocuğun adı bize ve yapay zekâ hizmetine hiç gönderilmez'), findsOneWidget);
      expect(find.textContaining('çocuğun adı çıkarılarak'), findsOneWidget);
    });

    testWidgets('resimli masal: resim hizmeti, resmin sunucumuzdan geldiği, saklama ve hak iadesi açıkça yazıyor', (tester) async {
      await _pumpAbout(tester);
      expect(find.textContaining('resimli masallarda resimleri de yapay zekâ çizer'), findsOneWidget);
      expect(find.textContaining('(fal.ai)'), findsOneWidget);
      expect(find.textContaining('resimler telefona bizim sunucumuz üzerinden gelir'), findsOneWidget);
      await _expandData(tester);
      expect(find.textContaining('Telefonunuz resim hizmetine bağlanmaz'), findsOneWidget);
      expect(find.textContaining('90 güne kadar saklayabilir'), findsOneWidget);
      expect(find.textContaining('IP adresini görür'), findsNothing, reason: 'telefon resim hizmetine bağlanmıyor');
      expect(find.textContaining('varsa resimleri (çocuğun adı çıkarılarak)'), findsNothing);
      expect(find.textContaining('(çocuğun adı çıkarılarak), varsa resimleri'), findsOneWidget);
      expect(find.textContaining('2 gün sonra otomatik silinir'), findsOneWidget, reason: 'masal isteği kaydı');
      await _scrollTo(tester, find.textContaining('resimlerden biri bile çizilemezse'));
      expect(find.textContaining('resimlerden biri bile çizilemezse'), findsOneWidget);
    });

    testWidgets('saklama süreleri backend sabitleriyle AYNI: değişirse bu test başarısız olur', (tester) async {
      final usageDays = _backendDays('USAGE_TTL_DAYS');
      final reportDays = _backendDays('REPORT_TTL_DAYS');

      await _pumpAbout(tester);
      await _expandData(tester);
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
      await _expandData(tester);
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

  group('iPhone', () {
    final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

    testWidgets('yedekleme iCloud, satın alma App Store; Google ve Play Store geçmez', (tester) async {
      await _pumpAbout(tester, url: _policy, email: 'a@b.c');
      await _expandData(tester);
      final all = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? t.textSpan?.toPlainText() ?? '').join('\n');
      final selectable = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
          .join('\n');
      final text = '$all\n$selectable';
      expect(text, contains('iCloud'));
      expect(text, contains('App Store işlem numarası'));
      expect(text, contains('App Store üzerinden masal hakkı'));
      expect(text, contains('ebeveyn sorusu'));
      expect(text, isNot(contains('Google')));
      expect(text, isNot(contains('Play Store')));
      // Saklama süreleri platformdan bağımsız aynı kalır.
      expect(text, contains('2 yıl sonra otomatik silinir'));
    }, variant: ios);

    testWidgets('gizlilik politikası bağlantısı ebeveyn sorusundan geçmeden AÇILMAZ', (tester) async {
      final opened = <Uri>[];
      await _pumpAbout(tester, url: _policy, open: (u) async {
        opened.add(u);
        return true;
      });
      await _scrollTo(tester, find.text('Gizlilik politikasını aç'));
      await tester.tap(find.text('Gizlilik politikasını aç'));
      await tester.pumpAndSettle();
      expect(find.text('Ebeveyn onayı'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
    }, variant: ios);
  });
}
