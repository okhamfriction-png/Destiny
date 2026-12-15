import 'dart:convert';
import 'dart:io';

import 'package:destiny/application/exercices/seance_exercice_destiny.dart';
import 'package:destiny/application/exercices/tour_des_lieux.dart';
import 'package:destiny/application/minuteur/minuteur_controller.dart';
import 'package:destiny/application/roles/banques_store.dart';
import 'package:destiny/application/roles/roles_controller.dart';
import 'package:destiny/application/services/audio_service.dart';
import 'package:destiny/application/state/music_controller.dart';
import 'package:destiny/application/state/reglages_destiny.dart';
import 'package:destiny/application/state/troupe_store.dart';
import 'package:destiny/application/state/visual_settings.dart';
import 'package:destiny/domain/entities/exercice.dart';
import 'package:destiny/domain/entities/location.dart';
import 'package:destiny/domain/exercices/exercices_destiny.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/domain/roles/roles.dart';
import 'package:destiny/domain/troupe/session.dart';
import 'package:destiny/presentation/banques/banques_screen.dart';
import 'package:destiny/presentation/banques/relations_screen.dart';
import 'package:destiny/presentation/banques/situations_screen.dart';
import 'package:destiny/presentation/bibliotheque/bibliotheque_screen.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/exercices/destiny/exercices_destiny_section.dart';
import 'package:destiny/presentation/exercices/exercices_screen.dart';
import 'package:destiny/presentation/exercices/fiche_exercice_screen.dart';
import 'package:destiny/presentation/roles/panneau_roles.dart';
import 'package:destiny/presentation/roles/roles_public.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:destiny/presentation/troupe/echauffement_screen.dart';
import 'package:destiny/presentation/troupe/preparer_screen.dart';
import 'package:destiny/presentation/troupe/troupe_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/grammaire_partagee.dart';
import 'troupe_test.dart' show CatalogueDeTest;

late Grammaire g;
late TextesDestiny t;
late CatalogueDeTest catalogue;

Finder _cle(String k) => find.byKey(ValueKey(k));

/// Un catalogue où l'on peut enregistrer un lieu.
class _CatalogueModifiable extends CatalogueDeTest {
  _CatalogueModifiable() : super(const [], []);

  @override
  Future<void> saveLocation(Location l) async => lieux.add(l);
}

Future<void> _ouvrir(WidgetTester tester, Widget page, {double echelle = 1, double hauteur = 5000}) async {
  tester.view.physicalSize = Size(390, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: themeDestiny(g, sombre: true),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(echelle)),
      child: DestinyDonnees(grammaire: g, textes: t, child: child!),
    ),
    home: page,
  ));
  await tester.pumpAndSettle();
}

