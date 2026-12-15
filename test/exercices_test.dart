import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:destiny/application/exercices/favoris_exercices_store.dart';
import 'package:destiny/application/exercices/seance_exercice_destiny.dart';
import 'package:destiny/application/services/audio_service.dart';
import 'package:destiny/application/son/conduite_son.dart';
import 'package:destiny/application/son/pack_audio.dart';
import 'package:destiny/application/son/regie_son.dart';
import 'package:destiny/application/son/reglages_regie_son.dart';
import 'package:destiny/domain/son/manifeste_audio.dart';
import 'package:destiny/domain/son/resolution_son.dart';
import 'package:destiny/application/state/visual_settings.dart';
import 'package:destiny/domain/entities/exercice.dart';
import 'package:destiny/domain/exercices/rangement.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/domain/minuteur/reglage_minuteur.dart';
import 'package:destiny/infrastructure/datasources/grammaire_source.dart';
import 'package:destiny/presentation/bibliotheque/bibliotheque_screen.dart';
import 'package:destiny/presentation/bibliotheque/pages_textes.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/application/minuteur/minuteur_controller.dart';
import 'package:destiny/presentation/minuteur/minuteur_screen.dart';
import 'package:destiny/presentation/exercices/destiny/exercice_destiny_screen.dart';
import 'package:destiny/presentation/exercices/destiny/exercices_destiny_section.dart';
import 'package:destiny/presentation/exercices/categorie_screen.dart';
import 'package:destiny/presentation/exercices/diction_screen.dart';
import 'package:destiny/presentation/exercices/exercices_screen.dart';
import 'package:destiny/presentation/exercices/repertoire_exercices.dart';
import 'package:destiny/presentation/destiny/page.dart';
import 'package:destiny/presentation/exercices/explication_exercice.dart';
import 'package:destiny/presentation/exercices/fiche_exercice_screen.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:destiny/presentation/exercices/reglages_compacts.dart';
import 'package:destiny/presentation/roles/panneau_roles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/textes_utilises.dart';
import 'regie_son_test.dart' show LecteurFactice, fichiersDuManifeste;
import 'troupe_test.dart' show CatalogueDeTest;

late GrammaireChargee chargee;
late TextesDestiny t;
late CarnetExercices carnet;
late ContexteBibliotheque bibliotheque;

Future<void> _ouvrir(WidgetTester tester, Widget page, {bool sombre = true}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: themeDestiny(chargee.grammaire, sombre: sombre),
    builder: (context, child) => DestinyDonnees(grammaire: chargee.grammaire, textes: t, child: child!),
    home: Scaffold(body: page),
  ));
  await tester.pumpAndSettle();
}

Future<void> _categories(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('onglet_categories')));
  await tester.pumpAndSettle();
}

