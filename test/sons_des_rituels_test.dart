import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les sons de l'appli, vérifiés sur les fichiers eux-mêmes : plus aucune
/// synthèse vocale (rien n'est dit aux DESTINY), plus aucun bruitage embarqué.
void main() {
  Iterable<File> sources() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));

  test('aucune synthèse vocale : ni le plugin, ni un appel, à aucun DESTINY', () {
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('flutter_tts')));
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), isNot(contains('TTS_SERVICE')));
    for (final f in sources()) {
      final s = f.readAsStringSync();
      expect(s, isNot(contains('flutter_tts')), reason: f.path);
      expect(s, isNot(contains('SyntheseVocale')), reason: f.path);
      expect(s, isNot(contains('.dire(')), reason: f.path);
    }
  });

  test('aucun bruitage embarqué : le Storm, les ambiances des lieux et les thèmes des univers seulement', () {
    final audio = Directory('assets/audio').listSync().map((e) => e.uri.pathSegments.where((x) => x.isNotEmpty).last);
    expect(audio.toSet(), {'DestinyStorm.wav', 'ambiences', 'universes'});
    for (final f in sources()) {
      final s = f.readAsStringSync();
      for (final ancien in ['playThunder', 'playCrack', 'playShine', 'playReveal', 'playEffet', 'bruitageAuto']) {
        expect(s, isNot(contains(ancien)), reason: '${f.path} : $ancien');
      }
    }
  });

  test('un seul rire pour le DESTINY n°2 : plus de code par type de danger', () {
    for (final f in [...sources(), File('assets/data/destiny_audio.json')]) {
      final s = f.readAsStringSync();
      for (final ancien in ['DESTINY2_CATASTROPHE', 'DESTINY2_THRILLER', 'DESTINY2_SURVIE']) {
        expect(s, isNot(contains(ancien)), reason: '${f.path} : $ancien');
      }
    }
  });

  test('les trois libellés du danger ne sont écrits qu\'à un seul endroit du code', () {
    for (final libelle in ['Il enferme', 'Il envahit', 'Il tue']) {
      final ou = [
        for (final f in sources())
          if (f.readAsStringSync().contains("'$libelle'")) f.path,
      ];
      expect(ou, [endsWith('domain/grammaire/modeles.dart')], reason: libelle);
    }
    for (final f in [...sources(), File('assets/data/destiny_textes.json'), File('assets/data/destiny_grammaire.json')]) {
      final s = f.readAsStringSync();
      expect(s, isNot(contains('se signale')), reason: f.path);
      expect(s, isNot(contains('Il se manifeste')), reason: f.path);
    }
  });
}