Future<(ContexteTroupe, SessionTroupe)> _session(WidgetTester tester, {ReglagesDestiny? reglages}) async {
  final store = TroupeStore();
  final s = (await tester.runAsync(store.nouvelle))!;
  return (
    ContexteTroupe(
      store: store,
      reglages: reglages ?? ReglagesDestiny(),
      catalogue: catalogue,
      audio: AudioService()..setMuted(true),
      musique: MusicController(),
      visuels: VisualSettings(),
    ),
    s,
  );
}

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    final d = donneesDeTest();
    catalogue = CatalogueDeTest(await d.loadDangers(), await d.loadLocations());
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    chargerBanquesDeTest();
    HistoriqueRoles.instance.effacer();
    TourDesLieux.instance = TourDesLieux();
  });

  testWidgets('une répétition : lieu, 4 prénoms, 4 rôles et 2 relations avant l\'acte 1, figés ensuite', (tester) async {
    final (ctx, s) = await _session(tester);
    expect(s.type, TypeSession.repetition);
    await _ouvrir(tester, PreparerScreen(contexte: ctx, session: s));
    final lieu = (await catalogue.getLocations()).firstWhere((l) => l.id == s.lieuId);
    expect(s.roles.lieu, s.lieuNom);
    expect({for (final r in s.roles.roles) r.prenom}, hasLength(4));
    expect({for (final r in s.roles.roles) r.role}, hasLength(4));
    expect(lieu.roles, containsAll([for (final r in s.roles.roles) r.role]));
    expect(s.roles.duos, hasLength(2));
    expect(s.roles.duos.every((d) => d.relation != null), isTrue);
    expect(_cle('duo_0'), findsOneWidget);
    expect(_cle('duo_1'), findsOneWidget);
    // Par défaut, pas de situation au long form.
    expect(_cle('situation_0'), findsNothing);
    // Un élément se relance seul, et c'est gardé dans la session.
    final avant = s.roles;
    await tester.tap(_cle('relancer_lien_1'));
    await tester.pump();
    expect(s.roles.duos[0].relation!.id, avant.duos[0].relation!.id);
    expect(s.roles.duos[1].relation!.id, isNot(avant.duos[1].relation!.id));

    // Le jeu : les cartes en grand, puis le cadenas.
    await _ouvrir(tester, EchauffementScreen(key: UniqueKey(), contexte: ctx, session: s));
    expect(_cle('jeu_roles'), findsOneWidget);
    expect(_cle('annonce_0'), findsOneWidget);
    expect(_cle('annonce_1'), findsOneWidget);
    expect(find.textContaining('${s.roles.roles[0].prenom}, '), findsWidgets);
    expect(_cle('roles_cadenas'), findsNothing);
    expect(_cle('jeu_changer_roles'), findsOneWidget);
    await tester.tap(_cle('echauffement_basculer'));
    await tester.pump();
    expect(s.rolesFiges, isTrue);
    expect(_cle('roles_cadenas'), findsOneWidget);
    expect(_cle('jeu_changer_roles'), findsNothing);
    final fige = s.roles;
    await tester.tap(_cle('echauffement_basculer'));
    await tester.pump(const Duration(seconds: 1));
    expect(s.roles, same(fige));
    expect(tester.takeException(), isNull);
  });

  testWidgets('avec « Situation de départ », chaque duo a la situation de sa paire', (tester) async {
    final reglages = ReglagesDestiny();
    expect(reglages.situationDepart, isFalse);
    await reglages.changer(situationDepart: true);
    final (ctx, s) = await _session(tester, reglages: reglages);
    await _ouvrir(tester, PreparerScreen(contexte: ctx, session: s));
    final b = BanquesStore.instance.banque;
    for (var k = 0; k < 2; k++) {
      final texte = b.situation(s.lieuNom, s.roles.roles[2 * k].role, s.roles.roles[2 * k + 1].role);
      expect(texte, isNotEmpty);
      expect(s.roles.duos[k].situation, texte);
      expect(find.textContaining(texte), findsOneWidget);
    }
  });

  testWidgets('un spectacle : par défaut le public donne les rôles, duo par duo', (tester) async {
    final (ctx, s) = await _session(tester);
    expect(ctx.reglages.rolesParPublic, isTrue);
    await _ouvrir(tester, PreparerScreen(contexte: ctx, session: s));
    await tester.tap(find.text(t.t('troupe.types.spectacle')));
    await tester.pumpAndSettle();
    expect(_cle('preparer_roles'), findsNothing);
    expect(s.roles.parPublic, isTrue);
    expect(s.roles.roles.every((r) => r.prenom.isEmpty), isTrue);
    await tester.tap(_cle('roles_public_ouvrir'));
    await tester.pumpAndSettle();
    expect(find.byType(RolesPublicScreen), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(8));

    await tester.enterText(_cle('public_prenom_0'), 'Julie');
    await tester.tap(_cle('public_choix_0'));
    await tester.pump();
    await tester.enterText(_cle('public_prenom_1'), 'Kevin');
    await tester.tap(_cle('public_choix_1'));
    await tester.pump();
    final lieu = (await catalogue.getLocations()).firstWhere((l) => l.id == s.lieuId);
    expect([for (final r in s.roles.roles.take(2)) r.role], lieu.roles.take(2));
    expect(s.roles.roles[0].feminin, isTrue, reason: 'Julie');
    // La question, en gros, avec ce qu'on sait déjà.
    final question = tester.widget<Text>(_cle('public_question')).data!;
    expect(question, allOf(contains('Julie'), contains('Kevin'), contains('famille ou amis')));
    expect(_cle('public_idee'), findsNothing);
    await tester.tap(_cle('public_famille'));
    await tester.pump();
    expect(s.roles.duos[0].type, TypeRelation.famille);
    // L'appli souffle une relation précise, sans la garder.
    expect(_cle('public_idee'), findsOneWidget);
    expect(s.roles.duos[0].relation, isNull);

    await tester.tap(_cle('public_suivant'));
    await tester.pumpAndSettle();
    // Les rôles du premier duo ne se redonnent pas.
    expect(tester.widget<ChoiceChip>(_cle('public_choix_0')).onSelected, isNull);
    await tester.tap(_cle('public_choix_2'));
    await tester.pump();
    await tester.tap(_cle('public_choix_3'));
    await tester.pump();
    await tester.tap(_cle('public_amis'));
    await tester.pump();
    await tester.tap(_cle('public_suivant'));
    await tester.pumpAndSettle();
    expect(find.byType(RolesPublicScreen), findsNothing);
    expect({for (final r in s.roles.roles) r.role}, hasLength(4));
    expect(find.textContaining('Julie et Kevin sont de la même famille.'), findsOneWidget);
    // De retour en répétition, l'appli tire tout.
    await tester.tap(find.text(t.t('troupe.types.repetition')));
    await tester.pumpAndSettle();
    expect(s.roles.parPublic, isFalse);
    expect(s.roles.duos.every((d) => d.relation != null), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('l\'exercice long form : les rôles avant l\'acte 1, figés au lancement', (tester) async {
    final carnet = CarnetExercices.depuisJson(
        jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>);
    await _ouvrir(
        tester,
        Scaffold(
          body: ExercicesScreen(
            audioService: AudioService()..setMuted(true),
            carnet: carnet,
            bibliotheque: ContexteBibliotheque(catalogue: catalogue, visuels: VisualSettings()),
          ),
        ));
    await tester.tap(_cle('onglet_favoris'));
    await tester.pumpAndSettle();
    await tester.tap(_cle('exercice_destiny_long_form'));
    await tester.pumpAndSettle();
    expect(_cle('exercice_roles'), findsOneWidget);
    final r = tester.widget<PanneauRoles>(_cle('exercice_roles')).controleur;
    expect(r.tirage.roles, hasLength(4));
    expect(r.tirage.duos, hasLength(2));
    expect(r.tirage.duos.every((d) => d.situation.isNotEmpty), isTrue);
    final lieu = (await catalogue.getLocations()).firstWhere((l) => l.name == r.lieu);
    expect(lieu.roles, containsAll([for (final x in r.tirage.roles) x.role]));
    await tester.tap(_cle('lancer_exercice_destiny'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(r.verrouille, isTrue);
    expect(_cle('roles_exercice'), findsOneWidget);
    // Un autre lieu : on annonce les nouveaux rôles avant de repartir.
    final avant = r.lieu;
    await tester.tap(_cle('nouveau_lieu_exercice'));
    await tester.pump();
    await tester.pump();
    expect(r.verrouille, isFalse);
    expect(r.lieu, isNot(avant));
    expect(_cle('duo_1'), findsWidgets);
    await tester.tap(_cle('lancer_acte_1'));
    await tester.pump();
    expect(r.verrouille, isTrue);
    await tester.tap(_cle('fermer_exercice'));
    await tester.pumpAndSettle();
    expect(r.verrouille, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo et Trio : prénoms, rôles, relation et situation, F ou M d\'une touche', (tester) async {
    final carnet = CarnetExercices.depuisJson(
        jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>);
    await _ouvrir(
        tester,
        Scaffold(
          body: ExercicesScreen(
            audioService: AudioService()..setMuted(true),
            carnet: carnet,
            bibliotheque: ContexteBibliotheque(catalogue: catalogue, visuels: VisualSettings()),
          ),
        ));
    final lieux = await catalogue.getLocations();
    final b = BanquesStore.instance.banque;
    final passes = <String>[];
    void complet(RolesController r, int joueurs) {
      final x = r.tirage;
      expect(x.roles, hasLength(joueurs));
      expect({for (final y in x.roles) y.prenom}, hasLength(joueurs));
      expect(lieux.firstWhere((l) => l.name == r.lieu).roles, containsAll([for (final y in x.roles) y.role]));
      expect(x.duos, hasLength(1));
      expect(x.duos.single.relation, isNotNull);
      expect(x.duos.single.situation, b.situation(r.lieu, x.roles[0].role, x.roles[1].role));
      expect(x.duos.single.situation, isNotEmpty);
      expect(passes, isNot(contains(r.lieu)), reason: 'un lieu ne revient pas');
      passes.add(r.lieu);
    }

    await tester.tap(_cle('onglet_favoris'));
    await tester.pumpAndSettle();
    for (final (id, joueurs) in [('duo', 2), ('trio', 3)]) {
      await tester.tap(_cle('exercice_destiny_$id'));
      await tester.pumpAndSettle();
      final r = tester.widget<PanneauRoles>(_cle('exercice_roles')).controleur;
      complet(r, joueurs);
      // Dans un exercice : rien que les rôles et « Tout relancer » (ni
      // annonce en grand, ni règles de la relation).
      expect(_cle('roles_tout_relancer'), findsOneWidget);
      expect(_cle('roles_annonce'), findsNothing);
      expect(_cle('roles_regles'), findsNothing);
      // F ou M : dans les filtres du comédien.
      expect(_cle('genre_0'), findsNothing);
      await tester.tap(_cle('filtres_0'));
      await tester.pumpAndSettle();
      for (final (cle, feminin) in [('genre_f', true), ('genre_m', false)]) {
        await tester.tap(find.descendant(of: _cle('genre_0'), matching: find.text(t.t('roles.$cle'))));
        await tester.pump();
        expect(r.tirage.roles[0].feminin, feminin);
      }
      Navigator.of(tester.element(_cle('genre_0'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(_cle('lancer_exercice_destiny'));
      await tester.pumpAndSettle();
      // Pendant le jeu : tout est sous les yeux, figé.
      expect(r.verrouille, isTrue);
      expect(_cle('annonce_0'), findsOneWidget);
      expect(find.textContaining(r.tirage.duos.single.situation), findsOneWidget);
      expect(_cle('annonce_seul'), joueurs == 3 ? findsOneWidget : findsNothing);
      // « Nouveau lieu » : tout change, et on relance quand on est prêts.
      await tester.tap(_cle('nouveau_lieu_exercice'));
      await tester.pumpAndSettle();
      complet(r, joueurs);
      await tester.tap(_cle('lancer_acte_1'));
      await tester.pumpAndSettle();
      await tester.tap(_cle('fermer_exercice'));
      await tester.pumpAndSettle();
      // De retour à la préparation : un nouveau tirage attend déjà.
      expect(r.verrouille, isFalse);
      complet(r, joueurs);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('la fiche « Le long form test » : les deux duos et le chrono ; les règles dans la bulle d\'aide',
      (tester) async {
    final m = MinuteurController(periodique: false);
    await _ouvrir(
        tester, FicheExerciceScreen(exercice: g.exercice('long_form_test')!, catalogue: catalogue, minuteur: m),
        hauteur: 9000);
    expect(_cle('duo_0'), findsOneWidget);
    expect(_cle('duo_1'), findsOneWidget);
    expect(_cle('situation_0'), findsOneWidget);
    // Rien que le jeu : pas de règles ni d'appels sur la fiche.
    expect(_cle('aide_regles_relation'), findsNothing);
    expect(_cle('aide_appels'), findsNothing);
    // De haut en bas : les duos, puis le chrono.
    double y(String k) => tester.getTopLeft(_cle(k)).dy;
    expect([y('duo_0'), y('duo_1'), y('fiche_chrono')], [...[y('duo_0'), y('duo_1'), y('fiche_chrono')]]..sort());
    await tester.tap(_cle('chrono_demarrer'));
    await tester.pump();
    final r = m.roles!;
    expect(m.tourne, isTrue);
    expect(m.reglage.tours, 1);
    expect(r.verrouille, isTrue);
    expect(_cle('minuteur_tour_suivant'), findsNothing);
    final tirage = r.tirage;
    await tester.tap(_cle('chrono_zero'));
    await tester.pump();
    expect(r.verrouille, isFalse);
    expect(r.tirage, same(tirage), reason: 'remettre à zéro garde les rôles');
    // Les règles de la relation : dans la bulle d'aide.
    await tester.tap(_cle('aide_exercice'));
    await tester.pumpAndSettle();
    expect(_cle('aide_regles_relation'), findsOneWidget);
    for (final x in t.liste('roles.regles')) {
      expect(find.textContaining(x, findRichText: true), findsWidgets);
    }
    expect(_cle('aide_appels'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('les banques : un 9e rôle signale ses paires, on écrit la situation', (tester) async {
    final lieu = (await catalogue.getLocations()).first;
    await _ouvrir(tester, LieuSituationsScreen(lieu: lieu, catalogue: _CatalogueModifiable()), hauteur: 8000);
    expect(_cle('situations_manquent'), findsNothing);
    await tester.tap(_cle('role_ajouter'));
    await tester.pumpAndSettle();
    await tester.enterText(_cle('champ_texte'), 'zouave');
    await tester.tap(_cle('champ_valider'));
    await tester.pumpAndSettle();
    expect(_cle('situations_manquent'), findsOneWidget);
    expect(find.text(t.t('banques.situations_manquent', {'n': '8'}).toUpperCase()), findsOneWidget);
    await tester.tap(_cle('paire_${clePaire(lieu.roles.first, 'zouave')}'));
    await tester.pumpAndSettle();
    await tester.enterText(_cle('champ_texte'), 'Le zouave a perdu son chapeau.');
    await tester.tap(_cle('champ_valider'));
    await tester.pumpAndSettle();
    expect(BanquesStore.instance.banque.situation(lieu.name, 'zouave', lieu.roles.first), 'Le zouave a perdu son chapeau.');
    expect(tester.takeException(), isNull);
  });

  testWidgets('les exercices Destiny tiennent sur un téléphone, texte agrandi', (tester) async {
    final contexte = ContexteExercicesDestiny(
      audio: AudioService()..setMuted(true),
      reglages: ReglagesExercicesDestinyStore(),
      carnet: CarnetExercices.depuisJson(
          jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>),
      catalogue: catalogue,
    );
    for (final e in ExerciceDestiny.values) {
      await _ouvrir(
          tester, KeyedSubtree(key: UniqueKey(), child: PreparationExerciceDestinyScreen(contexte: contexte, exercice: e)),
          echelle: 1.6, hauteur: 844);
      expect(tester.takeException(), isNull, reason: '${e.name} préparation');
      await tester.tap(_cle('lancer_exercice_destiny'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '${e.name} en jeu');
      await tester.tap(_cle('nouveau_lieu_exercice'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '${e.name} nouveau lieu');
      await tester.tap(_cle('fermer_exercice'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('les nouveaux écrans tiennent sur un téléphone, texte agrandi', (tester) async {
    final l = g.lieux.firstWhere((l) => l.nom == 'Supermarché');
    final r = RolesController(
        banque: BanquesStore.instance.banque, nombre: 3, avecSituation: true, historique: HistoriqueRoles())
      ..definirLieu(l.nom, l.roles);
    final public = RolesController(banque: BanquesStore.instance.banque, nombre: 4, historique: HistoriqueRoles())
      ..remplacer(TirageRoles(
        lieu: l.nom,
        roles: List.filled(4, RoleTire.aucun),
        duos: const [DuoTire(), DuoTire()],
        parPublic: true,
      ));
    for (final page in <Widget>[
      RolesScreen(catalogue: catalogue),
      AnnonceRolesScreen(controleur: r),
      Scaffold(body: SingleChildScrollView(child: PanneauRoles(controleur: r))),
      RolesPublicScreen(controleur: public, rolesDuLieu: l.roles),
      BanquesScreen(catalogue: catalogue),
      const BanqueScreen(cle: 'banques.evenements_scene'),
      const RelationsScreen(type: TypeRelation.amis),
      RolesSituationsScreen(catalogue: catalogue),
      LieuSituationsScreen(lieu: (await catalogue.getLocations()).first, catalogue: catalogue),
      const HistoriqueRolesScreen(),
      FicheExerciceScreen(exercice: g.exercice('long_form_test')!, catalogue: catalogue),
    ]) {
      await _ouvrir(tester, KeyedSubtree(key: UniqueKey(), child: page), echelle: 1.6, hauteur: 12000);
      expect(tester.takeException(), isNull, reason: '${page.runtimeType}');
    }
  });
}
