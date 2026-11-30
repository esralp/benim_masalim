import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChildProfile {
  final String id;
  final String name;
  final int age;
  final String gender;
  int readCount;
  List<String> usedThemes;

  /// Masallarda kullanılan farklı mekânlar, tonlar, havalar, yoldaşlar ve dersler
  /// (çeşitlilik başarımları için: "Dünya Gezgini", "Duygu Gezgini"...).
  List<String> usedPlaces;
  List<String> usedTones;
  List<String> usedSeasons;
  List<String> usedFriends;
  List<String> usedLessons;

  /// Bu çocuğun kazandığı başarımların kimlikleri. Başarımlar her çocuğa
  /// özeldir (eskiden tek bir ortak küme vardı; ikinci çocuk birincinin
  /// başarımlarını "kazanmış" görünüyordu).
  Set<String> achievements;

  ChildProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.gender,
    this.readCount = 0,
    List<String>? usedThemes,
    List<String>? usedPlaces,
    List<String>? usedTones,
    List<String>? usedSeasons,
    List<String>? usedFriends,
    List<String>? usedLessons,
    Set<String>? achievements,
  })  : usedThemes = usedThemes ?? [],
        usedPlaces = usedPlaces ?? [],
        usedTones = usedTones ?? [],
        usedSeasons = usedSeasons ?? [],
        usedFriends = usedFriends ?? [],
        usedLessons = usedLessons ?? [],
        achievements = achievements ?? {};

  /// Ad, yaş ya da cinsiyet düzenlenince kullanılır: kimlik, okuma sayısı, başarımlar ve
  /// çeşitlilik kayıtları AYNEN korunur (masallar kimliğe bağlı olduğu için kaybolmaz).
  ChildProfile copyWith({String? name, int? age, String? gender}) => ChildProfile(
        id: id,
        name: name ?? this.name,
        age: age ?? this.age,
        gender: gender ?? this.gender,
        readCount: readCount,
        usedThemes: [...usedThemes],
        usedPlaces: [...usedPlaces],
        usedTones: [...usedTones],
        usedSeasons: [...usedSeasons],
        usedFriends: [...usedFriends],
        usedLessons: [...usedLessons],
        achievements: {...achievements},
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'readCount': readCount,
        'usedThemes': usedThemes,
        'usedPlaces': usedPlaces,
        'usedTones': usedTones,
        'usedSeasons': usedSeasons,
        'usedFriends': usedFriends,
        'usedLessons': usedLessons,
        'achievements': achievements.toList(),
      };

  static List<String> _strings(Object? raw) => (raw as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

  factory ChildProfile.fromJson(Map<String, dynamic> json) => ChildProfile(
        // Geriye dönük uyumluluk: kimliği olmayan eski profillerde ve eski
        // masallarda çocuğun ADI kimlik olarak kullanılıyordu. Aynı değeri
        // veriyoruz ki eski masallar sahipsiz kalmasın. (Eskiden her açılışta
        // rastgele yeni bir kimlik üretiliyordu.)
        id: json['id'] as String? ?? json['name'] as String,
        name: json['name'] as String,
        age: json['age'] as int,
        gender: json['gender'] as String,
        readCount: json['readCount'] as int? ?? 0,
        usedThemes: _strings(json['usedThemes']),
        // Eski kayıtlarda bu alanlar yok: boş liste (çeşitlilik bu sürümden itibaren sayılır).
        usedPlaces: _strings(json['usedPlaces']),
        usedTones: _strings(json['usedTones']),
        usedSeasons: _strings(json['usedSeasons']),
        usedFriends: _strings(json['usedFriends']),
        usedLessons: _strings(json['usedLessons']),
        achievements: (json['achievements'] as List<dynamic>?)?.map((e) => e.toString()).toSet() ?? {},
      );
}

class GlobalState {
  static const _profilesKey = 'child_profiles';
  static const _activeIndexKey = 'active_profile_index';
  // Eski sürümde başarımlar tek bir ortak listede tutuluyordu.
  static const _legacyAchievementsKey = 'unlocked_achievements';

