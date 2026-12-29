import 'package:audioplayers/audioplayers.dart';

/// Plays real bundled ambient WAV loops (rain, nature, fan) for EDURA Focus.
class AmbientAudioService {
  final AudioPlayer _player = AudioPlayer();
  String _currentSound = 'none';
  double _volume = 0.5;
  String? lastError;

  String get currentSound => _currentSound;
  double get volume => _volume;

  static const Map<String, String> assetMap = {
    'rain': 'audio/rain.wav',
    'nature': 'audio/nature.wav',
    'fan': 'audio/fan.wav',
  };

  static const Map<String, String> labelMap = {
    'none': 'Tanpa suara',
    'rain': 'Hujan',
    'nature': 'Alam',
    'fan': 'Kipas',
  };

  Future<bool> play(String soundKey) async {
    lastError = null;
    if (soundKey == 'none' || !assetMap.containsKey(soundKey)) {
      await stop();
      return true;
    }
    try {
      await _player.stop();
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(_volume);
      await _player.play(AssetSource(assetMap[soundKey]!));
      _currentSound = soundKey;
      return true;
    } catch (e) {
      _currentSound = 'none';
      lastError = 'Audio latar tidak dapat diputar di perangkat ini.';
      return false;
    }
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    try {
      await _player.setVolume(_volume);
    } catch (_) {}
  }

  Future<void> stop() async {
    _currentSound = 'none';
    try {
      await _player.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _player.dispose();
    } catch (_) {}
  }
}
