import 'package:flutter/foundation.dart';

/// Bir sayfanın resminin neden olmadığı. `timeout`, `unavailable` ve `filtered` sunucudan gelir
/// (backend/functions/images.js, REASONS); diğerlerine telefon karar verir.
enum ImageIssue {
  timeout('Resmin çizilmesi çok uzun sürdü.'),
  unavailable('Resim ustamıza şu an ulaşılamadı.'),
  filtered('Bu sahne için çocuklara uygun bir resim çizilemedi.'),
  reference('İlk resim çizilemeyince bu resim de çizilmedi: kahraman her sayfada aynı görünsün diye.'),

  /// Resim geldi ama telefona kaydedilemedi.
  device('Resim telefona kaydedilemedi. Telefonda boş yer olduğundan emin olun.'),

  /// Uygulama kapalıyken ya da internetsizken resim süresi doldu.
  expired('Resmin çizilmesi için ayrılan süre doldu.');

  const ImageIssue(this.explanation);

  /// Popup'ta gösterilen açıklama.
  final String explanation;

  /// Tanınmayan bir sebep (ileride sunucu yeni bir kod eklerse) "ulaşılamadı" sayılır.
  static ImageIssue parse(Object? code) =>
      ImageIssue.values.firstWhere((v) => v.name == code, orElse: () => ImageIssue.unavailable);
}

/// Bir masalda resmi olmayan sayfalar ve masal hakkının geri verilip verilmediği.
@immutable
class ImageNotice {
  /// Sayfa numarası → sebep.
  final Map<int, ImageIssue> missing;

  /// Sunucu bu masalın hakkını geri verdi mi. Popup yalnızca bu doğruysa "geri verildi" der.
  final bool creditRefunded;

  const ImageNotice({this.missing = const {}, this.creditRefunded = false});

  static const none = ImageNotice();

  bool get isEmpty => missing.isEmpty;

  ImageIssue? issueFor(int page) => missing[page];

  Map<String, Object> toJson() => {
        'missing': {for (final e in missing.entries) '${e.key}': e.value.name},
        'creditRefunded': creditRefunded,
      };

  /// Bozuk veri masalı engellemez: okunamayan kısım yok sayılır.
  factory ImageNotice.fromJson(Object? json) {
    if (json is! Map) return none;
    final raw = json['missing'];
    return ImageNotice(
      missing: {
        if (raw is Map)
          for (final e in raw.entries)
            ?int.tryParse('${e.key}'): ImageIssue.parse(e.value),
      },
      creditRefunded: json['creditRefunded'] == true,
    );
  }
}
