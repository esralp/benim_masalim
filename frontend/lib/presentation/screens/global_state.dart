import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

class ChildProfile {
  final String id;
  final String name;
  final int age;
  final String gender;
  int readCount;
  List<String> usedThemes;

  ChildProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.gender,
    this.readCount = 0,
    List<String>? usedThemes,
  }) : usedThemes = usedThemes ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'gender': gender,
        'readCount': readCount,
        'usedThemes': usedThemes,
      };

  factory ChildProfile.fromJson(Map<String, dynamic> json) => ChildProfile(
        id: json['id'] as String? ?? '${DateTime.now().millisecondsSinceEpoch}_${json['name']}', // Geriye dönük uyumluluk
        name: json['name'] as String,
        age: json['age'] as int,
        gender: json['gender'] as String,
        readCount: json['readCount'] as int? ?? 0,
        usedThemes: (json['usedThemes'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      );
}

class GlobalState {
  static const _profilesKey = 'child_profiles';
  static const _activeIndexKey = 'active_profile_index';

  static final List<ChildProfile> profiles = [];
  static int activeProfileIndex = 0;

  static ChildProfile get activeProfile {
    if (profiles.isEmpty) {
      return ChildProfile(id: 'fallback_id', name: 'Kahraman', age: 5, gender: 'erkek'); // Fallback
    }
    return profiles[activeProfileIndex];
  }

  /// Uygulama açılışında cihazda kayıtlı profilleri yükler.
  /// Kullanıcı uygulamayı silip yeniden yüklemediği sürece bu veri kalıcı kalır.
  static Future<void> loadProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_profilesKey);

    profiles.clear();
    if (raw != null) {
      for (final item in raw) {
        profiles.add(ChildProfile.fromJson(jsonDecode(item) as Map<String, dynamic>));
      }
    }

    final savedIndex = prefs.getInt(_activeIndexKey) ?? 0;
    activeProfileIndex = (profiles.isNotEmpty && savedIndex < profiles.length) ? savedIndex : 0;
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
  static const _achievementsKey = 'unlocked_achievements';
  static Set<String> unlockedAchievements = {};
  
  // Peş peşe 3 masal kontrolü için oturum (uygulama açık kaldığı sürece) sayacı
  static int sessionStoryCount = 0;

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
      description: 'Peş peşe 3 masal yarattın.',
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
      description: 'Masallarını kitaplığında biriktirmeye başladın.',
      icon: Icons.library_books_rounded,
      color: Color(0xFF4DD0E1),
    ),
  ];

  /// Cihaza kaydedilmiş olan "Kazanılan Başarımlar" listesini yükler.
  static Future<void> loadAchievements() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_achievementsKey) ?? [];
    unlockedAchievements = raw.toSet();
  }

  /// Yeni bir başarım kazanıldığında çağrılır.
  /// Eğer zaten kazanılmışsa hiçbir şey yapmaz (animasyon oynatmaz).
  /// İlk defa kazanılıyorsa hem cihaza kaydeder hem de animasyonu tetikler.
  static Future<bool> unlockAchievement(String id) async {
    if (unlockedAchievements.contains(id)) return false; // Zaten kazanılmış

    unlockedAchievements.add(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_achievementsKey, unlockedAchievements.toList());
    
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

