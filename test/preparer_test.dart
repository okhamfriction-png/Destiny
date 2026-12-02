import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:destiny/application/services/audio_service.dart';
import 'package:destiny/application/son/conduite_son.dart';
import 'package:destiny/application/son/pack_audio.dart';
import 'package:destiny/application/son/regie_son.dart';
import 'package:destiny/application/son/reglages_regie_son.dart';
import 'package:destiny/domain/son/manifeste_audio.dart';
import 'package:destiny/domain/son/resolution_son.dart';
import 'package:destiny/application/state/music_controller.dart';
import 'package:destiny/application/state/reglages_destiny.dart';
import 'package:destiny/application/state/troupe_store.dart';
import 'package:destiny/application/state/visual_settings.dart';
import 'package:destiny/domain/grammaire/distribution.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/domain/troupe/session.dart';
import 'package:destiny/presentation/bibliotheque/archetypes_screen.dart';
import 'package:destiny/presentation/bibliotheque/dangers_lieux_screen.dart';
import 'package:destiny/presentation/destiny/cartes.dart';
import 'package:destiny/presentation/destiny/composants.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:destiny/presentation/troupe/composants_troupe.dart';
import 'package:destiny/presentation/troupe/preparer_screen.dart';
import 'package:destiny/presentation/troupe/troupe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/textes_utilises.dart';
import 'regie_son_test.dart' show LecteurFactice, fichiersDuManifeste;
import 'troupe_test.dart' show CatalogueDeTest;

late Grammaire g;
late TextesDestiny t;
late CatalogueDeTest catalogue;

