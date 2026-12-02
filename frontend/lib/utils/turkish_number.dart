/// Sayılara Türkçe ek: "3'ten", "6'dan", "10'dan", "40'tan".
///
/// Ek, sayının okunuşundaki SON kelimeye göre seçilir (ünlü uyumu ve sert ünsüz benzeşmesi):
/// 3 "üç" → 'ten, 6 "altı" → 'dan, 20 "yirmi" → 'den, 100 "yüz" → 'den.
library;

/// Birler basamağının okunuşuna göre ayrılma eki (0 = birler basamağı yok).
const _ones = ['', "'den", "'den", "'ten", "'ten", "'ten", "'dan", "'den", "'den", "'dan"];

/// Onlar basamağının okunuşuna göre (on, yirmi, otuz, kırk, elli, altmış, yetmiş, seksen, doksan).
const _tens = ['', "'dan", "'den", "'dan", "'tan", "'den", "'tan", "'ten", "'den", "'dan"];

/// Ayrılma hâli: `withAblative(3)` → "3'ten".
String withAblative(int n) {
  final a = n.abs();
  final String suffix;
  if (a == 0) {
    suffix = "'dan"; // sıfır
  } else if (a % 10 != 0) {
    suffix = _ones[a % 10];
  } else if (a % 100 != 0) {
    suffix = _tens[(a ~/ 10) % 10];
  } else if (a % 1000 != 0) {
    suffix = "'den"; // yüz
  } else if (a % 1000000 != 0) {
    suffix = "'den"; // bin
  } else {
    suffix = "'dan"; // milyon, milyar
  }
  return '$n$suffix';
}
