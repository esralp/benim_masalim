import 'package:audioplayers/audioplayers.dart';

class SoundHelper {
  // Tek bir player yerine her tıklamada hızlı yanıt için pool mantığı kullanabiliriz,
  // ancak ses çok kısa (50ms) olduğu için tek player da işimizi görecektir.
  // Daha iyi performans için AssetSource'u cacheliyoruz.
  static final AudioPlayer _player = AudioPlayer();

  static Future<void> init() async {
    await _player.setReleaseMode(ReleaseMode.stop);
  }

  static Future<void> playClick() async {
    try {
      if (_player.state == PlayerState.playing) {
        await _player.stop();
      }
      await _player.play(AssetSource('sounds/wood_click.mp3'), volume: 1.0);
    } catch (e) {
      print('Ses çalınamadı: $e');
    }
  }
}
