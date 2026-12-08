import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../services/flutter_story_service.dart';
import '../../services/story_illustrator.dart';
import 'saved_stories.dart';
import 'story_request.dart';

/// Hazırlanmış ama henüz kaydedilmemiş (ya da silinmemiş) masal.
class StoryDraft {
  final StoryRequest request;
  final List<SavedStoryPage> pages;
  final ImageNotice notice;

  /// Resimleri henüz tamamlanmamışsa sonraki resimleri istemek için gerekenler.
  final IllustrationJob? imageJob;

  const StoryDraft({required this.request, required this.pages, this.notice = ImageNotice.none, this.imageJob});

  /// Sayfa → resim dosyası ('' = yok).
  Map<int, String> get pageImages => {for (final p in pages) p.page: p.imagePath};

  /// Okuma ekranının beklediği biçim.
  List<Map<String, dynamic>> get pageMaps => [for (final p in pages) p.toJson()];

  Map<String, dynamic> toJson() => {
        'request': request.toJson(),
        'pages': [for (final p in pages) p.toJson()],
        'notice': notice.toJson(),
        if (imageJob != null) 'imageJob': imageJob!.toJson(),
      };

  factory StoryDraft.fromJson(Map<String, dynamic> json) {
    final pages = [
      for (final p in json['pages'] as List) SavedStoryPage.fromJson(p as Map<String, dynamic>),
    ];
    if (pages.isEmpty) throw const FormatException('Taslakta sayfa yok');
    return StoryDraft(
      request: StoryRequest.fromJson(json['request'] as Map<String, dynamic>),
      pages: pages,
      notice: ImageNotice.fromJson(json['notice']),
      imageJob: IllustrationJob.fromJson(json['imageJob']),
    );
  }
}

/// Hazır masal telefona ulaştığı AN buraya yazılır. Android uygulamayı kapatsa ya da çocuk üretim
/// ekranından çıksa da masal (kullanılan hak) kaybolmaz; ana menü onu yeniden sunar.
///
/// Tek taslak tutulur: yenisi istenmeden önce eskisi okunur ya da silinir. Dosya Android'in bulut
/// yedeğine girmez (yalnızca kaydedilen masallar girer; bkz. res/xml).
class StoryDraftStore {
  StoryDraftStore._();

  static const _fileName = 'draft_story.json';

  /// Sıradaki işlemlerin beklediği son işlem; sırada kimse yoksa null.
  static Future<void>? _tail;

  @visibleForTesting
  static void debugReset() => _tail = null;

  /// Yazma, okuma ve silme çağrıldıkları SIRAYLA çalışır: "sil" bitmeden gelen "oku" eski taslağı görmez.
  static Future<T> _synchronized<T>(Future<T> Function() action) {
    final result = Completer<T>();
    final previous = _tail ?? Future<void>.value();
    late final Future<void> mine;
    void leave() {
      if (identical(_tail, mine)) _tail = null;
    }

    mine = result.future.then<void>((_) => leave(), onError: (_) => leave());
    _tail = mine;
    previous.then((_) async {
      try {
        result.complete(await action());
      } catch (e, s) {
        result.completeError(e, s);
      }
    });
    return result.future;
  }

  static Future<File> _file() async => File('${(await SavedStoriesStore.directory()).path}/$_fileName');

  // Okuma ve silme eşzamanlıdır: dosya küçüktür ve ana menü "Maceramı Başlat" demeden önce buna bakar.
  static Future<StoryDraft?> _read() async {
    final file = await _file();
    if (!file.existsSync()) return null;
    return StoryDraft.fromJson(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
  }

  static Future<void> _write(StoryDraft draft) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(draft.toJson()), flush: true);
    await temp.rename(file.path);
  }

  /// Hata fırlatmaz: taslak yazılamasa da masal gösterilir.
  static Future<void> save(StoryDraft draft) => _synchronized(() async {
        try {
          await _write(draft);
        } catch (e) {
          debugPrint('Masal taslağı kaydedilemedi: $e');
        }
      });

  /// Sonradan gelen resimleri taslağa işler. Taslak bu resim sırasına ait değilse (kaydedildi,
  /// silindi) hiçbir şey yapmaz: silinmiş taslağı geri GETİRMEZ.
  static Future<void> updateImages(StoryIllustration illustration) => _synchronized(() async {
        try {
          final draft = await _read();
          if (draft == null || draft.imageJob?.id != illustration.job.id) return;
          await _write(StoryDraft(
            request: draft.request,
            pages: [
              for (final p in draft.pages)
                SavedStoryPage(
                  page: p.page,
                  text: p.text,
                  imagePath: illustration.fileFor(p.page).isEmpty ? p.imagePath : illustration.fileFor(p.page),
                ),
            ],
            notice: illustration.notice,
            imageJob: illustration.isFinished ? null : illustration.job,
          ));
        } catch (e) {
          debugPrint('Masal taslağının resimleri kaydedilemedi: $e');
        }
      });

  /// Bekleyen taslak; yoksa ya da okunamıyorsa null.
  static Future<StoryDraft?> load() => _synchronized(() async {
        try {
          return await _read();
        } catch (e) {
          debugPrint('Masal taslağı okunamadı: $e');
          return null;
        }
      });

  /// Taslağı unutur. Resimlere DOKUNMAZ: kaydedilen masal aynı resimleri kullanır.
  static Future<void> clear() => _synchronized(() async {
        try {
          final file = await _file();
          if (file.existsSync()) file.deleteSync();
        } catch (e) {
          debugPrint('Masal taslağı silinemedi: $e');
        }
      });

  /// Taslağı resimleriyle birlikte siler.
  static Future<void> discard(StoryDraft draft) async {
    final job = draft.imageJob;
    if (job != null) await IllustrationService.discard(IllustrationService.find(job.id));
    await clear();
    await StoryImages.deleteAll([...draft.pages.map((p) => p.imagePath), job?.cardFile ?? '']);
  }

  /// Çocuk profili silinince onun taslağı da silinir.
  static Future<void> clearForChild(String childId) async {
    final draft = await load();
    if (draft != null && draft.request.childId == childId) await discard(draft);
  }

  /// Taslağın kullandığı resim dosyaları (yetim resim temizliği bunlara dokunmaz). Taslak
  /// okunamıyorsa hata fırlatır; temizlik o zaman hiçbir şey silmez.
  static Future<Set<String>> imageNames() => _synchronized(() async {
        final draft = await _read();
        return {
          for (final p in draft?.pages ?? const <SavedStoryPage>[])
            if (p.imagePath.isNotEmpty) p.imagePath.split(RegExp(r'[/\\]')).last,
          // Resimleri süren masalın karakter kartı da kullanımdadır.
          if (draft?.imageJob?.cardFile.isNotEmpty ?? false) draft!.imageJob!.cardFile,
        };
      });
}
