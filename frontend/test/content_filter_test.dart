import 'dart:convert';
import 'dart:io';

import 'package:senin_masalin/services/content_filter.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sunucudaki liste ve ortak test örnekleri (backend/functions). Uygulamadaki filtre, sunucudakiyle
/// aynı listeyi taşımalı ve aynı örneklerde aynı sonucu vermeli.
Map<String, dynamic> _backendJson(String path) =>
    jsonDecode(File('../backend/functions/$path').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final list = _backendJson('blocked_words.json');
  final cases = _backendJson('test/blocked_words_cases.json');

  test('liste, sunucudaki blocked_words.json ile birebir aynı', () {
    expect(ContentFilter.words, list['words']);
    expect(ContentFilter.prefixes, list['prefixes']);
    expect(ContentFilter.joined, list['joined']);
  });

  test('küfür ve uygunsuz sözcükler; ekli, bitişik, harfleri ayrık, uzatılmış ve büyük harfli hâlleriyle yakalanır', () {
    for (final bad in (cases['blocked'] as List).cast<String>()) {
      expect(ContentFilter.isBlocked(bad), isTrue, reason: bad);
    }
  });

  test('masum sözcükler, ifadeler ve adlar engellenmez (sıkıcı, tamamına, götürmek, seksen, Amine...)', () {
    for (final ok in (cases['allowed'] as List).cast<String>()) {
      expect(ContentFilter.isBlocked(ok), isFalse, reason: ok);
    }
  });

  test('listedeki her sözcük kendi başına, küçük ve büyük harfle engellenir', () {
    String upperTr(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
    for (final word in [...ContentFilter.words, ...ContentFilter.prefixes, ...ContentFilter.joined]) {
      expect(ContentFilter.isBlocked(word), isTrue, reason: word);
      expect(ContentFilter.isBlocked(upperTr(word)), isTrue, reason: upperTr(word));
    }
  });

  test('boş ve yalnızca boşluk olan metin engellenmez', () {
    expect(ContentFilter.isBlocked(''), isFalse);
    expect(ContentFilter.isBlocked('   '), isFalse);
  });
}
