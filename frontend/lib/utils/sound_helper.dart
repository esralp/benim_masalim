import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class SoundHelper {
  static final AudioPlayer _pageFlipPlayer = AudioPlayer();

  // Sesleri önceden yükleyerek gecikmeyi (delay) sıfıra indirir
  static Future<void> preloadSounds() async {
    try {
      await _pageFlipPlayer.setSource(AssetSource('sounds/page_flip.mp3'));
    } catch (e) {
      if (kDebugMode) {
        print('Sesler önceden yüklenemedi: $e');
      }
    }
  }

  // Kitap okuma sayfası için sayfa çevirme sesi
  static Future<void> playPageFlipSound() async {
    try {
      if (_pageFlipPlayer.state == PlayerState.playing) {
        await _pageFlipPlayer.stop();
      }
      await _pageFlipPlayer.play(AssetSource('sounds/page_flip.mp3'), volume: 1.0);
    } catch (e) {
      if (kDebugMode) {
        print('Sayfa çevirme sesi çalınamadı: $e');
      }
    }
  }

  // BouncingButton için ahşap tıklama sesi (İptal edildi, kodların hata vermemesi için boş bırakıldı)
  static Future<void> playClickSound() async {}
}
