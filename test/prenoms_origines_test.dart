import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/roles/roles_controller.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/domain/roles/roles.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/roles/panneau_roles.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils/grammaire_partagee.dart';

late BanqueRoles banque;
late Grammaire g;
late TextesDestiny t;

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    banque = BanqueRoles.depuisJson(
      jsonDecode(File('assets/data/roles.json').readAsStringSync()) as Map<String, dynamic>,
      jsonDecode(File('assets/data/roles_evenements.json').readAsStringSync()) as Map<String, dynamic>,
    );
  });

  group('l\'origine des prénoms', () {
    test('chaque origine a de quoi distribuer huit comédiens, par genre', () {
      expect(banque.origineDe('Julie'), OriginePrenom.occidental);
      expect(banque.origineDe('Mehdi'), OriginePrenom.maghrebin);
      expect(banque.origineDe('Aminata'), OriginePrenom.africain);
      expect(banque.origineDe('Kenji'), OriginePrenom.asiatique);
      // Un prénom ajouté à la main est occidental.
      expect(banque.origineDe('Zéphyr'), OriginePrenom.occidental);
      for (final o in OriginePrenom.values) {
        for (final f in [true, false]) {
          final l = banque.prenomsDe(feminin: f, origine: o);
          expect(l.length, greaterThanOrEqualTo(12), reason: '$o $f');
          if (o != OriginePrenom.peuImporte) {
            expect(l.every((p) => banque.origineDe(p) == o), isTrue, reason: '$o $f');
          }
        }
      }
    });

    test('par défaut, tous les prénoms tirés sont occidentaux', () {
      final r = RolesController(banque: banque, nombre: 8, hasard: Random(3), historique: HistoriqueRoles());
      expect(r.origines, everyElement(OriginePrenom.occidental));
      for (var n = 0; n < 30; n++) {
        r.definirLieu('La boulangerie', const ['boulanger', 'client', 'livreur', 'apprenti']);
        for (final x in r.tirage.roles) {
          expect(banque.origineDe(x.prenom), OriginePrenom.occidental, reason: x.prenom);
        }
      }
    });

    test('changer l\'origine d\'un comédien retire son prénom, et elle tient aux tirages suivants', () {
      final r = RolesController(banque: banque, nombre: 4, hasard: Random(5), historique: HistoriqueRoles());
      r.definirLieu('La boulangerie', const ['boulanger', 'client', 'livreur', 'apprenti']);
      final autres = [for (final x in r.tirage.roles.skip(1)) x.prenom];
      r.changerOrigine(0, OriginePrenom.asiatique);
      expect(banque.origineDe(r.tirage.roles[0].prenom), OriginePrenom.asiatique);
      expect([for (final x in r.tirage.roles.skip(1)) x.prenom], autres);
      r.changerOrigine(1, OriginePrenom.africain);
      r.changerOrigine(2, OriginePrenom.maghrebin);
      for (var n = 0; n < 10; n++) {
        r.tirer();
        expect(banque.origineDe(r.tirage.roles[0].prenom), OriginePrenom.asiatique);
        expect(banque.origineDe(r.tirage.roles[1].prenom), OriginePrenom.africain);
        expect(banque.origineDe(r.tirage.roles[2].prenom), OriginePrenom.maghrebin);
        expect(banque.origineDe(r.tirage.roles[3].prenom), OriginePrenom.occidental);
        r.relancerPrenom(1);
        expect(banque.origineDe(r.tirage.roles[1].prenom), OriginePrenom.africain);
      }
      // Un comédien de plus : occidental.
      r.changerNombre(5);
      expect(r.origines.last, OriginePrenom.occidental);
      expect(r.origines.first, OriginePrenom.asiatique);
    });
  });

  testWidgets('dans le panneau des rôles, les filtres de chaque comédien : « Occidental » par défaut', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final r = RolesController(banque: banque, nombre: 2, hasard: Random(2), historique: HistoriqueRoles());
    r.definirLieu('La boulangerie', const ['boulanger', 'client']);
    await tester.pumpWidget(MaterialApp(
      theme: themeDestiny(g, sombre: true),
      builder: (context, child) => DestinyDonnees(grammaire: g, textes: t, child: child!),
      home: Scaffold(body: SingleChildScrollView(child: PanneauRoles(controleur: r, reglerNombre: false))),
    ));
    await tester.pumpAndSettle();
    // Les filtres du comédien : son genre et l'origine de son prénom.
    await tester.tap(find.byKey(const ValueKey('filtres_0')));
    await tester.pumpAndSettle();
    for (final o in ['Occidental', 'Maghrébin', 'Africain', 'Asiatique', 'Tous mélangés']) {
      expect(find.text(o), findsOneWidget, reason: o);
    }
    ChoiceChip puce(String o) => tester.widget<ChoiceChip>(find.byKey(ValueKey('origine_0_$o')));
    expect(puce('occidental').selected, isTrue);
    await tester.tap(find.byKey(const ValueKey('origine_0_asiatique')));
    await tester.pumpAndSettle();
    expect(puce('asiatique').selected, isTrue);
    expect(puce('occidental').selected, isFalse);
    // Le prénom change tout de suite, dans les filtres comme sur la carte.
    final prenom = tester.widget<Text>(find.byKey(const ValueKey('prenom_0'))).data!;
    expect(banque.origineDe(prenom), OriginePrenom.asiatique);
    expect(tester.widget<Text>(find.byKey(const ValueKey('filtres_prenom_0'))).data, prenom);
    Navigator.of(tester.element(find.byKey(const ValueKey('filtres_prenom_0')))).pop();
    await tester.pumpAndSettle();
    // Verrouillé pendant le jeu : plus de menu.
    r.verrouiller();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filtres_0')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