  static final List<ChildProfile> profiles = [];
  static int activeProfileIndex = 0;

  static ChildProfile get activeProfile {
    if (profiles.isEmpty) {
      return ChildProfile(id: 'fallback_id', name: 'Kahraman', age: 5, gender: 'erkek'); // Fallback
    }
    // Dizin bir şekilde taşarsa uygulama çökmesin.
    return profiles[activeProfileIndex.clamp(0, profiles.length - 1)];
  }

  /// Kimliği verilen çocuğu bulur; bulunamazsa null.
  static ChildProfile? profileById(String id) {
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Kimliği verilen çocuğu, yoksa aktif çocuğu döner.
  static ChildProfile profileFor(String? id) => (id == null ? null : profileById(id)) ?? activeProfile;

  /// Uygulama açılışında cihazda kayıtlı profilleri yükler.
  /// Kullanıcı uygulamayı silip yeniden yüklemediği sürece bu veri kalıcı kalır.
  ///
  /// Tek bir bozuk kayıt tüm profilleri (ve uygulamanın açılmasını) engellemez:
  /// okunamayan kayıt atlanır, diğerleri yüklenir.
  static Future<void> loadProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_profilesKey);

    profiles.clear();
    if (raw != null) {
      for (final item in raw) {
        try {
          profiles.add(ChildProfile.fromJson(jsonDecode(item) as Map<String, dynamic>));
        } catch (e) {
          debugPrint('Bozuk profil kaydı atlandı: $e');
        }
      }
    }

    final savedIndex = prefs.getInt(_activeIndexKey) ?? 0;
    activeProfileIndex = (profiles.isNotEmpty && savedIndex >= 0 && savedIndex < profiles.length) ? savedIndex : 0;

