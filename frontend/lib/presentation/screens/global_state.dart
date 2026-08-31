import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ChildProfile {
  final String name;
  final int age;
  final String gender;

  ChildProfile({
    required this.name,
    required this.age,
    required this.gender,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'age': age,
        'gender': gender,
      };

  factory ChildProfile.fromJson(Map<String, dynamic> json) => ChildProfile(
        name: json['name'] as String,
        age: json['age'] as int,
        gender: json['gender'] as String,
      );
}

class GlobalState {
  static const _profilesKey = 'child_profiles';
  static const _activeIndexKey = 'active_profile_index';

  static final List<ChildProfile> profiles = [];
  static int activeProfileIndex = 0;

  static ChildProfile get activeProfile {
    if (profiles.isEmpty) {
      return ChildProfile(name: 'Kahraman', age: 5, gender: 'erkek'); // Fallback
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
}
