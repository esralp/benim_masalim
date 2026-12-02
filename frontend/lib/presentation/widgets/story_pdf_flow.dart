import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/story_illustrator.dart';
import '../../services/story_pdf_export.dart';
import 'magic_dialog.dart';
import 'magic_snack.dart';

/// "PDF Olarak İndir"in ekran tarafı. Masalın sonu ve kütüphane aynı yolu kullanır:
/// resimler bitmeden PDF yapılmaz; kaydedilince bilgi penceresi, hata olursa anlaşılır mesaj çıkar.
abstract final class StoryPdfFlow {
  /// Resimler hâlâ geliyor: PDF'e eksik resimle girmesin diye beklenir.
  static bool imagesPending(StoryIllustration? illustration) =>
      illustration != null && !illustration.isFinished;

  /// Sayfanın o an bilinen resim dosyası: masal açıkken gelen resim de sayılır ('' = yok).
  static String imageOf(StoryIllustration? illustration, int page, String stored) {
    final latest = illustration?.fileFor(page) ?? '';
    return latest.isNotEmpty ? latest : stored;
  }

  /// PDF'i hazırlar ve Android'in kaydetme penceresini açar.
  ///
  /// [onBusy] PDF hazırlanırken true, bitince false ile çağrılır (ekran düğmeleri beklesin).
  /// [pages] resim beklemesi geçildikten sonra okunur (en güncel resimlerle).
  static Future<void> download(
    BuildContext context, {
    required String title,
    required List<StoryPdfSource> Function() pages,
    required ValueChanged<bool> onBusy,
    StoryIllustration? illustration,
    String? savedHint,
  }) async {
    if (imagesPending(illustration)) {
      await explainImagesPending(context, illustration!);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    onBusy(true);
    String? error;
    var saved = false;
    try {
      saved = await StoryPdfExporter.export(title: title, pages: pages());
    } on StoryPdfException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('PDF indirilemedi: $e');
      error = 'PDF hazırlanamadı. Lütfen tekrar deneyin.';
    }
    onBusy(false);
    if (!context.mounted) return;
    if (error != null) {
      showMagicSnack(messenger, error);
    } else if (saved) {
      await _showSaved(context, savedHint);
    }
    // Kaydetme penceresi kapatıldıysa (saved == false) bir şey söylemeye gerek yok.
  }

  static Future<void> explainImagesPending(BuildContext context, StoryIllustration illustration) {
    final waitingForNetwork = illustration.pageNumbers.any((p) => illustration.phaseOf(p) == PageImagePhase.paused);
    return showDialog<void>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.brush_rounded,
        title: 'Resimler hâlâ çiziliyor',
        message: waitingForNetwork
            ? 'Bazı resimler internet bağlantısı bekliyor. Bağlantı gelince çizilmeye devam eder; '
                'resimler bitince masalı PDF olarak indirebilirsiniz.'
            : 'Resimlerin hepsi PDF\'e girsin diye bitmelerini bekliyoruz. '
                'Bitince masalı PDF olarak indirebilirsiniz.',
        actions: [
          if (waitingForNetwork)
            MagicDialogAction('Tekrar dene', () {
              Navigator.of(ctx).pop();
              unawaited(illustration.start());
            }),
          MagicDialogAction('Tamam', () => Navigator.of(ctx).pop(), kind: MagicActionKind.primary),
        ],
      ),
    );
  }

  static Future<void> _showSaved(BuildContext context, String? hint) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.check_circle_rounded,
        title: 'PDF kaydedildi',
        message: hint == null
            ? 'Masalın PDF dosyası seçtiğiniz yere kaydedildi.'
            : 'Masalın PDF dosyası seçtiğiniz yere kaydedildi.\n\n$hint',
        actions: [
          MagicDialogAction('Tamam', () => Navigator.of(ctx).pop(), kind: MagicActionKind.primary),
        ],
      ),
    );
  }
}
