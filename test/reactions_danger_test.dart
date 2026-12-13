import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/exercices/conduite_exercice.dart';
import 'package:destiny/application/minuteur/minuteur_controller.dart';
import 'package:destiny/application/roles/banques_store.dart';
import 'package:destiny/application/roles/roles_controller.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/exercices/conduite_vues.dart';
import 'package:destiny/presentation/exercices/fiche_exercice_screen.dart';
import 'package:destiny/presentation/minuteur/minuteur_screen.dart';
import 'package:destiny/presentation/roles/panneau_roles.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/textes_utilises.dart';

late Grammaire g;
late TextesDestiny t;
late BanquesStore banques;

const ids = [
  'quatre_reactions',
  'niveaux_de_danger',
  'prise_de_conscience',
  'le_ralenti',
  'statut_sous_la_menace',
  'coup_a_la_porte',
];

class Horloge {
  DateTime maintenant = DateTime(2026, 12, 11, 20);
  DateTime call() => maintenant;
  void avancer(int s) => maintenant = maintenant.add(Duration(seconds: s));
}

RolesController rolesPour(ExerciceGrammaire e) =>
    RolesController(banque: banques.banque, nombre: e.nbJoueurs, avecSituation: e.situation, hasard: Random(2))
      ..definirLieu(g.lieux.first.nom, g.lieux.first.roles);

ConduiteExercice conduitePour(String id, {int graine = 1, List<Archetype>? archetypes, RolesController? roles}) {
  final e = g.exercice(id)!;
  return ConduiteExercice(
    exercice: e,
    archetypes: archetypes ?? g.archetypes,
    dangers: g.dangers,
    banques: {for (final b in e.banques) b: banques.contenu('banques.$b')},
    roles: roles,
    hasard: Random(graine),
  );
}

Future<void> ouvrir(WidgetTester tester, Widget page, {double texte = 1}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: themeDestiny(g, sombre: true),
    builder: (context, child) => DestinyDonnees(
      grammaire: g,
      textes: t,
      child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(texte)), child: child!),
    ),
    home: page,
  ));
  await tester.pumpAndSettle();
}

/// Le minuteur ouvert sur l'exercice [id], prêt à partir.
Future<(MinuteurController, ConduiteExercice, Horloge)> ouvrirJeu(WidgetTester tester, String id,
    {double texte = 1}) async {
  final e = g.exercice(id)!;
  final h = Horloge();
  final m = MinuteurController(horloge: h.call, periodique: false);
  final roles = e.roles ? rolesPour(e) : null;
  final c = conduitePour(id, roles: roles);
  m.preparer(e.minuteur, titre: e.titre, appels: e.appelsCoach, roles: roles, conduite: c);
  await ouvrir(tester, MinuteurScreen(controleur: m), texte: texte);
  return (m, c, h);
}

