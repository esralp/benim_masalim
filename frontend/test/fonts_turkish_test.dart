import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Uygulamaya gömülü yazı tiplerinin bütün Türkçe harfleri içerdiğini denetler.
///
/// Google Fonts'taki Fredoka'da ş, Ş, ğ, Ğ, İ YOK; bu harfler yazı tipinin kendi parçalarından (s + çengel,
/// g + kısa işareti, I + nokta) eklendi. Eksik harf, "s" ile ayrı bir çengel olarak kaymış çizilir
/// ("Hos¸geldin"). Yazı tipi yeniden indirilirse bu test hatırlatır.
const _turkish = 'çÇğĞıİöÖşŞüÜâîûÂÎÛ';

/// TrueType 'cmap' tablosundan bir karakterin glif numarası (yoksa 0). Biçim 4 ve 12 desteklenir.
int _glyphFor(ByteData d, int cp) {
  final numTables = d.getUint16(4);
  var cmapOffset = -1;
  for (var i = 0; i < numTables; i++) {
    final rec = 12 + i * 16;
    final tag = String.fromCharCodes([for (var k = 0; k < 4; k++) d.getUint8(rec + k)]);
    if (tag == 'cmap') cmapOffset = d.getUint32(rec + 8);
  }
  if (cmapOffset < 0) return 0;
  final subtables = d.getUint16(cmapOffset + 2);
  for (var i = 0; i < subtables; i++) {
    final platform = d.getUint16(cmapOffset + 4 + i * 8);
    final encoding = d.getUint16(cmapOffset + 6 + i * 8);
    final sub = cmapOffset + d.getUint32(cmapOffset + 8 + i * 8);
    final format = d.getUint16(sub);
    final unicode = platform == 0 || (platform == 3 && (encoding == 1 || encoding == 10));
    if (!unicode) continue;
    if (format == 12) {
      final groups = d.getUint32(sub + 12);
      for (var g = 0; g < groups; g++) {
        final p = sub + 16 + g * 12;
        final start = d.getUint32(p), end = d.getUint32(p + 4);
        if (cp >= start && cp <= end) return d.getUint32(p + 8) + (cp - start);
      }
    } else if (format == 4) {
      final segX2 = d.getUint16(sub + 6);
      final ends = sub + 14, starts = ends + segX2 + 2, deltas = starts + segX2, ranges = deltas + segX2;
      for (var s = 0; s < segX2 ~/ 2; s++) {
        final end = d.getUint16(ends + s * 2), start = d.getUint16(starts + s * 2);
        if (cp < start || cp > end) continue;
        final delta = d.getInt16(deltas + s * 2);
        final rangeOffset = d.getUint16(ranges + s * 2);
        if (rangeOffset == 0) return (cp + delta) & 0xFFFF;
        final gid = d.getUint16(ranges + s * 2 + rangeOffset + (cp - start) * 2);
        return gid == 0 ? 0 : (gid + delta) & 0xFFFF;
      }
    }
  }
  return 0;
}

void main() {
  final fonts = Directory('assets/fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf')).toList();

  test('gömülü yazı tipleri bulundu', () {
    expect(fonts.map((f) => f.uri.pathSegments.last), containsAll(['Fredoka-SemiBold.ttf', 'Fredoka-Bold.ttf']));
  });

  for (final font in fonts) {
    final name = font.uri.pathSegments.last;
    test('$name bütün Türkçe harfleri içerir', () {
      final data = ByteData.sublistView(font.readAsBytesSync());
      final missing = [for (final r in _turkish.runes) if (_glyphFor(data, r) == 0) String.fromCharCode(r)];
      expect(missing, isEmpty, reason: '$name içinde eksik harfler: ${missing.join(' ')}');
    });
  }
}
