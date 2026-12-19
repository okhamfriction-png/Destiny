import 'dart:convert';
import 'dart:io';

import 'package:destiny/application/exercices/favoris_exercices_store.dart';
import 'package:destiny/application/exercices/seance_exercice_destiny.dart';
import 'package:destiny/application/exercices/exercices_perso_store.dart';
import 'package:destiny/application/notes/acces_admin.dart';
import 'package:destiny/application/notes/notes_controller.dart';
import 'package:destiny/application/services/audio_service.dart';
import 'package:destiny/domain/entities/exercice.dart';
import 'package:destiny/domain/exercices/exercices_perso.dart';
import 'package:destiny/domain/notes/notes.dart';
import 'package:destiny/infrastructure/datasources/cache_notes.dart';
import 'package:destiny/infrastructure/datasources/grammaire_source.dart';
import 'package:destiny/infrastructure/platform/coffre_secret.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/exercices/destiny/exercices_destiny_section.dart';
import 'package:destiny/presentation/exercices/exercices_screen.dart';
import 'package:destiny/presentation/exercices/gerer_exercices.dart';
import 'package:destiny/presentation/notes/notes_screen.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'destiny_note_test.dart' show DepotMemoire, depotInitialise, deriverDirect, seance;
import 'outils/grammaire_partagee.dart';

