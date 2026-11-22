/// Tarihleri Türkçe ve sade yazar: "22 Aralık" (bu yıl içindeyse) ya da "5 Ocak 2027".
/// (intl paketine bağımlı olmamak için elle; yalnızca gün ve ay adı gerekiyor.)
library;

const _months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String formatTurkishDate(DateTime date, {DateTime? now}) {
  final local = date.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  final base = '${local.day} ${_months[local.month - 1]}';
  return local.year == today.year ? base : '$base ${local.year}';
}
