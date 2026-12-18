import 'dart:convert';
import 'dart:io';

import 'package:destiny/domain/entities/exercice.dart';
import 'package:destiny/domain/exercices/exercices_perso.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> places(Map<String, dynamic> carnet) => {
        for (final c in (carnet['rangement'] as Map)['categories'] as List)
          for (final s in (c as Map)['sous_categories'] as List)
            for (final p in (s as Map)['exercices'] as List) '${(p as Map)['id']}': '${c['id']}/${s['id']}',
      };

  test('sans ajouts, le carnet est celui de l\'appli', () {
    expect(fusionnerCarnet(base, null), same(base));
  });

  test('un nouvel exercice est rangé à sa place, avec ce qu\'il travaille', () {
    final c = fusionnerCarnet(base, {
      'exercices': [
        {'id': 'statue', 'nom': 'La statue', 'duree': 240, 'place': 'echauffer/spontaneite', 'travaille': ['corps']},
      ],
    });
    expect(places(c)['statue'], 'echauffer/spontaneite');
    final carnet = CarnetExercices.depuisJson(c);
    expect(carnet.exercices.any((e) => e.id == 'statue' && e.nom == 'La statue'), isTrue);
    expect(carnet.rangement.ajouts, ['statue']);
  });

  test('une modification ne touche que ce qu\'elle donne', () {
    final avant = (base['exercices'] as List).cast<Map>().firstWhere((e) => e['id'] == 'sept_huit');
    final c = fusionnerCarnet(base, {
      'exercices': [
        {'id': 'sept_huit', 'explication': {'astuce': 'Plus fort.'}},
      ],
    });
    final apres = (c['exercices'] as List).cast<Map>().firstWhere((e) => e['id'] == 'sept_huit');
    expect(apres['consigne'], avant['consigne']);
    expect(apres['nom'], avant['nom']);
    expect((apres['explication'] as Map)['astuce'], 'Plus fort.');
    expect((apres['explication'] as Map)['etapes'], (avant['explication'] as Map)['etapes']);
    expect(places(c)['sept_huit'], places(base)['sept_huit']);
    expect(CarnetExercices.depuisJson(c).rangement.ajouts, isEmpty);
  });

  test('déplacer et retirer', () {
    final c = fusionnerCarnet(base, {
      'exercices': [
        {'id': 'sept_huit', 'place': 'scene/lieu'},
      ],
      'retires': ['machine'],
    });
    expect(places(c)['sept_huit'], 'scene/lieu');
    expect(places(c).containsKey('machine'), isFalse);
    expect(CarnetExercices.depuisJson(c).rangement.retires, ['machine']);
    // Le carnet livré n'a pas bougé.
    expect(places(base)['sept_huit'], 'echauffer/corps_voix');
  });

  test('ajouter, remplacer, revenir à l\'appli', () {
    var a = avecExercice(null, {'id': 'x', 'nom': 'X'});
    a = avecExercice(a, {'id': 'x', 'nom': 'X2'});
    expect((a['exercices'] as List).length, 1);
    a = sansExercice(a, 'machine', retire: true);
    expect(a['retires'], ['machine']);
    a = avecExercice(a, {'id': 'machine', 'nom': 'M'});
    expect(a['retires'], isEmpty);
    a = sansExercice(a, 'x');
    expect([for (final e in a['exercices'] as List) (e as Map)['id']], ['machine']);
  });

  test('la vérification signale ce qui ne va pas', () {
    expect(verifierAjouts({'exercices': [{'id': 'sept_huit'}]}, base), isEmpty);
    final erreurs = verifierAjouts({
      'exercices': [
        {'id': 'Nouveau Truc'},
        {'id': 'ok', 'nom': 'Ok', 'place': 'nulle/part', 'travaille': ['magie']},
      ],
    }, base);
    expect(erreurs.join('\n'), allOf(contains('minuscules'), contains('nom manquant'), contains('nulle/part'), contains('magie')));
    expect(idDepuisNom('L\'échauffement à deux !'), 'l_echauffement_a_deux');
  });
}
