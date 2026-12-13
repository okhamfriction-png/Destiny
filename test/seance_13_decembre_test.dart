import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/exercices/conduite_exercice.dart';
import 'package:destiny/application/minuteur/minuteur_controller.dart';
import 'package:destiny/application/roles/banques_store.dart';
import 'package:destiny/application/roles/roles_controller.dart';
import 'package:destiny/domain/entities/exercice.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/presentation/banques/banques_screen.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/exercices/etapes_seance.dart';
import 'package:destiny/presentation/exercices/fiche_exercice_screen.dart';
import 'package:destiny/presentation/exercices/conduite_vues.dart';
import 'package:destiny/presentation/exercices/seances_screen.dart';
import 'package:destiny/application/exercices/seances_store.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/textes_utilises.dart';

late Grammaire g;
late TextesDestiny t;
late BanquesStore banques;
late Map<String, dynamic> rolesJson;

/// Les quatre exercices du 13 décembre, et le crescendo.
const nouveaux = ['echec_glorieux', 'oui_et', 'mais_donc', 'maitre_valet', 'crescendo'];

class Horloge {
  DateTime maintenant = DateTime(2026, 12, 13, 14);
  DateTime call() => maintenant;
  void avancer(int s) => maintenant = maintenant.add(Duration(seconds: s));
}

ConduiteExercice conduitePour(String id, {RolesController? roles, int graine = 1}) {
  final e = g.exercice(id)!;
  return ConduiteExercice(
    exercice: e,
    archetypes: g.archetypes,
    dangers: g.dangers,
    banques: {
      for (final b in [...e.banques, if (e.infoSecrete.isNotEmpty) e.infoSecrete]) b: banques.contenu('banques.$b'),
    },
    roles: roles,
    hasard: Random(graine),
  );
}

Future<void> ouvrir(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: themeDestiny(g, sombre: true),
    builder: (context, child) => DestinyDonnees(grammaire: g, textes: t, child: child!),
    home: page,
  ));
  await tester.pumpAndSettle();
}

