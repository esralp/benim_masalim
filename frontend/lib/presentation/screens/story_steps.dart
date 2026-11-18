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
    title: 'Temanı Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir tema fırlat!',
    customButtonText: 'Kendi Temanı Yarat',
    apply: (r, v) => r.copyWith(tema: v),
    options: const [
      SelectionOption('Orman', 'assets/images/magical_forest.webp'),
      SelectionOption('Uzay', 'assets/images/space_adventure.webp'),
      SelectionOption('Zaman', 'assets/images/time_travel.webp'),
      SelectionOption('Sualtı'),
      SelectionOption('Şato'),
      SelectionOption('Bahçe'),
      SelectionOption('Ejderha'),
      SelectionOption('Kule'),
      SelectionOption('Hayvanlar'),
    ],
  ),
  SelectionStep(
    title: 'Mekanını Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir mekan fırlat!',
    customButtonText: 'Kendi Mekanını Yarat',
    apply: (r, v) => r.copyWith(mekan: v),
    options: const [
      SelectionOption('Büyük Şato'),
      SelectionOption('Kamp'),
      SelectionOption('Issız Ada'),
      SelectionOption('Yüce Dağ'),
      SelectionOption('Şehir'),
      SelectionOption('Çöl'),
      SelectionOption('Yanardağ'),
      SelectionOption('Köy Evi'),
      SelectionOption('Harabe'),
    ],
  ),
  SelectionStep(
    title: 'Görevini Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir görev fırlat!',
    customButtonText: 'Kendi Görevini Yarat',
    apply: (r, v) => r.copyWith(gorev: v),
    options: const [
      SelectionOption('Kralı Kurtar'),
      SelectionOption('Hazine Bul'),
      SelectionOption('Ejderhayı Yen'),
      SelectionOption('Gizemi Çöz'),
      SelectionOption('Kaçış'),
      SelectionOption('Köyü Koru'),
      SelectionOption('Sihri Bul'),
      SelectionOption('Barış Yap'),
      SelectionOption('Yolu Bul'),
    ],
  ),
  SelectionStep(
    title: 'Dersini Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir öğüt fırlat!',
    customButtonText: 'Kendi Dersini Yarat',
    apply: (r, v) => r.copyWith(ders: v),
    options: const [
      SelectionOption('Sevgi'),
      SelectionOption('Dostluk'),
      SelectionOption('Cesaret'),
      SelectionOption('Adalet'),
      SelectionOption('Akıl'),
      SelectionOption('Sabır'),
      SelectionOption('Yardımlaşma'),
      SelectionOption('İyilik'),
      SelectionOption('Azim'),
    ],
  ),
  SelectionStep(
    title: 'Masalın Tonunu Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir duygu fırlat!',
    customButtonText: 'Kendi Tonunu Yarat',
    apply: (r, v) => r.copyWith(ton: v),
    options: const [
      SelectionOption('Komik'),
      SelectionOption('Duygusal'),
      SelectionOption('Havalı'),
      SelectionOption('Korkunç'),
      SelectionOption('Heyecanlı'),
      SelectionOption('Gizemli'),
      SelectionOption('Sakin'),
      SelectionOption('Büyülü'),
      SelectionOption('Aksiyon'),
    ],
  ),
  SelectionStep(
    title: 'Mevsimi Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir hava durumu fırlat!',
    customButtonText: 'Kendi Mevsimini Yarat',
    apply: (r, v) => r.copyWith(mevsim: v),
    options: const [
      SelectionOption('Güneşli'),
      SelectionOption('Yağmurlu'),
      SelectionOption('Karlı'),
      SelectionOption('Bulutlu'),
      SelectionOption('Fırtınalı'),
      SelectionOption('Rüzgarlı'),
      SelectionOption('İlkbahar'),
      SelectionOption('Sonbahar'),
      SelectionOption('Sıcak'),
    ],
  ),
  SelectionStep(
    title: 'Yoldaş Karakteri Seç!',
    subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir yoldaş fırlat!',
    customButtonText: 'Kendi Kahramanını Yarat',
    apply: (r, v) => r.copyWith(dostKarakter: v),
    options: const [
      SelectionOption('Köpek'),
      SelectionOption('Kedi'),
      SelectionOption('Tavşan'),
      SelectionOption('Tilki'),
      SelectionOption('Ayı'),
      SelectionOption('Tekboynuz'),
      SelectionOption('Robot'),
      SelectionOption('Uzaylı'),
      SelectionOption('Büyücü'),
    ],
  ),
];
