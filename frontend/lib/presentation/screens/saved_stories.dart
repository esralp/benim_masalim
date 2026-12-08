import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/flutter_story_service.dart';
import '../../services/story_illustrator.dart';
import 'story_draft_store.dart';

/// Kaydedilmiş bir masalın tek bir sayfası (metin + cihaza indirilmiş görsel yolu).
class SavedStoryPage {
  final int page;
  final String text;
  final String imagePath; // cihazdaki yerel dosya adı (resim yoksa boş)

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

  /// Resimleri henüz tamamlanmamış masalda sonraki resimleri istemek için gerekenler; yoksa null.
  final IllustrationJob? imageJob;

  /// Resmi olmayan sayfalar ve sebepleri ("Resim neden yok?").
  final ImageNotice imageNotice;

  SavedStory({
    required this.id,
    required this.childId,
    required this.childName,
    required this.title,
    required this.pages,
    required this.createdAt,
    this.imageJob,
    this.imageNotice = ImageNotice.none,
  });

  /// Sayfa → resim dosyası ('' = yok).
  Map<int, String> get pageImages => {for (final p in pages) p.page: p.imagePath};

  String get coverImagePath => pages.isNotEmpty ? pages.first.imagePath : '';

  Map<String, dynamic> toJson() => {
        'id': id,
        'childId': childId,
        'childName': childName,
        'title': title,
        'pages': pages.map((p) => p.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        if (imageJob != null) 'imageJob': imageJob!.toJson(),
        if (!imageNotice.isEmpty) 'imageNotice': imageNotice.toJson(),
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
        imageJob: IllustrationJob.fromJson(json['imageJob']),
        imageNotice: ImageNotice.fromJson(json['imageNotice']),
      );
}

/// Kütüphanedeki masalların cihaz üzerinde kalıcı saklanması.
/// (Uygulama silinip yeniden yüklenirse bu liste de sıfırlanır.)
///
/// Masallar uygulamanın belgeler klasöründeki tek bir JSON dosyasında durur.
/// Eskiden hepsi SharedPreferences içinde tek bir listeydi: her kayıtta tüm
/// liste yeniden yazılıyor ve Android bunu uygulama açılırken topluca
/// yüklüyordu; masal sayısı arttıkça yavaşlardı.
///
/// - Yazma işlemleri sıraya sokulur (iki işlem birbirinin verisini ezmez).
/// - Dosya önce geçici dosyaya yazılıp yerine taşınır (yarıda kesilirse bozulmaz).
/// - Okunamayan tek bir kayıt diğer masalları gizlemez.
/// - Eski SharedPreferences verisi ilk açılışta kayıpsız taşınır.
class SavedStoriesStore {
  static const _legacyKey = 'saved_stories';
  static const _fileName = 'saved_stories.json';

  static Directory? _directoryOverride;
  static Future<void> _lock = Future.value();

  /// Testlerde gerçek belgeler klasörü yerine geçici klasör kullanmak için.
  /// Kuyruğu da sıfırlar: önceki bir testten yarım kalmış bir işlem, sonraki
  /// testin kilidini sonsuza dek tutmasın.
  @visibleForTesting
  static void useDirectory(Directory? directory) {
    _directoryOverride = directory;
    _lock = Future.value();
  }

  /// Masal dosyalarının durduğu klasör (testlerde [useDirectory] ile değiştirilir).
  static Future<Directory> directory() async => _directoryOverride ?? await getApplicationDocumentsDirectory();

  static Future<File> _file() async => File('${(await directory()).path}/$_fileName');

  /// İşlemleri tek tek, sırayla çalıştırır (okuma-değiştirme-yazma yarışını önler).
  static Future<T> _synchronized<T>(Future<T> Function() action) {
    final result = Completer<T>();
    final previous = _lock;
    _lock = result.future.then<void>((_) {}, onError: (_) {});
    previous.then((_) async {
      try {
        result.complete(await action());
      } catch (e, s) {
        result.completeError(e, s);
      }
    });
    return result.future;
  }