Future<void> toucher(WidgetTester tester, String cle) async {
  final f = find.byKey(ValueKey(cle));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    Map<String, dynamic> lire(String f) =>
        jsonDecode(File('assets/data/$f').readAsStringSync()) as Map<String, dynamic>;
    banques = BanquesStore()..chargerDepuis(lire('roles.json'), lire('roles_evenements.json'));
  });

  group('les données', () {
    test('les 6 exercices du thème danger existent, avec un minuteur et des étapes', () {
      final l = g.exercices.where((e) => e.themeId == 'danger').toList();
      expect(l.map((e) => e.id), ids);
      expect(g.themeExercice('danger'), isNotNull);
      for (final e in l) {
        expect(e.minuteur.dureeS, greaterThan(0), reason: e.id);
        expect(e.etapes.length, greaterThanOrEqualTo(4), reason: e.id);
        expect(e.consignes, e.etapes, reason: e.id);
        expect(e.danger, isTrue, reason: e.id);
        expect(e.archetypes, isNot(ModeArchetypes.aucun), reason: e.id);
        expect(e.appelsCoach, isNotEmpty, reason: e.id);
      }
      String m(String id) {
        final r = g.exercice(id)!.minuteur;
        return '${r.tours} x ${r.dureeS} / ${r.pauseS}';
      }

      expect([for (final id in ids) m(id)],
          ['3 x 180 / 20', '1 x 480 / 0', '6 x 60 / 15', '1 x 480 / 0', '3 x 180 / 30', '4 x 240 / 30']);
    });

    test('la séance de 54 min, dans l\'ordre', () {
      final s = g.seancesExercices.firstWhere((s) => s.id == 'repetition_reactions_danger');
      expect(s.minutes, 54);
      expect([for (final e in s.etapes) (e.exerciceId, e.minutes)], [
        ('quatre_reactions', 10),
        ('prise_de_conscience', 8),
        ('niveaux_de_danger', 8),
        ('le_ralenti', 8),
        ('statut_sous_la_menace', 10),
        ('coup_a_la_porte', 10),
      ]);
      // Aucune étape ne dépasse sa durée, pauses comprises.
      for (final e in s.etapes) {
        expect(g.exercice(e.exerciceId)!.minuteur.pourMinutes(e.minutes).totalS, lessThanOrEqualTo(e.minutes * 60));
      }
    });

    test('les trois banques', () {
      expect(banques.contenu('banques.reactions_stress'), ['fuir', 'combattre', 'se figer', 'amadouer']);
      for (final b in ['taches_reelles', 'raisons_personnelles']) {
        final l = banques.contenu('banques.$b');
        expect(l.length, greaterThanOrEqualTo(20));
        expect(l.toSet(), hasLength(l.length));
      }
    });

    test('aucun texte ne manque', () {
      expect(textesManquants(['lib/presentation/exercices', 'lib/presentation/minuteur', 'lib/presentation/roles']),
          isEmpty);
      expect(t.liste('exercices.coach.temps'), ['Entendre', 'Comprendre', 'Décider']);
    });

    test('aucun archétype n\'est écrit en dur dans la conduite des exercices', () {
      final noms = {for (final a in g.archetypes) ...[a.id, a.nom]};
      for (final f in [
        'lib/application/exercices/conduite_exercice.dart',
        'lib/presentation/exercices/conduite_vues.dart',
      ]) {
        final code = File(f).readAsStringSync().toLowerCase().replaceAll(RegExp(r'///?.*'), '');
        for (final n in noms) {
          expect(code.contains(n.toLowerCase()), isFalse, reason: '$f : $n');
        }
      }
    });
  });

  group('les archétypes', () {
    test('jamais deux fois le même, toujours ceux de la grammaire', () {
      final connus = {for (final a in g.archetypes) a.id};
      for (final id in ids) {
        for (var graine = 0; graine < 60; graine++) {
          final c = conduitePour(id, graine: graine);
          void verifier() {
            final tires = [for (final a in c.archetypes) a.id];
            expect(tires.toSet(), hasLength(tires.length));
            expect(connus, containsAll(tires));
          }

          expect(c.archetypes, hasLength(g.exercice(id)!.nbJoueurs));
          verifier();
          final avant = c.archetypes.first.id;
          c.relancerArchetype(0);
          expect(c.archetypes.first.id, isNot(avant));
          verifier();
          c.changerNombre(8);
          expect(c.archetypes, hasLength(8));
          verifier();
          c.preparerTour(2);
          verifier();
        }
      }
    });

    test('une autre grammaire, d\'autres archétypes', () {
      final trois = g.archetypes.take(3).toList();
      final c = conduitePour('quatre_reactions', archetypes: trois);
      expect({for (final a in c.archetypes) a.id}, {for (final a in trois) a.id});
    });

    test('verrouillés au lancement du minuteur, libérés à la fin', () {
      final e = g.exercice('le_ralenti')!;
      final c = conduitePour('le_ralenti');
      final m = MinuteurController(periodique: false)..preparer(e.minuteur, titre: e.titre, conduite: c);
      m.demarrer();
      final avant = [for (final a in c.archetypes) a.id];
      c
        ..tirerArchetypes()
        ..relancerArchetype(0)
        ..changerNombre(2);
      expect([for (final a in c.archetypes) a.id], avant);
      m.remettreAZero();
      expect(c.verrouille, isFalse);
      c.relancerArchetype(0);
      expect(c.archetypes.first.id, isNot(avant.first));
    });

    test('en secret, visible seulement par le joueur qui l\'a révélé', () {
      final c = conduitePour('quatre_reactions');
      expect([for (var i = 0; i < 4; i++) c.archetypeVisible(i)], everyElement(isNull));
      c.toucherSecret(1);
      expect(c.archetypeVisible(1), c.archetypes[1]);
      expect([for (final i in [0, 2, 3]) c.archetypeVisible(i)], everyElement(isNull));
      c.toucherSecret(2);
      expect(c.archetypeVisible(1), isNull);
      expect(c.archetypeVisible(2), c.archetypes[2]);
      c.toucherSecret(2);
      expect([for (var i = 0; i < 4; i++) c.archetypeVisible(i)], everyElement(isNull));
      // Une carte oubliée se referme au lancement.
      c
        ..toucherSecret(0)
        ..verrouiller();
      expect(c.archetypeVisible(0), isNull);
    });
  });

  group('le danger', () {
    test('caché tant qu\'on ne le révèle pas, et un autre à chaque tour', () {
      final c = conduitePour('quatre_reactions');
      expect(c.dangerTire, isTrue);
      expect(c.danger, isNull);
      c.revelerDanger();
      final premier = c.danger!;
      expect(g.dangers.map((d) => d.id), contains(premier.id));
      c.preparerTour(2);
      expect(c.danger, isNull);
      c.revelerDanger();
      expect(c.danger!.id, isNot(premier.id));
    });

    test('au « Coup à la porte », archétype et danger sont pour B, qui change à chaque tour', () {
      final c = conduitePour('coup_a_la_porte');
      expect(c.joueursAvecArchetype, [1]);
      c.toucherSecret(0);
      expect(c.archetypeVisible(0), isNull);
      // Carte fermée : personne ne révèle le danger.
      c.revelerDanger();
      expect(c.danger, isNull);
      c.toucherSecret(1);
      expect(c.archetypeVisible(1), isNotNull);
      expect(c.danger, isNull);
      c.revelerDanger();
      expect(c.danger, isNotNull);
      c.toucherSecret(1);
      expect(c.danger, isNull);
      final (tache, raison) = (c.tirages['taches_reelles'], c.tirages['raisons_personnelles']);
      expect([tache, raison], everyElement(isNotNull));
      c.preparerTour(2);
      expect((c.joueurA, c.joueurB), (1, 0));
      expect(c.joueursAvecArchetype, [0]);
      expect(c.tirages['taches_reelles'], isNot(tache));
      c.relancerTirage('raisons_personnelles');
      expect(c.tirages['raisons_personnelles'], isNotNull);
    });
  });

  group('la conduite suit le minuteur', () {
    test('« Les quatre réactions » : étapes des tours, réactions imposées au tour 2', () {
      final h = Horloge();
      final e = g.exercice('quatre_reactions')!;
      final c = conduitePour('quatre_reactions');
      final m = MinuteurController(horloge: h.call, periodique: false)..preparer(e.minuteur, titre: e.titre, conduite: c);
      c.etapeSuivante();
      m.demarrer();
      expect(c.etape, 1, reason: 'lancer ne change pas l\'étape');
      expect(c.reactions, isEmpty);
      h.avancer(180);
      m.rafraichir();
      expect(m.phase, PhaseMinuteur.pause);
      expect(c.reactions.toSet(), {'fuir', 'combattre', 'se figer', 'amadouer'});
      h.avancer(20);
      m.rafraichir();
      expect((m.tour, c.etape), (2, 5));
      m.tourSuivant();
      expect((m.tour, c.etape), (3, 6));
      expect(c.reactions, isEmpty);
    });

    test('« Le statut » : les deux ordres restent pendant la pause, puis on repart du dernier', () {
      final h = Horloge();
      final e = g.exercice('statut_sous_la_menace')!;
      final c = conduitePour('statut_sous_la_menace');
      final m = MinuteurController(horloge: h.call, periodique: false)..preparer(e.minuteur, titre: e.titre, conduite: c);
      c.deplacerStatut(3, 0);
      expect(c.ordreAvant, [3, 0, 1, 2]);
      c.validerOrdreAvant();
      m.demarrer();
      c.deplacerStatut(0, 3);
      expect((c.ordreAvant.join(), c.ordreApres!.join()), ('3012', '0123'));
      h.avancer(180);
      m.rafraichir();
      expect(c.ordreApres, isNotNull);
      h.avancer(30);
      m.rafraichir();
      expect(c.ordreAvant, [0, 1, 2, 3]);
      expect(c.ordreApres, isNull);
    });

    test('les niveaux : un saut de plus de 2 est signalé, la variante en donne un par joueur', () {
      final c = conduitePour('niveaux_de_danger')..definirNiveau(3);
      expect(c.sautTropGrand, isFalse);
      c.definirNiveau(6);
      expect(c.sautTropGrand, isTrue);
      c.definirNiveau(1);
      expect(c.sautTropGrand, isFalse);
      c
        ..separerNiveaux(true)
        ..definirNiveau(3, joueur: 0);
      expect((c.niveau(0), c.niveau(1)), (3, 1));
    });
  });

  group('les écrans', () {
    testWidgets('« Les quatre réactions » : le secret, puis le danger révélé en grand', (tester) async {
      final (_, c, _) = await ouvrirJeu(tester, 'quatre_reactions');
      for (final a in c.archetypes) {
        expect(find.text(a.nom), findsNothing);
      }
      await toucher(tester, 'secret_0');
      expect(find.text(c.archetypes[0].nom), findsOneWidget);
      for (final a in c.archetypes.skip(1)) {
        expect(find.text(a.nom), findsNothing);
      }
      await toucher(tester, 'secret_0');
      expect(find.text(c.archetypes[0].nom), findsNothing);

      expect(find.byKey(const ValueKey('danger_nom')), findsNothing);
      for (final d in g.dangers) {
        expect(find.text(d.nom), findsNothing);
      }
      await toucher(tester, 'reveler_danger');
      expect(tester.widget<Text>(find.byKey(const ValueKey('danger_nom'))).data, c.danger!.nom);
    });

    testWidgets('les étapes : dans la bulle d\'aide, plus sur la fiche ni sur le minuteur', (tester) async {
      final (_, c, _) = await ouvrirJeu(tester, 'le_ralenti');
      expect(find.byKey(const ValueKey('etape_texte')), findsNothing);
      await ouvrir(
        tester,
        FicheExerciceScreen(
            exercice: c.exercice, minuteur: MinuteurController(periodique: false), banques: banques),
      );
      expect(find.byKey(const ValueKey('etape_texte')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('aide_exercice')));
      await tester.pumpAndSettle();
      for (final x in c.exercice.etapes) {
        await tester.scrollUntilVisible(find.text(x), 200, scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
        expect(find.text(x), findsOneWidget);
      }
    });

    testWidgets('« Ralenti » passe l\'écran en bleu sombre, « Normal » le remet', (tester) async {
      final (m, _, h) = await ouvrirJeu(tester, 'le_ralenti');
      Color? fond() => tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor;
      String temps() => tester.widget<Text>(find.byKey(const ValueKey('minuteur_temps'))).data!;
      final avant = fond();
      var cloches = 0;
      m.cloche = () async => cloches++;
      m.demarrer();
      await toucher(tester, 'appel_ralenti');
      expect((fond(), temps()), (kBleuRalenti, 'RALENTI'));
      h.avancer(60);
      m.rafraichir();
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('minuteur_temps_ralenti'))).data, '7:00');
      await toucher(tester, 'appel_normal');
      expect((fond(), temps()), (avant, '7:00'));
      expect(cloches, 0);
    });

    testWidgets('la barre de 1 à 7, commune puis une par joueur', (tester) async {
      final (_, c, _) = await ouvrirJeu(tester, 'niveaux_de_danger');
      await toucher(tester, 'niveau_3');
      expect(c.niveau(), 3);
      await toucher(tester, 'niveaux_separes');
      expect(find.byType(BarreNiveaux), findsNWidgets(2));
      expect((c.niveau(0), c.niveau(1)), (3, 3));
    });

    testWidgets('« La prise de conscience » : les trois temps en gros', (tester) async {
      await ouvrirJeu(tester, 'prise_de_conscience');
      for (final x in ['Entendre', 'Comprendre', 'Décider']) {
        expect(find.text(x), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('qui_a_b')), findsOneWidget);
    });

    testWidgets('les statuts : on glisse les cartes, avant et après côte à côte', (tester) async {
      final (_, c, _) = await ouvrirJeu(tester, 'statut_sous_la_menace');
      Future<void> glisser(int joueur, double dy) async {
        final p = find.byKey(ValueKey('poignee_$joueur'));
        await tester.ensureVisible(p);
        await tester.pumpAndSettle();
        final geste = await tester.startGesture(tester.getCenter(p));
        await tester.pump(const Duration(milliseconds: 50));
        for (var i = 0; i < 10; i++) {
          await geste.moveBy(Offset(0, dy / 10));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await geste.up();
        await tester.pumpAndSettle();
      }

      await glisser(1, -75);
      expect(c.ordreAvant, [1, 0, 2, 3]);
      await toucher(tester, 'statut_valider');
      await glisser(1, 75);
      expect(c.ordreAvant, [1, 0, 2, 3]);
      expect(c.ordreApres, [0, 1, 2, 3]);
      final y = [
        for (final cle in ['statut_avant', 'statut_apres'])
          tester.getTopLeft(find.byKey(ValueKey(t.t('exercices.coach.$cle')))),
      ];
      expect(y[0].dy, y[1].dy);
      expect(y[0].dx, lessThan(y[1].dx));
    });

    testWidgets('l\'archétype annoncé est sur la carte du joueur', (tester) async {
      final e = g.exercice('niveaux_de_danger')!;
      final roles = rolesPour(e);
      final c = conduitePour(e.id, roles: roles);
      await ouvrir(tester, AnnonceRolesScreen(controleur: roles, conduite: c));
      for (var i = 0; i < 2; i++) {
        expect(find.text('${roles.tirage.roles[i].prenom} · ${c.archetypes[i].nom}', findRichText: true), findsOneWidget);
      }
    });

    testWidgets('les fiches et les minuteurs tiennent sur un téléphone, texte agrandi', (tester) async {
      for (final id in ids) {
        final (_, c, _) = await ouvrirJeu(tester, id, texte: 1.6);
        c
          ..toucherSecret(c.joueurB)
          ..revelerDanger()
          ..validerOrdreAvant()
          ..tirerReactions()
          ..separerNiveaux(true)
          ..mettreAuRalenti(true);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'minuteur $id');
        await ouvrir(
          tester,
          FicheExerciceScreen(
            exercice: g.exercice(id)!,
            minuteur: MinuteurController(periodique: false),
            banques: banques,
          ),
          texte: 1.6,
        );
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull, reason: 'fiche $id');
      }
    });

    testWidgets('le chrono part sur la fiche : la même conduite, les archétypes verrouillés', (tester) async {
      final m = MinuteurController(periodique: false);
      await ouvrir(
          tester, FicheExerciceScreen(exercice: g.exercice('coup_a_la_porte')!, minuteur: m, banques: banques));
      final lancer = find.byKey(const ValueKey('chrono_demarrer'));
      await tester.scrollUntilVisible(lancer, 300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(lancer);
      await tester.pumpAndSettle();
      await tester.tap(lancer);
      await tester.pumpAndSettle();
      expect(find.byType(MinuteurScreen), findsNothing);
      final c = m.conduite!;
      expect(m.tourne, isTrue);
      expect(find.text(c.tirages['taches_reelles']!), findsOneWidget);
      expect(c.verrouille, isTrue);
      expect(find.byKey(const ValueKey('archetypes_relancer')), findsNothing);
      m.remettreAZero();
      await tester.pumpAndSettle();
    });
  });
}
