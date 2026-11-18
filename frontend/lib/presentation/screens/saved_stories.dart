import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../services/flutter_story_service.dart';

/// Kaydedilmiş bir masalın tek bir sayfası (metin + cihaza indirilmiş görsel yolu).
class SavedStoryPage {
  final int page;
  final String text;
  final String imagePath; // cihazdaki yerel dosya yolu

  SavedStoryPage({required this.page, required this.text, required this.imagePath});

  Map<String, dynamic> toJson() => {'page': page, 'text': text, 'imagePath': imagePath};

  factory SavedStoryPage.fromJson(Map<String, dynamic> json) => SavedStoryPage(
        page: json['page'] as int,
        text: json['text'] as String,
        imagePath: json['imagePath'] as String,
      );
}

/// Kütüphanede duran, tamamlanmış ve kaydedilmiş bir masal.
class SavedStory {
  final String id;
  final String childId;
  final String childName;
  final String title;
  final List<SavedStoryPage> pages;
  final DateTime createdAt;

  SavedStory({
    required this.id,
    required this.childId,
    required this.childName,
    required this.title,
    required this.pages,
    required this.createdAt,
  });

  String get coverImagePath => pages.isNotEmpty ? pages.first.imagePath : '';

  Map<String, dynamic> toJson() => {
        'id': id,
        'childId': childId,
        'childName': childName,
        'title': title,
        'pages': pages.map((p) => p.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory SavedStory.fromJson(Map<String, dynamic> json) => SavedStory(
        id: json['id'] as String,
        childId: json['childId'] as String? ?? json['childName'] as String, // Geriye dönük uyumluluk
        childName: json['childName'] as String,
        title: json['title'] as String,
        pages: (json['pages'] as List)
            .map((p) => SavedStoryPage.fromJson(p as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

/// Kütüphanedeki masalların cihaz üzerinde kalıcı saklanması.
/// (Uygulama silinip yeniden yüklenirse bu liste de sıfırlanır.)
class SavedStoriesStore {
  static const _key = 'saved_stories';

  static Future<List<SavedStory>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    return raw
        .map((item) => SavedStory.fromJson(jsonDecode(item) as Map<String, dynamic>))
        .toList();
  }

  /// Sadece belirli bir çocuğa ait masalları getirir (en yeni en üstte).
  static Future<List<SavedStory>> loadForChild(String childId) async {
    final all = await loadAll();
    final mine = all.where((s) => s.childId == childId).toList();
    mine.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine;
  }

  static Future<void> save(SavedStory story) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    raw.add(jsonEncode(story.toJson()));
    await prefs.setStringList(_key, raw);
  }

  /// Masalı ve cihazdaki resim dosyalarını siler.
  static Future<void> delete(String id) => _deleteWhere((s) => s.id == id);

  /// Bir çocuk profili silindiğinde onun bütün masallarını da siler
  /// (yoksa masallar ve resimleri telefonda sahipsiz kalıyordu).
  static Future<void> deleteForChild(String childId) => _deleteWhere((s) => s.childId == childId);

  static Future<void> _deleteWhere(bool Function(SavedStory) test) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await loadAll();
    final removed = all.where(test).toList();
    all.removeWhere(test);
    await prefs.setStringList(_key, all.map((s) => jsonEncode(s.toJson())).toList());
    await StoryImages.deleteAll(removed.expand((s) => s.pages.map((p) => p.imagePath)));
  }
}
