import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Masalın PDF hâli: okuma ekranıyla aynı görünüm (yıldızlı arka plan, altın çerçeveli resim,
/// yırtık parşömen üstünde Fredoka yazı), A4 dikey, kapaksız; masalın her sayfası bir PDF sayfası.
///
/// Saf Dart'tır (Flutter'a dokunmaz): telefonu dondurmamak için ayrı bir isolate'te çalıştırılır.
/// Resimlerin çözülmesi gibi Flutter işleri [StoryPdfAssets]'i hazırlayan tarafta yapılır.
abstract final class StoryPdf {
  static const PdfPageFormat format = PdfPageFormat.a4;

  /// Okuma ekranının son sayfasındaki notla aynı (emoji yerine küçük bir yıldız çizilir).
  static const String aiNoteIllustrated = 'Bu masal ve resimleri yapay zekâ ile hazırlandı.';
  static const String aiNote = 'Bu masal yapay zekâ ile yazıldı.';

  static Future<Uint8List> build(StoryPdfInput input) => document(input).save();

  @visibleForTesting
  static pw.Document document(StoryPdfInput input) => _StoryPdfBuilder(input).build();

  /// Sayfanın yerleşimi (resim boyu, yazı boyu); testler için.
  @visibleForTesting
  static List<StoryPdfPagePlan> plans(StoryPdfInput input) => _StoryPdfBuilder(input).plans();

  /// "Orman Macerası - 30.11.2026.pdf": yalnızca masalın adı ve tarih.
  ///
  /// Dosya adında kullanılamayan işaretler (/ \ : * ? " < > |) boşluğa çevrilir; çok uzun ad kısaltılır.
  static String fileName(String title, DateTime date) {
    var name = title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // Noktayla başlayan dosya Android'de gizli dosya sayılır.
    name = name.replaceFirst(RegExp(r'^[.\s]+'), '');
    if (name.runes.length > 80) name = String.fromCharCodes(name.runes.take(80)).trim();
    if (name.isEmpty) name = 'Masal';
    String two(int n) => n.toString().padLeft(2, '0');
    return '$name - ${two(date.day)}.${two(date.month)}.${date.year}.pdf';
  }
}

/// Flutter'ın çözdüğü bir resmin pikselleri (RGBA, ön çarpımsız alfa).
class PdfBitmap {
  const PdfBitmap(this.rgba, this.width, this.height);

  final Uint8List rgba;
  final int width;
  final int height;
}

/// Uygulamanın kendi görselleri ve yazı tipleri (her PDF'te aynı).
class StoryPdfAssets {
  const StoryPdfAssets({
    required this.textFont,
    required this.titleFont,
    required this.background,
    required this.parchment,
    required this.banner,
  });

  /// Fredoka SemiBold: masal metni (okuma ekranındaki gibi).
  final ByteData textFont;

  /// Fredoka Bold: başlık ve sayfa numarası.
  final ByteData titleFont;

  /// Okuma ekranının yıldızlı arka planı (JPEG baytları, olduğu gibi PDF'e girer).
  final Uint8List background;

  /// Yırtık parşömen, okuma ekranındaki altın tonuyla boyanmış hâli.
  final PdfBitmap parchment;

  /// 1. sayfadaki başlık tabelası.
  final PdfBitmap banner;
}

class StoryPdfPage {
  const StoryPdfPage({required this.text, this.image});

  final String text;

  /// Sayfanın resmi (JPEG ya da PNG dosyasının baytları); null = resim yok.
  final Uint8List? image;
}

class StoryPdfInput {
  const StoryPdfInput({required this.title, required this.pages, required this.assets});

  final String title;
  final List<StoryPdfPage> pages;
  final StoryPdfAssets assets;
}

/// Bir sayfanın yerleşimi: resim karesinin kenarı (resimsizse null) ve yazı boyu.
/// [shrunk] true ise metin en küçük yazı boyunda da sığmadı ve sayfaya sığacak kadar küçültüldü.
class StoryPdfPagePlan {
  const StoryPdfPagePlan({required this.imageSide, required this.fontSize, required this.shrunk});

  final double? imageSide;
  final double fontSize;
  final bool shrunk;
}

const _ink = PdfColor.fromInt(0xFF3E2723); // okuma ekranındaki metin rengi
const _brown = PdfColor.fromInt(0xFF5C3A16); // başlık
const _pageInk = PdfColor.fromInt(0xFF4A2B0F); // "Sayfa 1 / 4"
const _noteInk = PdfColor.fromInt(0xFF6D4C41); // yapay zekâ notu
const _gold = PdfColor.fromInt(0xFFD9B45C); // resim çerçevesi
const _softGold = PdfColor.fromInt(0xFFE6C47E); // resimsiz sayfadaki süs çizgisi

const _sparkleSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M12 0C13 7 17 11 24 12C17 13 13 17 12 24C11 17 7 13 0 12C7 11 11 7 12 0Z" fill="#D9B45C"/>'
    '</svg>';

class _StoryPdfBuilder {
  _StoryPdfBuilder(this.input)
      : _textFont = pw.Font.ttf(input.assets.textFont),
        _titleFont = pw.Font.ttf(input.assets.titleFont),
        _glyphs = TtfParser(input.assets.textFont).charToGlyphIndexMap.keys.toSet();

  final StoryPdfInput input;
  final pw.Font _textFont;
  final pw.Font _titleFont;

  /// Yazı tipinde bulunan karakterler: olmayanlar (ör. emoji) PDF'te boş kutu olmasın diye atılır.
  final Set<int> _glyphs;

  // ─── Ölçüler (pt; A4 = 595 x 842) ───
  static final double _pageWidth = StoryPdf.format.width;
  static final double _pageHeight = StoryPdf.format.height;
  static const double _firstTop = 28; // 1. sayfada tabelanın üstü
  static const double _top = 44; // diğer sayfalarda resmin üstü
  static const double _bannerWidth = 360;
  static const double _bannerGap = 10;
  static const double _imageGap = 14; // resimle parşömen arası
  static const double _ornamentHeight = 34;
  static const double _textSide = 44; // metnin sağ/sol boşluğu
  static const double _textTop = 36; // parşömenin yırtık üst kenarının altı
  static const double _textBottom = 46; // sayfa numarasına yer
  static const double _pageNumberBottom = 20;

  /// Metin kısaysa resim büyür (ekrandaki gibi sayfa genişliğinin ~%70'i); uzunsa önce resim, sonra yazı
  /// küçülür: resim kitabın yüzü, yazı da çocuğa okunacak kadar büyük kalmalı.
  static const List<(double, double)> _withImage = [
    (400, 15),
    (370, 15),
    (340, 15),
    (310, 15),
    (285, 15),
    (260, 15),
    (260, 14.5),
    (250, 14),
    (240, 13.5),
    (230, 13),
    (225, 12.5),
    (220, 12),
    (220, 11.5),
    (220, 11),
  ];
  static const List<double> _withoutImage = [15, 14.5, 14, 13.5, 13, 12.5, 12, 11.5, 11];

  late final pw.Document _doc = pw.Document(
    title: input.title,
    creator: 'Senin Masalın',
    producer: 'Senin Masalın',
    subject: _illustrated ? StoryPdf.aiNoteIllustrated : StoryPdf.aiNote,
    keywords: 'masal, yapay zekâ',
    theme: pw.ThemeData.withFont(base: _textFont, bold: _titleFont),
  );

  late final pw.Context _measure = pw.Context(document: _doc.document).inheritFromAll([_doc.theme!]);
  late final pw.ImageProvider _background = pw.MemoryImage(input.assets.background);
  late final pw.ImageProvider _parchment = _raw(input.assets.parchment);
  late final pw.ImageProvider _banner = _raw(input.assets.banner);

  /// Sayfaların resimleri; dosyası bozuk olan resim yok sayılır (masal yine iner).
  late final List<pw.ImageProvider?> _images = [for (final page in input.pages) _decode(page.image)];
  bool get _illustrated => _images.any((image) => image != null);

  late final double _bannerHeight = _bannerWidth * input.assets.banner.height / input.assets.banner.width;
  double get _textWidth => _pageWidth - 2 * _textSide;

  static pw.ImageProvider _raw(PdfBitmap bitmap) =>
      pw.RawImage(bytes: bitmap.rgba, width: bitmap.width, height: bitmap.height);

  static pw.ImageProvider? _decode(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (e) {
      debugPrint('PDF: sayfa resmi okunamadı, resimsiz devam ediliyor: $e');
      return null;
    }
  }

  pw.Document build() {
    final pagePlans = plans();
    for (var i = 0; i < input.pages.length; i++) {
      final plan = pagePlans[i];
      _doc.addPage(pw.Page(
        pageFormat: StoryPdf.format,
        margin: pw.EdgeInsets.zero,
        build: (context) => _page(i, plan),
      ));
    }
    return _doc;
  }

  List<StoryPdfPagePlan> plans() => [for (var i = 0; i < input.pages.length; i++) _plan(i)];

  // ─── Yerleşim ───

  double _contentTop(int index) => index == 0 ? _firstTop + _bannerHeight + _bannerGap : _top;

  double _parchmentTop(int index, double? imageSide) =>
      _contentTop(index) + (imageSide == null ? _ornamentHeight + 6 : imageSide + _imageGap);

  double _textRoom(int index, double? imageSide) =>
      _pageHeight - _parchmentTop(index, imageSide) - _textTop - _textBottom;

  StoryPdfPagePlan _plan(int index) {
    final paragraphs = _paragraphsOf(input.pages[index].text);
    final last = index == input.pages.length - 1;
    bool fits(double? side, double fontSize) {
      final block = _textBlock(paragraphs, fontSize, isLast: last);
      block.layout(_measure, pw.BoxConstraints(maxWidth: _textWidth), parentUsesSize: true);
      return block.box!.height <= _textRoom(index, side);
    }

    if (_images[index] != null) {
      for (final (side, fontSize) in _withImage) {
        if (fits(side, fontSize)) return StoryPdfPagePlan(imageSide: side, fontSize: fontSize, shrunk: false);
      }
      final (side, fontSize) = _withImage.last;
      return StoryPdfPagePlan(imageSide: side, fontSize: fontSize, shrunk: true);
    }
    for (final fontSize in _withoutImage) {
      if (fits(null, fontSize)) return StoryPdfPagePlan(imageSide: null, fontSize: fontSize, shrunk: false);
    }
    return StoryPdfPagePlan(imageSide: null, fontSize: _withoutImage.last, shrunk: true);
  }

  // ─── Sayfa ───

  pw.Widget _page(int index, StoryPdfPagePlan plan) {
    final side = plan.imageSide;
    final image = _images[index];
    final parchmentTop = _parchmentTop(index, side);
    final paragraphs = _paragraphsOf(input.pages[index].text);
    final text = _textBlock(paragraphs, plan.fontSize, isLast: index == input.pages.length - 1);

    return pw.Stack(
      children: [
        pw.Positioned.fill(child: pw.Image(_background, fit: pw.BoxFit.cover)),
        // Okuma ekranındaki gibi parşömen resmin altından sayfanın sonuna kadar uzanır.
        pw.Positioned(
          left: 0,
          right: 0,
          top: parchmentTop,
          bottom: 0,
          child: pw.Image(_parchment, fit: pw.BoxFit.fill),
        ),
        if (index == 0)
          pw.Positioned(
            left: (_pageWidth - _bannerWidth) / 2,
            top: _firstTop,
            child: _titleBanner(),
          ),
        if (image != null && side != null)
          pw.Positioned(
            left: (_pageWidth - side) / 2,
            top: _contentTop(index),
            child: _imageFrame(image, side),
          )
        else
          pw.Positioned(left: 0, right: 0, top: _contentTop(index), child: _ornament()),
        pw.Positioned(
          left: _textSide,
          right: _textSide,
          top: parchmentTop + _textTop,
          bottom: _textBottom,
          child: plan.shrunk
              ? pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  alignment: pw.Alignment.topCenter,
                  child: pw.SizedBox(width: _textWidth, child: text),
                )
              : text,
        ),
        pw.Positioned(
          left: 0,
          right: 0,
          bottom: _pageNumberBottom,
          child: pw.Center(
            child: pw.Text(
              'Sayfa ${index + 1} / ${input.pages.length}',
              style: pw.TextStyle(font: _titleFont, fontSize: 11, color: _pageInk),
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _titleBanner() {
    return pw.SizedBox(
      width: _bannerWidth,
      height: _bannerHeight,
      child: pw.Stack(
        alignment: pw.Alignment.center,
        children: [
          pw.Image(_banner, width: _bannerWidth, height: _bannerHeight),
          // Uzun başlık tabelanın iç kısmına sığacak kadar küçülür.
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 3),
            child: pw.SizedBox(
              width: _bannerWidth * 0.68,
              height: _bannerHeight * 0.42,
              child: pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                child: pw.Text(
                  _printable(input.title),
                  style: pw.TextStyle(font: _titleFont, fontSize: 18, color: _brown),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _imageFrame(pw.ImageProvider image, double side) {
    final radius = side * 0.065; // ekrandaki 24 / 360 oranı
    return pw.Container(
      width: side,
      height: side,
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFFDF8EE),
        borderRadius: pw.BorderRadius.circular(radius),
        border: pw.Border.all(color: _gold, width: 4),
        image: pw.DecorationImage(image: image, fit: pw.BoxFit.cover),
      ),
    );
  }

  /// Resimsiz sayfada boş çerçeve yerine okuma ekranındaki küçük süs.
  pw.Widget _ornament() {
    return pw.SizedBox(
      height: _ornamentHeight,
      child: pw.Center(
        child: pw.SizedBox(
          width: _pageWidth * 0.5,
          child: pw.Row(
            children: [
              pw.Expanded(child: pw.Container(height: 1.5, color: _softGold)),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8),
                child: pw.SvgImage(svg: _sparkleSvg, width: 18, height: 18),
              ),
              pw.Expanded(child: pw.Container(height: 1.5, color: _softGold)),
            ],
          ),
        ),
      ),
    );
  }

  pw.Widget _textBlock(List<String> paragraphs, double fontSize, {required bool isLast}) {
    // Okuma ekranı: Fredoka SemiBold, satır yüksekliği 1.5 (Fredoka'nın kendi satırı ~1.2).
    final style = pw.TextStyle(font: _textFont, fontSize: fontSize, lineSpacing: fontSize * 0.3, color: _ink);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < paragraphs.length; i++)
          pw.Padding(
            padding: pw.EdgeInsets.only(bottom: i == paragraphs.length - 1 ? 0 : fontSize * 0.6),
            child: pw.Text(paragraphs[i], style: style),
          ),
        // Okuma ekranındaki gibi: masalın yapay zekâ ile hazırlandığı son sayfada yazar.
        if (isLast) ...[
          pw.SizedBox(height: fontSize * 1.1),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.SvgImage(svg: _sparkleSvg, width: 9, height: 9),
              pw.SizedBox(width: 4),
              pw.Text(
                _illustrated ? StoryPdf.aiNoteIllustrated : StoryPdf.aiNote,
                style: pw.TextStyle(font: _textFont, fontSize: 9.5, color: _noteInk),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Okuma ekranıyla aynı paragraf ayrımı (boş satır).
  List<String> _paragraphsOf(String text) => _printable(text)
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();

  /// Yazı tipinde olmayan karakterleri (emoji vb.) atar; satır sonları kalır.
  String _printable(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x0A || _glyphs.contains(rune)) {
        buffer.writeCharCode(rune);
      } else if (rune == 0x09 || rune == 0x0D) {
        buffer.write(rune == 0x09 ? ' ' : '');
      }
    }
    return buffer.toString().replaceAll(RegExp(r'[  ]{2,}'), ' ');
  }
}
