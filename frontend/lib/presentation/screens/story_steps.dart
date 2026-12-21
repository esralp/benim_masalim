import 'story_request.dart';

/// Raftaki tek bir seçenek (ör. "Uzay").
class SelectionOption {
  final String name;
  final String image;

  const SelectionOption(this.name, [this.image = _placeholderImage]);
}

/// Henüz kendi görseli olmayan seçenekler bu resmi kullanır.
const _placeholderImage = 'assets/images/magical_forest.webp';

/// Masal sihirbazının bir adımı: ekrandaki yazılar, raftaki 9 seçenek ve
/// seçilen değerin StoryRequest'in hangi alanına yazılacağı.
class SelectionStep {
  final String title;
  final String subtitle;
  final String customButtonText;
  final List<SelectionOption> options;
  final StoryRequest Function(StoryRequest request, String value) apply;

  const SelectionStep({
    required this.title,
    required this.subtitle,
    required this.customButtonText,
    required this.options,
    required this.apply,
  });
}

/// Sihirbazın 7 adımı, sırasıyla. Yeni seçenek/görsel eklemek ya da bir
/// yazıyı değiştirmek için sadece bu listeyi düzenlemek yeterli.
/// Raf 3x3 olduğu için her adımda tam 9 seçenek olmalı.
final List<SelectionStep> storySteps = [
  SelectionStep(
    title: 'Temanızı Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir tema fırlatın!',
    customButtonText: 'Kendi Temanızı Yaratın',
    apply: (r, v) => r.copyWith(tema: v),
    options: const [
      SelectionOption('Orman', 'assets/images/tema_orman.webp'),
      SelectionOption('Uzay', 'assets/images/tema_uzay.webp'),
      SelectionOption('Zaman', 'assets/images/tema_zaman.webp'),
      SelectionOption('Sualtı', 'assets/images/tema_sualti.webp'),
      SelectionOption('Şato', 'assets/images/tema_sato.webp'),
      SelectionOption('Bahçe', 'assets/images/tema_bahce.webp'),
      SelectionOption('Ejderha', 'assets/images/tema_ejderha.webp'),
      SelectionOption('Kule', 'assets/images/tema_kule.webp'),
      SelectionOption('Hayvanlar', 'assets/images/tema_hayvanlar.webp'),
    ],
  ),
  SelectionStep(
    title: 'Mekanınızı Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir mekan fırlatın!',
    customButtonText: 'Kendi Mekanınızı Yaratın',
    apply: (r, v) => r.copyWith(mekan: v),
    options: const [
      SelectionOption('Büyük Şato', 'assets/images/mekan_buyuk_sato.webp'),
      SelectionOption('Kamp', 'assets/images/mekan_kamp.webp'),
      SelectionOption('Issız Ada', 'assets/images/mekan_issiz_ada.webp'),
      SelectionOption('Yüce Dağ', 'assets/images/mekan_yuce_dag.webp'),
      SelectionOption('Şehir', 'assets/images/mekan_sehir.webp'),
      SelectionOption('Çöl', 'assets/images/mekan_col.webp'),
      SelectionOption('Yanardağ', 'assets/images/mekan_yanardag.webp'),
      SelectionOption('Köy Evi', 'assets/images/mekan_koy_evi.webp'),
      SelectionOption('Harabe', 'assets/images/mekan_harabe.webp'),
    ],
  ),
  SelectionStep(
    title: 'Görevinizi Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir görev fırlatın!',
    customButtonText: 'Kendi Görevinizi Yaratın',
    apply: (r, v) => r.copyWith(gorev: v),
    options: const [
      SelectionOption('Kralı Kurtar', 'assets/images/gorev_krali_kurtar.webp'),
      SelectionOption('Hazine Bul', 'assets/images/gorev_hazine_bul.webp'),
      SelectionOption('Ejderhayla Dost Ol', 'assets/images/tema_ejderha.webp'),
      SelectionOption('Gizemi Çöz', 'assets/images/gorev_gizemi_coz.webp'),
      SelectionOption('Kaçış', 'assets/images/gorev_kacis.webp'),
      SelectionOption('Köyü Koru', 'assets/images/gorev_koyu_koru.webp'),
      SelectionOption('Sihri Bul', 'assets/images/gorev_sihri_bul.webp'),
      SelectionOption('Barış Yap', 'assets/images/gorev_baris_yap.webp'),
      SelectionOption('Yolu Bul', 'assets/images/gorev_yolu_bul.webp'),
    ],
  ),
  SelectionStep(
    title: 'Dersinizi Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir öğüt fırlatın!',
    customButtonText: 'Kendi Dersinizi Yaratın',
    apply: (r, v) => r.copyWith(ders: v),
    options: const [
      SelectionOption('Sevgi', 'assets/images/ders_sevgi.webp'),
      SelectionOption('Dostluk', 'assets/images/ders_dostluk.webp'),
      SelectionOption('Cesaret', 'assets/images/ders_cesaret.webp'),
      SelectionOption('Adalet', 'assets/images/ders_adalet.webp'),
      SelectionOption('Akıl', 'assets/images/ders_akil.webp'),
      SelectionOption('Sabır', 'assets/images/ders_sabir.webp'),
      SelectionOption('Yardımlaşma', 'assets/images/ders_yardimlasma.webp'),
      SelectionOption('İyilik', 'assets/images/ders_iyilik.webp'),
      SelectionOption('Azim', 'assets/images/ders_azim.webp'),
    ],
  ),
  SelectionStep(
    title: 'Masalın Tonunu Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir duygu fırlatın!',
    customButtonText: 'Kendi Tonunuzu Yaratın',
    apply: (r, v) => r.copyWith(ton: v),
    options: const [
      SelectionOption('Komik', 'assets/images/ton_komik.webp'),
      SelectionOption('Duygusal', 'assets/images/ton_duygusal.webp'),
      SelectionOption('Havalı', 'assets/images/ton_havali.webp'),
      SelectionOption('Merak Dolu', 'assets/images/ton_korkunc.webp'),
      SelectionOption('Heyecanlı', 'assets/images/ton_heyecanli.webp'),
      SelectionOption('Gizemli', 'assets/images/ton_gizemli.webp'),
      SelectionOption('Sakin', 'assets/images/ton_sakin.webp'),
      SelectionOption('Büyülü', 'assets/images/ton_buyulu.webp'),
      SelectionOption('Aksiyon', 'assets/images/ton_aksiyon.webp'),
    ],
  ),
  SelectionStep(
    title: 'Hava Durumunu Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir hava durumu fırlatın!',
    customButtonText: 'Kendi Havanızı Yaratın',
    apply: (r, v) => r.copyWith(mevsim: v),
    options: const [
      SelectionOption('Güneşli', 'assets/images/mevsim_gunesli.webp'),
      SelectionOption('Yağmurlu', 'assets/images/mevsim_yagmurlu.webp'),
      SelectionOption('Karlı', 'assets/images/mevsim_karli.webp'),
      SelectionOption('Bulutlu', 'assets/images/mevsim_bulutlu.webp'),
      SelectionOption('Fırtınalı', 'assets/images/mevsim_firtinali.webp'),
      SelectionOption('Rüzgarlı', 'assets/images/mevsim_ruzgarli.webp'),
      SelectionOption('İlkbahar', 'assets/images/mevsim_ilkbahar.webp'),
      SelectionOption('Sonbahar', 'assets/images/mevsim_sonbahar.webp'),
      SelectionOption('Sıcak', 'assets/images/mevsim_sicak.webp'),
    ],
  ),
  SelectionStep(
    title: 'Yoldaş Karakteri Seçin!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir yoldaş fırlatın!',
    customButtonText: 'Kendi Kahramanınızı Yaratın',
    apply: (r, v) => r.copyWith(dostKarakter: v),
    options: const [
      SelectionOption('Köpek', 'assets/images/dost_kopek.webp'),
      SelectionOption('Kedi', 'assets/images/dost_kedi.webp'),
      SelectionOption('Tavşan', 'assets/images/dost_tavsan.webp'),
      SelectionOption('Tilki', 'assets/images/dost_tilki.webp'),
      SelectionOption('Ayı', 'assets/images/dost_ayi.webp'),
      SelectionOption('Tekboynuz', 'assets/images/dost_tekboynuz.webp'),
      SelectionOption('Robot', 'assets/images/dost_robot.webp'),
      SelectionOption('Uzaylı', 'assets/images/dost_uzayli.webp'),
      SelectionOption('Büyücü', 'assets/images/dost_buyucu.webp'),
    ],
  ),
];