  /// Dosyadaki ham kayıtları döner. Dosya yoksa eski depodan taşır.
  /// Dosya tamamen bozuksa yedeğini alıp [FormatException] fırlatır.
  static Future<List<Map<String, dynamic>>> _readRaw() async {
    final file = await _file();
    if (!await file.exists()) return _migrateLegacy(file);

    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) throw const FormatException('Kayıt dosyası liste değil');
      return decoded.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    } on FormatException {
      try {
        await file.copy('${file.path}.bozuk'); // Silmeden önce yedeğini sakla.
      } catch (_) {}
      rethrow;
    }
  }

  static Future<void> _writeRaw(List<Map<String, dynamic>> entries) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(entries), flush: true);
    await temp.rename(file.path);
  }

  /// Eski SharedPreferences listesini dosyaya taşır. Eski anahtar ANCAK yeni
  /// dosya başarıyla yazıldıktan sonra silinir.
  static Future<List<Map<String, dynamic>>> _migrateLegacy(File file) async {
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getStringList(_legacyKey);
    if (legacy == null) return [];

    final entries = <Map<String, dynamic>>[];
    for (final item in legacy) {
      try {
        final decoded = jsonDecode(item);
        if (decoded is Map) entries.add(Map<String, dynamic>.from(decoded));
      } catch (e) {
        debugPrint('Eski bozuk masal kaydı atlandı: $e');
      }
    }
    await _writeRaw(entries);
    await prefs.remove(_legacyKey);
    return entries;
  }

  /// Bozuk dosya durumunda boş liste sayar (uygulama yine çalışır).
  static Future<List<Map<String, dynamic>>> _readRawOrEmpty() async {
    try {
      return await _readRaw();
    } on FormatException {
      return [];
    }
  }

  static SavedStory? _tryParse(Map<String, dynamic> raw) {
    try {
      return SavedStory.fromJson(raw);
    } catch (e) {
      debugPrint('Okunamayan masal kaydı atlandı: $e');
      return null;
    }
  }

  static Future<List<SavedStory>> loadAll() => _synchronized(() async {
        final raw = await _readRawOrEmpty();
        return raw.map(_tryParse).whereType<SavedStory>().toList();
      });

  /// Sadece belirli bir çocuğa ait masalları getirir (en yeni en üstte).
  static Future<List<SavedStory>> loadForChild(String childId) async {
    final all = await loadAll();
    final mine = all.where((s) => s.childId == childId).toList();
    mine.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine;
  }

  static Future<void> save(SavedStory story) => _synchronized(() async {
        final raw = await _readRawOrEmpty();
        raw.add(story.toJson());
        await _writeRaw(raw);
      });

  /// Resimleri sonradan gelen bir masalın kaydını günceller. Bu resim sırasına ait masal
  /// kütüphanede yoksa hiçbir şey yapmaz (kayıt OLUŞTURMAZ).
  static Future<void> updateImages(StoryIllustration illustration) => _synchronized(() async {
        final raw = await _readRawOrEmpty();
        var changed = false;
        for (final entry in raw) {
          final job = entry['imageJob'];
          if (job is! Map || job['id'] != illustration.job.id) continue;
          final pages = entry['pages'];
          if (pages is! List) continue;
          for (final page in pages) {
            if (page is Map && page['page'] is int) {
              final file = illustration.fileFor(page['page'] as int);
              if (file.isNotEmpty) page['imagePath'] = file;
            }
          }
          if (!illustration.notice.isEmpty) entry['imageNotice'] = illustration.notice.toJson();
          if (illustration.isFinished) {
            entry.remove('imageJob');
          } else {
            entry['imageJob'] = illustration.job.toJson(); // Karakter kartı sonradan gelmiş olabilir.
          }
          changed = true;
        }
        if (changed) await _writeRaw(raw);
      });

  /// Masalı ve cihazdaki resim dosyalarını siler.
  static Future<void> delete(String id) => _deleteWhere((s) => s.id == id);

  /// Bir çocuk profili silindiğinde onun bütün masallarını da siler
  /// (yoksa masallar ve resimleri telefonda sahipsiz kalıyordu).
  static Future<void> deleteForChild(String childId) => _deleteWhere((s) => s.childId == childId);

  static Future<void> _deleteWhere(bool Function(SavedStory) test) async {
    final removed = await _synchronized(() async {
      final raw = await _readRawOrEmpty();
      final kept = <Map<String, dynamic>>[];
      final removed = <SavedStory>[];
      for (final entry in raw) {
        final story = _tryParse(entry);
        // Okunamayan kayıtlara dokunma: silinecekler arasında olmadığını
        // bilemeyiz, veriyi kaybetmeyelim.
        if (story != null && test(story)) {
          removed.add(story);
        } else {
          kept.add(entry);
        }
      }
      if (removed.isNotEmpty) await _writeRaw(kept);
      return removed;
    });
    for (final story in removed) {
      IllustrationService.cancel(story.imageJob?.id); // Silinen masala resim istenmesin.
    }
    await StoryImages.deleteAll(
        removed.expand((s) => [...s.pages.map((p) => p.imagePath), s.imageJob?.cardFile ?? '']));
  }

  /// Hiçbir masala bağlı olmayan resim dosyalarını siler (ör. üretilip de
  /// kaydedilmeyen masalların resimleri). Uygulama açılışında çağrılır.
  ///
  /// Güvenlik önlemleri: kayıt dosyası okunamıyorsa HİÇBİR ŞEY silmez;
  /// okunamayan kayıtların resimlerini de korur (ham veriden tarar); yakın
  /// zamanda oluşturulmuş dosyalara ([minAge]) dokunmaz. Silinen dosya sayısını döner.
  static Future<int> cleanupOrphanImages({Duration minAge = const Duration(days: 1)}) async {
    try {
      final raw = await _synchronized(_readRaw); // Bozuksa burada fırlatır → iptal.

      // Henüz kaydedilmemiş masalın (taslak) resimleri de kullanımdadır.
      final referenced = <String>{...await StoryDraftStore.imageNames()};
      for (final entry in raw) {
        // Resimleri süren masalın karakter kartı da kullanımdadır.
        final job = entry['imageJob'];
        if (job is Map && job['cardFile'] is String) referenced.add(job['cardFile'] as String);
        final pages = entry['pages'];
        if (pages is! List) continue;
        for (final page in pages) {
          if (page is Map && page['imagePath'] is String) {
            final name = (page['imagePath'] as String).split(RegExp(r'[/\\]')).last;
            if (name.isNotEmpty) referenced.add(name);
          }
        }
      }

      final cutoff = DateTime.now().subtract(minAge);
      var deleted = 0;
      for (final file in await StoryImages.listFiles()) {
        final name = file.uri.pathSegments.last;
        if (referenced.contains(name)) continue;
        try {
          if (file.lastModifiedSync().isAfter(cutoff)) continue;
          await file.delete();
          deleted++;
        } catch (_) {
          // Silinemeyen dosya yüzünden temizliği bırakmayalım.
        }
      }
      return deleted;
    } catch (e) {
      debugPrint('Yetim resim temizliği atlandı: $e');
      return 0;
    }
  }
}
