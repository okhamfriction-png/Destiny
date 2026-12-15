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
import 'package:shared_preferences/shared_preferences.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/textes_utilises.dart';

late Grammaire g;
late TextesDestiny t;
late BanqueRoles banque;
late Map<String, dynamic> roles;
late Map<String, dynamic> evenements;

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
    evenements = jsonDecode(File('assets/data/roles_evenements.json').readAsStringSync()) as Map<String, dynamic>;
    banque = BanqueRoles.depuisJson(roles, evenements);
  });

  group('les banques', () {
    test('au moins 150 prénoms, sans doublon', () {
      final tous = [...banque.prenomsFeminins, ...banque.prenomsMasculins, ...banque.prenomsMixtes];
      expect(tous.length, greaterThanOrEqualTo(150));
      expect(tous.toSet(), hasLength(tous.length));
    });

    test('chacun des 40 lieux a 8 rôles, les 6 premiers sont ceux d\'avant', () {
      final avant = jsonDecode(File('test/donnees/roles_lieux_2_10.json').readAsStringSync()) as Map<String, dynamic>;
      expect(g.lieux, hasLength(40));
      for (final l in g.lieux) {
        expect(l.roles, hasLength(8), reason: l.nom);
        expect(l.roles.toSet(), hasLength(8), reason: l.nom);
        expect(l.roles.take(6), avant[l.id], reason: l.nom);
      }
      expect(banque.rolesSecours.length, greaterThanOrEqualTo(12));
    });

    test('la grammaire et le fichier des situations disent la même chose', () {
      final lieux = {for (final l in evenements['lieux'] as List) '${(l as Map)['id']}': l};
      expect(lieux.keys.toSet(), {for (final l in g.lieux) l.id});
      for (final l in g.lieux) {
        final x = lieux[l.id]!;
        expect([x['nom'], x['roles'], x['espaces']], [l.nom, l.roles, l.espaces], reason: l.nom);
      }
    });

    test('chaque lieu a exactement 28 situations, une par paire, sans doublon', () {
      for (final l in evenements['lieux'] as List) {
        final ev = (l as Map)['evenements'] as List;
        expect(ev, hasLength(28), reason: '${l['nom']}');
        final paires = {for (final e in ev) clePaire('${(e as Map)['roles'][0]}', '${e['roles'][1]}')};
        expect(paires, {for (final (a, b) in pairesDe([for (final r in l['roles'] as List) '$r'])) clePaire(a, b)});
        expect({for (final e in ev) (e as Map)['evenement']}, hasLength(28), reason: '${l['nom']}');
      }
    });

    test('une situation : une seule phrase courte, les deux rôles dans le même événement, avec un enjeu', () {
      for (final l in evenements['lieux'] as List) {
        for (final e in (l as Map)['evenements'] as List) {
          final texte = '${(e as Map)['evenement']}';
          final bas = texte.toLowerCase();
          for (final r in e['roles'] as List) {
            expect(bas, contains('$r'.toLowerCase()), reason: '${l['nom']} : $texte');
          }
          expect(texte.endsWith('.') && '.'.allMatches(texte).length == 1, isTrue, reason: texte);
          expect(texte.split(' ').length, lessThanOrEqualTo(22), reason: texte);
          // Un fait et son enjeu, jamais une simple demande (« X demande à Y… »).
          expect(RegExp(r"\b(demande|demandent) (à|au|aux|son|sa|ses|une?|du|de|d')").hasMatch(texte), isFalse,
              reason: texte);
        }
      }
    });

    test('la situation d\'une paire est la même dans les deux ordres', () {
      for (final l in g.lieux) {
        for (final (a, b) in pairesDe(l.roles)) {
          final s = banque.situation(l.nom, a, b);
          expect(s, isNotEmpty, reason: '${l.nom} : $a, $b');
          expect(banque.situation(l.nom, b, a), s);
        }
      }
      expect(banque.situation('Supermarché', 'caissier', 'manager'),
          'Le manager chronomètre le caissier pendant qu\'il passe les articles.');
      expect(banque.situation('Usine', 'inspecteur', 'contremaître'),
          'L\'inspecteur trouve l\'issue de secours condamnée, et le contremaître a la clé dans sa poche.');
      expect(banque.situation('Camping', 'gérant', 'vacancier'),
          'Le vacancier plante sa tente sur l\'emplacement réservé du gérant.');
    });

    test('les lieux du catalogue retrouvent leurs situations, malgré d\'autres identifiants', () async {
      for (final l in await donneesDeTest().loadLocations()) {
        expect(banque.pairesSansSituation(l.name, l.roles), isEmpty, reason: l.name);
      }
    });

    test('les relations : treize liens forts et simples (famille, amis de toujours, travail qui compte)', () {
      expect({for (final r in banque.relations) r.type}, TypeRelation.values.toSet());
      expect([for (final x in TypeRelation.values) x.name], ['famille', 'amis', 'travail']);
      expect([for (final r in banque.relationsDe(TypeRelation.famille)) r.id],
          ['fratrie', 'jumeaux', 'cousins', 'parent_enfant', 'oncle_neveu', 'grand_parent', 'parrain']);
      expect([for (final r in banque.relationsDe(TypeRelation.amis)) r.id], ['enfance', 'meilleur_ami', 'comme_fratrie']);
      expect([for (final r in banque.relationsDe(TypeRelation.travail)) r.id], ['mentor', 'premier_chef', 'debuts']);
      // Plus de liens faibles : ni voisins, ni colocataires, ni partenaires
      // de belote, ni cousins éloignés.
      final tout = jsonEncode((evenements['relations'] as Map)['liste']);
      for (final x in ['voisin', 'coloc', 'belote', 'jogging', 'éloigné', 'voyage', 'fac']) {
        expect(tout, isNot(contains(x)), reason: x);
      }
      expect(roles.containsKey('relations'), isFalse, reason: 'une seule source : roles_evenements.json');
    });

    test('les phrases de relation se lisent à voix haute', () {
      String phrase(String id, {bool a = true, bool f = true, String nom = 'Julie', String autre = 'Kevin'}) =>
          banque.relations.firstWhere((r) => r.id == id).phrase(coteA: a, feminin: f, nom: nom, autre: autre);
      expect(phrase('parent_enfant'), 'Julie est la mère de Kevin');
      expect(phrase('parent_enfant', a: false, f: false, nom: 'Kevin', autre: 'Anaïs'), 'Kevin est le fils d\'Anaïs');
      expect(phrase('comme_fratrie'), 'Julie est comme une sœur pour Kevin');
      expect(phrase('mentor', f: false, nom: 'Kevin', autre: 'Julie'), 'Kevin est le mentor de Julie : il lui a tout appris');
      expect(phrase('mentor', a: false), 'Julie est la protégée de Kevin, qui lui a tout appris');
      expect(phrase('premier_chef', nom: 'Julie', autre: 'Anaïs'), 'Julie a été la première cheffe d\'Anaïs');
      // Un duo mixte : la phrase ne dit ni « ils » ni « elles ».
      expect(phrase('debuts'), 'Julie a fait ses débuts avec Kevin : inséparables depuis le premier jour');
      for (final r in banque.relations) {
        for (final a in [true, false]) {
          for (final f in [true, false]) {
            final x = r.phrase(coteA: a, feminin: f, nom: 'Camille', autre: 'Alex');
            expect(x, allOf(startsWith('Camille '), contains('Alex'), isNot(contains('{')), isNot(contains('de A'))),
                reason: x);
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
        'evenements_scene': 10,
        'envies_acte1': 40,
      };
      for (final e in minimums.entries) {
        expect(banque.banques[e.key]!.length, greaterThanOrEqualTo(e.value), reason: e.key);
      }
    });

    test('ce qu\'on ajoute depuis l\'écran Banques s\'ajoute au tirage', () {
      final store = BanquesStore()..chargerDepuis(roles, evenements, ajouts: {
        'prenoms.mixtes': ['Zéphyr'],
        'banques.objets': ['une boussole cassée'],
      });
      expect(store.banque.prenomsMixtes, contains('Zéphyr'));
      expect(store.contenu('banques.objets'), contains('une boussole cassée'));
    });

    test('on modifie et on retire aussi ce que l\'appli apporte', () async {
      SharedPreferences.setMockInitialValues({});
      final store = BanquesStore()..chargerDepuis(roles, evenements);
      final premier = store.contenu('prenoms.feminins').first;
      await store.modifier('prenoms.feminins', premier, 'Zélie-Rose');
      expect(store.contenu('prenoms.feminins'), allOf(contains('Zélie-Rose'), isNot(contains(premier))));
      await store.retablir('prenoms.feminins');
      expect(store.contenu('prenoms.feminins').first, premier);
      // Une relation : modifiée, puis retirée.
      await store.enregistrerRelation(const ModeleRelation(
          id: 'parent_enfant', type: TypeRelation.famille, a: {'F': 'maman', 'M': 'papa'}, b: {'F': 'fille', 'M': 'fils'}));
      expect(store.banque.relations.firstWhere((r) => r.id == 'parent_enfant').a['F'], 'maman');
      expect(store.banque.relations, hasLength(13));
      await store.retirerRelation('parent_enfant');
      expect(store.banque.relations, hasLength(12));
    });

    test('un 9e rôle signale ses 8 paires sans situation ; un rôle renommé garde les siennes', () async {
      SharedPreferences.setMockInitialValues({});
      final store = BanquesStore()..chargerDepuis(roles, evenements);
      final l = g.lieux.first;
      final neuf = [...l.roles, 'dompteur de puces'];
      expect(store.banque.pairesSansSituation(l.nom, l.roles), isEmpty);
      expect(store.banque.pairesSansSituation(l.nom, neuf), hasLength(8));
      await store.ecrireSituation(l.nom, 'dompteur de puces', l.roles.first, 'Une puce manque à l\'appel.');
      expect(store.banque.pairesSansSituation(l.nom, neuf), hasLength(7));
      expect(store.banque.situation(l.nom, l.roles.first, 'dompteur de puces'), 'Une puce manque à l\'appel.');
      await store.renommerRole(l.nom, l.roles.first, 'grand chef', l.roles);
      expect(store.banque.pairesSansSituation(l.nom, ['grand chef', ...l.roles.skip(1)]), isEmpty);
    });
  });

  group('le tirage des rôles', () {
    test('4 joueurs : 2 duos, 4 rôles du lieu et 4 prénoms différents, 2 relations, rien entre les duos', () {
      final tireur = TireurRoles(banque, hasard: Random(7));
      for (var i = 0; i < 800; i++) {
        final lieu = g.lieux[i % g.lieux.length];
        final x = tireur.tirer(
            lieu: lieu.nom, roles: lieu.roles, genres: List.filled(4, GenreDemande.peuImporte), situation: true);
        expect({for (final r in x.roles) r.prenom}, hasLength(4));
        expect({for (final r in x.roles) r.role}, hasLength(4));
        expect(lieu.roles, containsAll([for (final r in x.roles) r.role]));
        // Une relation par duo : il n'y a pas de place pour un lien entre duos.
        expect(x.duos, hasLength(2));
        for (var k = 0; k < 2; k++) {
          final d = x.duos[k];
          expect(d.relation, isNotNull);
          expect(d.type, d.relation!.type);
          expect(d.situation, banque.situation(lieu.nom, x.roles[2 * k].role, x.roles[2 * k + 1].role));
          final autres = [for (var j = 0; j < 4; j++) if (j ~/ 2 != k) x.roles[j].prenom];
          for (final p in autres) {
            expect(x.phraseRelation(k)!.split(RegExp(r"[ ,']")), isNot(contains(p)));
          }
        }
      }
    });

    test('en nombre impair, le dernier est seul ; sans demande, pas de situation', () {
      final tireur = TireurRoles(banque, hasard: Random(8));
      final l = g.lieux.first;
      for (final (n, duos) in [(1, 0), (2, 1), (3, 1), (5, 2), (6, 3)]) {
        final x = tireur.tirer(lieu: l.nom, roles: l.roles, genres: List.filled(n, GenreDemande.peuImporte));
        expect(x.duos, hasLength(duos));
        expect(x.seul, n.isOdd ? n - 1 : null);
        expect(x.duos.every((d) => d.situation.isEmpty), isTrue);
      }
    });

    test('la forme de la relation suit le genre du prénom', () {
      final tireur = TireurRoles(banque, hasard: Random(13));
      final l = g.lieux.first;
      for (var i = 0; i < 600; i++) {
        final x = tireur.tirer(lieu: l.nom, roles: l.roles, genres: List.filled(2, GenreDemande.peuImporte));
        final d = x.duos.single;
        for (final premier in [true, false]) {
          final moi = x.roles[premier ? 0 : 1];
          final cote = premier == d.premierEstA ? d.relation!.a : d.relation!.b;
          expect(d.relation!.forme(coteA: premier == d.premierEstA, feminin: moi.feminin), cote[moi.feminin ? 'F' : 'M']);
          if (!moi.feminin) {
            expect(banque.prenomsFeminins, isNot(contains(moi.prenom)));
            expect(x.phraseRelation(0, dePremier: premier), isNot(matches(RegExp('est (la|une) (sœur|mère|fille) '))));
          }
        }
      }
    });

    test('un rôle au nom féminin reçoit un prénom féminin, sauf « masculin » : alors un autre rôle', () {
      final tireur = TireurRoles(banque, hasard: Random(17));
      final lieux = [for (final l in g.lieux) if (l.roles.any(banque.estFeminin)) l];
      expect(lieux, isNotEmpty);
      var vus = 0;
      for (var i = 0; i < 1500; i++) {
        final l = lieux[i % lieux.length];
        final x = tireur.tirer(lieu: l.nom, roles: l.roles, genres: const [
          GenreDemande.peuImporte,
          GenreDemande.masculin,
          GenreDemande.peuImporte,
          GenreDemande.masculin,
        ]);
        for (final (j, r) in x.roles.indexed) {
          if (banque.estFeminin(r.role)) {
            vus++;
            expect(r.feminin, isTrue, reason: r.role);
            expect(banque.prenomsMasculins, isNot(contains(r.prenom)));
          }
          if (j.isOdd) expect(r.feminin, isFalse);
        }
      }
      expect(vus, greaterThan(50));
    });

    test('relancer un seul élément ; un nouveau rôle relit la situation', () {
      final l = g.lieux.first;
      final r = RolesController(
          banque: banque, nombre: 4, avecSituation: true, hasard: Random(4), historique: HistoriqueRoles())
        ..definirLieu(l.nom, l.roles);
      for (var i = 0; i < 60; i++) {
        final a = r.tirage;
        r.relancerRole(1);
        final b = r.tirage;
        expect(b.roles[1].role, isNot(a.roles[1].role));
        expect(b.roles[1].prenom, a.roles[1].prenom);
        expect(b.duos[0].situation, banque.situation(l.nom, b.roles[0].role, b.roles[1].role));
        expect(b.duos[1].situation, a.duos[1].situation);
        r.relancerPrenom(0);
        expect(r.tirage.roles[0].role, b.roles[0].role);
        expect(r.tirage.duos[0].situation, b.duos[0].situation);
        final c = r.tirage;
        r.relancerRelation(1);
        expect(r.tirage.duos[1].relation!.id, isNot(c.duos[1].relation!.id));
        expect(r.tirage.duos[0].relation!.id, c.duos[0].relation!.id);
        final d = r.tirage;
        r.relancerSituation(0);
        expect(r.tirage.duos[0].situation, isNot(d.duos[0].situation));
        expect([for (final x in r.tirage.roles) x.prenom], [for (final x in d.roles) x.prenom]);
        expect({for (final x in r.tirage.roles) x.role}, hasLength(4));
      }
    });

    test('un lieu tapé à la main : les rôles de secours, aucune situation', () {
      final r = RolesController(
          banque: banque, nombre: 2, avecSituation: true, hasard: Random(4), historique: HistoriqueRoles())
        ..definirLieu('La cave de tonton', const []);
      expect(r.lieuSansSituation, isTrue);
      expect(banque.rolesSecours, containsAll([for (final x in r.tirage.roles) x.role]));
      expect(r.tirage.duos.single.situation, isEmpty);
    });

    test('un tirage se relit ; celui de la 2.11 garde prénoms et rôles, pas ses liens', () {
      final l = g.lieux.first;
      final x = TireurRoles(banque, hasard: Random(6))
          .tirer(lieu: l.nom, roles: l.roles, genres: List.filled(5, GenreDemande.peuImporte), situation: true);
      final y = TirageRoles.depuisJson(jsonDecode(jsonEncode(x.versJson())) as Map<String, dynamic>);
      expect(y.versJson(), x.versJson());
      expect(y.phraseRelation(0), x.phraseRelation(0));
      final ancien = TirageRoles.depuisJson({
        'lieu': 'Supermarché',
        'roles': [
          {'prenom': 'Julie', 'feminin': true, 'metier': 'caissier', 'metier_affiche': 'caissière'},
          {'prenom': 'Kevin', 'feminin': false, 'metier': 'manager'},
        ],
        'liens': [
          {'a': 0, 'b': 1, 'type': 'collegues', 'modele': {'texte': 'collègues'}},
        ],
      });
      expect(ancien.roles.first.roleAccorde, 'caissière');
      expect(ancien.duos.single.relation, isNull);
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

    test('les rôles se mettent au féminin', () {
      for (final (m, f) in [
        ('serveur', 'serveuse'),
        ('directeur', 'directrice'),
        ('caissier', 'caissière'),
        ('chef cuisinier', 'cheffe cuisinière'),
        ('mariée', 'mariée'),
      ]) {
        expect(banque.feminin(m), f);
      }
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
      r.relancerRole(1);
      r.relancerRelation(0);
      r.relancerSituation(0);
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

    test('les duos l\'un après l\'autre : tout est retiré pendant la pause, la carte passe au duo suivant', () {
      final h = Horloge();
      final m = MinuteurController(horloge: h.call, periodique: false)..cloche = () async {};
      final r = RolesController(
          banque: banque, nombre: 4, avecSituation: true, hasard: Random(9), historique: HistoriqueRoles());
      final l = g.lieux.first;
      r.definirLieu(l.nom, l.roles);
      m.preparer(const ReglageMinuteur(dureeS: 180, tours: 4, pauseS: 20),
          roles: r, duosAlternes: true, auNouveauTour: (n) => r.definirLieu(g.lieux[n].nom, g.lieux[n].roles, force: true));
      expect(r.duoActif, 0);
      m.demarrer();
      h.avancer(180);
      m.rafraichir();
      expect((m.phase, r.duoActif, r.lieu), (PhaseMinuteur.pause, 1, g.lieux[2].nom));
      final t2 = r.tirage;
      h.avancer(20);
      m.rafraichir();
      expect((m.phase, m.tour), (PhaseMinuteur.jeu, 2));
      expect(r.tirage, same(t2), reason: 'un seul tirage par tour');
      expect(r.verrouille, isTrue);
      m.tourSuivant();
      expect((m.tour, r.duoActif, r.lieu), (3, 0, g.lieux[3].nom));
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
      // Sauf les marionnettes, les quatre réactions (des archétypes seuls) et
      // le maître et le serviteur (deux statuts, sans rôles).
      const sansRoles = {'marionnettes', 'quatre_reactions', 'maitre_valet'};
      for (final e in g.exercices.where((e) => e.lieu != ModeLieu.aucun && !sansRoles.contains(e.id))) {
        expect(e.roles, isTrue, reason: e.id);
      }
    });

    test('les 24 nouveaux exercices sont là, dans leurs thèmes (« Lieu, rôles, situation », doublon du Duo, est parti)', () {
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
        ('', 15),
        ('change', 10),
        ('trois_crans', 10),
        ('va_le_chercher', 12),
        ('evenement_d_abord', 15),
        ('long_form_test', 10),
      ]);
      expect(s.minutes, 78);
      // Le Duo (l'ancien « Lieu, rôles, situation ») s'ouvre depuis l'étape.
      expect(s.etapes[1].exerciceLie, 'destiny_duo');
      // Les tours tiennent dans l'étape, pauses comprises.
      expect({for (final e in s.etapes.where((e) => e.exerciceId.isNotEmpty)) e.exerciceId: g.exercice(e.exerciceId)!.minuteur.pourMinutes(e.minutes).tours}, {
        'crow_deux_repliques': 6,
        'change': 5,
        'trois_crans': 4,
        'va_le_chercher': 3,
        'evenement_d_abord': 8,
        'long_form_test': 1,
      });
    });

    test('la situation de départ : quatre exercices seulement', () {
      expect([for (final e in g.exercices) if (e.situation) e.id],
          ['crow_deux_repliques', 'long_form_test', 'niveaux_de_danger', 'le_ralenti']);
      expect(t.liste('roles.regles'), hasLength(5));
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
          'lib/presentation/troupe/echauffement_screen.dart',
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
