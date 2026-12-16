import 'dart:io';

import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/widgets/parental_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bir düğmeyle [action]'ı çalıştırıp sonucunu ekrana yazan küçük bir uygulama.
Widget _host(Future<Object?> Function(BuildContext) action) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              final result = await action(context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('SONUÇ: $result')));
              }
            },
            child: const Text('AÇ'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('AÇ'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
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

  group('ebeveyn bilgilendirmesi', () {
    testWidgets('"Okudum, devam et" doğrudan onaylar (yetişkin sorusu YOK); onay kaydedilir ve true döner', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);
      expect(find.textContaining('yetişkin sorusu'), findsNothing, reason: 'metin artık yetişkin sorusundan söz etmemeli');

      await tester.tap(find.text('Okudum, devam et'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(await GlobalState.hasAcceptedParentalNotice(), isTrue);
      expect(find.text('SONUÇ: true'), findsOneWidget);
    });

    testWidgets('pencere AÇIK RIZA değil bilgilendirmedir (KVKK 2026/347): "onaylarsınız" demez; veri sorumlusunu ve kişisel bilgi uyarısını söyler',
        (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);
      expect(find.text('Ebeveyn bilgilendirmesi'), findsOneWidget);
      expect(find.text('Okudum, devam et'), findsOneWidget);
      expect(find.textContaining('onaylarsınız'), findsNothing);
      expect(find.textContaining('izin verdiğinizi'), findsNothing);
      expect(find.textContaining('Veri sorumlusu Albatix Software'), findsOneWidget);
      expect(find.textContaining('kişisel bilgiler yazmayın'), findsOneWidget);
      expect(find.textContaining('kullanım koşullarında'), findsOneWidget);
    });

    testWidgets('bilgilendirmeden Vazgeç: onay yok, false döner', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);
      await tester.tap(find.text('Vazgeç'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);
      expect(find.text('SONUÇ: false'), findsOneWidget);
    });

    testWidgets('resim hizmetini söyler: kime ne gider, telefon resmi oradan indirir, IP adresi', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);
      expect(find.textContaining('(fal.ai)'), findsOneWidget);
      expect(find.textContaining('görünüşünün ve sahnelerin tarifi'), findsOneWidget);
      expect(find.textContaining('Resimler telefona bizim sunucumuz üzerinden gelir'), findsOneWidget);
      expect(find.textContaining('IP adresi'), findsNothing, reason: 'telefon resim hizmetine bağlanmıyor');
      expect(find.textContaining('metni (çocuğun adı çıkarılarak) ve varsa resimleri'), findsOneWidget);
    });

    testWidgets('eski sürüm (v1-v5) onayları geçerli SAYILMAZ: metin değiştiği için yeniden sorulur', (tester) async {
      SharedPreferences.setMockInitialValues({for (var v = 1; v <= 5; v++) 'parental_notice_v${v}_accepted': true});
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);
    });
  });

  test('uygulamada yetişkin kapısı HİÇBİR yerde yok (kullanıcı kararı)', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final source = f.readAsStringSync();
      if (source.contains('ParentalGate') || source.contains('Yetişkin Kapısı')) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });
}
