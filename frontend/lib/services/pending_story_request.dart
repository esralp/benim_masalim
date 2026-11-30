import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Henüz telefona ulaşmamış masal isteğinin numarası.
///
/// Masal yazdırılırken bağlantı kopar ya da uygulama kapanırsa sunucu masalı bitirip hakkı düşmüş
/// olabilir. Bir sonraki istek AYNI numarayla gönderilir; sunucu ikinci kez hak düşmez
/// (backend/functions/ledger.js). Numara ancak bir masal telefona ulaşınca silinir. Masal içeriği ya da
/// kişisel bilgi tutulmaz.
class PendingStoryRequest {
  PendingStoryRequest._();

  static const _key = 'pending_story_request';

  /// Sunucudaki REQUEST_RETENTION_DAYS ile aynı: bundan sonra yeni bir numara alınır.
  static const retention = Duration(days: 2);

  /// Testlerde saati ilerletmek için.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static Future<Map<String, dynamic>?> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return null;
    final value = jsonDecode(raw);
    if (value is! Map<String, dynamic> || value['id'] is! String || value['startedAt'] is! int) return null;
    final startedAt = DateTime.fromMillisecondsSinceEpoch(value['startedAt'] as int);
    return clock().difference(startedAt) < retention ? value : null;
  }

  static Future<void> _write(Map<String, dynamic> value) async =>
      (await SharedPreferences.getInstance()).setString(_key, jsonEncode(value));

  static String _newId() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  /// Masal istenmeden önce çağrılır; istekte gönderilecek numarayı döner. Telefon kaydı
  /// okunamasa ya da yazılamasa bile masal istenebilir.
  static Future<String> begin() async {
    Map<String, dynamic>? current;
    try {
      current = await _read();
    } catch (e) {
      debugPrint('Yarım kalan istek okunamadı (önemli değil): $e');
    }
    final value = {
      'id': current?['id'] ?? _newId(),
      'startedAt': clock().millisecondsSinceEpoch,
      // Uygulama istek sürerken kapanırsa bu "true" olarak kalır.
      'inFlight': true,
      'lost': current?['lost'] == true || current?['inFlight'] == true,
    };
    try {
      await _write(value);
    } catch (e) {
      debugPrint('İstek numarası kaydedilemedi (önemli değil): $e');
    }
    return value['id'] as String;
  }

  /// Masal telefona ulaştı.
  static Future<void> delivered() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (e) {
      debugPrint('İstek numarası silinemedi (önemli değil): $e');
    }
  }

  /// İstek hata ile bitti. [outcomeUnknown]: sunucunun masalı yazıp yazmadığı bilinmiyor (bağlantı
  /// koptu, süre doldu...). Sunucunun kesin bir cevabı (ör. "hak kalmadı") önceki belirsizliği silmez.
  static Future<void> failed({required bool outcomeUnknown}) async {
    try {
      final current = await _read();
      if (current == null) return;
      await _write({...current, 'inFlight': false, 'lost': current['lost'] == true || outcomeUnknown});
    } catch (e) {
      debugPrint('İstek durumu kaydedilemedi (önemli değil): $e');
    }
  }

  /// Akıbeti bilinmeyen bir istek var mı? Varsa "hakkın kalmadı" penceresi baştan gösterilmez:
  /// ulaşmayan masal yeni hak istemeden yeniden yazdırılabilir.
  static Future<bool> hasUnresolved() async {
    try {
      final current = await _read();
      return current != null && (current['inFlight'] == true || current['lost'] == true);
    } catch (_) {
      return false;
    }
  }
}
