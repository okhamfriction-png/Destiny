import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:destiny/application/maximes.dart';
import 'package:destiny/application/services/audio_service.dart';
import 'package:destiny/application/services/export_pdf.dart';
import 'package:destiny/application/state/music_controller.dart';
import 'package:destiny/application/state/reglages_destiny.dart';
import 'package:destiny/application/state/troupe_store.dart';
import 'package:destiny/application/state/visual_settings.dart';
import 'package:destiny/domain/entities/danger.dart';
import 'package:destiny/domain/entities/dilemma.dart';
import 'package:destiny/domain/entities/location.dart';
import 'package:destiny/domain/grammaire/distribution.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/domain/repositories/catalog_store.dart';
import 'package:destiny/domain/troupe/session.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:destiny/presentation/destiny/composants.dart';
import 'package:destiny/presentation/exercices/destiny/exercices_destiny_section.dart';
import 'package:destiny/presentation/troupe/composants_troupe.dart';
import 'package:destiny/presentation/troupe/historique_screen.dart';
import 'package:destiny/presentation/troupe/echauffement_screen.dart';
import 'package:destiny/presentation/troupe/regie_screen.dart';
import 'package:destiny/presentation/troupe/troupe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/grammaire_partagee.dart';

class CatalogueDeTest implements CatalogStore {
  CatalogueDeTest(this.dangers, this.lieux);
  final List<Danger> dangers;
  final List<Location> lieux;
  @override
  Future<List<Danger>> getDangers() async => dangers;
  @override
  Future<List<Location>> getLocations() async => lieux;
  @override
  Future<List<Dilemma>> getDilemmas() async => const [];
  @override
  Future<RapportSynchroCatalogue?> dernierRapport() async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

late Grammaire g;
late TextesDestiny t;
late CatalogueDeTest catalogue;

SessionTroupe _sessionComplete() => SessionTroupe(
      id: '1',
      date: DateTime(2026, 11, 2),
      personnages: [
        PersonnageTroupe(joueur: 'Léa', archetypeId: 'alarmiste', animalId: 'rat', fixeBesoin: 'oser parler'),
        PersonnageTroupe(joueur: 'Tom', archetypeId: 'leader', animalId: 'lion', choixFinal: ChoixFinal.besoin),
      ],
      lieuNom: 'Aquarium',
      groupe: 'une famille',
      dangerNom: 'Un incendie',
      paliers: g.dangerNomme('Un incendie')!.textes,
      objets: ['une clé', 'une lampe', 'une photo'],
      mystere: 'Qui a fermé la vanne ?',
      destinys: [const EvenementDestiny(numero: 1, secondes: 600, manuel: true)],
      notes: [const NoteRegie(secondes: 1390, texte: 'La sœur nomme le besoin du frère')],
      ceQuiAMarche: ['Le silence de l\'acte 3'],
      acteAtteint: 2,
    );

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    final d = donneesDeTest();
    catalogue = CatalogueDeTest(await d.loadDangers(), await d.loadLocations());
  });

  group('Session', () {
    test('se relit à l\'identique depuis le JSON', () {
      final s = _sessionComplete();
      final relu = SessionTroupe.depuisJson(jsonDecode(jsonEncode(s.versJson())) as Map<String, dynamic>);
      expect(jsonEncode(relu.versJson()), jsonEncode(s.versJson()));
      expect(relu.notes.single.horodatage, '23:10');
      expect(relu.personnages.last.choixFinal, ChoixFinal.besoin);
    });

    test('le store garde l\'historique et la session en cours', () async {
      SharedPreferences.setMockInitialValues({});
      final store = TroupeStore();
      await store.charger();
      final s = await store.nouvelle();
      expect(store.enCours?.id, s.id);
      s.etape = EtapeSession.terminee;
      await store.enregistrer(s);
      expect(store.enCours, isNull);
      final relu = TroupeStore();
      await relu.charger();
      expect(relu.sessions.single.etape, EtapeSession.terminee);
    });

    test('une sauvegarde illisible n\'est jamais écrasée', () async {
      SharedPreferences.setMockInitialValues({'troupe_sessions_v1': 'pas du json'});
      final store = TroupeStore();
      await store.charger();
      await store.nouvelle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('troupe_sessions_v1'), 'pas du json');
    });

    test('les réglages Destiny se gardent', () async {
      SharedPreferences.setMockInitialValues({'son_destiny': 'thunder'});
      final r = ReglagesDestiny();
      await r.charger();
      // L'ancien choix du son Destiny est oublié : c'est toujours le Storm.
      expect(r.versJson(), isNot(contains('son_destiny')));
      expect(r.chronos.map((c) => c.dureeMinutes), [12, 27, 33]);
      await r.changer(declenchement: Declenchement.manuel, musiqueFin: 'aucune');
      await r.changerMusiqueActe(2, 'music/atm_cave.m4a');
      final relu = ReglagesDestiny();
      await relu.charger();
      expect(relu.declenchement, Declenchement.manuel);
      expect(relu.musiqueFin, 'aucune');
      expect(relu.musiquesActes, [ChoixMusique.commencement, 'music/atm_cave.m4a', ChoixMusique.lieu, 'aucune']);
      expect(relu.regieSon, isTrue);
    });

    test('les musiques d\'avant la 2.0.3 deviennent celles des actes 1, 3 et 4', () async {
      SharedPreferences.setMockInitialValues({
        'reglages_destiny_v1': jsonEncode({
          'musique_debut': 'music/a.m4a',
          'ambiance_acte2': 'music/b.m4a',
          'musique_fin': 'music/c.m4a',
        }),
      });
      final r = ReglagesDestiny();
      await r.charger();
      expect(r.musiquesActes, ['music/a.m4a', ChoixMusique.aucune, 'music/b.m4a', 'music/c.m4a']);
      // Une version plus ancienne relit toujours ses clés.
      expect(r.versJson()['musique_fin'], 'music/c.m4a');
      expect(r.versJson()['ambiance_acte2'], 'music/b.m4a');
    });
  });

  test('la fiche PDF d\'un spectacle', () async {
    Future<ByteData> f(String n) async =>
        ByteData.sublistView(Uint8List.fromList(await File('assets/fonts/$n').readAsBytes()));
    final octets = await fichePdfSession(
      s: _sessionComplete(),
      g: g,
      t: t,
      polices: PolicesPdf(
        titre: await f('Cinzel-Bold.ttf'),
        texte: await f('Montserrat-Regular.ttf'),
        texteGras: await f('Montserrat-Bold.ttf'),
        italique: await f('Montserrat-Italic.ttf'),
      ),
    );
    expect(String.fromCharCodes(octets.take(4)), '%PDF');
    expect(octets.length, greaterThan(2000));
  });

  testWidgets('l\'accueil reprend la partie en cours, spectacle ou répétition, quelle que soit l\'étape', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TroupeStore();
    await tester.runAsync(store.charger);
    for (final type in TypeSession.values) {
      final s = (await tester.runAsync(store.nouvelle))!
        ..type = type
        ..etape = EtapeSession.regie;
      await tester.runAsync(() => store.enregistrer(s));
      final ctx = ContexteTroupe(
        store: store,
        reglages: ReglagesDestiny(),
        catalogue: catalogue,
        audio: AudioService()..setMuted(true),
        musique: MusicController(),
        visuels: VisualSettings(),
      );
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        theme: themeDestiny(g, sombre: true),
        builder: (context, child) => DestinyDonnees(grammaire: g, textes: t, child: child!),
        home: Scaffold(
          body: TroupeScreen(contexte: ctx, versExercices: () {}),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text(t.t('troupe.reprendre_type.${type.name}')), findsOneWidget, reason: type.name);
      expect(find.text(t.t('troupe.reprendre', {'etape': t.t('troupe.etapes.regie')})), findsNothing);
    }
  });

  testWidgets('l\'accueil : préparer un spectacle, puis trois grosses icônes sans texte (Duo, exercices, historique)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var versExercices = 0;
    final ctx = ContexteTroupe(
      store: TroupeStore(),
      reglages: ReglagesDestiny(),
      catalogue: catalogue,
      audio: AudioService()..setMuted(true),
      musique: MusicController(),
      visuels: VisualSettings(),
    );
    final maximes = BanqueMaximes.depuisJson(jsonDecode(File('assets/data/maximes.json').readAsStringSync()));
    await tester.pumpWidget(MaterialApp(
      theme: themeDestiny(g, sombre: true),
      builder: (context, child) => DestinyDonnees(grammaire: g, textes: t, child: child!),
      home: Scaffold(
          body: TroupeScreen(
              contexte: ctx, versExercices: () => versExercices++, tirage: 0, maximes: maximes, hasardMaximes: Random(7))),
    ));
    await tester.pumpAndSettle();
    expect(find.text(t.t('troupe.preparer')), findsOneWidget);
    // La maxime du jour : une phrase d'un grand auteur, signée. Plus de
    // règle d'or sur l'accueil.
    expect(tester.widget<Text>(find.byKey(const ValueKey('maxime_texte'))).data, '« ${maximes.autres.first.texte} »');
    expect(maximes.autres.first.texte, startsWith('Le monde entier est un théâtre'));
    expect(tester.widget<Text>(find.byKey(const ValueKey('maxime_auteur'))).data,
        '— William Shakespeare, Comme il vous plaira');
    expect(find.text(t.t('troupe.maxime_du_jour').toUpperCase()), findsOneWidget);
    expect(find.text(g.reglesDOr.first.titre), findsNothing);
    // La flèche en tire une autre, à chaque fois différente de la précédente.
    final vues = <String>{};
    var avant = tester.widget<Text>(find.byKey(const ValueKey('maxime_texte'))).data!;
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byKey(const ValueKey('maxime_autre')));
      await tester.pumpAndSettle();
      final apres = tester.widget<Text>(find.byKey(const ValueKey('maxime_texte'))).data!;
      expect(apres, isNot(avant));
      vues.add(tester.widget<Text>(find.byKey(const ValueKey('maxime_auteur'))).data!);
      avant = apres;
    }
    // Une fois sur deux, La Rochefoucauld.
    expect(vues, contains('— La Rochefoucauld, Maximes'));
    expect(vues.length, greaterThan(1));
    // On la touche pour la lire en entier.
    await tester.tap(find.byKey(const ValueKey('maxime_lire')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('maxime_entiere'))).data, avant);
    Navigator.of(tester.element(find.byKey(const ValueKey('maxime_entiere')))).pop();
    await tester.pumpAndSettle();
    // Plus de « Jouer une histoire », de bibliothèque, de minuteur, de rôles
    // ni de banques (rôles et banques sont dans les réglages).
    for (final x in ['Jouer une histoire', 'Explorer la bibliothèque', 'Minuteur', 'Rôles', 'Banques']) {
      expect(find.text(x), findsNothing, reason: x);
    }
    for (final k in ['entree_minuteur', 'entree_roles', 'entree_banques']) {
      expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
    }
    // Les trois icônes, sans texte, sous « Préparer un spectacle » : le Duo à
    // gauche, l'historique à droite.
    final duo = tester.getCenter(find.byKey(const ValueKey('accueil_duo')));
    final exos = tester.getCenter(find.byKey(const ValueKey('accueil_exercices')));
    final histo = tester.getCenter(find.byKey(const ValueKey('accueil_historique')));
    expect(duo.dx, lessThan(exos.dx));
    expect(exos.dx, lessThan(histo.dx));
    expect(duo.dy, greaterThan(tester.getCenter(find.text(t.t('troupe.preparer'))).dy));
    expect(find.text(t.t('troupe.entrees.historique')), findsNothing);
    expect(find.text(t.t('troupe.entrees.exercice')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('accueil_exercices')));
    expect(versExercices, 1);
    await tester.tap(find.byKey(const ValueKey('accueil_historique')));
    await tester.pumpAndSettle();
    expect(find.byType(HistoriqueScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('accueil_duo')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(PreparationExerciceDestinyScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un spectacle de bout en bout', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = TroupeStore();
    final reglages = ReglagesDestiny();
    final audio = AudioService()..setMuted(true);
    final ctx = ContexteTroupe(
      store: store,
      reglages: reglages,
      catalogue: catalogue,
      audio: audio,
      musique: MusicController(),
      visuels: VisualSettings(),
    );
    await tester.pumpWidget(MaterialApp(
      theme: themeDestiny(g, sombre: true),
      builder: (context, child) => DestinyDonnees(grammaire: g, textes: t, child: child!),
      home: Scaffold(
        body: TroupeScreen(contexte: ctx, versExercices: () {}),
      ),
    ));
    await tester.pumpAndSettle();

    // Préparer : un tirage équilibré à 4, puis chacun choisit son animal.
    await tester.tap(find.text(t.t('troupe.preparer')));
    await tester.pumpAndSettle();
    final s = store.enCours!;
    expect(s.personnages, hasLength(4));
    expect(validerDistribution(g, [for (final p in s.personnages) p.archetypeId]).valide, isTrue);
    expect(find.text(t.t('distribution.ok')), findsOneWidget);
    for (final p in s.personnages) {
      await tester.tap(find.text(g.animauxDe(p.archetypeId).first.nom).first);
      await tester.pump();
    }
    await tester.tap(find.text(t.t('preparer.vers_echauffement')));
    await tester.pumpAndSettle();

    // Le jeu (chaque archétype en petit rectangle, les paliers du danger).
    // Plus de mise en place dans le fil.
    expect(find.text(t.t('echauffement.titre')), findsWidgets);
    expect(find.byType(RectangleArchetype), findsNWidgets(4));
    expect(find.byType(FrisePaliers), findsOneWidget);
    expect(find.text(t.t('troupe.fil.miseEnPlace')), findsNothing);
    // Au début, un lieu seulement : le danger tombe au DESTINY n°1.
    expect(s.dangerNom, isEmpty);
    expect(s.paliers, isEmpty);
    expect(find.byKey(const ValueKey('danger_au_destiny')), findsOneWidget);

    // « Régie » : la table de régie s'ouvre directement, par-dessus le jeu,
    // avec le chrono et DESTINY ; DESTINY fait monter le danger d'un niveau.
    await tester.tap(find.text(t.t('troupe.fil.regie')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TabletteSon), findsOneWidget);
    expect(find.byType(RegieScreen), findsNothing);
    final destiny = find.descendant(
        of: find.ancestor(of: find.byType(TabletteSon), matching: find.byType(Material)).first,
        matching: find.byKey(const ValueKey('pilote_destiny')));
    // DESTINY : l'éclair, la lumière bleue, puis une seule annonce. Aucune
    // fenêtre, aucune question, aucun bouton : elle se ferme seule et l'acte
    // suivant repart.
    Future<void> destinyPuisAnnonce(Duration duree, void Function() pendant) async {
      await tester.tap(destiny);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      expect(find.byKey(const ValueKey('annonce_destiny')), findsOneWidget);
      expect(
          find.descendant(of: find.byKey(const ValueKey('rituel_destiny')), matching: find.byType(ButtonStyleButton)),
          findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      pendant();
      await tester.pump(duree);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing, reason: 'l\'annonce se ferme seule');
    }

    String phrase() => tester.widget<Text>(find.byKey(const ValueKey('annonce_phrase'))).data!;

    // DESTINY n°1 : le danger, tiré au hasard, et rien d'autre (10 s).
    await destinyPuisAnnonce(const Duration(seconds: 10), () {
      expect(s.dangerNom, isNotEmpty);
      expect(s.paliers, hasLength(3));
      expect(phrase(), s.dangerNom);
    });
    expect(s.acteAtteint, 2);
    expect(s.destinys.single.manuel, isTrue);

    // DESTINY n°2 : « Il envahit » (5 s).
    await destinyPuisAnnonce(const Duration(seconds: 5), () => expect(phrase(), PalierId.envahit.nom));
    expect(s.acteAtteint, 3);

    // DESTINY n°3 : le Storm, et vers 12 s, pendant le rire, « Il tue » et
    // le chiffre des survivants (1 à 3) avec sa phrase, 5 s.
    await tester.tap(destiny);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    expect(find.byKey(const ValueKey('annonce_destiny')), findsNothing);
    expect(find.byKey(const ValueKey('annonce_survivants')), findsNothing);
    expect(
        find.descendant(of: find.byKey(const ValueKey('rituel_destiny')), matching: find.byType(ButtonStyleButton)),
        findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 600));
    final n = int.parse(s.survivants);
    expect(n, inInclusiveRange(1, 3));
    expect(n, lessThan(s.personnages.length));
    expect(find.byKey(const ValueKey('annonce_chiffre')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('annonce_survivants'))).data, '$n');
    expect(phrase(), t.t('annonce.survivants_$n'));
    expect(find.text(PalierId.tue.nom.toUpperCase()), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing, reason: 'l\'annonce se ferme seule');
    expect(s.acteAtteint, 4);
    await tester.tap(find.byKey(const ValueKey('fermer_regie_son')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Plus de groupe, de mystère, de moments forts ni de « Pour la régie ».
    expect(find.text(t.t('regie.noter')), findsNothing);
    expect(find.text(t.t('regie.mystere').toUpperCase()), findsNothing);
    expect(find.text(t.t('regie.rappel').toUpperCase()), findsNothing);
    expect(find.text(t.t('mise_en_place.groupe').toUpperCase()), findsNothing);

    // « Terminer », en bas du jeu : plus de débrief, retour à l'accueil.
    final terminer = find.byKey(const ValueKey('terminer_spectacle'));
    await tester.ensureVisible(terminer);
    await tester.pumpAndSettle();
    await tester.tap(terminer);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.t('troupe.oui')));
    await tester.pumpAndSettle();
    expect(find.text(t.t('debrief.intro')), findsNothing);
    expect(find.byType(TroupeScreen), findsOneWidget);
    expect(find.byType(EchauffementScreen), findsNothing);
    expect(s.etape, EtapeSession.terminee);
  });
}