/// L'écran Destiny Note sur un téléphone : trois onglets, une catégorie à la
/// fois, et les favoris qui vont dans les exercices de la répétition.
void main() {
  late GrammaireChargee chargee;
  late CarnetExercices carnet;
  late DepotMemoire depot;
  late NotesController n;

  setUpAll(() async {
    chargee = await chargerGrammaire();
    carnet = CarnetExercices.depuisJson(
        jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>);
  });

  /// Un carnet de notes ouvert, avec une séance et quatre notes.
  Future<void> preparer(WidgetTester tester, {ProchaineSeance? prochaine = seance}) async {
    SharedPreferences.setMockInitialValues({});
    FavorisExercicesStore.instance = FavorisExercicesStore();
    ContexteExercicesDestiny.courant = ContexteExercicesDestiny(
      audio: AudioService()..setMuted(true),
      reglages: ReglagesExercicesDestinyStore(),
      carnet: carnet,
    );
    await tester.runAsync(() async {
      depot = await depotInitialise('le bon');
      final acces = AccesAdmin(coffre: CoffreMemoire(), fabriqueDepot: (_) => depot, deriver: deriverDirect);
      await acces.deverrouiller(token: 'tok', motDePasse: 'le bon');
      n = NotesController(acces: acces, cache: CacheMemoire(), aujourdhui: () => '2026-11-21');
      EntreeNote entree(String titre, String date, TypeNote type) => EntreeNote(
            id: idEntree(date, type, titre),
            date: date,
            type: type,
            titre: titre,
            resume: 'Deux lignes de résumé.',
            creeLe: date,
            misAJourLe: date,
          );
      await n.enregistrerEntree(entree('« Météorite »', '2026-11-19', TypeNote.spectacle));
      await n.enregistrerEntree(entree('Répète des lieux', '2026-11-15', TypeNote.repetition));
      await n.enregistrerEntree(entree('Répète des statuts', '2026-10-25', TypeNote.repetition));
      await n.enregistrerEntree(entree('Un jingle d\'entrée', '2026-10-02', TypeNote.idee));
      if (prochaine != null) await n.enregistrerSeance(prochaine);
      await n.ouvrir();
    });
  }

  Future<void> ouvrir(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: themeDestiny(chargee.grammaire, sombre: true),
      builder: (context, child) => DestinyDonnees(grammaire: chargee.grammaire, textes: chargee.textes, child: child!),
      home: Scaffold(body: page),
    ));
    await tester.pumpAndSettle();
  }

  /// Laisse le chiffrement et l'envoi se faire, puis redessine.
  Future<void> laisserEnregistrer(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pumpAndSettle();
  }

  Finder cle(String c) => find.byKey(ValueKey(c));
  String k(String x, [Map<String, String> v = const {}]) => chargee.textes.t('notes.$x', v);

  testWidgets('trois onglets : la séance d\'abord, puis les notes et les repères', (tester) async {
    await preparer(tester);
    await ouvrir(tester, NotesScreen(notes: n));
    // La séance : la date, l'heure, le lieu, et les deux gestes côte à côte.
    expect(find.text('Dimanche 22 novembre'), findsOneWidget);
    expect(find.text('14 h – 17 h'), findsOneWidget);
    expect(find.text('Salle Vilar'), findsOneWidget);
    expect(tester.getCenter(cle('modifier_seance')).dy, moreOrLessEquals(tester.getCenter(cle('copier_seance')).dy, epsilon: 1));
    // Les exercices sont dépliés, numérotés ; pas de bouton « Nouvelle note » ici.
    expect(find.text('En duo, les objets'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(cle('nouvelle_note'), findsNothing);
    // Une partie se replie d'une touche.
    await tester.tap(cle('partie_exercices'));
    await tester.pumpAndSettle();
    expect(find.text('En duo, les objets'), findsNothing);
    // Rien ne déborde sur un téléphone.
    expect(tester.takeException(), isNull);

    // Les notes : rangées par mois, une catégorie à la fois.
    await tester.tap(cle('notes_onglet_fil'));
    await tester.pumpAndSettle();
    expect(cle('nouvelle_note'), findsOneWidget);
    expect(find.text('NOVEMBRE 2026'), findsOneWidget);
    expect(find.text('OCTOBRE 2026'), findsOneWidget);
    expect(find.text('${k('tout')} · 4'), findsOneWidget);
    expect(find.text('Répétitions · 2'), findsOneWidget);
    // Les catégories vides ne prennent pas de place.
    expect(cle('filtre_promo'), findsNothing);
    // Toutes sur une seule ligne.
    expect(tester.getCenter(cle('filtre_tout')).dy, tester.getCenter(cle('filtre_repetition')).dy);
    await tester.tap(cle('filtre_repetition'));
    await tester.pumpAndSettle();
    expect(find.text('Répète des lieux'), findsOneWidget);
    expect(find.text('« Météorite »'), findsNothing);
    // On la touche de nouveau : tout revient.
    await tester.tap(cle('filtre_repetition'));
    await tester.pumpAndSettle();
    expect(find.text('« Météorite »'), findsOneWidget);
    // La recherche, sans accents ; la croix l'efface.
    await tester.enterText(cle('recherche_notes'), 'meteorite');
    await tester.pumpAndSettle();
    expect(find.text('Répète des lieux'), findsNothing);
    expect(find.text('${k('tout')} · 1'), findsOneWidget);
    await tester.tap(cle('effacer_recherche_notes'));
    await tester.pumpAndSettle();
    expect(find.text('Répète des lieux'), findsOneWidget);

    // Les repères : trois grandes lignes.
    await tester.tap(cle('notes_onglet_reperes'));
    await tester.pumpAndSettle();
    for (final c in ['regles', 'journal', 'modeles']) {
      expect(cle(c), findsOneWidget, reason: c);
    }
    expect(cle('nouvelle_note'), findsNothing);
    await tester.tap(cle('journal'));
    await tester.pumpAndSettle();
    expect(find.text(k('journal')), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mes favoris vont dans les exercices de la répétition : on coche, on décoche, c\'est enregistré',
      (tester) async {
    await preparer(tester,
        prochaine: ProchaineSeance.depuisJson({
          ...seance.versJson(),
          'deroule': ['Tour de cercle', 'Trio · 8 min'],
        }));
    await ouvrir(tester, NotesScreen(notes: n));
    await tester.ensureVisible(cle('seance_favoris'));
    await tester.pumpAndSettle();
    await tester.tap(cle('seance_favoris'));
    await tester.pumpAndSettle();
    expect(find.text(k('favoris_titre')), findsOneWidget);
    // Les favoris de départ ; le Trio, déjà dans la séance, est coché.
    bool coche(String id) => tester.widget<CheckboxListTile>(cle('favori_seance_$id')).value!;
    expect(coche('destiny_trio'), isTrue);
    expect(coche('destiny_duo'), isFalse);
    expect(coche('destiny_long_form'), isFalse);
    // Rien n'a changé : rien à enregistrer.
    expect(tester.widget<FilledButton>(cle('favoris_seance_enregistrer')).onPressed, isNull);
    await tester.tap(cle('favori_seance_destiny_duo'));
    await tester.tap(cle('favori_seance_destiny_trio'));
    await tester.pump();
    await tester.tap(cle('favoris_seance_enregistrer'));
    await laisserEnregistrer(tester);
    // Le Duo arrive à la fin avec sa durée, le Trio s'en va, le reste ne bouge pas.
    expect(n.seance!.deroule, ['Tour de cercle', 'Duo · 2 min']);
    expect(n.seance!.misAJourLe, '2026-11-21');
    expect(n.seance!.lieu, 'Salle Vilar');
    expect(find.text(k('favoris_titre')), findsNothing);
    expect(find.text('Duo · 2 min'), findsOneWidget);
    expect(find.text('Trio · 8 min'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('depuis l\'onglet Favoris des exercices, le même bouton ; sans Destiny Note, pas de bouton',
      (tester) async {
    await preparer(tester);
    await ouvrir(tester, ExercicesScreen(audioService: AudioService()..setMuted(true), carnet: carnet, notes: n));
    await tester.tap(cle('favoris_vers_repetition'));
    await tester.pumpAndSettle();
    await tester.tap(cle('favori_seance_destiny_long_form'));
    await tester.pump();
    await tester.tap(cle('favoris_seance_enregistrer'));
    await laisserEnregistrer(tester);
    expect(n.seance!.deroule.last, startsWith('Long form'));
    expect(n.seance!.deroule, hasLength(4));

    await ouvrir(tester, ExercicesScreen(key: UniqueKey(), audioService: AudioService()..setMuted(true), carnet: carnet));
    expect(cle('favoris_vers_repetition'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pas encore de séance : on propose de la créer', (tester) async {
    await preparer(tester, prochaine: null);
    await ouvrir(tester, NotesScreen(notes: n));
    expect(find.text(k('aucune_seance')), findsOneWidget);
    expect(cle('programmer_repetition'), findsOneWidget);
    expect(cle('programmer_spectacle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'agenda : à venir, l\'historique, et programmer une répétition au prochain dimanche libre',
      (tester) async {
    await preparer(tester);
    await tester.runAsync(() => n.enregistrerSeance(const ProchaineSeance(
        id: 'passee', date: '2026-11-15', lieu: 'Salle Claudel', deroule: ['Duo · 2 min'])));
    await ouvrir(tester, NotesScreen(notes: n));
    // On arrive sur la prochaine séance, pas sur celle qui est passée.
    expect(find.text('Dimanche 22 novembre'), findsOneWidget);
    await tester.tap(cle('notes_onglet_agenda'));
    await tester.pumpAndSettle();
    expect(find.text('${k('a_venir')} · 1'), findsOneWidget);
    expect(find.text('${k('historique')} · 1'), findsOneWidget);
    expect(cle('agenda_passee'), findsNothing);
    await tester.tap(find.text('${k('historique')} · 1'));
    await tester.pumpAndSettle();
    expect(cle('agenda_passee'), findsOneWidget);
    await tester.tap(find.text('${k('a_venir')} · 1'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Une nouvelle répétition : le dimanche suivant (le 22 est pris).
    await tester.tap(cle('programmer_repetition'));
    await tester.pumpAndSettle();
    expect(find.text('Dimanche 29 novembre'), findsOneWidget);
    // De vrais exercices : choisis dans le catalogue (plus de ligne libre).
    expect(cle('ecrire_exercices'), findsNothing);
    expect(cle('creer_exercices'), findsOneWidget);
    await tester.tap(cle('choisir_echauffements'));
    await tester.pumpAndSettle();
    await tester.tap(cle('choix_sept_huit'));
    await tester.pump();
    await tester.tap(cle('choix_valider'));
    await tester.pumpAndSettle();
    await tester.tap(cle('choisir_exercices'));
    await tester.pumpAndSettle();
    await tester.tap(cle('choix_destiny_trio'));
    await tester.pump();
    await tester.tap(cle('choix_valider'));
    await tester.pumpAndSettle();
    expect(find.text('1 · 2 min'), findsOneWidget);
    expect(find.byKey(const ValueKey('hors_catalogue_exercices_0')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(cle('enregistrer_seance'));
    await laisserEnregistrer(tester);
    final nouvelle = n.agenda.seances.firstWhere((s) => s.date == '2026-11-29');
    expect(nouvelle.type, TypeNote.repetition);
    expect(nouvelle.echauffements, ['Le huit compté · 2 min']);
    expect(nouvelle.deroule.single, startsWith('Trio'));
    // Le lieu et l'heure viennent de la dernière répétition.
    expect(nouvelle.lieu, 'Salle Vilar');
    expect(find.text('${k('a_venir')} · 2'), findsOneWidget);
  });

  testWidgets('pendant la répète : un exercice s\'ouvre d\'un appui et se coche au retour ; un inconnu est signalé',
      (tester) async {
    await preparer(tester,
        prochaine: ProchaineSeance.depuisJson({
          ...seance.versJson(),
          'date': '2026-11-21',
          'echauffements': ['Le huit compté · 2 min'],
          'deroule': ['Un exercice inventé · 5 min'],
        }));
    await ouvrir(tester, NotesScreen(notes: n));
    expect(find.text('Le huit compté · 2 min'), findsOneWidget);
    // L'inconnu : signalé, à créer.
    expect(find.text(k('hors_catalogue')), findsOneWidget);
    // Le vrai exercice s'ouvre : sa fiche, puis retour, coché.
    expect(find.descendant(of: cle('fait_echauffements_0'), matching: find.byIcon(Icons.check_circle_rounded)),
        findsNothing);
    await tester.tap(cle('ouvrir_echauffements_0'));
    await tester.pumpAndSettle();
    expect(find.byType(NotesScreen), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.descendant(of: cle('fait_echauffements_0'), matching: find.byIcon(Icons.check_circle_rounded)),
        findsOneWidget);
    // Le numéro se décoche à la main.
    await tester.tap(cle('fait_echauffements_0'));
    await tester.pumpAndSettle();
    expect(find.text('1.'), findsNWidgets(2));
    // Toucher l'inconnu propose de le créer.
    await tester.ensureVisible(cle('ouvrir_exercices_0'));
    await tester.pumpAndSettle();
    await tester.tap(cle('ouvrir_exercices_0'));
    await tester.pumpAndSettle();
    expect(cle('creer_depuis_seance'), findsOneWidget);
    await tester.tap(find.text(k('annuler')));
    await tester.pumpAndSettle();

    // Dans l'éditeur : l'inconnu est marqué, et la séance ne s'enregistre pas.
    await tester.ensureVisible(cle('modifier_seance'));
    await tester.pumpAndSettle();
    await tester.tap(cle('modifier_seance'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(cle('hors_catalogue_exercices_0'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(cle('hors_catalogue_exercices_0'), findsOneWidget);
    await tester.tap(cle('enregistrer_seance'));
    await tester.pumpAndSettle();
    expect(cle('hors_catalogue_dialogue'), findsOneWidget);
    expect(find.textContaining('« Un exercice inventé »'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modifier un exercice de l\'appli : seul ce qui change part dans les données de la troupe',
      (tester) async {
    await preparer(tester);
    final donnees = DepotMemoire();
    final store = ExercicesPersoStore(lecteur: () async => '');
    final acces = AccesAdmin(
        coffre: CoffreMemoire(),
        fabriqueDepot: (_) => depot,
        fabriqueDonnees: (_) => donnees,
        deriver: deriverDirect);
    await tester.runAsync(() => acces.deverrouiller(token: 'tok', motDePasse: 'le bon'));
    final huit = carnet.exercices.firstWhere((e) => e.id == 'sept_huit');
    await ouvrir(
      tester,
      EditionExerciceScreen(
        acces: acces,
        store: store,
        exercice: {
          'id': 'sept_huit',
          'nom': huit.nom,
          'consigne': huit.consigne,
          'duree': huit.reglageMinuteur.dureeS,
          'place': 'echauffer/corps_voix',
          'travaille': const ['corps', 'voix'],
          'explication': {
            'but': huit.explication!.but,
            'joueurs': huit.explication!.joueurs,
            'etapes': huit.explication!.etapes,
            'astuce': huit.explication!.astuce,
          },
        },
        rangement: carnet.rangement,
        categories: carnet.rangement.categories,
        dansLAppli: true,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(cle('perso_minutes'), '3');
    await tester.scrollUntilVisible(cle('perso_astuce'), 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(cle('perso_astuce'), 'Plus fort à chaque tour.');
    await tester.ensureVisible(cle('perso_enregistrer'));
    await tester.tap(cle('perso_enregistrer'));
    await laisserEnregistrer(tester);
    final ecrit = jsonDecode(donnees.fichiers[kFichierExercicesPerso]!.contenu) as Map<String, dynamic>;
    expect(ecrit['exercices'], [
      {
        'id': 'sept_huit',
        'duree': 180,
        'minuteur': {'duree_s': 180, 'tours': 1, 'pause_s': 0},
        'explication': {'astuce': 'Plus fort à chaque tour.'},
      },
    ]);
    expect(store.ajouts, ecrit);
  });

  test('le déroulé : ajouter sans doublon, retirer, et ne pas toucher au reste', () {
    expect(ligneDeroule('Duo', '2 min'), 'Duo · 2 min');
    expect(ligneDeroule(' Miroir '), 'Miroir');
    expect(estLigneDe('Duo · 2 min', 'Duo'), isTrue);
    expect(estLigneDe('duo', 'Duo'), isTrue);
    expect(estLigneDe('En duo, les objets', 'Duo'), isFalse);
    expect(estLigneDe('Duo des statuts', 'Duo'), isFalse);
    expect(
      derouleAvecExercices(
        ['Tour de cercle', 'Duo · 2 min', 'Trio · 8 min'],
        ajoutes: [(titre: 'Duo', duree: '2 min'), (titre: 'Miroir', duree: '3 min'), (titre: 'Change !', duree: '')],
        retires: ['Trio'],
      ),
      ['Tour de cercle', 'Duo · 2 min', 'Miroir · 3 min', 'Change !'],
    );
    expect(moisEtAnnee('2026-12-15'), 'Décembre 2026');
    expect(moisEtAnnee('pas une date'), 'pas une date');
  });

  testWidgets('à dire : une note se tape d\'un geste, se met au propre avec son icône, se coche, se retire',
      (tester) async {
    await preparer(tester, prochaine: ProchaineSeance.depuisJson({...seance.versJson(), 'date': '2026-11-21'}));
    await ouvrir(tester, NotesScreen(notes: n));
    await tester.ensureVisible(cle('a_dire_champ'));
    await tester.enterText(cle('a_dire_champ'), '- Gabriel : plus de voix\n• ! ne pas lâcher son partenaire');
    await tester.pumpAndSettle();
    await tester.ensureVisible(cle('a_dire_envoyer'));
    await tester.pumpAndSettle();
    await tester.tap(cle('a_dire_envoyer'));
    await laisserEnregistrer(tester);
    final s = n.agenda.seances.firstWhere((x) => x.date == '2026-11-21');
    expect(s.aDire, ['Gabriel : plus de voix', '! ne pas lâcher son partenaire']);
    // Au propre : sans puce, le prénom à part, chacune son icône.
    expect(find.textContaining('Plus de voix', findRichText: true), findsOneWidget);
    expect(find.textContaining('Gabriel · ', findRichText: true), findsOneWidget);
    expect(find.descendant(of: cle('a_dire_dit_0'), matching: find.byIcon(Icons.person_rounded)), findsOneWidget);
    expect(find.descendant(of: cle('a_dire_dit_1'), matching: find.byIcon(Icons.priority_high_rounded)), findsOneWidget);
    // C'est dit : cochée.
    await tester.tap(cle('a_dire_dit_0'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: cle('a_dire_dit_0'), matching: find.byIcon(Icons.check_circle_rounded)), findsOneWidget);
    // Un appui long : on la retire.
    await tester.ensureVisible(cle('a_dire_1'));
    await tester.pumpAndSettle();
    await tester.longPress(cle('a_dire_1'));
    await tester.pumpAndSettle();
    await tester.tap(cle('a_dire_supprimer'));
    await laisserEnregistrer(tester);
    expect(n.agenda.seances.firstWhere((x) => x.date == '2026-11-21').aDire, ['Gabriel : plus de voix']);
  });

  testWidgets('ouvertes avant l\'onglet Exercices, les notes prennent quand même le vrai son', (tester) async {
    await preparer(tester);
    var fabrique = 0;
    ContexteExercicesDestiny.courant = null;
    ContexteExercicesDestiny.fabrique = (c) {
      fabrique++;
      return ContexteExercicesDestiny(audio: AudioService(), reglages: ReglagesExercicesDestinyStore(), carnet: c);
    };
    addTearDown(() => ContexteExercicesDestiny.fabrique = null);
    await ouvrir(tester, NotesScreen(notes: n));
    await laisserEnregistrer(tester);
    expect(fabrique, greaterThan(0));
  });

}
