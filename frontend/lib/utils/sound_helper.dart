import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Butona basınca çalan ses: tahta görselli butonlarda tahta, gümüş tabelada metal, diğerlerinde yok.
enum ButtonSound { none, wood, metal }

class SoundHelper {
  /// Testlerde false yapılır: ses eklentisi (platform kanalı) testlerde yoktur.
  /// false iken hiçbir ses işlemi yapılmaz ve oynatıcı hiç oluşturulmaz.
  @visibleForTesting
  static bool enabled = true;

  /// Testler için: istenen buton sesleri sırayla ([enabled] false olsa da kaydedilir).
  @visibleForTesting
  static final List<ButtonSound> debugPlayed = [];

  /// Uygulamanın sesleri, telefonda çalan başka bir sesi (ör. ebeveynin açtığı ninni) durdurmaz;
  /// onunla birlikte çalar. Paketin varsayılanı o sesi kalıcı olarak durduruyordu.
  static final AudioContext _mixWithOthers =
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();

  static final AudioPlayer _pageFlipPlayer = AudioPlayer();

  /// Tahta butonlar: freesound.org/s/342200 (Christopherderp, CC0). Dosya yüksek kaydedilmiş;
  /// tam seste gece okumalarında irkiltir.
  static final _ShortSound _wood = _ShortSound('sounds/clickwood.wav', volume: 0.5);

  /// Gümüş tabela. Tahta sesten ~8-10 dB güçlü ve çınlaması daha uzun; kulağa aynı yükseklikte
  /// gelsin diye daha kısık çalınır.
  static final _ShortSound _metal = _ShortSound('sounds/clickmetal.wav', volume: 0.2);

  // Sesleri önceden yükleyerek gecikmeyi (delay) sıfıra indirir
  static Future<void> preloadSounds() async {
    if (!enabled) return;
    try {
      await _pageFlipPlayer.setAudioContext(_mixWithOthers);
      await _pageFlipPlayer.setSource(AssetSource('sounds/page_flip.mp3'));
    } catch (e) {
      if (kDebugMode) {
        print('Sesler önceden yüklenemedi: $e');
      }
    }
    for (final sound in [_wood, _metal]) {
      try {
        await sound.prepare();
      } catch (e) {
        if (kDebugMode) {
          print('${sound.asset} önceden yüklenemedi: $e');
        }
      }
    }
  }

  /// Butona basınca çalan ses.
  static Future<void> playButton(ButtonSound sound) async {
    if (sound == ButtonSound.none) return;
    debugPlayed.add(sound);
    if (!enabled) return;
    final player = sound == ButtonSound.metal ? _metal : _wood;
    try {
      await player.play();
    } catch (e) {
      if (kDebugMode) {
        print('${player.asset} çalınamadı: $e');
      }
    }
  }

  // Kitap okuma sayfası için sayfa çevirme sesi
  static Future<void> playPageFlipSound() async {
    if (!enabled) return;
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
}

/// Kısa buton sesi: düşük gecikmeli oynatıcıyla (Android'de SoundPool) bir kez yüklenir ve her
/// basışta baştan çalınır. Yükleme başarısız olursa bir sonraki basışta yeniden denenir.
class _ShortSound {
  _ShortSound(this.asset, {required this.volume});

  final String asset;
  final double volume;
  late final AudioPlayer _player = AudioPlayer();
  Future<void>? _ready;

  Future<void> prepare() {
    return _ready ??= () async {
      try {
        await _player.setAudioContext(SoundHelper._mixWithOthers);
        await _player.setPlayerMode(PlayerMode.lowLatency);
        // Varsayılan (release) durdurunca sesi bellekten atar; her basışta yeniden yüklemek gerekirdi.
        await _player.setReleaseMode(ReleaseMode.stop);
        await _player.setVolume(volume);
        await _player.setSource(AssetSource(asset));
      } catch (_) {
        _ready = null;
        rethrow;
      }
    }();
  }

  Future<void> play() async {
    await prepare();
    // Düşük gecikmeli oynatıcı sesin bittiğini bildirmez; durdurmadan yeniden başlatılamaz.
    await _player.stop();
    await _player.resume();
  }
}
