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
    Set<String>? achievements,
  })  : usedThemes = usedThemes ?? [],
        achievements = achievements ?? {};

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'readCount': readCount,
        'usedThemes': usedThemes,
        'achievements': achievements.toList(),
      };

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
        usedThemes: (json['usedThemes'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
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
  static const _parentalNoticeKey = 'parental_notice_v4_accepted';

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
    ),
    const Achievement(
      id: 'serial_writer',
      title: 'Seri Yazar',
      description: 'Kısa sürede arka arkaya 3 masal yarattın.',
      icon: Icons.menu_book_rounded,
      color: Color(0xFFFFD54F),
    ),
    const Achievement(
      id: 'concept_master',
      title: 'Konsept Ustası',
      description: '5 farklı temada masal oluşturdun.',
      icon: Icons.color_lens_rounded,
      color: Color(0xFFBA68C8),
    ),
    const Achievement(
      id: 'night_owl',
      title: 'Gece Kuşu',
      description: 'Gece saatinde masal yarattın.',
      icon: Icons.nights_stay_rounded,
      color: Color(0xFF5C6BC0),
    ),
    const Achievement(
      id: 'detail_hunter',
      title: 'Detay Avcısı',
      description: 'Masal promptuna özel detaylar girdin.',
      icon: Icons.saved_search_rounded,
      color: Color(0xFFE57373),
    ),
    const Achievement(
      id: 'sweet_dreams',
      title: 'Tatlı Rüyalar',
      description: 'Uyku temalı sakin bir masal oluşturdun.',
      icon: Icons.bedtime_rounded,
      color: Color(0xFF9575CD),
    ),
    const Achievement(
      id: 'hero_growing',
      title: 'Kahraman Büyüyor',
      description: 'Kendi isminle 5 masalda başrol oldun.',
      icon: Icons.emoji_people_rounded,
      color: Color(0xFFA1887F),
    ),
    const Achievement(
      id: 'story_time',
      title: 'Masal Saati',
      description: 'Aynı gün içinde 2 farklı masal yarattın.',
      icon: Icons.hourglass_bottom_rounded,
      color: Color(0xFF7986CB),
    ),
    const Achievement(
      id: 'collector',
      title: 'Koleksiyoncu',
      description: 'Kitaplığında 7 masal biriktirdin.',
      icon: Icons.library_books_rounded,
      color: Color(0xFF4DD0E1),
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

class Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });
}
