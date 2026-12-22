import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/domain/exercices/exercices_perso.dart';
import 'package:destiny/domain/exercices/options_scene.dart';
import 'package:destiny/domain/notes/exercices_de_seance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('les styles tournent : aucun ne revient avant que tous soient passés', () {
    const styles = ['une sitcom', 'un western', 'un film muet', 'un opéra'];
    var vus = <String>{};
    final h = Random(3);
    final tires = <String>[];
    for (var i = 0; i < 8; i++) {
      final r = tirerStyle(styles, vus, sauf: {if (tires.isNotEmpty) tires.last}, hasard: h);
      tires.add(r.style!);
      vus = r.vus;
    }
    expect(tires.take(4).toSet(), hasLength(4));
    expect(tires.skip(4).take(4).toSet(), hasLength(4));
    for (var i = 1; i < tires.length; i++) {
      expect(tires[i], isNot(tires[i - 1]), reason: 'jamais deux fois de suite');
    }
    expect(tirerStyle(const [], {}).style, isNull);
  });

  test('chaque option tire le bon nombre de styles', () {
    expect(OptionScene.classique.nombreStyles(2), 0);
    expect(OptionScene.maniere.nombreStyles(3), 1);
    expect(OptionScene.styleChacun.nombreStyles(3), 3);
    expect(OptionScene.depuis('doublage'), OptionScene.doublage);
    expect(OptionScene.depuis('rien'), OptionScene.classique);
  });

  test('une séance qui cite un exercice fondu ouvre celui qui l\'a repris ; le long form n\'existe plus', () {
    final carnet = fusionnerCarnet(
        jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>, null);
    final grammaire = jsonDecode(File('assets/data/destiny_grammaire.json').readAsStringSync()) as Map<String, dynamic>;
    final catalogue = catalogueExercices(carnet, grammaire);
    final repris = exercicesRepris(carnet, grammaire);
    expect(catalogue.containsKey('a_la_maniere_de'), isFalse);
    expect(catalogue.containsKey('destiny_long_form'), isFalse);
    expect(chercherAuCatalogue(catalogue, 'À la manière de · 3 min', repris: repris)?.id, 'destiny_duo');
    expect(chercherAuCatalogue(catalogue, 'change', repris: repris)?.id, 'destiny_duo');
    expect(chercherAuCatalogue(catalogue, 'Les zones de genre', repris: repris)?.id, 'destiny_trio');
    expect(chercherAuCatalogue(catalogue, 'Long form · 45 min', repris: repris), isNull);
  });
}