    await _migrateLegacyAchievements(prefs);
  }

  /// Eski sürümdeki ortak başarım listesini çocukların kendi listesine taşır.
  /// Hiçbir şey kaybolmasın diye mevcut her çocuğa verilir (eskiden hepsi
  /// bunları zaten kazanılmış görüyordu). Taşıma bitince eski anahtar silinir.
  static Future<void> _migrateLegacyAchievements(SharedPreferences prefs) async {
    final legacy = prefs.getStringList(_legacyAchievementsKey);
    if (legacy == null || profiles.isEmpty) return;
    for (final p in profiles) {
      p.achievements.addAll(legacy);
    }
    await saveProfiles();
    await prefs.remove(_legacyAchievementsKey);
  }

  // Ebeveyn bilgilendirmesi: çocuğun bilgileri masal yazılırken bir yapay zekâ
  // hizmetine gönderildiği için, ilk masaldan önce ebeveynden bir kez onay alınır.
  // Metin önemli ölçüde değişirse sürüm numarası artırılıp yeniden sorulur.
  // v2: sağlayıcı adı (Anthropic), verinin yurt dışında işlenmesi, bildirimlerin 30 gün
  // saklanması ve yetişkin kapısı eklendi.
  // v3: çocuğun adı artık gönderilmiyor (yer tutucu ad), bildirimlerden ad çıkarılıyor.
  // v4: masal hakları (3 ücretsiz + ayda 1, sonrası Google Play ile ücretli) ve cihaz hesap numarası.
  // v5: profiller ve masallar, telefonun Google yedeklemesi açıksa kullanıcının Google yedeğine de girer.
  // v6: resimli masallar: resim hizmeti (fal.ai), ona giden tarifler ve indirme sırasında IP adresi.
  static const _parentalNoticeKey = 'parental_notice_v6_accepted';

  static Future<bool> hasAcceptedParentalNotice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_parentalNoticeKey) ?? false;
  }

  static Future<void> acceptParentalNotice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_parentalNoticeKey, true);
  }

  /// Profil listesindeki ve aktif profildeki her değişiklikten sonra
  /// çağrılıp cihaza kaydedilmesi gerekir (yoksa uygulama kapanınca kaybolur).
  static Future<void> saveProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = profiles.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList(_profilesKey, raw);
    await prefs.setInt(_activeIndexKey, activeProfileIndex);
  }

  // ==========================================
  // BAŞARIMLAR (ACHIEVEMENTS) SİSTEMİ
  // ==========================================

  static final List<Achievement> allAchievements = [
    const Achievement(
      id: 'first_story',
      title: 'İlk İlham',
      description: 'İlk masalını başarıyla yarattın.',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFFFF8A65),
      category: AchievementCategory.writing,
    ),
    const Achievement(
      id: 'serial_writer',
      title: 'Seri Yazar',
      description: 'Kısa sürede arka arkaya 3 masal yarattın.',
      icon: Icons.menu_book_rounded,
      color: Color(0xFFFFD54F),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'concept_master',
      title: 'Konsept Ustası',
      description: '5 farklı temada masal oluşturdun.',
      icon: Icons.color_lens_rounded,
      color: Color(0xFFBA68C8),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'night_owl',
      title: 'Gece Kuşu',
      description: 'Gece saatinde masal yarattın.',
      icon: Icons.nights_stay_rounded,
      color: Color(0xFF5C6BC0),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'detail_hunter',
      title: 'Detay Avcısı',
      description: 'Bir seçimde kendi fikrini yazdın.',
      icon: Icons.saved_search_rounded,
      color: Color(0xFFE57373),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'sweet_dreams',
      title: 'Tatlı Rüyalar',
      description: 'Sakin tonda bir masal yarattın.',
      icon: Icons.bedtime_rounded,
      color: Color(0xFF9575CD),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'hero_growing',
      title: 'Kahraman Büyüyor',
      description: 'Kendi isminle 5 masalda başrol oldun.',
      icon: Icons.emoji_people_rounded,
      color: Color(0xFFA1887F),
      category: AchievementCategory.writing,
    ),
    const Achievement(
      id: 'story_time',
      title: 'Masal Saati',
      description: 'Aynı gün içinde 2 farklı masal yarattın.',
      icon: Icons.hourglass_bottom_rounded,
      color: Color(0xFF7986CB),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'collector',
      title: 'Koleksiyoncu',
      description: 'Kitaplığında 7 masal biriktirdin.',
      icon: Icons.library_books_rounded,
      color: Color(0xFF4DD0E1),
      category: AchievementCategory.writing,
    ),
    // ─── Kitaplık büyüdükçe ───
    const Achievement(
      id: 'story_explorer',
      title: 'Masal Kâşifi',
      description: 'Kitaplığında 10 masal biriktirdin.',
      icon: Icons.explore_rounded,
      color: Color(0xFF4DB6AC),
      category: AchievementCategory.writing,
    ),
    const Achievement(
      id: 'story_treasure',
      title: 'Masal Hazinesi',
      description: 'Kitaplığında 20 masal biriktirdin.',
      icon: Icons.diamond_rounded,
      color: Color(0xFF26A69A),
      category: AchievementCategory.writing,
    ),
    const Achievement(
      id: 'legend_teller',
      title: 'Efsane Masalcı',
      description: 'Kitaplığında 40 masal biriktirdin.',
      icon: Icons.emoji_events_rounded,
      color: Color(0xFFFFB300),
      category: AchievementCategory.writing,
    ),
    const Achievement(
      id: 'story_wizard',
      title: 'Masal Sihirbazı',
      description: 'Kitaplığında 60 masal biriktirdin.',
      icon: Icons.auto_fix_high_rounded,
      color: Color(0xFF8E24AA),
      category: AchievementCategory.writing,
    ),
    const Achievement(
      id: 'hundred_stories',
      title: 'Yüzüncü Masal',
      description: 'Kitaplığında 100 masal biriktirdin.',
      icon: Icons.stars_rounded,
      color: Color(0xFFFF6F00),
      category: AchievementCategory.writing,
    ),
    // ─── Okudukça (masalın sonuna kadar) ───
    const Achievement(
      id: 'first_read',
      title: 'İlk Okuma',
      description: 'İlk masalını sonuna kadar okudun.',
      icon: Icons.import_contacts_rounded,
      color: Color(0xFFAED581),
      category: AchievementCategory.reading,
    ),
    const Achievement(
      id: 'bookworm',
      title: 'Kitap Kurdu',
      description: '5 masalı sonuna kadar okudun.',
      icon: Icons.chrome_reader_mode_rounded,
      color: Color(0xFF81C784),
      category: AchievementCategory.reading,
    ),
    const Achievement(
      id: 'reading_champion',
      title: 'Okuma Şampiyonu',
      description: '15 masalı sonuna kadar okudun.',
      icon: Icons.military_tech_rounded,
      color: Color(0xFF43A047),
      category: AchievementCategory.reading,
    ),
    const Achievement(
      id: 'reading_master',
      title: 'Okuma Ustası',
      description: '30 masalı sonuna kadar okudun.',
      icon: Icons.local_library_rounded,
      color: Color(0xFF2E7D32),
      category: AchievementCategory.reading,
    ),
    const Achievement(
      id: 'reading_legend',
      title: 'Okuma Efsanesi',
      description: '50 masalı sonuna kadar okudun.',
      icon: Icons.workspace_premium_rounded,
      color: Color(0xFF1B5E20),
      category: AchievementCategory.reading,
    ),
    // ─── Çeşitlilik ───
    const Achievement(
      id: 'world_traveler',
      title: 'Dünya Gezgini',
      description: '5 farklı mekânda masal yarattın.',
      icon: Icons.travel_explore_rounded,
      color: Color(0xFF64B5F6),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'weather_wizard',
      title: 'Her Havada',
      description: '4 farklı havada masal yarattın.',
      icon: Icons.wb_sunny_rounded,
      color: Color(0xFFFFCA28),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'emotion_explorer',
      title: 'Duygu Gezgini',
      description: '4 farklı tonda masal yarattın.',
      icon: Icons.theater_comedy_rounded,
      color: Color(0xFFF06292),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'friend_collector',
      title: 'Dost Canlısı',
      description: '5 farklı yoldaşla maceraya çıktın.',
      icon: Icons.pets_rounded,
      color: Color(0xFFFFA726),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'wise_heart',
      title: 'Bilge Kalp',
      description: '5 farklı dersle masal yarattın.',
      icon: Icons.favorite_rounded,
      color: Color(0xFFEF5350),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'all_themes',
      title: 'Tema Ustası',
      description: '9 farklı temada masal yarattın.',
      icon: Icons.style_rounded,
      color: Color(0xFF7B1FA2),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'all_places',
      title: 'Dünya Turu',
      description: '9 farklı mekânda masal yarattın.',
      icon: Icons.public_rounded,
      color: Color(0xFF1E88E5),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'all_tones',
      title: 'Duygu Ustası',
      description: '9 farklı tonda masal yarattın.',
      icon: Icons.emoji_emotions_rounded,
      color: Color(0xFFD81B60),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'all_seasons',
      title: 'Hava Ustası',
      description: '9 farklı havada masal yarattın.',
      icon: Icons.thunderstorm_rounded,
      color: Color(0xFF3949AB),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'all_friends',
      title: 'Kalabalık Ekip',
      description: '9 farklı yoldaşla maceraya çıktın.',
      icon: Icons.groups_rounded,
      color: Color(0xFFEF6C00),
      category: AchievementCategory.discovery,
    ),
    const Achievement(
      id: 'all_lessons',
      title: 'Bilgelik Ağacı',
      description: '9 farklı dersle masal yarattın.',
      icon: Icons.park_rounded,
      color: Color(0xFF558B2F),
      category: AchievementCategory.discovery,
    ),
    // ─── Zaman ───
    const Achievement(
      id: 'early_bird',
      title: 'Erkenci Kuş',
      description: 'Sabah erkenden masal yarattın.',
      icon: Icons.wb_twilight_rounded,
      color: Color(0xFFFF8F00),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'weekend_fun',
      title: 'Tatil Keyfi',
      description: 'Hafta sonu masal yarattın.',
      icon: Icons.celebration_rounded,
      color: Color(0xFFAB47BC),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'loyal_teller',
      title: 'Sadık Masalcı',
      description: '3 farklı günde masal yarattın.',
      icon: Icons.event_repeat_rounded,
      color: Color(0xFF7E57C2),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'story_week',
      title: 'Masal Haftası',
      description: '7 farklı günde masal yarattın.',
      icon: Icons.calendar_month_rounded,
      color: Color(0xFF5E35B1),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'story_fan',
      title: 'Masal Tutkunu',
      description: '14 farklı günde masal yarattın.',
      icon: Icons.date_range_rounded,
      color: Color(0xFF4527A0),
      category: AchievementCategory.habit,
    ),
    const Achievement(
      id: 'story_month',
      title: 'Masal Ayı',
      description: '30 farklı günde masal yarattın.',
      icon: Icons.event_available_rounded,
      color: Color(0xFF311B92),
      category: AchievementCategory.habit,
    ),
    // ─── Maceralar ───
    const Achievement(
      id: 'dragon_friend',
      title: 'Ejderha Dostu',
      description: 'Ejderhalı bir maceraya atıldın.',
      icon: Icons.local_fire_department_rounded,
      color: Color(0xFFE64A19),
      category: AchievementCategory.adventure,
    ),
    const Achievement(
      id: 'space_traveler',
      title: 'Uzay Yolcusu',
      description: 'Uzayda bir maceraya çıktın.',
      icon: Icons.rocket_launch_rounded,
      color: Color(0xFF3949AB),
      category: AchievementCategory.adventure,
    ),
    const Achievement(
      id: 'sea_explorer',
      title: 'Deniz Kâşifi',
      description: 'Denizlerde bir maceraya daldın.',
      icon: Icons.scuba_diving_rounded,
      color: Color(0xFF26C6DA),
      category: AchievementCategory.adventure,
    ),
    const Achievement(
      id: 'palace_guest',
      title: 'Saray Misafiri',
      description: 'Bir şatoda masal yarattın.',
      icon: Icons.castle_rounded,
      color: Color(0xFFAB47BC),
      category: AchievementCategory.adventure,
    ),
    const Achievement(
      id: 'time_traveler',
      title: 'Zaman Yolcusu',
      description: 'Zamanda yolculuğa çıktın.',
      icon: Icons.history_rounded,
      color: Color(0xFF8D6E63),
      category: AchievementCategory.adventure,
    ),
    const Achievement(
      id: 'treasure_hunter',
      title: 'Hazine Avcısı',
      description: 'Kayıp bir hazinenin peşine düştün.',
      icon: Icons.map_rounded,
      color: Color(0xFFFFA000),
      category: AchievementCategory.adventure,
    ),
    const Achievement(
      id: 'peace_maker',
      title: 'Barış Elçisi',
      description: 'Bir kavgayı barışla çözdün.',
      icon: Icons.handshake_rounded,
      color: Color(0xFF66BB6A),
      category: AchievementCategory.adventure,
    ),
  ];

  /// Yeni bir başarım kazanıldığında çağrılır. Başarım, kimliği verilen
  /// çocuğa (verilmezse aktif çocuğa) yazılır.
  /// Zaten kazanılmışsa hiçbir şey yapmaz ve false döner (animasyon oynatılmaz).
  /// İlk defa kazanılıyorsa cihaza kaydeder ve true döner.
  static Future<bool> unlockAchievement(String id, {String? profileId}) async {
    final profile = profileFor(profileId);
    if (!profile.achievements.add(id)) return false; // Zaten kazanılmış
    await saveProfiles();
    return true; // Yeni kazanıldı!
  }
}

/// Profil ekranında başarımlar bu gruplar altında, bu sırayla gösterilir.
enum AchievementCategory {
  writing('Masal Yazma'),
  reading('Okuma'),
  discovery('Keşif'),
  habit('Alışkanlıklar'),
  adventure('Maceralar');

  const AchievementCategory(this.label);
  final String label;
}

class Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final AchievementCategory category;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.category,
  });
}
