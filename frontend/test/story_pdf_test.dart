import 'package:benim_masalim/services/story_pdf.dart';
import 'package:benim_masalim/services/story_pdf_export.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;

String words(int count) {
  const sample = ['Ela', 'ormanda', 'küçük', 'bir', 'tilkiyle', 'karşılaştı', 've', 'birlikte', 'şarkı', 'söylediler.'];
  return List.generate(count, (i) => sample[i % sample.length]).join(' ');
}

/// Yaşa göre masal uzunluğu: 60-80, 100-130, 130-160 kelime; dört paragraf.
String story(int wordsPerPage) =>
    List.generate(4, (_) => words(wordsPerPage ~/ 4)).join('\n\n');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('dosya adı', () {
    final date = DateTime(2026, 11, 30);

    test('yalnızca masalın adı ve tarih', () {
      expect(StoryPdf.fileName('Orman Macerası', date), 'Orman Macerası - 30.11.2026.pdf');
      expect(StoryPdf.fileName('Kamp Macerası', DateTime(2027, 1, 5)), 'Kamp Macerası - 05.01.2027.pdf');
    });

    test('dosya adında kullanılamayan işaretler temizlenir', () {
      expect(StoryPdf.fileName('Ay/Güneş: "Yol"? <Masal>|*', date), 'Ay Güneş Yol Masal - 30.11.2026.pdf');
      expect(StoryPdf.fileName('..gizli', date), 'gizli - 30.11.2026.pdf');
      expect(StoryPdf.fileName('  \n ', date), 'Masal - 30.11.2026.pdf');
    });

    test('çok uzun ad kısaltılır', () {
      final name = StoryPdf.fileName('Ş' * 200, date);
      expect(name, '${'Ş' * 80} - 30.11.2026.pdf');
    });
  });

  group('PDF', () {
    late StoryPdfAssets assets;
    late Uint8List photo;

    setUpAll(() async {
      assets = await StoryPdfExporter.loadAssets();
      // Gerçek bir JPEG (fal.ai resimleri de JPEG); boyutu ölçmek için yeterli.
      final data = await rootBundle.load('assets/images/arkaplan.jpg');
      photo = data.buffer.asUint8List();
    });

    StoryPdfInput input({int wordsPerPage = 120, List<Uint8List?>? images, List<String>? texts}) => StoryPdfInput(
          title: 'Orman Macerası',
          pages: [
            for (var i = 0; i < 4; i++)
              StoryPdfPage(text: texts?[i] ?? story(wordsPerPage), image: images == null ? photo : images[i]),
          ],
          assets: assets,
        );

    test('kapaksız, masalın dört sayfası = dört A4 sayfa', () async {
      final doc = StoryPdf.document(input());
      final bytes = await doc.save();
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(doc.document.pdfPageList.pages, hasLength(4));
      for (final page in doc.document.pdfPageList.pages) {
        expect(page.pageFormat, PdfPageFormat.a4);
      }
      // Dört resimli masal paylaşılabilecek kadar küçük kalsın.
      expect(bytes.length, lessThan(4 * 1024 * 1024));
      // ignore: avoid_print
      print('PDF boyutu: ${(bytes.length / 1024).round()} KB');
    });

    test('kısa masalda resim en büyük, yazı en büyük', () {
      for (final plan in StoryPdf.plans(input(wordsPerPage: 70))) {
        expect(plan.imageSide, 400);
        expect(plan.fontSize, 15);
        expect(plan.shrunk, isFalse);
      }
    });

    test('uzun masal da tek sayfaya sığar: önce resim, sonra yazı küçülür', () {
      final medium = StoryPdf.plans(input(wordsPerPage: 160));
      final long = StoryPdf.plans(input(wordsPerPage: 250));
      for (var i = 0; i < 4; i++) {
        expect(medium[i].shrunk, isFalse);
        expect(medium[i].fontSize, 15, reason: '160 kelimelik sayfada yazı küçülmez');
        expect(medium[i].imageSide, lessThan(400));
        expect(long[i].shrunk, isFalse);
        expect(long[i].imageSide, lessThanOrEqualTo(medium[i].imageSide!));
        expect(long[i].fontSize, lessThan(15));
        expect(long[i].fontSize, greaterThanOrEqualTo(11));
      }
      // Çok uzun metin (beklenmez) yine aynı sayfada kalır; küçültülerek.
      final huge = StoryPdf.plans(input(wordsPerPage: 600));
      expect(huge.every((plan) => plan.shrunk), isTrue);
    });

    test('resmi olmayan sayfa yalnızca metin; bozuk resim dosyası masalı durdurmaz', () async {
      final broken = Uint8List.fromList(List.filled(64, 7));
      final doc = input(images: [photo, null, broken, photo]);
      final plans = StoryPdf.plans(doc);
      expect(plans[0].imageSide, isNotNull);
      expect(plans[1].imageSide, isNull);
      expect(plans[2].imageSide, isNull);
      expect(plans[3].imageSide, isNotNull);
      final bytes = await StoryPdf.build(doc);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('yazı tipinde olmayan karakterler (emoji) PDF\'i bozmaz', () async {
      final texts = List.filled(4, 'Ela 🦊 tilkiyle “şarkı” söyledi… Güneş ✨ doğdu — İyi geceler!');
      final bytes = await StoryPdf.build(input(texts: texts));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });
  });
}