Future<(TroupeStore, SessionTroupe)> _preparer(WidgetTester tester,
    {bool sombre = true, double echelle = 1, double hauteur = 3000, RegieSon? regieSon}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = Size(390, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = TroupeStore();
  final s = (await tester.runAsync(store.nouvelle))!;
  final ctx = ContexteTroupe(
    store: store,
    reglages: ReglagesDestiny(),
    catalogue: catalogue,
    audio: AudioService()..setMuted(true),
    musique: MusicController(),
    visuels: VisualSettings(),
    regieSon: regieSon,
  );
  await tester.pumpWidget(MaterialApp(
    theme: themeDestiny(g, sombre: sombre),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelle)),
      child: DestinyDonnees(grammaire: g, textes: t, child: child!),
    ),
    home: PreparerScreen(contexte: ctx, session: s),
  ));
  await tester.pumpAndSettle();
  return (store, s);
}

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    final d = donneesDeTest();
    catalogue = CatalogueDeTest(await d.loadDangers(), await d.loadLocations());
  });

  testWidgets('la musique d\'entrée : le nouveau fichier, avant le choix du lieu, coupée en fondu par « Tirer »',
      (tester) async {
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
    await _preparer(tester, regieSon: regieSon);
    final entree = find.byKey(const ValueKey('bouton_entree'));
    expect(entree, findsOneWidget);
    await tester.tap(entree);
    await tester.pump();
    expect(journal, ['musique:jouer:Bruitages/00 - Musique Destiny.mp3']);
    expect(find.text(t.t('entree.couper')), findsOneWidget);
    // « Tirer » : on passe au choix du lieu, elle sort en fondu.
    await tester.tap(find.text(t.t('preparer.tirer')));
    await tester.pump();
    await tester.pump();
    expect(journal.last, 'musique:arreter');
    expect(regieSon.conduite.entreeEnCours, isFalse);
    expect(find.text(t.t('entree.bouton')), findsOneWidget);
  });

  testWidgets('à l\'arrivée : une répétition, tout est déjà tiré, sans prénoms', (tester) async {
    final (_, s) = await _preparer(tester);
    expect(s.type, TypeSession.repetition);
    expect(find.byType(TextField), findsNothing, reason: 'plus de prénoms en spectacle ni en répétition');
    expect(s.lieuNom, isNotEmpty);
    // Au début, un lieu seulement : le danger tombe au DESTINY n°1.
    expect(s.dangerNom, isEmpty);
    expect(s.paliers, isEmpty);
    expect(find.byKey(const ValueKey('danger_au_destiny')), findsOneWidget);
    expect(s.personnages, hasLength(4));
    expect(validerDistribution(g, [for (final p in s.personnages) p.archetypeId]).valide, isTrue);
    expect(find.text(s.lieuNom), findsOneWidget);
    for (final p in s.personnages) {
      expect(find.text(g.archetype(p.archetypeId)!.nom), findsOneWidget);
      for (final a in g.animauxDe(p.archetypeId)) {
        expect(find.text(a.nom), findsWidgets);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('on passe à l\'échauffement sans choisir d\'animal', (tester) async {
    final (_, s) = await _preparer(tester);
    expect(s.personnages.every((p) => p.animalId.isEmpty), isTrue);
    final bouton = find.widgetWithText(FilledButton, t.t('preparer.vers_echauffement'));
    expect(tester.widget<FilledButton>(bouton).onPressed, isNotNull);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(s.etape, EtapeSession.echauffement);
    // Plus de grandes cartes : chaque archétype en petit rectangle, sans
    // animal tant qu'il n'est pas choisi.
    expect(find.byType(CarteArchetype), findsNothing);
    expect(find.byType(RectangleArchetype), findsNWidgets(4));
    expect(find.byType(MedaillonAnimal), findsNothing);
  });

  testWidgets('choisir un animal est facultatif, et se défait', (tester) async {
    final (_, s) = await _preparer(tester);
    final p = s.personnages.first;
    final animal = g.animauxDe(p.archetypeId).last;
    await tester.tap(find.text(animal.nom).first);
    await tester.pump();
    expect(p.animalId, animal.id);
    await tester.tap(find.text(animal.nom).first);
    await tester.pump();
    expect(p.animalId, isEmpty);
  });

  testWidgets('l\'exemple de vouloir apparaît sous les animaux quand on en choisit un, change avec lui, part avec lui',
      (tester) async {
    final (_, s) = await _preparer(tester);
    final p = s.personnages.first;
    final [premier, second, ...] = g.animauxDe(p.archetypeId);
    String ligne(Animal a) => '« ${a.exempleVouloir} »';
    expect(find.byType(ExempleVouloir), findsNothing, reason: 'aucun animal choisi');
    await tester.tap(find.text(premier.nom).first);
    await tester.pump();
    expect(find.byType(ExempleVouloir), findsOneWidget);
    final texte = tester.widget<Text>(find.byKey(const ValueKey('exemple_vouloir'))).textSpan!.toPlainText();
    expect(texte, '${t.t('trouver_vouloir.exemple')} ${ligne(premier)}');
    // En italique, couleur du texte secondaire, sans troncature.
    final rich = tester.widget<Text>(find.byKey(const ValueKey('exemple_vouloir')));
    expect(rich.style!.fontStyle, FontStyle.italic);
    expect(rich.maxLines, isNull);
    // On change d'animal : la ligne change.
    await tester.tap(find.text(second.nom).first);
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const ValueKey('exemple_vouloir'))).textSpan!.toPlainText(),
        endsWith(ligne(second)));
    // On le désélectionne : elle disparaît.
    await tester.tap(find.text(second.nom).first);
    await tester.pump();
    expect(find.byType(ExempleVouloir), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en mode kids, c\'est l\'exemple des enfants qui s\'affiche, jamais l\'exemple adulte', (tester) async {
    final (_, s) = await _preparer(tester);
    s.kids = true;
    final p = s.personnages.first;
    final animal = g.animauxDe(p.archetypeId).first;
    await tester.tap(find.text(animal.nom).first);
    await tester.pump();
    final texte = tester.widget<Text>(find.byKey(const ValueKey('exemple_vouloir'))).textSpan!.toPlainText();
    expect(texte, endsWith('« ${animal.exempleVouloirKids} »'));
    expect(texte, isNot(contains(animal.exempleVouloir)));
    expect(find.textContaining(animal.exempleVouloir, findRichText: true), findsNothing);
    // Sans exemple pour les enfants : rien, plutôt que l'exemple adulte.
    final sansKids = animal.avecExemples(kids: '');
    expect(sansKids.exempleVouloirPour(kids: true), isEmpty);
    expect(sansKids.exempleVouloirPour(kids: false), animal.exempleVouloir);
  });

  testWidgets('« Tirer » et « un autre lieu » changent le tirage', (tester) async {
    final (_, s) = await _preparer(tester);
    final lieu = s.lieuId;
    await tester.tap(find.byTooltip(t.t('preparer.autre_lieu')));
    await tester.pump();
    expect(s.lieuId, isNot(lieu));
    expect(find.byTooltip(t.t('preparer.autre_danger')), findsNothing);
    final avant = s.lieuId;
    await tester.tap(find.text(t.t('preparer.tirer')));
    await tester.pumpAndSettle();
    expect(s.lieuId, isNot(avant));
    expect(s.dangerId, isEmpty);
    expect(validerDistribution(g, [for (final p in s.personnages) p.archetypeId]).valide, isTrue);
  });

  testWidgets('un bouton info à chaque niveau : lieu, archétype, animal', (tester) async {
    final (_, s) = await _preparer(tester);
    Future<void> info(String nom, Type fiche) async {
      await tester.tap(find.byTooltip(t.t('preparer.info_de', {'nom': nom})).first);
      await tester.pumpAndSettle();
      expect(find.byType(fiche), findsOneWidget, reason: nom);
      await tester.tap(find.byKey(const ValueKey('fermer_fenetre')));
      await tester.pumpAndSettle();
    }

    await info(s.lieuNom, FicheLieu);
    final arch = g.archetype(s.personnages.first.archetypeId)!;
    await info(arch.nom, FicheArchetype);
    await info(g.animauxDe(arch.id).first.nom, FicheAnimal);
  });

  testWidgets('le théâtre se joue en adulte : plus d\'interrupteur kids', (tester) async {
    final (_, s) = await _preparer(tester);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(SigleKids), findsNothing);
    expect(s.kids, isFalse);
  });

  for (final sombre in [true, false]) {
    testWidgets('tient sur un téléphone, texte agrandi (${sombre ? 'sombre' : 'clair'})', (tester) async {
      await _preparer(tester, sombre: sombre, echelle: 1.6, hauteur: 844);
      expect(tester.takeException(), isNull);
    });
  }

  test('chaque texte de Préparer existe', () {
    expect(textesManquants(['lib/presentation/troupe/preparer_screen.dart']), isEmpty);
  });
}
