import 'dart:io';

import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:benim_masalim/services/credits_service.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

late Directory imagesDir;

List<String> filesOnDisk() => imagesDir.listSync().map((e) => e.uri.pathSegments.last).toList()..sort();

Map<dynamic, dynamic> page(int n, {String? url}) => {'page': n, 'text': 'Metin $n', 'imageUrl': url};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final root = Directory.systemTemp.createTempSync('masal_service_');
    imagesDir = Directory('${root.path}/images')..createSync();
    StoryImages.debugSetDirectory(imagesDir);
    addTearDown(() {
      StoryImages.debugSetDirectory(null);
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
  });

  test('resimsiz masal (kImagesEnabled=false): ağa hiç çıkılmaz, sayfalar sıralı döner', () async {
    var calls = 0;
    final service = StoryService(httpClient: MockClient((_) async {
      calls++;
      return http.Response('x', 200);
    }));

    final pages = await service.downloadPages([page(2), page(1), page(3)]);

    expect(calls, 0);
    expect(pages.map((p) => p.page), [1, 2, 3]);
    expect(pages.every((p) => p.imagePath.isEmpty), isTrue);
    expect(filesOnDisk(), isEmpty);
  });

  group('resim adresi güvenliği', () {
    test('yalnızca fal.ai sunucularının https adresleri güvenilir', () {
      for (final ok in [
        'https://v3.fal.media/files/abc/x.jpg',
        'https://fal.media/files/x.jpg',
        'https://v3b.fal.media/files/x.png',
        'https://queue.fal.run/x',
        'https://FAL.MEDIA/files/x.jpg',
        'https://v3.fal.media:443/files/x.jpg',
      ]) {
        expect(StoryService.isTrustedImageUrl(ok), isTrue, reason: ok);
      }
    });

    test('http, başka şemalar, başka alan adları, taklit adresler ve garip biçimler REDDEDİLİR', () {
      for (final bad in [
        'http://v3.fal.media/files/x.jpg', // https değil
        'file:///etc/passwd',
        'data:image/png;base64,AAAA',
        'javascript:alert(1)',
        'https://example.com/x.jpg', // başka alan adı
        'https://evilfal.media/x.jpg', // "fal.media" ile bitiyor ama alt alan adı değil
        'https://fal.media.evil.com/x.jpg', // taklit
        'https://v3.fal.media@evil.com/x.jpg', // kullanıcı bilgisi hilesi: gerçek sunucu evil.com
        'https://user:pass@v3.fal.media/x.jpg',
        'https://v3.fal.media:8443/x.jpg', // farklı port
        'https://127.0.0.1/x.jpg',
        'https://localhost/x.jpg',
        'https:///x.jpg',
        '',
        'bozuk adres',
        '//v3.fal.media/x.jpg',
      ]) {
        expect(StoryService.isTrustedImageUrl(bad), isFalse, reason: bad);
      }
    });

    test('güvenilmeyen adresten HİÇ indirme denenmez ve diskte dosya kalmaz', () async {
      var calls = 0;
      final service = StoryService(httpClient: MockClient((_) async {
        calls++;
        return http.Response('x', 200);
      }));

      await expectLater(
        service.downloadPages([page(1, url: 'https://evil.example.com/1.jpg')]),
        throwsA(isA<StoryGenerationException>()),
      );
      expect(calls, 0, reason: 'güvenilmeyen sunucuya istek atılmamalı');
      expect(filesOnDisk(), isEmpty);
    });

    test('güvenilir bir sayfa ile güvenilmeyen bir sayfa karışırsa hiçbir dosya yetim kalmaz', () async {
      final service = StoryService(httpClient: MockClient((_) async => http.Response('tamam', 200)));
      await expectLater(
        service.downloadPages([
          page(1, url: 'https://v3.fal.media/files/1.jpg'),
          page(2, url: 'http://v3.fal.media/files/2.jpg'),
        ]),
        throwsA(isA<StoryGenerationException>()),
      );
      expect(filesOnDisk(), isEmpty);
    });
  });

  test('resimler indirilip kalıcı klasöre kaydedilir', () async {
    final service = StoryService(httpClient: MockClient((_) async => http.Response('resim-verisi', 200)));

    final pages = await service.downloadPages([page(1, url: 'https://v3.fal.media/files/1.jpg'), page(2, url: 'https://v3.fal.media/files/2.jpg')]);

    expect(pages.map((p) => p.imagePath).every((n) => n.endsWith('.jpg')), isTrue);
    expect(filesOnDisk().length, 2);
    for (final p in pages) {
      expect(File('${imagesDir.path}/${p.imagePath}').readAsStringSync(), 'resim-verisi');
    }
  });

  test('geçici sunucu hatasında (500) tekrar dener ve düzelirse başarılı olur', () async {
    var attempts = 0;
    final service = StoryService(httpClient: MockClient((_) async {
      attempts++;
      return attempts < 3 ? http.Response('hata', 500) : http.Response('tamam', 200);
    }));

    final pages = await service.downloadPages([page(1, url: 'https://v3.fal.media/files/1.jpg')]);

    expect(attempts, 3);
    expect(pages.single.imagePath, isNotEmpty);
  });

  test('ağ hatasında da tekrar dener', () async {
    var attempts = 0;
    final service = StoryService(httpClient: MockClient((_) async {
      attempts++;
      if (attempts == 1) throw const SocketException('bağlantı yok');
      return http.Response('tamam', 200);
    }));

    final pages = await service.downloadPages([page(1, url: 'https://v3.fal.media/files/1.jpg')]);

    expect(attempts, 2);
    expect(pages.single.imagePath, isNotEmpty);
  });

  test('kalıcı hatada (404) TEKRAR DENEMEZ ve anlaşılır hata verir', () async {
    var attempts = 0;
    final service = StoryService(httpClient: MockClient((_) async {
      attempts++;
      return http.Response('yok', 404);
    }));

    await expectLater(
      service.downloadPages([page(1, url: 'https://v3.fal.media/files/1.jpg')]),
      throwsA(isA<StoryGenerationException>().having((e) => e.message, 'message', contains('1. sayfa'))),
    );
    expect(attempts, 1);
  });

  test('deneme hakkı bitince StoryGenerationException fırlatır (ham istisna sızmaz)', () async {
    var attempts = 0;
    final service = StoryService(httpClient: MockClient((_) async {
      attempts++;
      throw http.ClientException('koptu');
    }));

    await expectLater(
      service.downloadPages([page(1, url: 'https://v3.fal.media/files/1.jpg')]),
      throwsA(isA<StoryGenerationException>()),
    );
    expect(attempts, 3);
  });

  test('bir sayfa başarısız olursa diğer sayfaların indirdiği dosyalar silinir (yetim kalmaz)', () async {
    final service = StoryService(httpClient: MockClient((request) async {
      return request.url.path.endsWith('2.jpg') ? http.Response('yok', 404) : http.Response('tamam', 200);
    }));

    await expectLater(
      service.downloadPages([
        page(1, url: 'https://v3.fal.media/files/1.jpg'),
        page(2, url: 'https://v3.fal.media/files/2.jpg'),
        page(3, url: 'https://v3.fal.media/files/3.jpg'),
      ]),
      throwsA(isA<StoryGenerationException>()),
    );

    expect(filesOnDisk(), isEmpty);
  });

  group('backend hata kodlarının sınıflandırılması', () {
    final service = StoryService(httpClient: MockClient((_) async => http.Response('', 200)));
    StoryGenerationException map(String code, [String message = '']) =>
        service.exceptionFor(FirebaseFunctionsException(code: code, message: message));

    test('resource-exhausted (günlük fren): backend mesajı korunur; tekrar denenmez', () {
      final e = map('resource-exhausted', 'Bugün çok masal yazdık (20 masal).');
      expect(e.kind, GenerationFailure.quotaExhausted);
      expect(e.retryable, isFalse);
      expect(e.message, 'Bugün çok masal yazdık (20 masal).');
    });

    test('resource-exhausted + no-credits: hak alma penceresi için ayrı tür; güncel haklar taşınır ve yayınlanır', () {
      CreditsService.instance.debugReset();
      final e = service.exceptionFor(FirebaseFunctionsException(
        code: 'resource-exhausted',
        message: 'Masal hakkın kalmadı.',
        details: {
          'reason': 'no-credits',
          'credits': {'total': 0, 'welcomeLeft': 0, 'paidCredits': 0, 'monthlyAvailable': false, 'nextMonthlyAt': '2026-12-22T10:00:00.000Z'},
        },
      ));
      expect(e.kind, GenerationFailure.noCredits);
      expect(e.retryable, isFalse);
      expect(e.credits?.total, 0);
      expect(e.credits?.nextMonthlyAt, DateTime.utc(2026, 12, 22, 10).toLocal());
      expect(CreditsService.instance.state.value, e.credits, reason: 'menüdeki rozet de güncellenmeli');
      CreditsService.instance.debugReset();
    });

    test('invalid-argument ve failed-precondition: seçimler değişmeli; tekrar denenmez', () {
      for (final code in ['invalid-argument', 'failed-precondition']) {
        final e = map(code, 'Bu seçim masal için uygun değil.');
        expect(e.kind, GenerationFailure.changeChoices, reason: code);
        expect(e.retryable, isFalse, reason: code);
        expect(e.message, 'Bu seçim masal için uygun değil.');
      }
    });

    test('doğrulama hatası "Play Store" gibi yanıltıcı bir şey demez; yeniden açmayı önerir', () {
      for (final code in ['unauthenticated', 'permission-denied']) {
        final e = map(code, 'ham');
        expect(e.message, contains('yeniden aç'), reason: code);
        expect(e.message, isNot(contains('Play Store')), reason: code);
      }
    });

    test('mesaj gelmezse anlamlı bir varsayılan mesaj kullanılır', () {
      expect(map('resource-exhausted').message, contains('Yarın'));
      expect(map('invalid-argument').message, contains('farklı seçimler'));
    });

    test('geçici sayılan hatalar: ağ/sunucu meşgul, doğrulama, bilinmeyen kod', () {
      for (final code in ['unavailable', 'deadline-exceeded', 'unauthenticated', 'permission-denied', 'internal', 'unknown']) {
        final e = map(code, 'ham sunucu mesajı sızmamalı');
        expect(e.kind, GenerationFailure.transient, reason: code);
        expect(e.retryable, isTrue, reason: code);
        expect(e.message, isNot(contains('ham sunucu mesajı')), reason: '$code: iç hata metni kullanıcıya gösterilmemeli');
      }
    });
  });

  test('rapor gönderirken Firebase yoksa, üretim değil bildirime özgü mesaj verir', () async {
    final service = StoryService(httpClient: MockClient((_) async => http.Response('', 200)));
    await expectLater(
      service.reportStory(title: 't', pages: ['x'], reason: ''),
      throwsA(isA<StoryGenerationException>().having((e) => e.message, 'message', allOf(contains('Bildirim'), isNot(contains('Masal üretimi'))))),
    );
  });

  test('CreditsState: sunucu cevabı okunur; bozuk alanlar güvenli tarafta (0 / yok) yorumlanır', () {
    final ok = CreditsState.fromMap({
      'total': 4,
      'welcomeLeft': 2,
      'welcomeTotal': 3,
      'paidCredits': 1,
      'monthlyAvailable': true,
      'nextMonthlyAt': '2026-12-22T10:00:00.000Z',
    });
    expect(ok.total, 4);
    expect(ok.hasCredits, isTrue);
    expect(ok.monthlyAvailable, isTrue);
    expect(ok.nextMonthlyAt, DateTime.utc(2026, 12, 22, 10).toLocal());

    final bad = CreditsState.fromMap({'total': -3, 'welcomeLeft': 'x', 'paidCredits': double.nan, 'monthlyAvailable': 'evet', 'nextMonthlyAt': 'dün'});
    expect(bad.total, 0);
    expect(bad.hasCredits, isFalse);
    expect(bad.welcomeLeft, 0);
    expect(bad.paidCredits, 0);
    expect(bad.monthlyAvailable, isFalse);
    expect(bad.nextMonthlyAt, isNull);
  });

  test('Firebase hazır değilken haklar null döner (çökmez); masal üretimi anlaşılır hata verir', () async {
    final service = StoryService(httpClient: MockClient((_) async => http.Response('', 200)));
    CreditsService.instance.debugReset();
    expect(await CreditsService.instance.refresh(), isNull);

    const request = StoryRequest(childId: 'c', name: 'Ela', age: 6, gender: 'kız');
    await expectLater(
      service.generateStory(request),
      throwsA(isA<StoryGenerationException>().having((e) => e.message, 'message', contains('bu cihazda'))),
    );
  });
}