Future<void> toucher(WidgetTester tester, String cle) async {
  final f = find.byKey(ValueKey(cle));
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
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
    rolesJson = lire('roles.json');
    banques = BanquesStore()..chargerDepuis(rolesJson, lire('roles_evenements.json'));
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('les exercices', () {
    test('les quatre nouveaux exercices et le crescendo ont un minuteur et des étapes', () {
      for (final id in nouveaux) {
        final e = g.exercice(id);
        expect(e, isNotNull, reason: id);
        expect(e!.minuteur.dureeS, greaterThan(0), reason: id);
        expect(e.minuteur.totalS, greaterThan(0), reason: id);
        expect(e.etapes, isNotEmpty, reason: id);
        expect(e.consignes, e.etapes, reason: id);
        expect(e.but, isNotEmpty, reason: id);
        expect(e.contreExemples, isNotEmpty, reason: id);
      }
      String m(String id) {
        final r = g.exercice(id)!.minuteur;
        return '${r.tours}x${r.dureeS}';
      }

      expect([for (final id in nouveaux) m(id)], ['1x300', '4x60', '4x60', '6x120', '6x240']);
      expect({for (final id in nouveaux) id: g.exercice(id)!.themeId}, {
        'echec_glorieux': 'echauffement',
        'oui_et': 'echauffement',
        'mais_donc': 'echauffement',
        'maitre_valet': 'statut',
        'crescendo': 'scene',
      });
    });

    test('« Oui, et » et « Le maître et le valet » sont complétés, pas dupliqués', () {
      final carnet = CarnetExercices.depuisJson(
          jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>);
      final ids = [for (final e in carnet.exercices) e.id, for (final e in g.exercices) e.id];
      expect(ids.toSet(), hasLength(ids.length));
      expect(carnet.exercices.map((e) => e.id), isNot(contains('oui_et')));
      expect(carnet.exercices.map((e) => e.id), isNot(contains('maitre_valet')));
      expect(g.exercice('maitre_valet')!.titre, 'Le maître et le serviteur');
      expect(g.exercice('oui_et')!.titre, '« Oui, et » à toute vitesse');
      // Ils restent dans le menu, une seule fois chacun.
      final places = [
        for (final c in carnet.rangement.categories)
          for (final s in c.sousCategories)
            for (final p in s.exercices) p.id,
      ];
      for (final id in nouveaux) {
        expect(places.where((x) => x == id), hasLength(1), reason: id);
      }
    });

    test('« Oui, et » et « Mais… donc » ont un métronome de 40 à 120, sans son', () {
      for (final id in ['oui_et', 'mais_donc']) {
        final r = g.exercice(id)!.metronome!;
        expect((r.min, r.max), (40, 120), reason: id);
        final c = conduitePour(id);
        c.changerBpm(200);
        expect(c.bpm, 120);
        c.changerBpm(10);
        expect(c.bpm, 40);
      }
      expect(conduitePour('echec_glorieux').bpm, 0);
    });

    test('« Le maître et le serviteur » : un lieu tiré, pas de rôles, ni événement, ni danger', () {
      final e = g.exercice('maitre_valet')!;
      expect(e.lieu, ModeLieu.tire);
      expect((e.roles, e.situation, e.danger), (false, false, false));
      expect(e.nomsAB, ['Maître', 'Serviteur']);
      expect(e.minuteur.pauseS, 20);
      expect(banques.contenu('banques.${e.infoSecrete}').length, greaterThanOrEqualTo(30));
    });

    test('l\'info secrète n\'est visible que pour le serviteur qui l\'a révélée', () {
      final c = conduitePour('maitre_valet');
      final maitre = c.joueurA;
      final serviteur = c.joueurB;
      expect(c.infoTiree, isTrue);
      // Personne ne la voit tant que le serviteur n'a pas touché sa carte.
      expect((c.infoVisible(maitre), c.infoVisible(serviteur)), (null, null));
      // Le maître n'a pas de carte.
      c.toucherSecret(maitre);
      expect((c.infoVisible(maitre), c.infoVisible(serviteur)), (null, null));
      // Le serviteur la révèle : lui seul la voit.
      c.toucherSecret(serviteur);
      final info = c.infoVisible(serviteur);
      expect(info, isNotNull);
      expect(banques.contenu('banques.infos_secretes'), contains(info));
      expect(c.infoVisible(maitre), isNull);
      // Un autre tap la cache.
      c.toucherSecret(serviteur);
      expect(c.infoVisible(serviteur), isNull);
      // Au tour suivant, les rôles s'inversent : l'ancien serviteur ne voit plus rien.
      c.toucherSecret(serviteur);
      c.preparerTour(2);
      expect(c.joueurB, maitre);
      c.toucherSecret(serviteur);
      expect(c.infoVisible(serviteur), isNull);
      c.toucherSecret(maitre);
      expect(c.infoVisible(maitre), isNotNull);
    });

    test('le crescendo garde les mêmes duos, lieux et rôles sur ses trois tours', () {
      final e = g.exercice('crescendo')!;
      expect((e.rolesParTour, e.lieuParTour, e.duosAlternes, e.situation), (false, false, true, false));
      final lieu = g.lieux.first;
      final roles = RolesController(banque: banques.banque, nombre: e.nbJoueurs, hasard: Random(3))
        ..definirLieu(lieu.nom, lieu.roles);
      final c = conduitePour(e.id, roles: roles);
      final m = MinuteurController(horloge: Horloge().call, periodique: false)
        ..preparer(e.minuteur, titre: e.titre, appels: e.appelsCoach, roles: roles, conduite: c, duosAlternes: true);
      String photo() => [
            roles.lieu,
            for (final r in roles.tirage.roles) '${r.prenom}/${r.role}',
            for (final d in roles.tirage.duos) '${d.type}/${d.relation?.id}',
          ].join(' ; ');
      final depart = photo();
      expect(roles.tirage.roles, hasLength(4));
      expect(roles.tirage.duos, hasLength(2));
      m.demarrer();
      final situations = <int, List<String>>{};
      final etapes = <int>[];
      final duos = <int?>[];
      for (var tour = 1; tour <= 6; tour++) {
        expect(m.tour, tour);
        expect(photo(), depart, reason: 'tour $tour');
        situations[tour] = [for (final d in roles.tirage.duos) d.situation];
        etapes.add(c.etape);
        duos.add(roles.duoActif);
        if (tour < 6) m.tourSuivant();
      }
      // Tour 1 (une envie) sans événement ; l'événement de la paire de rôles
      // arrive au tour 2 de chaque duo.
      for (final tour in [1, 2]) {
        expect(situations[tour]!.every((s) => s.isEmpty), isTrue, reason: 'tour $tour');
      }
      for (final tour in [3, 4, 5, 6]) {
        expect(situations[tour]!.every((s) => s.isNotEmpty), isTrue, reason: 'tour $tour');
      }
      expect(etapes, [0, 0, 1, 1, 2, 2]);
      expect(duos, [0, 1, 0, 1, 0, 1]);
      // Une étape de séance de 50 minutes ne multiplie pas ses trois tours.
      expect(e.minuteur.pourMinutes(50), e.minuteur);
      // Remis à zéro, l'événement se cache de nouveau.
      m.remettreAZero();
      expect(roles.tirage.duos.every((d) => d.situation.isEmpty), isTrue);
      expect(photo(), depart);
    });
  });

  group('les émotions', () {
    test('chaque émotion de la banque a un niveau', () {
      final brutes = (rolesJson['banques'] as Map)['emotions'] as List;
      final niveaux = <String, String>{};
      for (final x in brutes) {
        expect(x, isA<Map<String, dynamic>>());
        final m = x as Map<String, dynamic>;
        expect(['leger', 'moyen', 'fort'], contains(m['niveau']), reason: '${m['nom']}');
        niveaux['${m['nom']}'] = '${m['niveau']}';
      }
      final emotions = banques.contenu('banques.emotions');
      expect(emotions, hasLength(brutes.length));
      for (final x in emotions) {
        expect(banques.banque.niveauDe('emotions', x), isNotEmpty, reason: x);
      }
      const attendues = {
        'leger': ['enthousiasme', 'curiosité', 'fierté', 'nostalgie', 'gêne', 'impatience', 'tendresse', 'malice'],
        'moyen': ['agacement', 'jalousie', 'inquiétude', 'vexation', 'excitation', 'soulagement', 'culpabilité', 'méfiance'],
        'fort': ['colère', 'panique', 'honte', 'euphorie', 'désespoir', 'rage', 'dégoût', 'terreur'],
      };
      for (final e in attendues.entries) {
        for (final x in e.value) {
          expect(niveaux[x], e.key, reason: x);
        }
      }
    });

    testWidgets('« Tirer » propose un filtre par niveau, léger d\'office à l\'acte 1', (tester) async {
      await ouvrir(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: TirageBanque(cle: 'banques.emotions', banques: banques, hasard: Random(4), niveauParDefaut: 'leger'),
          ),
        ),
      );
      final legeres = [
        for (final x in banques.contenu('banques.emotions'))
          if (banques.banque.niveauDe('emotions', x) == 'leger') x,
      ];
      for (final n in ['tous', 'leger', 'moyen', 'fort']) {
        expect(find.byKey(ValueKey('niveau_banques.emotions_$n')), findsOneWidget);
      }
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.byKey(const ValueKey('tirer_banques.emotions')));
        await tester.pump();
        final tire = tester.widget<Text>(find.byKey(const ValueKey('tire_banques.emotions'))).data;
        expect(legeres, contains(tire));
      }
      await tester.tap(find.byKey(const ValueKey('niveau_banques.emotions_fort')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('tirer_banques.emotions')));
      await tester.pump();
      final fort = tester.widget<Text>(find.byKey(const ValueKey('tire_banques.emotions'))).data!;
      expect(banques.banque.niveauDe('emotions', fort), 'fort');
    });

    test('les thèmes de l\'acte 1 tirent dans les émotions légères', () {
      expect([for (final th in g.themesExercices) if (th.acte == 1) th.id], ['crow', 'lieu', 'enjeu', 'scene']);
    });
  });

  group('les règles du 13 décembre', () {
    test('quatre règles, en haut des thèmes crow, scène et statut', () {
      final r = g.regles('regles_13_decembre')!;
      expect(r.titre, 'Règles du 13 décembre');
      expect(r.regles.map((x) => x.titre), [
        'Une envie, pas un problème.',
        'On ne sort jamais du lieu.',
        'Le statut se joue, il ne se dit pas.',
        'On coupe au moment le plus fort.',
      ]);
      expect(r.themes, ['crow', 'scene', 'statut']);
      for (final th in ['crow', 'scene', 'statut']) {
        expect(g.reglesDuTheme(th), [r]);
      }
      for (final th in ['echauffement', 'lieu', 'enjeu', 'danger', 'destiny', 'jeux']) {
        expect(g.reglesDuTheme(th), isEmpty);
      }
    });

    testWidgets('la carte est dans la bulle d\'aide du crescendo, pas de « L\'échec glorieux »', (tester) async {
      await ouvrir(tester,
          FicheExerciceScreen(exercice: g.exercice('crescendo')!, minuteur: MinuteurController(periodique: false), banques: banques));
      expect(find.byKey(const ValueKey('regles_regles_13_decembre')), findsNothing, reason: 'pas sur la fiche');
      await toucher(tester, 'aide_exercice');
      expect(find.byKey(const ValueKey('regles_regles_13_decembre')), findsOneWidget);
      expect(find.text('1. Une envie, pas un problème.'), findsOneWidget);
      final echec = g.exercice('echec_glorieux')!;
      await tester.pumpWidget(const SizedBox());
      await ouvrir(tester,
          FicheExerciceScreen(exercice: echec, minuteur: MinuteurController(periodique: false), banques: banques));
      expect(find.text('« ${echec.ceQuiCompte} »'), findsNothing);
      await toucher(tester, 'aide_exercice');
      expect(find.byKey(const ValueKey('regles_regles_13_decembre')), findsNothing);
      final compte = find.text('« ${echec.ceQuiCompte} »');
      await tester.scrollUntilVisible(compte, 200, scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
      expect(compte, findsOneWidget);
    });
  });

  group('les écrans', () {
    testWidgets('la fiche du maître et du serviteur : un tap révèle l\'info, un autre la cache', (tester) async {
      await ouvrir(tester,
          FicheExerciceScreen(exercice: g.exercice('maitre_valet')!, minuteur: MinuteurController(periodique: false), banques: banques));
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('qui_a_b')), 300, scrollable: find.byType(Scrollable).first);
      expect(tester.widget<Text>(find.byKey(const ValueKey('qui_a_b'))).data,
          t.t('exercices.coach.qui_a_b_noms', {'na': 'Maître', 'a': 'Comédien 1', 'nb': 'Serviteur', 'b': 'Comédien 2'}));
      expect(find.byKey(const ValueKey('info_secrete_texte')), findsNothing);
      await toucher(tester, 'secret_info');
      final info = tester.widget<Text>(find.byKey(const ValueKey('info_secrete_texte'))).data;
      expect(banques.contenu('banques.infos_secretes'), contains(info));
      await toucher(tester, 'secret_info');
      expect(find.byKey(const ValueKey('info_secrete_texte')), findsNothing);
    });

    testWidgets('le métronome se règle sur la fiche de « Oui, et »', (tester) async {
      await ouvrir(tester,
          FicheExerciceScreen(exercice: g.exercice('oui_et')!, minuteur: MinuteurController(periodique: false), banques: banques));
      String bpm() => tester.widget<Text>(find.byKey(const ValueKey('metronome_bpm'))).data!;
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('metronome_bpm')), 300, scrollable: find.byType(Scrollable).first);
      expect(bpm(), t.t('exercices.coach.metronome_bpm', {'n': '60'}));
      await toucher(tester, 'metronome_plus');
      expect(bpm(), t.t('exercices.coach.metronome_bpm', {'n': '65'}));
    });

    testWidgets('la séance : les règles dans la bulle d\'aide, dix étapes, et le choix du coach', (tester) async {
      final s = g.seancesExercices.firstWhere((x) => x.id == 'on_joue_beaucoup');
      expect(s.titre, 'On joue beaucoup, on teste beaucoup');
      expect([for (final e in s.etapes) '${titreEtape(g, e)} ${e.minutes}'], [
        'Échauffement libre 5',
        'L\'échec glorieux 5',
        '« Oui, et » à toute vitesse 5',
        'Mais… donc 5',
        'Le maître et le serviteur 30',
        'Le crescendo 50',
        'Pause 10',
        'Le long form test 30',
        'Au choix du coach 30',
        'Débrief 10',
      ]);
      expect(s.etapes.first.note, contains('Méchant'));
      expect(s.etapes.last.priorite, isTrue);
      final choix = s.etapes[8].choix;
      expect(choix.map((c) => c.etapes.map((e) => e.estExercice ? e.exerciceId : e.exerciceLie).toList()), [
        ['destiny_long_form'],
        ['quatre_reactions', 'prise_de_conscience'],
      ]);
      expect(s.avecChoix(8, choix[1]).etapes.map((e) => e.exerciceId).skip(8).take(2),
          ['quatre_reactions', 'prise_de_conscience']);

      await ouvrir(tester, SeanceScreen(seance: s, store: SeancesStore()));
      expect(find.byKey(const ValueKey('regles_regles_13_decembre')), findsNothing);
      await toucher(tester, 'aide_exercice');
      expect(find.byKey(const ValueKey('regles_regles_13_decembre')), findsOneWidget);
      expect(find.text(s.aide), findsOneWidget);
      await toucher(tester, 'fermer_fenetre');
      await toucher(tester, 'etape_8');
      expect(find.byType(ChoixEtapeScreen), findsOneWidget);
      await toucher(tester, 'choix_1');
      expect(find.byType(FicheExerciceScreen), findsOneWidget);
      expect(find.text(t.t('seances.etape', {'n': '9', 'total': '11'})), findsNothing, reason: 'pas de compteur');
      expect(find.text(g.exercice('quatre_reactions')!.titre), findsWidgets);
    });

    testWidgets('l\'échauffement libre : la note du coach, sans favori ; le débrief : la priorité', (tester) async {
      final s = g.seancesExercices.firstWhere((x) => x.id == 'on_joue_beaucoup');
      await ouvrir(tester, SeanceScreen(seance: s, store: SeancesStore()));
      await toucher(tester, 'etape_0');
      expect(find.byKey(const ValueKey('note_coach')), findsOneWidget);
      expect(find.byKey(const ValueKey('favori_etape_libre')), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await toucher(tester, 'etape_9');
      await toucher(tester, 'seance_priorite');
      await tester.enterText(find.byKey(const ValueKey('seance_priorite')), 'Couper au moment le plus fort');
      await tester.pumpAndSettle();
      expect(await PrioritesSeances.lire(s.id), 'Couper au moment le plus fort');
    });

    testWidgets('la fiche : le métronome bat quand le chrono tourne ; la question à observer est dans l\'aide',
        (tester) async {
      final h = Horloge();
      final m = MinuteurController(horloge: h.call, periodique: false);
      await ouvrir(tester, FicheExerciceScreen(exercice: g.exercice('oui_et')!, minuteur: m, banques: banques));
      bool bat() => tester.widget<PulsationMetronome>(find.byType(PulsationMetronome)).actif;
      expect(bat(), isFalse);
      final demarrer = find.byKey(const ValueKey('chrono_demarrer'));
      await tester.scrollUntilVisible(demarrer, 300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(demarrer);
      await tester.pumpAndSettle();
      await tester.tap(demarrer);
      await tester.pump(const Duration(milliseconds: 300));
      expect(m.tourne, isTrue);
      expect(m.reglage.tours, 1, reason: 'un seul chrono');
      expect(bat(), isTrue);
      await tester.tap(find.byKey(const ValueKey('chrono_pause')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(bat(), isFalse);
      await toucher(tester, 'chrono_zero');
      expect(m.actif, isFalse);
      await tester.pumpWidget(const SizedBox());

      final e = g.exercice('crescendo')!;
      await ouvrir(tester,
          FicheExerciceScreen(exercice: e, minuteur: MinuteurController(periodique: false), banques: banques));
      expect(find.text(e.questionEntreTours), findsNothing);
      // L'événement : on l'ajoute quand on veut, d'un tap.
      final evenement = find.byKey(const ValueKey('fiche_evenement'));
      await tester.scrollUntilVisible(evenement, 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const ValueKey('situation_0')), findsNothing);
      await tester.ensureVisible(evenement);
      await tester.pumpAndSettle();
      await tester.tap(evenement);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('situation_0')), findsOneWidget);
      await toucher(tester, 'aide_exercice');
      final question = find.text('« ${e.questionEntreTours} »');
      await tester.scrollUntilVisible(question, 200,
          scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
      expect(question, findsOneWidget);
    });

    test('chaque texte des nouveaux écrans existe', () {
      expect(
          textesManquants([
            'lib/presentation/exercices',
            'lib/presentation/banques/banques_screen.dart',
            'lib/presentation/minuteur/minuteur_screen.dart',
          ]),
          isEmpty);
    });
  });
}
