import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'flutter_story_service.dart' show StoryImages;
import 'story_pdf.dart';

/// PDF indirilemediğinde ebeveyne gösterilecek mesajla birlikte.
class StoryPdfException implements Exception {
  const StoryPdfException(this.message);

  final String message;

  @override
  String toString() => 'StoryPdfException: $message';
}

/// Masalın bir sayfası: metin ve cihazdaki resim dosyası ('' = resim yok).
typedef StoryPdfSource = ({String text, String imagePath});

/// Masalı PDF'e çevirip Android'in kendi "Kaydet" penceresiyle ebeveynin seçtiği yere kaydeder.
///
/// Hiçbir şey sunucuya gitmez; depolama izni istenmez (belgeyi kullanıcı kendisi kaydeder).
/// Paylaşma yoktur: uygulama yalnızca kaydeder.
abstract final class StoryPdfExporter {
  static const _channel = MethodChannel('senin_masalin/files');

  /// Kaydetme penceresi Android'in belge seçicisidir; başka platformda düğme gösterilmez.
  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Testlerde PDF'i ayrı isolate'te üretmek yerine sahte bayt döndürmek için.
  @visibleForTesting
  static Future<Uint8List> Function(StoryPdfInput input)? debugBuild;

  /// Testlerde gerçek geçici klasör yerine.
  @visibleForTesting
  static Future<Directory> Function()? debugTempDirectory;

  /// Sayfa resmi bundan büyükse bozuk sayılır (resimler ~1 MB'tır).
  static const int _maxImageBytes = 8 * 1024 * 1024;

  /// true: kaydedildi; false: ebeveyn kaydetme penceresini kapattı.
  /// Hata olursa [StoryPdfException] (mesajı ekranda gösterilebilir).
  static Future<bool> export({
    required String title,
    required List<StoryPdfSource> pages,
    DateTime? date,
  }) async {
    final fileName = StoryPdf.fileName(title, date ?? DateTime.now());

    final Uint8List bytes;
    try {
      final input = StoryPdfInput(
        title: title,
        pages: [for (final page in pages) StoryPdfPage(text: page.text, image: await _readImage(page.imagePath))],
        assets: await loadAssets(),
      );
      bytes = await (debugBuild ?? _buildInBackground)(input);
    } catch (e) {
      debugPrint('PDF oluşturulamadı: $e');
      throw const StoryPdfException('PDF hazırlanamadı. Lütfen tekrar deneyin.');
    }

    // Android'e dosya yolu verilir (baytları kanaldan geçirmek belleği şişirir); kopyalanınca silinir.
    final File file;
    try {
      final temp = await (debugTempDirectory ?? getTemporaryDirectory)();
      final dir = Directory('${temp.path}/pdf_export');
      // Önceki bir denemeden (uygulama kapanmışsa) kalan dosyalar da gitsin.
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      file = File('${dir.path}/${_randomName()}.pdf');
      await file.writeAsBytes(bytes, flush: true);
    } catch (e) {
      debugPrint('PDF geçici dosyaya yazılamadı: $e');
      throw const StoryPdfException('PDF hazırlanamadı. Telefonda boş yer olduğundan emin olup tekrar deneyin.');
    }

    try {
      final saved = await _channel.invokeMethod<bool>('saveDocument', {
        'path': file.path,
        'fileName': fileName,
        'mimeType': 'application/pdf',
      });
      return saved ?? false;
    } on PlatformException catch (e) {
      debugPrint('PDF kaydedilemedi: ${e.code} ${e.message}');
      if (e.code == 'UNAVAILABLE') {
        throw const StoryPdfException('Bu telefonda dosya kaydetme penceresi açılamadı.');
      }
      throw const StoryPdfException(
        'PDF kaydedilemedi. Seçtiğiniz yerde boş yer olduğundan emin olup tekrar deneyin.',
      );
    } on MissingPluginException {
      throw const StoryPdfException('Bu telefonda PDF kaydedilemiyor.');
    } finally {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {
        // Geçici klasörde kalırsa bir sonraki indirmede silinir.
      }
    }
  }

  /// PDF'i ayrı bir isolate'te üretir: dört resimli sayfa birkaç saniye sürebilir, ekran donmasın.
  static Future<Uint8List> _buildInBackground(StoryPdfInput input) => Isolate.run(() => StoryPdf.build(input));

  static Future<Uint8List?> _readImage(String stored) async {
    final file = StoryImages.resolve(stored);
    if (file == null) return null;
    try {
      if (!await file.exists() || await file.length() > _maxImageBytes) return null;
      return await file.readAsBytes();
    } catch (e) {
      debugPrint('PDF: resim okunamadı, sayfa resimsiz olacak: $e');
      return null;
    }
  }

  /// Okuma ekranının görselleri ve yazı tipleri. Her indirmede yeniden okunur (bellekte tutulmaz).
  @visibleForTesting
  static Future<StoryPdfAssets> loadAssets() async {
    final textFont = await rootBundle.load('assets/fonts/Fredoka-SemiBold.ttf');
    final titleFont = await rootBundle.load('assets/fonts/Fredoka-Bold.ttf');
    final background = await rootBundle.load('assets/images/arkaplan.jpg');
    return StoryPdfAssets(
      textFont: textFont,
      titleFont: titleFont,
      background: background.buffer.asUint8List(background.offsetInBytes, background.lengthInBytes),
      // Parşömen sayfada yatayda geniş, dikeyde kısa durur (ekrandaki gibi "fill"): bu boyut yeterince
      // keskin ve PDF'i şişirmez. Renk, okuma ekranındaki altın tonla aynı.
      parchment: await _bitmap(
        'assets/images/parsomen_yirtik.webp',
        width: 800,
        height: 640,
        tint: const ui.Color(0x3DFFD98A),
      ),
      banner: await _bitmap('assets/images/masal_resim_1.webp', width: 720),
    );
  }

  static Future<PdfBitmap> _bitmap(String asset, {required int width, int? height, ui.Color? tint}) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      targetWidth: width,
      targetHeight: height,
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    var image = frame.image;
    if (tint != null) {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImage(
        image,
        ui.Offset.zero,
        ui.Paint()..colorFilter = ui.ColorFilter.mode(tint, ui.BlendMode.srcATop),
      );
      final picture = recorder.endRecording();
      final tinted = await picture.toImage(image.width, image.height);
      picture.dispose();
      image.dispose();
      image = tinted;
    }
    try {
      final pixels = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      return PdfBitmap(pixels!.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes), image.width, image.height);
    } finally {
      image.dispose();
    }
  }

  static String _randomName() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}
