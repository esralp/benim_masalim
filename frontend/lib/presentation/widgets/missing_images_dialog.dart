import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/image_notice.dart';
import '../screens/about_screen.dart' show kContactEmail;
import 'magic_dialog.dart';

/// Masalın bazı (ya da bütün) resimleri gelmediğinde sebebini anlatan, uygulamanın tasarımındaki popup.
class MissingImagesDialog extends StatelessWidget {
  final ImageNotice notice;

  /// Verilirse yalnızca o sayfanın sebebi gösterilir (resimsiz sayfadaki düğmeden açılınca).
  final int? page;

  /// Masaldaki toplam sayfa sayısı ("resimler" mi "bazı resimler" mi gelemedi).
  final int pageCount;

  const MissingImagesDialog({super.key, required this.notice, required this.pageCount, this.page});

  static Future<void> show(BuildContext context, ImageNotice notice, {required int pageCount, int? page}) =>
      showDialog<void>(
        context: context,
        builder: (_) => MissingImagesDialog(notice: notice, pageCount: pageCount, page: page),
      );

  /// "2. sayfa", "2. ve 3. sayfalar", "2., 3. ve 4. sayfalar".
  @visibleForTesting
  static String pagesLabel(List<int> pages) {
    if (pages.length == 1) return '${pages.single}. sayfa';
    final head = pages.sublist(0, pages.length - 1).map((p) => '$p.').join(', ');
    return '$head ve ${pages.last}. sayfalar';
  }

  /// Sebebe göre gruplanmış satırlar; sayfa sırası korunur.
  List<({String pages, ImageIssue issue})> get _rows {
    final byIssue = <ImageIssue, List<int>>{};
    final entries = notice.missing.entries.where((e) => page == null || e.key == page).toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final e in entries) {
      byIssue.putIfAbsent(e.value, () => []).add(e.key);
    }
    return [for (final e in byIssue.entries) (pages: pagesLabel(e.value), issue: e.key)];
  }

  String get _footer {
    if (notice.creditRefunded) return 'Masalınız hazır! Bu masal için kullanılan masal hakkı geri verildi. 💛';
    // Yalnızca telefona kaydedilemeyen resimlerde sunucu hak iadesi yapmaz.
    if (notice.missing.values.every((i) => i == ImageIssue.device)) return 'Masalınız hazır, resimsiz de okuyabilirsiniz.';
    return 'Masalınız hazır. Masal hakkınızla ilgili bir sorun görürseniz bize yazabilirsiniz: $kContactEmail';
  }

  String get _title {
    if (page != null) return 'Bu sayfanın resmi yok 🎨';
    return notice.missing.length >= pageCount ? 'Resimler gelemedi 🎨' : 'Bazı resimler gelemedi 🎨';
  }

  @override
  Widget build(BuildContext context) {
    final text = GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w600, height: 1.35, color: const Color(0xFF6D4C41));
    return MagicDialog(
      icon: Icons.brush_rounded,
      title: _title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in _rows)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF9EE),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEAD1B6), width: 2),
              ),
              child: Column(
                children: [
                  Text(
                    row.pages,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF5C3A16),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(row.issue.explanation, textAlign: TextAlign.center, style: text),
                ],
              ),
            ),
          const SizedBox(height: 2),
          Text(_footer, textAlign: TextAlign.center, style: text.copyWith(color: const Color(0xFF4A2B0F))),
        ],
      ),
      actions: [
        MagicDialogAction(
          page == null ? 'Masalı oku' : 'Tamam',
          () => Navigator.of(context).pop(),
          kind: MagicActionKind.primary,
        ),
      ],
    );
  }
}
