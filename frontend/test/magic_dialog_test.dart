import 'dart:io';

import 'package:benim_masalim/presentation/widgets/magic_dialog.dart';
import 'package:benim_masalim/presentation/widgets/magic_icon_button.dart';
import 'package:benim_masalim/presentation/widgets/magic_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Pencereyi bir düğmeyle açan küçük bir uygulama.
Future<void> _openDialog(WidgetTester tester, WidgetBuilder dialog) async {
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => showDialog<void>(context: context, builder: dialog),
            child: const Text('AÇ'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('AÇ'));
  await tester.pumpAndSettle();
}

void phone(WidgetTester t, double w, double h, {double scale = 1.0}) {
  t.view.physicalSize = Size(w, h) * 2;
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    GoogleFonts.berkshireSwash();
    GoogleFonts.fredoka(fontWeight: FontWeight.w600);
    await GoogleFonts.pendingFonts();
  });

  group('MagicDialog', () {
    testWidgets('başlık, metin ve eylemler görünür; eylemler çalışır', (tester) async {
      var confirmed = 0;
      await _openDialog(
        tester,
        (ctx) => MagicDialog(
          title: 'Başlık',
          message: 'Açıklama metni',
          actions: [
            MagicDialogAction('Vazgeç', () => Navigator.of(ctx).pop()),
            MagicDialogAction('Tamam', () {
              confirmed++;
              Navigator.of(ctx).pop();
            }, kind: MagicActionKind.primary),
          ],
        ),
      );

      expect(find.text('Başlık'), findsOneWidget);
      expect(find.text('Açıklama metni'), findsOneWidget);

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(confirmed, 1);
      expect(find.text('Başlık'), findsNothing, reason: 'eylemden sonra pencere kapanmalı');
    });

    testWidgets('iki eylem yan yana dizilir', (tester) async {
      await _openDialog(
        tester,
        (ctx) => MagicDialog(
          title: 'İki',
          message: 'm',
          actions: [MagicDialogAction('Sol', () {}), MagicDialogAction('Sağ', () {}, kind: MagicActionKind.primary)],
        ),
      );
      final left = tester.getRect(find.text('Sol'));
      final right = tester.getRect(find.text('Sağ'));
      expect((left.center.dy - right.center.dy).abs(), lessThan(2), reason: 'aynı satırda olmalı');
      expect(right.center.dx, greaterThan(left.center.dx));
    });

    testWidgets('üç eylem alt alta dizilir (verilen sırayla)', (tester) async {
      await _openDialog(
        tester,
        (ctx) => MagicDialog(
          title: 'Üçlü pencere',
          message: 'm',
          actions: [
            MagicDialogAction('Birinci', () {}, kind: MagicActionKind.primary),
            MagicDialogAction('İkinci', () {}),
            MagicDialogAction('Üçüncü', () {}, kind: MagicActionKind.danger),
          ],
        ),
      );
      final ys = [for (final t in ['Birinci', 'İkinci', 'Üçüncü']) tester.getRect(find.text(t)).center.dy];
      expect(ys[0], lessThan(ys[1]));
      expect(ys[1], lessThan(ys[2]));
    });

    testWidgets('dar ekranda ve büyük yazı ayarında taşma yok; uzun metin kaydırılır, eylemler her zaman görünür',
        (tester) async {
      phone(tester, 320, 568, scale: 1.6);
      final long = List.generate(30, (i) => 'Bu uzun bir açıklama satırıdır ($i).').join(' ');
      await _openDialog(
        tester,
        (ctx) => MagicDialog(
          icon: Icons.family_restroom_rounded,
          title: 'Ebeveynler için kısa bilgi',
          message: long,
          actions: [
            MagicDialogAction('Anladım, devam et', () {}, kind: MagicActionKind.primary),
            MagicDialogAction('Daha fazla bilgi', () {}),
            MagicDialogAction('Vazgeç', () {}, kind: MagicActionKind.link),
          ],
        ),
      );

      expect(tester.takeException(), isNull, reason: 'taşma/hata');
      for (final label in ['Anladım, devam et', 'Daha fazla bilgi', 'Vazgeç']) {
        final r = tester.getRect(find.text(label));
        expect(Rect.fromLTWH(0, 0, 320, 568).contains(r.center), isTrue, reason: '"$label" ekranda değil ($r)');
      }
    });

    testWidgets('uzun etiket (ör. "Anladım, devam et") iki eylemli satırda kırpılmaz, küçülerek sığar', (tester) async {
      phone(tester, 320, 568, scale: 1.3);
      await _openDialog(
        tester,
        (ctx) => MagicDialog(
          title: 'T',
          message: 'm',
          actions: [
            MagicDialogAction('Kaydetmeden çık', () {}, kind: MagicActionKind.danger),
            MagicDialogAction('Anladım, devam et', () {}, kind: MagicActionKind.primary),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.getRect(find.text('Anladım, devam et'));
      final button = tester.getRect(find.ancestor(of: find.text('Anladım, devam et'), matching: find.byType(FittedBox)).first);
      expect(text.left >= button.left - 0.5 && text.right <= button.right + 0.5, isTrue, reason: 'yazı butonun dışına taşmış');
    });

    testWidgets('message ve content birlikte verilemez', (tester) async {
      expect(
        () => MagicDialog(title: 'x', message: 'a', content: const SizedBox(), actions: const []),
        throwsAssertionError,
      );
    });
  });

  group('showMagicSnack', () {
    testWidgets('mesajı koyu ahşap zeminli, altın çerçeveli şeritle gösterir; yenisi eskisinin yerine geçer', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(onPressed: () => showMagicSnack(ScaffoldMessenger.of(context), 'Birinci'), child: const Text('A')),
                  ElevatedButton(onPressed: () => showMagicSnack(ScaffoldMessenger.of(context), 'İkinci'), child: const Text('B')),
                ],
              ),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('A'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Birinci'), findsOneWidget);

      final snack = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snack.backgroundColor, const Color(0xFF5C3A16));
      expect(snack.behavior, SnackBarBehavior.floating);
      expect((snack.shape as RoundedRectangleBorder).side.color, const Color(0xFFD9B45C));

      await tester.tap(find.text('B'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('İkinci'), findsOneWidget);
      expect(find.text('Birinci'), findsNothing, reason: 'eski şerit kuyrukta beklememeli');
    });
  });

  group('MagicIconButton', () {
    testWidgets('dokununca çalışır, ipucu metni vardır ve parmak için yeterince büyüktür', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: MagicIconButton(icon: Icons.info_outline_rounded, tooltip: 'Hakkında', onTap: () => taps++),
          ),
        ),
      ));

      expect(find.byTooltip('Hakkında'), findsOneWidget);
      final size = tester.getSize(find.byType(MagicIconButton));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));

      await tester.tap(find.byTooltip('Hakkında'));
      expect(taps, 1);
    });
  });

  group('tasarım kuralı', () {
    // Uygulamadaki bütün uyarılar tek tasarımla görünsün: varsayılan (beyaz) AlertDialog ve
    // varsayılan SnackBar bir daha geri gelmesin.
    test('lib içinde varsayılan AlertDialog/SnackBar kullanılmaz (MagicDialog / showMagicSnack kullanılır)', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final source = entity.readAsStringSync();
        if (RegExp(r'\bAlertDialog\(').hasMatch(source)) offenders.add('$path: AlertDialog');
        // SnackBar'ın tek doğru kurulduğu yer magic_snack.dart.
        if (!path.endsWith('widgets/magic_snack.dart') && RegExp(r'\bSnackBar\(').hasMatch(source)) {
          offenders.add('$path: SnackBar');
        }
      }
      expect(offenders, isEmpty, reason: 'Şunlar uygulamanın tasarımına uymayan varsayılan bileşenleri kullanıyor: $offenders');
    });

    test('ekranlarda tema dışı düz siyah geri oku kalmadı (MagicIconButton.back kullanılır)', () {
      final offenders = <String>[];
      for (final entity in Directory('lib/presentation').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        if (RegExp(r'Icons\.chevron_left,\s*color:\s*Colors\.black').hasMatch(source)) {
          offenders.add(entity.path.replaceAll('\\', '/'));
        }
      }
      expect(offenders, isEmpty, reason: 'Siyah geri oku kullanan ekranlar: $offenders');
    });

    test('kullanıcıya gösterilen mesajlara ham hata metni ("\$e") konmaz', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final userFacing = line.contains('showMagicSnack') || line.contains('_snack(') || line.contains('Text(');
          if (userFacing && (line.contains(r'$e') || line.contains('e.toString()'))) {
            offenders.add('${entity.path.replaceAll('\\', '/')}:${i + 1}');
          }
        }
      }
      expect(offenders, isEmpty, reason: 'Ham hata metni gösteren satırlar: $offenders');
    });
  });
}
