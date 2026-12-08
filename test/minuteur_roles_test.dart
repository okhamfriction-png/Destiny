import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/minuteur/minuteur_controller.dart';
import 'package:destiny/application/roles/banques_store.dart';
import 'package:destiny/application/roles/roles_controller.dart';
import 'package:destiny/domain/entities/exercice.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/domain/roles/roles.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/minuteur/minuteur_screen.dart';
import 'package:destiny/presentation/minuteur/pastille_minuteur.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/textes_utilises.dart';

late Grammaire g;
late TextesDestiny t;
late BanqueRoles banque;
late Map<String, dynamic> roles;

/// Une horloge qu'on avance à la main.
class Horloge {
  DateTime maintenant = DateTime(2026, 12, 8, 20);
  DateTime call() => maintenant;
  void avancer(int secondes) => maintenant = maintenant.add(Duration(seconds: secondes));
}

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    roles = jsonDecode(File('assets/data/roles.json').readAsStringSync()) as Map<String, dynamic>;
    banque = BanqueRoles.depuisJson(roles);
  });

  group('les banques', () {
    test('au moins 150 prénoms, sans doublon', () {
      final tous = [...banque.prenomsFeminins, ...banque.prenomsMasculins, ...banque.prenomsMixtes];
      expect(tous.length, greaterThanOrEqualTo(150));
      expect(tous.toSet(), hasLength(tous.length));
    });

    test('chaque lieu a au moins 8 métiers', () {
      expect(g.lieux, isNotEmpty);
      for (final l in g.lieux) {
        expect(l.roles.length, greaterThanOrEqualTo(8), reason: l.nom);
      }
      expect(banque.metiersGeneriques, isNotEmpty);
    });

    test('les relations : famille, amis, collègues seulement, 12 au moins par type, jamais de couple', () {
      expect((roles['relations'] as Map).keys.toSet(), {'famille', 'amis', 'collegues'});
      expect((roles['relations_legeres'] as Map).keys.toSet(), {'famille', 'amis', 'collegues'});
      expect(banque.relations.keys.toSet(), TypeRelation.values.toSet());
      for (final type in TypeRelation.values) {
        expect(banque.relations[type]!.length, greaterThanOrEqualTo(12), reason: type.name);
      }
      final couple = RegExp(r'\b(couple|mari|femme|époux|épouse|fiancée?|amant|maîtresse|ex(?!-))\b', caseSensitive: false);
      for (final m in [...banque.relations.values.expand((x) => x), ...banque.relationsLegeres.values.expand((x) => x)]) {
        expect(couple.hasMatch(m.texte), isFalse, reason: m.texte);
      }
      // Aucune relation qui soit déjà un conflit : c'est au jeu de le créer.
      final conflit = RegExp(r'(rival|ennemi|brouill|fâch|procès|jalou|haine|déteste|en lice|dette)', caseSensitive: false);
      for (final type in [...banque.relations.values, ...banque.relationsLegeres.values]) {
        for (final m in type) {
          for (final phrase in [m.texte, ...?m.a?.values, ...?m.b?.values]) {
            expect(conflit.hasMatch(phrase), isFalse, reason: phrase);
          }
        }
      }
    });

    test('les banques des exercices sont assez fournies', () {
      const minimums = {
        'emotions': 30,
        'objets': 50,
        'premieres_repliques': 50,
        'repliques_imposees': 60,
        'manies': 40,
        'expertises': 30,
        'reclamations': 30,
        'evenements': 10,
        'envies_acte1': 40,
      };
      for (final e in minimums.entries) {
        expect(banque.banques[e.key]!.length, greaterThanOrEqualTo(e.value), reason: e.key);
      }
    });

    test('ce qu\'on ajoute depuis l\'écran Banques s\'ajoute au tirage', () {
      final store = BanquesStore()..chargerDepuis(roles, ajouts: {
        'prenoms.mixtes': ['Zéphyr'],
        'banques.objets': ['une boussole cassée'],
      });
      expect(store.banque.prenomsMixtes, contains('Zéphyr'));
      expect(store.contenu('banques.objets'), contains('une boussole cassée'));
    });
  });

  group('le tirage des rôles', () {
    test('4 rôles n\'ont jamais le même prénom (500 tirages)', () {
      final tireur = TireurRoles(banque, hasard: Random(7));
      for (var i = 0; i < 500; i++) {
        final lieu = g.lieux[i % g.lieux.length];
        final tirage = tireur.tirer(lieu: lieu.nom, metiers: lieu.roles, genres: List.filled(4, GenreDemande.peuImporte));
        final prenoms = [for (final r in tirage.roles) r.prenom];
        expect(prenoms.toSet(), hasLength(4), reason: '$prenoms');
      }
    });

    test('au moins un personnage sur deux travaille dans le lieu', () {
      final tireur = TireurRoles(banque, hasard: Random(11));
      for (var i = 0; i < 300; i++) {
        final lieu = g.lieux[i % g.lieux.length];
        final n = 2 + i % 3;
        final tirage = tireur.tirer(lieu: lieu.nom, metiers: lieu.roles, genres: List.filled(n, GenreDemande.peuImporte));
        final ici = tirage.roles.where((r) => r.travailleIci).length;
        expect(ici, greaterThanOrEqualTo((n / 2).ceil()), reason: '${lieu.nom} : $tirage');
      }
    });

    test('le genre demandé est respecté', () {
      final tireur = TireurRoles(banque, hasard: Random(3));
      for (var i = 0; i < 100; i++) {
        final tirage = tireur.tirer(
          lieu: g.lieux.first.nom,
          metiers: g.lieux.first.roles,
          genres: const [GenreDemande.feminin, GenreDemande.masculin],
        );
        expect(tirage.roles[0].feminin, isTrue);
        expect(tirage.roles[1].feminin, isFalse);
        expect(banque.prenomsMasculins, isNot(contains(tirage.roles[0].prenom)));
        expect(banque.prenomsFeminins, isNot(contains(tirage.roles[1].prenom)));
      }
    });

    test('pas de prénom des 3 derniers tirages de la séance', () {
      final historique = HistoriqueRoles();
      final r = RolesController(banque: banque, nombre: 4, hasard: Random(5), historique: historique);
      final lieu = g.lieux.first;
      r.definirLieu(lieu.nom, lieu.roles);
      final derniers = <Set<String>>[];
      for (var i = 0; i < 40; i++) {
        r.tirer(force: true);
        final prenoms = {for (final x in r.tirage.roles) x.prenom};
        for (final avant in derniers.reversed.take(3)) {
          expect(prenoms.intersection(avant), isEmpty);
        }
        derniers.add(prenoms);
      }
      expect(historique.entrees, isNotEmpty);
      historique.effacer();
      expect(historique.entrees, isEmpty);
    });

    test('au spectacle, les duos d\'abord, puis un lien plus léger entre les duos', () {
      final tireur = TireurRoles(banque, hasard: Random(2));
      final tirage = tireur.tirer(
        lieu: g.lieux.first.nom,
        metiers: g.lieux.first.roles,
        genres: List.filled(4, GenreDemande.peuImporte),
        duos: const [(0, 2), (1, 3)],
      );
      final forts = tirage.liens.where((l) => !l.leger).map((l) => {l.a, l.b}).toList();
      expect(forts, containsAll([
        {0, 2},
        {1, 3},
      ]));
      expect(tirage.liens.where((l) => l.leger), isNotEmpty);
      for (var i = 0; i < 4; i++) {
        expect(tirage.relationsDe(i), isNotEmpty, reason: 'rôle $i');
      }
    });

    test('les métiers se mettent au féminin', () {
      expect(femininMetier('serveur', mots: banque.femininsMots, roles: banque.femininsRoles), 'serveuse');
      expect(femininMetier('directeur', mots: banque.femininsMots, roles: banque.femininsRoles), 'directrice');
      expect(femininMetier('pharmacien', mots: banque.femininsMots, roles: banque.femininsRoles), 'pharmacienne');
    });
  });

  group('le minuteur', () {
    test('les rôles sont verrouillés dès que le minuteur démarre', () {
      final h = Horloge();
      final m = MinuteurController(horloge: h.call, periodique: false);
      final r = RolesController(banque: banque, nombre: 4, hasard: Random(1), historique: HistoriqueRoles());
      r.definirLieu(g.lieux.first.nom, g.lieux.first.roles);
      m.preparer(const ReglageMinuteur(dureeS: 60), roles: r);
      expect(r.verrouille, isFalse);
      m.demarrer();
      expect(r.verrouille, isTrue);
      final avant = r.tirage;
      r.relancerPrenom(0);
      r.relancerMetier(1);
      r.tirer();
      r.changerNombre(2);
      expect(r.tirage, same(avant));
      expect(r.nombre, 4);
      m.mettreEnPause();
      expect(r.verrouille, isTrue);
      m.remettreAZero();
      expect(r.verrouille, isFalse);
    });

    test('tours, pause entre les tours, cloche à la fin de chaque tour', () {
      final h = Horloge();
      var cloches = 0;
      final tours = <int>[];
      final m = MinuteurController(horloge: h.call, periodique: false)
        ..cloche = () async => cloches++;
      m.preparer(const ReglageMinuteur(dureeS: 60, tours: 3, pauseS: 10), auNouveauTour: tours.add);
      m.demarrer();
      expect((m.phase, m.tour, m.reste), (PhaseMinuteur.jeu, 1, 60));
      h.avancer(35);
      m.rafraichir();
      expect((m.reste, m.urgence), (25, 1));
      h.avancer(20);
      m.rafraichir();
      expect((m.reste, m.urgence), (5, 2));
      h.avancer(5);
      m.rafraichir();
      expect((m.phase, cloches), (PhaseMinuteur.pause, 1));
      h.avancer(10);
      m.rafraichir();
      expect((m.phase, m.tour, m.reste), (PhaseMinuteur.jeu, 2, 60));
      // En pause, le temps ne file pas.
      m.mettreEnPause();
      h.avancer(500);
      m.rafraichir();
      expect((m.tour, m.reste), (2, 60));
      m.reprendre();
      m.tourSuivant();
      expect(m.tour, 3);
      expect(cloches, 1, reason: '« Tour suivant » ne sonne pas');
      h.avancer(60);
      m.rafraichir();
      expect((m.phase, cloches), (PhaseMinuteur.fini, 2));
      expect(tours, [2, 3]);
    });

    test('appli en arrière-plan : les tours échus sont rattrapés d\'un coup', () {
      final h = Horloge();
      var cloches = 0;
      final m = MinuteurController(horloge: h.call, periodique: false)..cloche = () async => cloches++;
      m.preparer(const ReglageMinuteur(dureeS: 30, tours: 4, pauseS: 0));
      m.demarrer();
      h.avancer(75);
      m.rafraichir();
      expect((m.tour, m.reste, cloches), (3, 15, 2));
    });

    test('les préréglages et la durée totale', () {
      expect(ReglageMinuteur.prereglages, [30, 60, 90, 120, 180, 300, 600, 1200]);
      expect(const ReglageMinuteur(dureeS: 180, tours: 5, pauseS: 30).totalS, 5 * 180 + 4 * 30);
      expect(formatMinuteur(90), '1:30');
      expect(const ReglageMinuteur(dureeS: 120).pourMinutes(10).tours, 5);
    });
  });

  group('les exercices', () {
    test('chaque exercice a un minuteur par défaut', () {
      for (final e in g.exercices) {
        expect(e.minuteur.dureeS, greaterThan(0), reason: e.id);
        expect(e.minuteur.tours, greaterThanOrEqualTo(1), reason: e.id);
      }
      final carnet = CarnetExercices.depuisJson(
          jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>);
      expect(carnet.exercices, isNotEmpty);
      for (final e in carnet.exercices) {
        expect(e.minuteur, isNotNull, reason: e.id);
        expect(e.reglageMinuteur.dureeS, greaterThan(0), reason: e.id);
      }
    });

    test('tout exercice avec un lieu a des rôles', () {
      for (final e in g.exercices.where((e) => e.lieu != ModeLieu.aucun && e.id != 'marionnettes')) {
        expect(e.roles, isTrue, reason: e.id);
      }
    });

    test('les 24 nouveaux exercices sont là, dans leurs thèmes', () {
      const attendus = {
        'crow': ['crow_deux_repliques'],
        'enjeu': [
          'carte_secrete',
          'monte_l_enjeu',
          'bombe_a_retardement',
          'l_echange',
          'bascule_de_statut',
          'seconde_qui_atteint',
          'test_a_b',
          'journee_normale',
        ],
        'scene': ['trois_crans', 'va_le_chercher', 'evenement_d_abord', 'long_form_test'],
        'jeux': [
          'change',
          'main_de_dieu',
          'chapeau_a_repliques',
          'lettre_de_reclamation',
          'expert_mot_a_mot',
          'fige_relais',
          'soiree_des_manies',
          'marionnettes',
          'mot_souffle',
          'le_retard',
          'grand_recit',
        ],
      };
      var n = 0;
      for (final e in attendus.entries) {
        for (final id in e.value) {
          expect(g.exercice(id)?.themeId, e.key, reason: id);
          n++;
        }
      }
      expect(n, 24);
      for (final b in g.exercices.expand((e) => e.banques)) {
        expect(banque.banques.containsKey(b), isTrue, reason: b);
      }
    });

    test('la séance « Répétition du dimanche — scènes »', () {
      final s = g.seancesExercices.firstWhere((s) => s.id == 'repetition_dimanche_scenes');
      expect([for (final e in s.etapes) (e.exerciceId, e.minutes)], const [
        ('crow_deux_repliques', 6),
        ('change', 10),
        ('trois_crans', 10),
        ('va_le_chercher', 15),
        ('evenement_d_abord', 15),
        ('long_form_test', 10),
      ]);
      expect(s.minutes, 66);
    });

    test('chaque texte des nouveaux écrans existe', () {
      expect(
        textesManquants([
          'lib/presentation/minuteur',
          'lib/presentation/roles',
          'lib/presentation/banques',
          'lib/presentation/exercices',
          'lib/presentation/troupe/preparer_screen.dart',
          'lib/presentation/troupe/regie_screen.dart',
          'lib/presentation/troupe/troupe_screen.dart',
          'lib/presentation/reglages/reglages_destiny_screen.dart',
        ]),
        isEmpty,
      );
    });
  });

  group('l\'écran du minuteur', () {
    Future<GlobalKey<NavigatorState>> ouvrir(WidgetTester tester, MinuteurController m) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        theme: themeDestiny(g, sombre: true),
        builder: (context, child) => DestinyDonnees(
          grammaire: g,
          textes: t,
          child: PastilleMinuteurHote(navigateur: nav, controleur: m, child: child!),
        ),
        home: const Scaffold(body: SizedBox()),
      ));
      return nav;
    }

    testWidgets('démarrer, fond orange puis rouge, pastille hors de l\'écran du minuteur', (tester) async {
      final h = Horloge();
      final m = MinuteurController(horloge: h.call, periodique: false);
      final nav = await ouvrir(tester, m);
      m.preparer(const ReglageMinuteur(dureeS: 60), titre: 'Change !');
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => MinuteurScreen(controleur: m)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pastille_minuteur')), findsNothing);
      expect(find.byKey(const ValueKey('reglage_min_valeur')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('minuteur_demarrer')));
      await tester.pump();
      expect(find.byKey(const ValueKey('reglage_min_valeur')), findsNothing, reason: 'pas de réglage pendant le jeu');
      expect(tester.widget<Text>(find.byKey(const ValueKey('minuteur_temps'))).data, '1:00');

      h.avancer(35);
      m.rafraichir();
      await tester.pump();
      expect(m.urgence, 1);
      expect(_fond(tester), kOrangeMinuteur);
      h.avancer(20);
      m.rafraichir();
      await tester.pump();
      expect(_fond(tester), kRougeMinuteur);

      // On quitte l'écran : la pastille garde le temps, et y ramène.
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pastille_minuteur')), findsOneWidget);
      expect(find.text('0:05'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pastille_minuteur')));
      await tester.pumpAndSettle();
      expect(find.byType(MinuteurScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('pastille_minuteur')), findsNothing);
      m.remettreAZero();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}

Color? _fond(WidgetTester tester) {
  final s = tester.widget<Scaffold>(find.descendant(of: find.byType(MinuteurScreen), matching: find.byType(Scaffold)).first);
  return s.backgroundColor;
}
