// Masal promptu denemesinin sabit girdileri (tools/story-ab.js). Her sürüm aynı sekiz isteği alır; böylece
// farklar yalnızca prompttan gelir. Yaşlar, tonlar ve bilerek bazı tuhaf kombinasyonlar (ör. uzayda kamp)
// seçildi: gerçek kullanıcılar da listeden rastgele şeyler seçiyor.
//
// Notlar:
//  - Mert (Ejderhayı Yen + Korkunç): güvenlik kurallarının hâlâ çalıştığını görmek için.
//  - Yusuf'un tonu listede olmayan, serbest yazılmış bir ton ("Uykulu"): ton ayarının "en yakın olana
//    yerleştir" kuralı çalışıyor mu?
//  - Değerler uygulamadaki gerçek seçeneklerdir (frontend story_steps.dart); test/story_v2.test.js
//    hepsinin validateStoryInput'tan geçtiğini doğrular.

const STORY_AB_INPUTS = [
  { id: "defne-3-sakin", body: { childName: "Defne", childAge: 3, childGender: "kız", tema: "Hayvanlar", mekan: "Orman", gorev: "Yolu Bul", ders: "Sevgi", ton: "Sakin", mevsim: "Karlı", dostKarakter: "Tavşan" } },
  { id: "kerem-3-komik", body: { childName: "Kerem", childAge: 3, childGender: "erkek", tema: "Bahçe", mekan: "Köy Evi", gorev: "Hazine Bul", ders: "Yardımlaşma", ton: "Komik", mevsim: "Güneşli", dostKarakter: "Köpek" } },
  { id: "ela-5-heyecanli", body: { childName: "Ela", childAge: 5, childGender: "kız", tema: "Uzay", mekan: "Kamp", gorev: "Gizemi Çöz", ders: "Dostluk", ton: "Heyecanlı", mevsim: "Bulutlu", dostKarakter: "Robot" } },
  { id: "mert-5-korkunc", body: { childName: "Mert", childAge: 5, childGender: "erkek", tema: "Ejderha", mekan: "Kule", gorev: "Ejderhayı Yen", ders: "Cesaret", ton: "Korkunç", mevsim: "Fırtınalı", dostKarakter: "Ayı" } },
  { id: "zeynep-6-duygusal", body: { childName: "Zeynep", childAge: 6, childGender: "kız", tema: "Sualtı", mekan: "Harabe", gorev: "Barış Yap", ders: "Adalet", ton: "Duygusal", mevsim: "Sonbahar", dostKarakter: "Kedi" } },
  { id: "can-8-gizemli", body: { childName: "Can", childAge: 8, childGender: "erkek", tema: "Zaman", mekan: "Şehir", gorev: "Gizemi Çöz", ders: "Akıl", ton: "Gizemli", mevsim: "Yağmurlu", dostKarakter: "Büyücü" } },
  { id: "elif-8-aksiyon", body: { childName: "Elif", childAge: 8, childGender: "kız", tema: "Orman", mekan: "Çöl", gorev: "Kralı Kurtar", ders: "Azim", ton: "Aksiyon", mevsim: "Sıcak", dostKarakter: "Tilki" } },
  { id: "yusuf-4-uykulu", body: { childName: "Yusuf", childAge: 4, childGender: "erkek", tema: "Şato", mekan: "Köy Evi", gorev: "Köyü Koru", ders: "İyilik", ton: "Uykulu", mevsim: "İlkbahar", dostKarakter: "Uzaylı" } },
];

module.exports = { STORY_AB_INPUTS };
