import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:senin_masalin/services/credits_service.dart';
import 'package:senin_masalin/services/flutter_story_service.dart';
import 'package:senin_masalin/services/pending_story_request.dart';
import 'package:senin_masalin/services/story_illustrator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

late Directory imagesDir;

List<String> filesOnDisk() => imagesDir.listSync().map((e) => e.uri.pathSegments.last).toList()..sort();

/// Geçerli bir JPEG başlığı taşıyan küçük veri.
final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);
final _jpegUri = 'data:image/jpeg;base64,${base64Encode(_jpeg)}';

Map<dynamic, dynamic> page(int n, {String? image}) => {'page': n, 'text': 'Metin $n', 'imageUrl': null, 'imageData': image};

const _request = StoryRequest(childId: 'c', name: 'Ela', age: 6, gender: 'kız', tema: 'Orman');

Map<String, dynamic> _response({Object? images, String? image}) => {
      'pages': [for (var i = 1; i <= 4; i++) page(i, image: image)],
      'images': images,
      'credits': null,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PendingStoryRequest.clock = DateTime.now;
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

  group('masal cevabı: metin hemen gelir', () {
    test('resimsiz masal: sayfalar sıralı döner, resim işi yok, diske bir şey yazılmaz', () {
      final story = StoryService.storyFromResponse([page(2), page(1), page(3)], null, requestId: 'r1');
      expect(story.pages.map((p) => p.page), [1, 2, 3]);
      expect(story.pages.every((p) => p.imagePath.isEmpty), isTrue);
      expect(story.imageJob, isNull);
      expect(filesOnDisk(), isEmpty);
    });

    test('resimli masal: sunucunun bileti istek numarasıyla resim işine dönüşür', () {
      final story = StoryService.storyFromResponse([page(1)], {'ticket': 'bilet.imza'}, requestId: 'r1');
      expect((story.imageJob!.id, story.imageJob!.ticket), ('r1', 'bilet.imza'));
      expect(story.imageJob!.isExpired(DateTime.now()), isFalse);
      expect(story.imageJob!.isExpired(DateTime.now().add(const Duration(days: 2, minutes: 1))), isTrue);
    });

    test('bilet bozuksa masal resimsiz açılır; bozuk sayfa hata sayılır', () {
      for (final images in [<String, Object>{}, {'ticket': 5}, {'ticket': ''}, 'bozuk']) {
        expect(StoryService.storyFromResponse([page(1)], images, requestId: 'r').imageJob, isNull, reason: '$images');
      }
      expect(() => StoryService.storyFromResponse([], null, requestId: 'r'), throwsA(anything));
      expect(() => StoryService.storyFromResponse([{'page': 1, 'text': null}], null, requestId: 'r'), throwsA(anything));
    });

    test('resim süresi sunucudaki saklama süresiyle aynı', () {
      final ledger = File('../backend/functions/ledger.js').readAsStringSync();
      final days = int.parse(RegExp(r'const REQUEST_RETENTION_DAYS = (\d+);').firstMatch(ledger)!.group(1)!);
      expect(IllustrationJob.lifetime.inDays, days);
    });
  });

  group('tek sayfa resmi', () {
    Future<PageDrawResult> draw(
      Object? answer, {
      int pageNumber = 1,
      String? reference,
      List<Map<String, Object>>? sent,
    }) {
      final service = StoryService(drawBackend: (payload) async {
        sent?.add(payload);
        if (answer is Map) return Map<String, dynamic>.from(answer);
        throw answer!;
      });
      return service.drawPage(ticket: 'bilet', page: pageNumber, referenceFile: reference);
    }

    test('gelen resim kalıcı klasöre kaydedilir', () async {
      final sent = <Map<String, Object>>[];
      final result = await draw({'imageData': _jpegUri, 'creditRefunded': false}, sent: sent) as PageDrawn;
      expect(File('${imagesDir.path}/${result.fileName}').readAsBytesSync(), _jpeg);
      expect(sent.single, {'ticket': 'bilet', 'page': 1});
    });

    test('2-4. sayfada kayıtlı 1. resim sunucuya geri gönderilir (aynı kahraman)', () async {
      File('${imagesDir.path}/ilk.jpg').writeAsBytesSync(_jpeg);
      final sent = <Map<String, Object>>[];
      await draw({'imageData': _jpegUri}, pageNumber: 3, reference: 'ilk.jpg', sent: sent);
      expect(sent.single['reference'], _jpegUri);
    });

    test('1. resim telefonda okunamıyorsa sunucuya hiç istek gitmez', () async {
      final sent = <Map<String, Object>>[];
      final result = await draw({'imageData': _jpegUri}, pageNumber: 2, reference: 'yok.jpg', sent: sent) as PageFailed;
      expect(result.issue, ImageIssue.reference);
      expect(sent, isEmpty);
    });

    test('sunucu çizemedi: sebep ve hak iadesi taşınır', () async {
      final result = await draw({'imageData': null, 'reason': 'filtered', 'creditRefunded': true}) as PageFailed;
      expect((result.issue, result.creditRefunded), (ImageIssue.filtered, true));
    });

    test('bozuk, resim olmayan, bağlantı ya da aşırı büyük veri kaydedilmez ("telefona kaydedilemedi")', () async {
      final huge = base64Encode([0xFF, 0xD8, 0xFF, ...List.filled(5 * 1024 * 1024, 0)]);
      for (final bad in [
        'https://v3.fal.media/files/x.jpg',
        'data:image/jpeg;base64,!!!',
        'data:image/jpeg;base64,${base64Encode(utf8.encode('<html>'))}',
        'data:text/html;base64,${base64Encode(_jpeg)}',
        'data:image/jpeg;base64,$huge',
      ]) {
        final result = await draw({'imageData': bad}) as PageFailed;
        expect(result.issue, ImageIssue.device);
      }
      expect(filesOnDisk(), isEmpty);
    });

    test('resim klasörü yazılamıyorsa (dolu disk vb.) "telefona kaydedilemedi"', () async {
      StoryImages.debugSetDirectory(Directory('${imagesDir.path}/yok/boyle/klasor'));
      expect((await draw({'imageData': _jpegUri}) as PageFailed).issue, ImageIssue.device);
    });

    test('hata kodları: "hâlâ çiziliyor" beklenir; bağlantı sorunları tekrar denenir; süre ve red kesindir', () async {
      PageDrawResult map(String code, [String? reason]) => StoryService.drawFailureFor(FirebaseFunctionsException(
          code: code, message: '', details: reason == null ? null : {'reason': reason}));
      expect((map('aborted') as PageRetryLater).inProgress, isTrue);
      for (final code in ['unavailable', 'deadline-exceeded', 'internal', 'unknown', 'unauthenticated', 'resource-exhausted']) {
        expect((map(code) as PageRetryLater).inProgress, isFalse, reason: code);
      }
      expect((map('failed-precondition', 'expired') as PageFailed).issue, ImageIssue.expired);
      expect((map('failed-precondition', 'reference-mismatch') as PageFailed).issue, ImageIssue.unavailable);
      for (final code in ['invalid-argument', 'permission-denied']) {
        expect((map(code) as PageFailed).creditRefunded, isFalse, reason: code);
      }
      expect(await draw(const SocketException('koptu')), isA<PageRetryLater>());
    });
  });

  group('istek numarası: ulaşmayan masalda ikinci hak düşmesin', () {
    test('istek sunucuya numara, resmi veri olarak alabildiği bilgisi ve eski sunucu için skipImages taşır', () async {
      final sent = <Map<String, Object>>[];
      await StoryService(backend: (p) async {
        sent.add(p);
        return _response();
      }).generateStory(_request);
      expect(sent.single['requestId'], matches(RegExp(r'^[a-f0-9]{32}$')));
      expect(sent.single['inlineImages'], isTrue);
      expect(sent.single['skipImages'], isTrue);
    });

    Future<List<String>> idsAfter(List<Object?> outcomes) async {
      final ids = <String>[];
      var call = 0;
      final service = StoryService(backend: (p) async {
        ids.add(p['requestId']! as String);
        final outcome = outcomes[call++];
        if (outcome != null) throw outcome;
        return _response();
      });
      for (var i = 0; i < outcomes.length; i++) {
        try {
          await service.generateStory(_request);
        } on StoryGenerationException catch (_) {}
      }
      return ids;
    }

    test('bağlantı koparsa ya da süre dolarsa SONRAKİ istek aynı numarayı gönderir', () async {
      final ids = await idsAfter([
        const SocketException('koptu'),
        FirebaseFunctionsException(code: 'deadline-exceeded', message: ''),
        FirebaseFunctionsException(code: 'aborted', message: ''),
        null,
      ]);
      expect(ids.toSet().length, 1);
      expect(await PendingStoryRequest.hasUnresolved(), isFalse);
    });

    test('masal telefona ulaşınca numara yenilenir', () async {
      final ids = await idsAfter([null, null]);
      expect(ids.toSet().length, 2);
    });

    test('akıbeti bilinmeyen istek varken "çözülmemiş" sayılır; kesin ret tek başına saymaz', () async {
      await idsAfter([FirebaseFunctionsException(code: 'resource-exhausted', message: 'x')]);
      expect(await PendingStoryRequest.hasUnresolved(), isFalse);
      await idsAfter([const SocketException('koptu')]);
      expect(await PendingStoryRequest.hasUnresolved(), isTrue);
      // Sonraki denemede kesin ret (ör. günlük sınır) kaybolan masalı unutturmaz.
      await idsAfter([FirebaseFunctionsException(code: 'resource-exhausted', message: 'x')]);
      expect(await PendingStoryRequest.hasUnresolved(), isTrue);
    });

    test('uygulama istek sürerken kapanırsa numara korunur ve çözülmemiş sayılır', () async {
      final first = await PendingStoryRequest.begin();
      expect(await PendingStoryRequest.hasUnresolved(), isTrue);
      expect(await PendingStoryRequest.begin(), first);
    });

    test('süre sunucudakiyle aynı (ledger.js); dolunca yeni numara alınır', () async {
      final ledger = File('../backend/functions/ledger.js').readAsStringSync();
      final days = int.parse(RegExp(r'const REQUEST_RETENTION_DAYS = (\d+);').firstMatch(ledger)!.group(1)!);
      expect(PendingStoryRequest.retention.inDays, days);
      final first = await PendingStoryRequest.begin();
      PendingStoryRequest.clock = () => DateTime.now().add(PendingStoryRequest.retention + const Duration(minutes: 1));
      expect(await PendingStoryRequest.hasUnresolved(), isFalse);
      expect(await PendingStoryRequest.begin(), isNot(first));
    });

    test('bozuk kayıt masal istemeyi engellemez', () async {
      SharedPreferences.setMockInitialValues({'pending_story_request': '{bozuk'});
      expect(await PendingStoryRequest.hasUnresolved(), isFalse);
      expect(await PendingStoryRequest.begin(), hasLength(32));
    });
  });

  group('bildirim resmi', () {
    test('küçük resim olduğu gibi gider', () async {
      expect(await StoryService.reportImageData(_jpeg), _jpegUri);
    });

    test('resim olmayan veri gönderilmez', () async {
      expect(await StoryService.reportImageData(Uint8List.fromList(utf8.encode('<html></html>'))), isNull);
    });

    test('sınır, sunucunun karakter sınırının altında kalır', () {
      final validation = File('../backend/functions/validation.js').readAsStringSync();
      final max = int.parse(
          RegExp(r'const MAX_REPORT_IMAGE_CHARS = ([0-9_]+);').firstMatch(validation)!.group(1)!.replaceAll('_', ''));
      final encoded = (StoryService.maxReportImageBytes / 3).ceil() * 4 + 'data:image/jpeg;base64,'.length;
      expect(encoded, lessThanOrEqualTo(max));
    });
  });

  group('backend hata kodlarının sınıflandırılması', () {
    final service = StoryService();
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
        message: 'Masal hakkınız kalmadı.',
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

    test('aborted: aynı masal hâlâ hazırlanıyor; tekrar denenebilir', () {
      final e = map('aborted');
      expect(e.kind, GenerationFailure.transient);
      expect(e.message, contains('hâlâ hazırlanıyor'));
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
    final service = StoryService();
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
    final service = StoryService();
    CreditsService.instance.debugReset();
    expect(await CreditsService.instance.refresh(), isNull);

    const request = StoryRequest(childId: 'c', name: 'Ela', age: 6, gender: 'kız');
    await expectLater(
      service.generateStory(request),
      throwsA(isA<StoryGenerationException>().having((e) => e.message, 'message', contains('bu cihazda'))),
    );
  });
}
