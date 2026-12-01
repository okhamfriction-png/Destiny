import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Le son Destiny de l'appli (le Storm), et l'interrupteur du son. L'appli
/// n'a plus aucun bruitage : les seuls sons sont les musiques, le Storm, les
/// rires du DESTINY n°2, les survivants et la cloche de fin d'exercice (ces
/// trois-là viennent du pack audio).
class AudioService {
  AudioService() {
    _storm.setReleaseMode(ReleaseMode.stop);
  }

  /// Chemin relatif au préfixe 'assets/' utilisé par audioplayers.
  static const String stormAsset = 'audio/DestinyStorm.wav';

  /// La durée du Storm (le fichier `assets/audio/DestinyStorm.wav`).
  static const Duration dureeStorm = Duration(milliseconds: 21776);

  final AudioPlayer _storm = AudioPlayer();

  bool _muted = false; // son activé par défaut
  bool get muted => _muted;

  /// Prévient quand on coupe ou remet le son (la régie son du spectacle
  /// s'arrête net avec le reste).
  final ValueNotifier<bool> muetNotifier = ValueNotifier<bool>(false);

  /// Active/désactive le son. En coupant, on stoppe ce qui joue.
  void setMuted(bool value) {
    _muted = value;
    muetNotifier.value = value;
    if (value) _storm.stop();
  }

  /// Le son Destiny (le Storm).
  Future<void> playStorm() async {
    if (_muted) return;
    await _storm.stop();
    await _storm.play(AssetSource(stormAsset));
  }

  Future<void> stopStorm() => _storm.stop();

  void dispose() => _storm.dispose();
}