Future<void> _favoris(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('onglet_favoris')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    chargee = await chargerGrammaire();
    t = chargee.textes;
    carnet = CarnetExercices.depuisJson(
        jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>);
    final d = donneesDeTest();
    bibliotheque = ContexteBibliotheque(
      catalogue: CatalogueDeTest(await d.loadDangers(), await d.loadLocations()),
      visuels: VisualSettings(),
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FavorisExercicesStore.instance = FavorisExercicesStore();
  });

  group('le carnet', () {
    test('les anciens thèmes restent, intacts', () {
      // 28 exercices d'avant, et les 3 exercices Destiny (Duo, Trio, Long
      // form). « Oui, et » et « Le maître et le valet », complétés le 13
      // décembre, sont passés dans la grammaire. Les doublons sont partis en
      // 2.18.0 : l'Impro filée (le Duo), « Scène en trois répliques » (CROW en
      // deux répliques) et « Une phrase chacun » (« Oui, et »).
      // En 2.19.0, neuf exercices de « Jouer ensemble » (écoute, accepter et
      // construire, dialogue) s'ajoutent ; en 2.20.0, Tilt !.
      expect(carnet.exercices, hasLength(41));
      expect(carnet.exercices.where((e) => e.categorie != 'Destiny'), hasLength(38));
      for (final id in ['destiny_impro_filee', 'trois_repliques', 'phrase_chacun']) {
        expect(carnet.exercices.map((e) => e.id), isNot(contains(id)));
      }
      expect({for (final e in carnet.exercices) e.categorie},
          {'Échauffement', 'Statut', 'Spontanéité', 'Écoute', 'Dialogue', 'Imagination', 'Destiny'});
      expect(carnet.virelangues, hasLength(50));
    });

    test('un carnet abîmé ne bloque rien', () {
      final c = CarnetExercices.depuisJson({
        'exercices': [
          {'id': 'a', 'nom': 'A', 'consigne': 'x', 'duree': 60, 'categorie': 'Statut'},
          {'nom': 'sans id'},
          'pas un exercice',
        ],
      });
      expect(c.exercices.map((e) => e.id), ['a']);
      expect(c.virelangues, isEmpty);
    });

    test('les durées de la grammaire donnent des chronos', () {
      expect(minutesDuree('5 à 10 min'), [5, 10]);
      expect(minutesDuree('30 min avant de jouer'), [30]);
      expect(minutesDuree('2 à 3 min par scène, puis le débrief'), [2, 3]);
      expect(minutesDuree('le temps qu\'il faut'), [5]);
      for (final e in chargee.grammaire.exercices) {
        expect(minutesDuree(e.duree), isNotEmpty, reason: e.id);
      }
    });
  });

  group('le rangement du menu', () {
    test('chaque exercice a une place, et une seule', () {
      final r = carnet.rangement;
      final places = [for (final c in r.categories) for (final s in c.sousCategories) for (final p in s.exercices) p];
      expect(places.map((p) => p.id).toList()..sort(), [
        for (final e in carnet.exercices) e.id,
        for (final e in chargee.grammaire.exercices) e.id,
        'virelangues',
      ]..sort());
      final connues = {for (final c in r.competences) c.id};
      for (final p in places) {
        expect(p.travaille, isNotEmpty, reason: p.id);
        expect(p.travaille.length, lessThanOrEqualTo(2), reason: p.id);
        expect(connues, containsAll(p.travaille), reason: p.id);
      }
      for (final s in [for (final c in r.categories) ...c.sousCategories]) {
        if (s.theme != null) expect(chargee.grammaire.themeExercice(s.theme!), isNotNull, reason: s.id);
      }
    });

    test('un rangement abîmé ne bloque rien', () {
      expect(RangementExercices.depuisJson('x').categories, isEmpty);
      final r = RangementExercices.depuisJson({
        'categories': [
          3,
          {'id': 'a', 'nom': 'A', 'sous_categories': [{'nom': 'sans id'}, {'id': 'b', 'nom': 'B', 'exercices': ['x']}]},
        ],
      });
      expect(r.categories.single.sousCategories.single.exercices, isEmpty);
    });
  });

  group('les exercices de la grammaire', () {
    test('les 59 exercices sont rangés dans les dix thèmes', () {
      final g = chargee.grammaire;
      expect(g.exercices, hasLength(59));
      for (final th in g.themesExercices) {
        expect(g.exercices.where((e) => e.themeId == th.id), isNotEmpty, reason: th.id);
        if (const ['crow', 'lieu', 'destiny'].contains(th.id)) expect(th.principe, contains('Mark Jane'));
      }
      expect(g.exercices.every((e) => g.themesExercices.any((th) => th.id == e.themeId)), isTrue);
    });

    test('chaque exercice renvoie à une notion de la Bibliothèque', () {
      final cles = {for (final (k, _, _) in entreesBibliotheque(bibliotheque)) k};
      for (final e in chargee.grammaire.exercices) {
        expect(cles, contains(notionExercice(e)), reason: e.id);
      }
      expect(kNotionsExercices.keys.toSet(), {for (final e in chargee.grammaire.exercices) e.id});
    });

    test('chaque texte des exercices existe', () {
      expect(textesManquants(['lib/presentation/exercices']), isEmpty);
    });
  });

  group('l\'écran', () {
    for (final sombre in [true, false]) {
      testWidgets('deux onglets : les favoris d\'abord, les catégories à droite (${sombre ? 'sombre' : 'clair'})',
          (tester) async {
        await _ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet),
            sombre: sombre);
        expect(find.descendant(of: find.byType(TabBar), matching: find.byType(Tab)), findsNWidgets(2));
        // On arrive sur les favoris ; les catégories sont le second onglet.
        expect(tester.getCenter(find.byKey(const ValueKey('onglet_favoris'))).dx,
            lessThan(tester.getCenter(find.byKey(const ValueKey('onglet_categories'))).dx));
        expect(find.byKey(const ValueKey('exercice_destiny_duo')), findsOneWidget);
        expect(find.byKey(const ValueKey('exercices_recherche')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('onglet_categories')));
        await tester.pumpAndSettle();
        expect(find.text('Le principe du jour'.toUpperCase()), findsNothing);
        for (final c in carnet.rangement.categories) {
          await tester.scrollUntilVisible(find.byKey(ValueKey('categorie_${c.id}')), 100,
              scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first);
        }

        // Une catégorie : ses sous-catégories, qu'on peut filtrer.
        await tester.tap(find.byKey(const ValueKey('categorie_scene')));
        await tester.pumpAndSettle();
        expect(find.byType(CategorieScreen), findsOneWidget);
        expect(find.byKey(const ValueKey('sous_demarrer')), findsOneWidget);
        expect(find.byKey(const ValueKey('exercice_crow_deux_repliques')), findsOneWidget);
        // Le principe du thème se lit dans une fenêtre.
        final crow = chargee.grammaire.themesExercices.firstWhere((th) => th.id == 'crow');
        await tester.tap(find.byKey(const ValueKey('principe_demarrer')));
        await tester.pumpAndSettle();
        expect(find.text(crow.principe), findsOneWidget);
        expect(find.text(crow.explication), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('fermer_fenetre')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('filtre_enjeu')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('sous_demarrer')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('exercice_carte_secrete')));
        await tester.pumpAndSettle();
        expect(find.byType(FicheExerciceScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('les favoris : ceux de départ, un cœur les ajoute ou les enlève, et ils sont gardés', (tester) async {
      await _ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet));
      await _favoris(tester);
      for (final id in ['destiny_duo', 'destiny_trio', 'destiny_long_form']) {
        expect(find.byKey(ValueKey('exercice_$id')), findsOneWidget, reason: id);
      }
      await tester.tap(find.byKey(const ValueKey('favori_destiny_trio')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('exercice_destiny_trio')), findsNothing);
      // Depuis une catégorie, puis depuis la fiche.
      await tester.tap(find.byKey(const ValueKey('onglet_categories')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('categorie_ensemble')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('favori_miroir')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exercice_meme_mot')));
      await tester.pumpAndSettle();
      expect(find.byType(FicheCarnetScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('favori_meme_mot')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _favoris(tester);
      expect(find.byKey(const ValueKey('exercice_miroir')), findsOneWidget);
      // Relus sur l'appareil : le même ordre, et pas le retour du Trio.
      final relus = FavorisExercicesStore();
      await relus.charger(depart: carnet.rangement.favorisDeDepart);
      expect(relus.ids, ['destiny_duo', 'destiny_long_form', 'miroir', 'meme_mot']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('les favoris : on fait glisser une carte par sa poignée pour changer l\'ordre, et il est gardé',
        (tester) async {
      await _ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet));
      await _favoris(tester);
      double haut(String id) => tester.getTopLeft(find.byKey(ValueKey('exercice_$id'))).dy;
      expect(haut('destiny_duo'), lessThan(haut('destiny_trio')));
      expect(haut('destiny_trio'), lessThan(haut('destiny_long_form')));
      expect(find.text(t.t('exercices.menu.favoris_aide_ordre')), findsOneWidget);
      // Le Duo descend sous le Trio.
      final ecart = haut('destiny_trio') - haut('destiny_duo');
      final geste = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('poignee_destiny_duo'))));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 6; i++) {
        await geste.moveBy(Offset(0, ecart * 1.2 / 6));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await geste.up();
      await tester.pumpAndSettle();
      expect(haut('destiny_trio'), lessThan(haut('destiny_duo')));
      expect(haut('destiny_duo'), lessThan(haut('destiny_long_form')));
      // Toucher la carte l'ouvre toujours ; le cœur l'enlève toujours.
      await tester.tap(find.byKey(const ValueKey('favori_destiny_long_form')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('exercice_destiny_long_form')), findsNothing);
      // Relus sur l'appareil : le nouvel ordre.
      final relus = FavorisExercicesStore();
      await relus.charger(depart: carnet.rangement.favorisDeDepart);
      expect(relus.ids, ['destiny_trio', 'destiny_duo']);
      // Un seul favori : plus de poignée, rien à ranger.
      await tester.tap(find.byKey(const ValueKey('favori_destiny_duo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('poignee_destiny_trio')), findsNothing);
      expect(find.text(t.t('exercices.menu.favoris_aide')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('les favoris : déplacer avant un autre, ou à la fin', () async {
      SharedPreferences.setMockInitialValues({});
      final f = FavorisExercicesStore();
      await f.charger(depart: ['a', 'b', 'c', 'd']);
      await f.deplacer('d', avant: 'a');
      expect(f.ids, ['d', 'a', 'b', 'c']);
      await f.deplacer('d');
      expect(f.ids, ['a', 'b', 'c', 'd']);
      await f.deplacer('a', avant: 'c');
      expect(f.ids, ['b', 'a', 'c', 'd']);
      // Rien ne bouge pour un inconnu, ni pour soi-même.
      await f.deplacer('z', avant: 'a');
      await f.deplacer('b', avant: 'b');
      await f.deplacer('c', avant: 'inconnu');
      expect(f.ids, ['b', 'a', 'd', 'c']);
      final relus = FavorisExercicesStore();
      await relus.charger();
      expect(relus.ids, ['b', 'a', 'd', 'c']);
    });

    testWidgets('la recherche : par nom, par compétence, sans accents', (tester) async {
      await _ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet));
      await _categories(tester);
      final champ = find.byKey(const ValueKey('exercices_recherche'));
      await tester.enterText(champ, 'tac au');
      await tester.pumpAndSettle();
      expect(find.byType(CarteExercice), findsOneWidget);
      expect(find.byKey(const ValueKey('exercice_tac_au_tac')), findsOneWidget);
      await tester.enterText(champ, 'SPONTANEITE');
      await tester.pumpAndSettle();
      expect(find.byType(CarteExercice), findsAtLeastNWidgets(2));
      await tester.enterText(champ, 'xyz');
      await tester.pumpAndSettle();
      expect(find.text(t.t('exercices.menu.aucun_resultat')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exercices_effacer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('categorie_scene')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('les virelangues : dans Diction, en une page', (tester) async {
      await _ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet));
      await _categories(tester);
      await tester.tap(find.byKey(const ValueKey('categorie_echauffer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filtre_diction')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('exercice_virelangues')));
      await tester.pumpAndSettle();
      expect(find.byType(DictionScreen), findsOneWidget);
      await tester.tap(find.text(t.t('exercices.au_hasard')));
      await tester.pumpAndSettle();
      expect(find.textContaining('/ 50'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chaque catégorie tient sur un petit téléphone, texte agrandi', (tester) async {
      late RepertoireExercices repertoire;
      await _ouvrir(
          tester,
          Builder(builder: (context) {
            repertoire = RepertoireExercices.construire(context,
                carnet: carnet,
                destiny: ContexteExercicesDestiny(
                    audio: AudioService(), reglages: ReglagesExercicesDestinyStore(), carnet: carnet));
            return const SizedBox.shrink();
          }));
      expect(repertoire.categories, hasLength(7), reason: 'rien dans « Autres »');
      expect(repertoire.toutes, hasLength(101));
      for (final c in repertoire.categories) {
        await _ouvrir(
            tester,
            MediaQuery(
                data: const MediaQueryData(size: Size(390, 844), textScaler: TextScaler.linear(1.6)),
                child: CategorieScreen(categorie: c, repertoire: repertoire)));
        await tester.drag(find.byType(ListView), const Offset(0, -2500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: c.nom);
      }
    });

    test('Jouer ensemble s\'étoffe, et « À la manière de » a sa catégorie, avec ses styles à tirer', () {
      final r = carnet.rangement;
      List<String> ids(String cat, String sous) => [
            for (final e in r.categories.firstWhere((c) => c.id == cat).sousCategories.firstWhere((s) => s.id == sous).exercices)
              e.id
          ];
      expect(ids('ensemble', 'ecoute'), containsAll(['compter_ensemble', 'zip_zap_boing', 'balle_sonore', 'clap_qui_circule',
          'histoire_relais']));
      // Change, Switch et Tilt : des exercices à part, rangés ensemble.
      expect(ids('ensemble', 'appels'), ['change', 'switch_personnages', 'tilt']);
      expect(ids('echauffer', 'spontaneite'), isNot(contains('change')));
      expect(ids('ensemble', 'construire'), containsAll(['oui_mais_oui_et', 'heureusement_malheureusement']));
      expect(ids('ensemble', 'dialogue'), contains('questions_seulement'));
      final maniere = r.categories.firstWhere((c) => c.id == 'maniere');
      expect(maniere.nom, 'À la manière de');
      expect([for (final s in maniere.sousCategories) ...s.exercices.map((e) => e.id)], [
        'a_la_maniere_de', 'meme_scene_trois_styles', 'doublage', 'changement_de_genre', 'zones_de_genre', 'un_style_chacun',
      ]);
      final g = chargee.grammaire;
      for (final e in g.exercices.where((e) => e.themeId == 'maniere')) {
        expect(e.banques, ['styles'], reason: e.id);
        expect(e.source, isNotEmpty, reason: e.id);
      }
      final roles = jsonDecode(File('assets/data/roles.json').readAsStringSync()) as Map<String, dynamic>;
      expect((roles['banques'] as Map)['styles'], hasLength(greaterThanOrEqualTo(30)));
      // Le Switch a sa fiche, avec son appel.
      final sw = carnet.exercices.firstWhere((e) => e.id == 'switch_personnages');
      expect(sw.appelsCoach, ['Switch !']);
      expect(carnet.exercices.firstWhere((e) => e.id == 'tilt').appelsCoach, ['Tilt !']);
      final duo = carnet.exercices.firstWhere((e) => e.id == 'destiny_duo');
      expect(duo.appelsCoach, isEmpty);
      expect(duo.explication!.etapes.join(), isNot(contains('Switch')));
    });

    testWidgets('un Duo Destiny en deux touches : lieu au hasard, 2 min, pause', (tester) async {
      await _ouvrir(
          tester,
          ExercicesScreen(
              audioService: AudioService()..setMuted(true), carnet: carnet, bibliotheque: bibliotheque));
      // Les trois exercices Destiny sont dans les favoris de départ.
      await _favoris(tester);
      expect(find.byKey(const ValueKey('exercice_destiny_trio')), findsOneWidget);
      expect(find.byKey(const ValueKey('exercice_destiny_long_form')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exercice_destiny_duo')));
      await tester.pumpAndSettle();
      expect(find.byType(PreparationExerciceDestinyScreen), findsOneWidget);
      // Change et Switch ne sont plus dans le Duo : ce sont des exercices à part.
      expect(find.byKey(const ValueKey('appels_preparation')), findsNothing);
      // L'écran va à l'essentiel. En haut, la barre : le lieu, son dé, puis
      // la musique et la durée, une icône chacune. Dessous, les rôles et
      // « Tout relancer ».
      final roles = tester.widget<PanneauRoles>(find.byKey(const ValueKey('exercice_roles'))).controleur;
      expect(find.text(t.t('exercices.destiny.nouveau_lieu')), findsNothing);
      expect(find.byKey(const ValueKey('roles_tout_relancer')), findsOneWidget);
      expect(find.byKey(const ValueKey('roles_annonce')), findsNothing);
      expect(find.byKey(const ValueKey('roles_regles')), findsNothing);
      final de = find.byKey(const ValueKey('nouveau_lieu_preparation'));
      final musique = find.byKey(const ValueKey('bouton_musique'));
      final duree = find.byKey(const ValueKey('bouton_duree'));
      double x(Finder f) => tester.getCenter(f).dx;
      expect(tester.widget(de), isA<BoutonDe>());
      expect(x(de), greaterThan(x(find.byKey(const ValueKey('choix_lieu')))));
      expect(x(musique), greaterThan(x(de)));
      expect(x(duree), greaterThan(x(musique)));
      for (final f in [musique, duree]) {
        expect(tester.getCenter(f).dy, moreOrLessEquals(tester.getCenter(de).dy, epsilon: 1));
        expect(tester.getCenter(f).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('exercice_roles'))).dy));
      }
      // Le dé tourne et tire un autre lieu.
      final avant = roles.lieu;
      await tester.tap(de);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<RotationTransition>(find.descendant(of: de, matching: find.byType(RotationTransition))).turns.value,
          greaterThan(0));
      await tester.pumpAndSettle();
      expect(roles.lieu, isNot(avant));
      // La durée : 2 min d'office ; on touche l'icône pour 3 min ou libre.
      expect(find.descendant(of: duree, matching: find.text('2:00')), findsOneWidget);
      await tester.tap(duree);
      await tester.pumpAndSettle();
      for (final s in [90, 300, 480]) {
        expect(find.byKey(ValueKey('duree_$s')), findsNothing);
      }
      expect(find.byKey(const ValueKey('duree_libre_bouton')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('duree_180')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: duree, matching: find.text('3:00')), findsOneWidget);
      await tester.tap(duree);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('duree_120')));
      await tester.pumpAndSettle();
      // La musique : l'acte 1 d'office, les quatre actes dans le menu.
      expect(find.descendant(of: musique, matching: find.text('1')), findsOneWidget);
      await tester.tap(musique);
      await tester.pumpAndSettle();
      // « Sans musique » est aussi au menu : l'icône passe à la note barrée.
      for (var a = 0; a <= 4; a++) {
        expect(find.byKey(ValueKey('acte_$a')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('acte_0')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: musique, matching: find.byIcon(Icons.music_off_rounded)), findsOneWidget);
      await tester.tap(musique);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('acte_3')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: musique, matching: find.text('3')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('lancer_exercice_destiny')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lancer_exercice_destiny')));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciceDestinyScreen), findsOneWidget);
      expect(find.text('02:00'), findsOneWidget);
      expect(find.byKey(const ValueKey('appels_exercice')), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('01:57'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pause_exercice')));
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('01:57'), findsOneWidget, reason: 'en pause, le chrono ne bouge plus');
      expect(find.text(t.t('exercices.destiny.reprendre')), findsOneWidget);
      final lieu = tester.widget<Text>(find.byKey(const ValueKey('lieu_exercice'))).data;
      await tester.tap(find.byKey(const ValueKey('nouveau_lieu_exercice')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const ValueKey('lieu_exercice'))).data, isNot(lieu));
      await tester.tap(find.byKey(const ValueKey('arreter_exercice')));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciceDestinyScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'le long form : la musique d\'entrée avant le choix du lieu (pas dans les exercices courts), '
        'puis les DESTINY à 10, 22 et 37 min, sans fenêtre ni bouton', (tester) async {
      final m = ManifesteAudio.depuisJson(
          jsonDecode(File('assets/data/destiny_audio.json').readAsStringSync()) as Map<String, dynamic>);
      final journal = <String>[];
      final pack = PackAudio.pourTests(m, IndexPack(fichiersDuManifeste(m)));
      final reglages = ReglagesRegieSon(ValeursRegieSon()..sansCourbes());
      final regieSon = RegieSon(
        pack: pack,
        reglages: reglages,
        conduite: ConduiteSon(
          pack: pack,
          reglages: reglages,
          fabrique: (bus) => LecteurFactice(bus, journal),
          attendre: (d) => d >= const Duration(seconds: 60) ? Completer<void>().future : Future<void>.value(),
        ),
      );
      await _ouvrir(
          tester,
          ExercicesScreen(
              audioService: AudioService(), carnet: carnet, bibliotheque: bibliotheque, regieSon: regieSon));
      await _favoris(tester);
      // Un exercice court : pas de musique d'entrée.
      for (final court in ['duo', 'trio']) {
        final carte = find.byKey(ValueKey('exercice_destiny_$court'));
        await tester.ensureVisible(carte);
        await tester.tap(carte);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('bouton_entree')), findsNothing, reason: court);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      // Le long form : « Entrée » lance la nouvelle musique d'entrée…
      final carte = find.byKey(const ValueKey('exercice_destiny_long_form'));
      await tester.ensureVisible(carte);
      await tester.tap(carte);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('bouton_entree')));
      await tester.pump();
      expect(journal, ['musique:jouer:Bruitages/00 - Musique Destiny.mp3']);
      expect(regieSon.conduite.entreeEnCours, isTrue);
      // …qui sort en fondu dès qu'on passe au choix du lieu.
      await tester.tap(find.byKey(const ValueKey('nouveau_lieu_preparation')));
      await tester.pump();
      await tester.pump();
      expect(journal.last, 'musique:arreter');
      expect(regieSon.conduite.entreeEnCours, isFalse);

      final lancer = find.byKey(const ValueKey('lancer_exercice_destiny'));
      await tester.ensureVisible(lancer);
      await tester.pumpAndSettle();
      await tester.tap(lancer);
      await tester.pump();
      await tester.pump();
      expect(find.text('45:00'), findsOneWidget);
      expect(find.text(t.t('exercices.destiny.prochain', {'n': '1', 'temps': '10:00'})), findsOneWidget);
      for (final (n, temps) in [(1, '22:00'), (2, '37:00')]) {
        await tester.tap(find.byKey(const ValueKey('destiny_maintenant')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 7));
        expect(find.byKey(const ValueKey('rituel_destiny')), findsOneWidget, reason: 'DESTINY n°$n');
        expect(
            find.descendant(of: find.byKey(const ValueKey('rituel_destiny')), matching: find.byType(ButtonStyleButton)),
            findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        await tester.pump(const Duration(seconds: 11));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing, reason: 'il se ferme seul');
        expect(find.text(t.t('exercices.destiny.prochain', {'n': '${n + 1}', 'temps': temps})), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('danger_du_soir')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('destiny_maintenant')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 14));
      expect(find.byKey(const ValueKey('annonce_survivants')), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing);
      expect(find.byKey(const ValueKey('survivants_exercice')), findsOneWidget);
      expect(find.text(t.t('exercices.destiny.tous_passes')), findsOneWidget);
      expect(journal.where((e) => e.startsWith('bruitage') || e.contains('_to_delete')), isEmpty);
      await tester.tap(find.byKey(const ValueKey('fermer_exercice')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('un exercice du carnet : son titre et son chrono, l\'explication dans la bulle d\'aide', (tester) async {
      final m = MinuteurController.instance;
      m.remettreAZero();
      await _ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet));
      await _categories(tester);
      await tester.tap(find.byKey(const ValueKey('categorie_echauffer')));
      await tester.pumpAndSettle();
      final id = carnet.rangement.categories.first.sousCategories.first.exercices.first.id;
      final premier = carnet.exercices.firstWhere((e) => e.id == id);
      // Le « ? » : l'explication en fenêtre, sans quitter la liste.
      await tester.tap(find.byKey(ValueKey('aide_${premier.id}')));
      await tester.pumpAndSettle();
      expect(find.byType(ExplicationVue), findsOneWidget);
      expect(find.descendant(of: find.byType(ExplicationVue), matching: find.text(premier.explication!.but)),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fermer_fenetre')));
      await tester.pumpAndSettle();
      // L'exercice : son titre et son chrono, rien d'autre.
      await tester.tap(find.text(premier.nom));
      await tester.pumpAndSettle();
      expect(find.byType(FicheCarnetScreen), findsOneWidget);
      expect(find.text(premier.consigne), findsNothing);
      expect(find.byType(ExplicationVue), findsNothing);
      expect(find.byKey(const ValueKey('reglage_tours_valeur')), findsNothing, reason: 'pas de tours');
      // Comme tout exercice, il a sa barre : un lieu au choix (rien n'est
      // tiré d'office), le dé, la durée.
      expect(find.byKey(const ValueKey('choix_lieu')), findsOneWidget);
      expect(find.byKey(const ValueKey('bouton_duree')), findsOneWidget);
      final fiche = tester.widget<ChoixLieuRoles>(find.byKey(const ValueKey('fiche_lieu')));
      expect(fiche.lieu, isEmpty);
      await tester.tap(find.byKey(const ValueKey('tirer_lieu')));
      await tester.pumpAndSettle();
      expect(tester.widget<ChoixLieuRoles>(find.byKey(const ValueKey('fiche_lieu'))).lieu, isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('chrono_demarrer')));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const ValueKey('bouton_duree')), findsNothing, reason: 'pas de réglage pendant le jeu');
      expect(find.byType(MinuteurScreen), findsNothing, reason: 'le chrono est sur la fiche');
      expect(m.titre, premier.nom);
      expect(m.reglage.dureeS, premier.reglageMinuteur.dureeS);
      expect(m.reglage.tours, 1);
      expect(m.tourne, isTrue);
      await tester.tap(find.byKey(const ValueKey('chrono_pause')));
      await tester.pump();
      expect(m.enPause, isTrue);
      await tester.tap(find.byKey(const ValueKey('chrono_zero')));
      await tester.pump();
      expect(m.actif, isFalse);
      expect(find.text(formatMinuteur(premier.reglageMinuteur.dureeS)), findsOneWidget);
      // L'explication : dans la bulle d'aide.
      await tester.tap(find.byKey(const ValueKey('aide_exercice')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(ExplicationVue), matching: find.text(premier.explication!.but)),
          findsOneWidget);
    });

    test('chaque exercice est expliqué : le but, les étapes, un exemple, ce qu\'il faut éviter', () {
      void exemple(String id, List<String> lignes) {
        expect(lignes.length, greaterThanOrEqualTo(2), reason: id);
        for (final l in lignes) {
          // « Nom | réplique », ou une didascalie entre parenthèses.
          expect(l.split(' | ').length == 2 || (l.startsWith('(') && !l.contains('|')), isTrue, reason: '$id : $l');
        }
      }

      for (final e in carnet.exercices) {
        final x = e.explication!;
        expect([x.but, x.joueurs, x.astuce].every((s) => s.isNotEmpty), isTrue, reason: e.id);
        expect(x.etapes.length, greaterThanOrEqualTo(3), reason: e.id);
        expect(x.aEviter, isNotEmpty, reason: e.id);
        exemple(e.id, x.exemple);
      }
      for (final e in chargee.grammaire.exercices) {
        expect(e.but, isNotEmpty, reason: e.id);
        expect(e.exemples.isNotEmpty || e.exempleJoue.isNotEmpty, isTrue, reason: e.id);
        if (e.exempleJoue.isNotEmpty) exemple(e.id, e.exempleJoue);
      }
    });

    testWidgets('toutes les explications tiennent sur un téléphone, texte agrandi', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final page in [
        for (final e in carnet.exercices) FicheCarnetScreen(exercice: e),
        for (final e in chargee.grammaire.exercices)
          PageDestiny(titre: e.titre, enfants: [ExplicationVue(explication: explicationGrammaire(e))]),
      ]) {
        await _ouvrir(tester,
            MediaQuery(data: const MediaQueryData(size: Size(390, 844), textScaler: TextScaler.linear(1.6)), child: page));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('la fiche : cartes à tirer et chrono ; débrief et Bibliothèque dans la bulle d\'aide', (tester) async {
      final e = chargee.grammaire.exercices.firstWhere((x) => x.id == 'trois_phrases');
      final theme = chargee.grammaire.themesExercices.firstWhere((th) => th.id == e.themeId);
      await _ouvrir(
        tester,
        FicheExerciceScreen(exercice: e, theme: theme, bibliotheque: bibliotheque),
      );
      expect(find.text(e.titre), findsOneWidget);
      expect(find.text(e.but), findsNothing, reason: 'le but est dans la bulle d\'aide');

      final tirer = find.text(t.t('exercices.tirer'));
      await tester.scrollUntilVisible(tirer, 200);
      await tester.ensureVisible(tirer);
      await tester.pumpAndSettle();
      expect(find.text(t.t('exercices.cartes_vide')), findsOneWidget);
      await tester.tap(tirer);
      await tester.pumpAndSettle();
      final tiree = e.cartesATirer.where((c) => find.text(c).evaluate().isNotEmpty).toList();
      expect(tiree, hasLength(1));

      // Jamais deux fois la même carte de suite.
      for (var i = 0; i < 5; i++) {
        final avant = e.cartesATirer.firstWhere((c) => find.text(c).evaluate().isNotEmpty);
        await tester.tap(tirer);
        await tester.pumpAndSettle();
        expect(find.text(avant), findsNothing);
      }

      // Le chrono : 3 min, un seul temps, sans tours.
      expect(e.minuteur.dureeS, 180);
      // La barre : le lieu et son dé, puis la durée en une icône (2 min,
      // 3 min, ou libre). Plus de réglage sous le chrono.
      final duree = find.byKey(const ValueKey('bouton_duree'));
      await tester.ensureVisible(duree);
      expect(find.byKey(const ValueKey('choix_lieu')), findsOneWidget);
      expect(tester.getCenter(duree).dx, greaterThan(tester.getCenter(find.byKey(const ValueKey('tirer_lieu'))).dx));
      expect(find.byKey(const ValueKey('reglage_min_valeur')), findsNothing);
      expect(find.byKey(const ValueKey('reglage_tours_valeur')), findsNothing);
      expect(find.byKey(const ValueKey('prereglage_30')), findsNothing);
      String chrono() => tester.widget<Text>(find.byKey(const ValueKey('chrono_temps'))).data!;
      expect(chrono(), '3:00');
      await tester.tap(duree);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('duree_180')), findsOneWidget);
      expect(find.byKey(const ValueKey('duree_libre_bouton')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('duree_120')));
      await tester.pumpAndSettle();
      expect(chrono(), '2:00');
      // « Libre » : plus ou moins 30 secondes.
      await tester.tap(duree);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('duree_libre_bouton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('duree_plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('duree_valider')));
      await tester.pumpAndSettle();
      expect(chrono(), '2:30');
      expect(find.text('« ${e.debrief} »'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('aide_exercice')));
      await tester.pumpAndSettle();
      expect(find.byType(BadgeMarkJane), findsNothing);
      final debrief = find.text('« ${e.debrief} »');
      await tester.scrollUntilVisible(debrief, 200, scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
      expect(debrief, findsOneWidget);
      final biblio = find.text(t.t('exercices.voir_bibliotheque'));
      await tester.scrollUntilVisible(biblio, 200, scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
      await tester.pumpAndSettle();
      await tester.tap(biblio);
      await tester.pumpAndSettle();
      expect(find.byType(VouloirBesoinScreen), findsOneWidget);
    });

    testWidgets('chaque fiche tient sur un téléphone', (tester) async {
      for (final e in chargee.grammaire.exercices) {
        await _ouvrir(
          tester,
          FicheExerciceScreen(exercice: e, bibliotheque: bibliotheque),
        );
        expect(tester.takeException(), isNull, reason: e.id);
      }
    });
  });
}
