import 'package:destiny/domain/exercices/exercices_perso.dart';
import 'package:destiny/domain/notes/exercices_de_seance.dart';
import 'package:flutter_test/flutter_test.dart';

/// Les exercices d'une séance sont de vrais exercices du catalogue.
void main() {
  final base = <String, dynamic>{
    'exercices': [
      {'id': 'sept_huit', 'nom': 'Le huit compté', 'consigne': '…', 'minuteur': {'duree_s': 120, 'tours': 1, 'pause_s': 0}},
      {'id': 'vieux', 'nom': 'Un vieil exercice', 'consigne': '…'},
    ],
    'rangement': {
      'categories': [
        {'id': 'echauffer', 'nom': "S'échauffer", 'sous_categories': [
          {'id': 'corps_voix', 'nom': 'Corps et voix', 'exercices': [{'id': 'sept_huit'}, {'id': 'vieux'}]},
        ]},
      ],
      'competences': [],
    },
  };
  final grammaire = <String, dynamic>{
    'exercices': [
      {'id': 'bascule_de_statut', 'titre': 'La bascule de statut', 'minuteur': {'duree_s': 180}},
    ],
  };
  final troupe = <String, dynamic>{
    'exercices': [
      {'id': 'prix_a_payer_a_quatre', 'nom': 'Le prix à payer à quatre', 'consigne': '…', 'duree': 1200,
       'place': 'echauffer/corps_voix'},
    ],
    'retires': ['vieux'],
  };
  final catalogue = catalogueExercices(fusionnerCarnet(base, troupe), grammaire);

  test('le catalogue : le carnet, la grammaire et les exercices de la troupe, sans les retirés', () {
    expect(catalogue.keys, containsAll(['sept_huit', 'bascule_de_statut', 'prix_a_payer_a_quatre']));
    expect(catalogue.containsKey('vieux'), isFalse);
    expect(catalogue['prix_a_payer_a_quatre']!.secondes, 1200);
  });

  test('une ligne se retrouve par son id ou son nom, avec ou sans durée, sans accents', () {
    expect(chercherAuCatalogue(catalogue, 'bascule_de_statut')?.id, 'bascule_de_statut');
    expect(chercherAuCatalogue(catalogue, 'La bascule de statut · 15 min')?.id, 'bascule_de_statut');
    expect(chercherAuCatalogue(catalogue, 'le prix a payer a QUATRE')?.id, 'prix_a_payer_a_quatre');
    expect(chercherAuCatalogue(catalogue, 'sept_huit · 3 min')?.id, 'sept_huit');
    expect(chercherAuCatalogue(catalogue, 'Un exercice inventé · 5 min'), isNull);
    expect(chercherAuCatalogue(catalogue, 'Un vieil exercice'), isNull);
  });

  test('la ligne de séance : le nom du catalogue, la durée demandée ou la sienne', () {
    final e = chercherAuCatalogue(catalogue, 'bascule_de_statut')!;
    expect(ligneDuCatalogue(e), 'La bascule de statut · 3 min');
    expect(ligneDuCatalogue(e, duree: '15 min'), 'La bascule de statut · 15 min');
    expect(titreDeLigne('Duo · 2 min'), 'Duo');
    expect(dureeDeLigne('Duo · 2 min'), '2 min');
    expect(dureeDeLigne('Duo'), '');
    expect(minutesLisibles(150), '2,5 min');
  });
}
