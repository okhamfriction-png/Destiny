import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/exercices/seance_exercice_destiny.dart';
import 'package:destiny/application/exercices/tour_des_lieux.dart';
import 'package:destiny/application/services/audio_service.dart';
import 'package:destiny/application/son/conduite_son.dart';
import 'package:destiny/application/son/lecteur_son.dart';
import 'package:destiny/application/son/pack_audio.dart';
import 'package:destiny/application/son/reglages_regie_son.dart';
import 'package:destiny/domain/entities/danger.dart';
import 'package:destiny/domain/exercices/exercices_destiny.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/troupe/annonce_destiny.dart';
import 'package:destiny/domain/son/manifeste_audio.dart';
import 'package:destiny/domain/son/resolution_son.dart';
import 'package:destiny/domain/troupe/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'regie_son_test.dart' show LecteurFactice, fichiersDuManifeste;

late ManifesteAudio m;
late List<Danger> dangers;

/// Un lecteur qui note, pour chaque volume réglé, l'instant (horloge
/// virtuelle du test).
class LecteurHorodate extends LecteurFactice {
  LecteurHorodate(super.bus, super.journal, this.horloge);

  final double Function() horloge;
  final List<(double, double)> courbe = [];

  @override
  Future<void> jouer(SourceSon source, {double volume = 1, bool boucle = false}) async {
    courbe.add((horloge(), volume));
    await super.jouer(source, volume: volume, boucle: boucle);
  }

  @override
  Future<void> regler(double volume) async {
    courbe.add((horloge(), volume));
    await super.regler(volume);
  }
}

/// Un exercice avec une horloge virtuelle : chaque attente fait avancer le
/// temps d'autant, tout de suite. Une attente d'une minute ou plus (les
/// délais de sécurité) ne se termine jamais.
({SeanceExerciceDestiny seance, Map<BusSon, LecteurHorodate> lecteurs, List<String> journal, double Function() t})
    exercice(
  ExerciceDestiny e, {
  int dureeS = 120,
  int acte = 1,
  int protagonistes = 4,
  List<String>? fichiers,
  ReglagesExercicesDestiny? reglages,
  int graine = 1,
}) {
  var t = 0.0;
  final journal = <String>[];
  final lecteurs = <BusSon, LecteurHorodate>{};
  final seance = SeanceExerciceDestiny(
    exercice: e,
    pack: PackAudio.pourTests(m, IndexPack(fichiers ?? fichiersDuManifeste(m))),
    regie: ValeursRegieSon(),
    reglages: reglages ?? ReglagesExercicesDestiny(),
    lieux: [for (final l in m.lieux.values) (id: l.id, nom: l.nom)],
    lieuId: 'casino',
    dureeS: dureeS,
    acte: acte,
    protagonistes: protagonistes,
    // Les niveaux viennent de la grammaire : ici, trois niveaux factices.
    dangers: [for (final d in dangers) d.copyWith(paliers: const ['1', '2', '3'])],
    muet: () => false,
    // Le son Destiny dure 12 s (le lecteur le dit, comme un vrai).
    fabrique: (b) => lecteurs[b] = LecteurHorodate(b, journal, () => t)
      ..dureeConnue = b == BusSon.destiny ? const Duration(seconds: 12) : null,
    attendre: (d) {
      if (d >= const Duration(seconds: 60)) return Future<void>.delayed(const Duration(days: 1));
      t += d.inMilliseconds / 1000;
      return Future<void>.value();
    },
    hasard: Random(graine),
    minuteur: false,
  );
  return (seance: seance, lecteurs: lecteurs, journal: journal, t: () => t);
}

/// Le volume de la courbe à l'instant [instant] (le dernier réglé avant).
double volumeA(List<(double, double)> courbe, double instant) {
  var v = 0.0;
  for (final (t, x) in courbe) {
    if (t <= instant + 1e-9) v = x;
  }
  return v;
}

Future<void> laisserTourner() async {
  for (var i = 0; i < 2000; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUpAll(() {
    m = ManifesteAudio.depuisJson(
        jsonDecode(File('assets/data/destiny_audio.json').readAsStringSync()) as Map<String, dynamic>);
    dangers = [
      for (final d in (jsonDecode(File('assets/data/dangers.json').readAsStringSync())['dangers'] as List))
        Danger.fromJson(d as Map<String, dynamic>),
    ];
  });

  group('les sons des exercices', () {
    test('le manifeste a la musique d\'entrée, le rire du DESTINY n°2, les trois survivants et la cloche', () {
      expect(m.version, 4);
      for (final code in [kCodeEntree, kCodeDestiny2, codeSurvivants(1), codeSurvivants(2), codeSurvivants(3), kCodeCloche]) {
        expect(m.sons[code]?.debut, isNotEmpty, reason: code);
      }
      expect(m.sons[kCodeEntree]!.reconnait('00 - Musique Destiny.mp3'), isTrue);
      expect(m.sons[kCodeEntree]!.reconnait('00 - Avant-spectacle - House of the Rising Sun.mp3'), isFalse);
      expect(m.sons['SURVIVANTS_2']!.reconnait('Survivants 2 - Deux survivront.mp3'), isTrue);
      // « Thriller » n'est que le nom des fichiers : ils servent pour tous les types.
      expect(m.sons[kCodeDestiny2]!.reconnait('Destiny 2 Thriller B5.mp3'), isTrue);
      // L'import du pack prend la cloche, posée à plat.
      expect(cheminDansPack(m, '/Volumes/ShikaZero/Spectacle/Bruitages/Cloche de fin d\'exercice.mp3'),
          'Bruitages/Cloche de fin d\'exercice.mp3');
    });

    test('les types de danger : « Survie » partout, et un type pour chaque danger actif', () {
      expect(TypeDanger.survie.style, 'Survie');
      expect(TypeDanger.deStyle('Survie / Dilemme'), TypeDanger.survie, reason: 'l\'ancien nom');
      expect(TypeDanger.deStyle('Fantastique'), isNull);
      expect(dangers.where((d) => d.style.contains('Dilemme') && d.style.contains('Survie')), isEmpty);
      expect(dangers.where((d) => d.style == 'Survie'), isNotEmpty);
      for (final d in dangers.where((d) => d.actif)) {
        expect(TypeDanger.deStyle(d.style), isNotNull, reason: d.id);
      }
    });
  });

  group('le spectacle', () {
    test('le DESTINY n°2 joue le même rire pour les trois types ; les deux autres, le son Destiny habituel', () async {
      for (final type in TypeDanger.values) {
        final d = dangers.firstWhere((x) => TypeDanger.deStyle(x.style) == type);
        final journal = <String>[];
        final conduite = ConduiteSon(
          pack: PackAudio.pourTests(m, IndexPack(fichiersDuManifeste(m))),
          reglages: ReglagesRegieSon(ValeursRegieSon()),
          muet: () => false,
          fabrique: (b) => LecteurFactice(b, journal)..dureeConnue = const Duration(seconds: 12),
          attendre: (d) =>
              d >= const Duration(seconds: 60) ? Future<void>.delayed(const Duration(days: 1)) : Future<void>.value(),
        );
        conduite.preparer(lieuId: 'eglise', dangerId: d.id, acte: 2);
        unawaited(conduite.destiny(2));
        await laisserTourner();
        expect(journal.firstWhere((j) => j.startsWith('destiny:jouer:')), startsWith('destiny:jouer:Bruitages/Destiny 2 '),
            reason: type.name);
        journal.clear();
        unawaited(conduite.destiny(3));
        await laisserTourner();
        expect(journal.firstWhere((j) => j.startsWith('destiny:jouer:')), 'destiny:jouer:${AudioService.stormAsset}');
        // Ni bruitage ni REVEAL ; sans survivants, rien sur la voie des effets.
        expect(journal.where((j) => j.startsWith('bruitage') || j.startsWith('stinger')), isEmpty);
      }
    });
  });

  group('la pause', () {
    test('pendant les 20 s à 100 %, la pause fige la musique ; à la reprise, elle repart et descend à 5 %', () async {
      final journal = <String>[];
      final lecteurs = <BusSon, LecteurFactice>{};
      var t = 0.0;
      var bloque = true;
      final conduite = ConduiteSon(
        pack: PackAudio.pourTests(m, IndexPack(fichiersDuManifeste(m))),
        reglages: ReglagesRegieSon(ValeursRegieSon()),
        muet: () => false,
        fabrique: (b) => lecteurs[b] = LecteurFactice(b, journal),
        // Le maintien de 20 s ne se termine pas tant que [bloque] : on met en
        // pause pendant.
        attendre: (d) async {
          if (d >= const Duration(seconds: 15) && bloque) return Completer<void>().future;
          t += d.inMilliseconds / 1000;
        },
      );
      conduite.preparer(lieuId: 'eglise', dangerId: 'incendie');
      unawaited(conduite.ouverture());
      await laisserTourner();
      final musique = lecteurs[BusSon.musique]!;
      expect(musique.volume, closeTo(1, 1e-9), reason: '100 % pendant le maintien');
      expect(conduite.phase, PhaseFluide.jeuMuet);
      await conduite.pause();
      expect(journal, contains('musique:pause'));
      expect(conduite.enPause, isTrue);
      expect(musique.actif, isTrue, reason: 'en pause, pas arrêtée');
      bloque = false;
      await conduite.reprendre();
      await laisserTourner();
      expect(journal, contains('musique:reprendre'));
      expect(musique.volume, closeTo(0.05, 1e-9), reason: 'elle a fini de descendre au fond');
      expect(t, greaterThanOrEqualTo(10), reason: 'la descente prend 10 s');
      expect(conduite.niveauMusique, closeTo(0.05, 1e-9));
      // Le fader de la table suit le volume réel.
      expect(conduite.volumeVisible(BusSon.musique).value, closeTo(0.05, 1e-9));
      // Bougé à la main, il donne son volume à la musique, tout de suite.
      await conduite.reglerVolumeManuel(BusSon.musique, 0.6);
      expect(musique.volume, closeTo(0.6, 1e-9));
      expect(conduite.volumeVisible(BusSon.musique).value, closeTo(0.6, 1e-9));
    });

    test('une pause pendant le son Destiny : à la reprise, il finit, puis la musique de l\'acte part', () async {
      final journal = <String>[];
      final lecteurs = <BusSon, LecteurFactice>{};
      final conduite = ConduiteSon(
        pack: PackAudio.pourTests(m, IndexPack(fichiersDuManifeste(m))),
        reglages: ReglagesRegieSon(ValeursRegieSon()),
        muet: () => false,
        fabrique: (b) => lecteurs[b] = LecteurFactice(b, journal),
        // Les délais de sécurité ne finissent jamais : la fin du son Destiny
        // vient du lecteur.
        attendre: (d) => d >= const Duration(seconds: 60) ? Completer<void>().future : Future<void>.value(),
      );
      conduite.preparer(lieuId: 'eglise', dangerId: 'incendie');
      unawaited(conduite.ouverture());
      await laisserTourner();
      final acte1 = lecteurs[BusSon.musique]!.enCours;
      expect(acte1, isNotNull);
      unawaited(conduite.destiny(1));
      await laisserTourner();
      expect(lecteurs[BusSon.destiny]!.actif, isTrue, reason: 'le son Destiny joue');
      // L'acte 1 est sorti sous le Destiny ; l'acte 2 n'est pas encore parti.
      expect(lecteurs[BusSon.musique]!.enCours, isNull);
      await conduite.pause();
      expect(journal, contains('destiny:pause'));
      expect(lecteurs[BusSon.destiny]!.actif, isTrue, reason: 'en pause, pas coupé');
      unawaited(conduite.reprendre());
      await laisserTourner();
      expect(journal, contains('destiny:reprendre'));
      lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      final acte2 = lecteurs[BusSon.musique]!.enCours;
      expect(acte2, isNotNull, reason: 'la musique de l\'acte 2 est partie après la pause');
      expect(acte2!.chemin, isNot(acte1!.chemin));
      expect(conduite.niveauMusique, closeTo(0.05, 1e-9), reason: 'puis elle est descendue au fond');
    });

    test('Stop arrête la musique, même pendant qu\'elle se lance', () async {
      final journal = <String>[];
      final lecteurs = <BusSon, LecteurFactice>{};
      final conduite = ConduiteSon(
        pack: PackAudio.pourTests(m, IndexPack(fichiersDuManifeste(m))),
        reglages: ReglagesRegieSon(ValeursRegieSon()),
        muet: () => false,
        fabrique: (b) => lecteurs[b] = LecteurFactice(b, journal),
        attendre: (d) => d >= const Duration(seconds: 15) ? Completer<void>().future : Future<void>.value(),
      );
      conduite.preparer(lieuId: 'eglise', dangerId: 'incendie');
      unawaited(conduite.ouverture());
      await conduite.stopTout();
      await laisserTourner();
      expect(lecteurs[BusSon.musique]!.actif, isFalse);
      expect(conduite.niveauMusique, 0);
    });
  });

  group('les règles', () {
    test('le dé du danger du spectacle : un type, puis un danger jouable de ce type', () {
      // Les niveaux viennent de la grammaire : ici, trois niveaux factices.
      final jouables = [for (final d in dangers) d.copyWith(paliers: const ['1', '2', '3'])];
      for (var i = 0; i < 40; i++) {
        final r = tirerDanger(jouables, hasard: Random(i));
        expect(r.danger, isNotNull);
        expect(r.danger!.actif, isTrue);
        expect(r.danger!.paliers, hasLength(3));
        expect(TypeDanger.deStyle(r.danger!.style), r.type);
        final autre = tirerDanger(jouables, type: r.type, sauf: r.danger!.id, hasard: Random(i));
        expect(autre.type, r.type);
        expect(autre.danger!.id, isNot(r.danger!.id));
      }
      expect(tirerDanger(const []).danger, isNull);
      // Sans ses trois niveaux, un danger ne se joue pas.
      expect(tirerDanger(dangers).danger, isNull);
    });

    test('les survivants : seulement 1, 2 ou 3, et jamais tous les protagonistes', () {
      expect(survivantsPossibles(2), [1]);
      expect(survivantsPossibles(3), [1, 2]);
      expect(survivantsPossibles(4), [1, 2, 3]);
      for (var n = 4; n <= 8; n++) {
        expect(survivantsPossibles(n), [1, 2, 3]);
      }
      expect(survivantsPossibles(1), isEmpty);
      for (var joueurs = 2; joueurs <= 8; joueurs++) {
        final vus = <int>{};
        for (var graine = 0; graine < 200; graine++) {
          final n = tirerSurvivants(joueurs, hasard: Random(graine))!;
          expect(n, inInclusiveRange(1, 3));
          expect(n, lessThan(joueurs), reason: 'jamais tous : $joueurs joueurs');
          vus.add(n);
        }
        expect(vus, survivantsPossibles(joueurs).toSet(), reason: 'chaque nombre sort ($joueurs joueurs)');
      }
      expect(tirerSurvivants(1), isNull);
      final s = SessionTroupe(id: 'x', date: DateTime(2026))..survivants = '2';
      expect(SessionTroupe.depuisJson(s.versJson()).survivants, '2');
    });

    test('les annonces : affichées, jamais dites ; les trois phrases des survivants', () {
      const textes = {
        'annonce.survivants_1': 'Un seul survivra.',
        'annonce.survivants_2': 'Deux survivront.',
        'annonce.survivants_3': 'Trois survivront.',
      };
      String t(String cle, [Map<String, String> v = const {}]) => textes[cle]!;
      const danger = AnnonceDestiny(niveau: PalierId.enferme, danger: 'Une prise d\'otage');
      expect(danger.phrase(t), 'Une prise d\'otage');
      expect(danger.titre(), 'Il enferme');
      expect(danger.duree, const Duration(seconds: 10));
      const envahit = AnnonceDestiny(niveau: PalierId.envahit);
      expect(envahit.phrase(t), 'Il envahit');
      expect(envahit.titre(), isEmpty);
      expect(envahit.duree, const Duration(seconds: 5));
      for (final (n, attendu) in [(1, 'Un seul survivra.'), (2, 'Deux survivront.'), (3, 'Trois survivront.')]) {
        final a = AnnonceDestiny(niveau: PalierId.tue, survivants: n);
        // « Il tue », puis le chiffre.
        expect(a.phrase(t), 'Il tue');
        expect(a.titre(), isEmpty);
        expect(a.phrase(t, chiffre: true), attendu);
        expect(a.titre(chiffre: true), 'Il tue');
        expect(codeSurvivants(n), 'SURVIVANTS_$n');
      }
      // Les textes de l'appli ont bien ces trois phrases.
      final vrais = jsonDecode(File('assets/data/destiny_textes.json').readAsStringSync())['annonce'] as Map;
      expect(vrais, textes.map((k, v) => MapEntry(k.split('.').last, v)));
    });

    test('les moments des trois DESTINY du long form : 10, 22 et 37 min, au prorata de la durée', () {
      expect(ReglagesExercicesDestiny().momentsDestinyMin, [10, 22, 37]);
      const base = [10.0, 22.0, 37.0];
      expect(momentsAuProrata(base, 2700, 2700), [600, 1320, 2220]);
      // Un long form raccourci à 6 min : 1 min 20, 2 min 56, 4 min 56.
      expect(momentsAuProrata(base, 2700, 360), [80, 176, 296]);
      // Toujours dans l'ordre et dans la durée, même très court.
      expect(momentsAuProrata(base, 2700, 3), [1, 2, 2]);
    });

    test('les réglages se relisent, et une valeur absente garde son défaut', () {
      final r = ReglagesExercicesDestiny()
        ..maintienS = 15
        ..dureesS[ExerciceDestiny.trio] = 600
        ..momentsDestinyMin = [8, 20, 35];
      final relu = ReglagesExercicesDestiny.depuisJson(jsonDecode(jsonEncode(r.versJson())) as Map<String, dynamic>);
      expect(relu.maintienS, 15);
      expect(relu.descenteS, 10);
      expect(relu.dureeDe(ExerciceDestiny.trio), 600);
      expect(relu.dureeDe(ExerciceDestiny.duo), 120);
      expect(relu.momentsDestinyMin, [8, 20, 35]);
      final vide = ReglagesExercicesDestiny.depuisJson({});
      expect(vide.fondMinute, 0);
      expect(vide.fondLongForm, 0.05);
      expect(vide.dureeDe(ExerciceDestiny.trio), 480);
      expect(vide.dureeDe(ExerciceDestiny.longForm), 2700);
      // L'ancien réglage d'avant la 2.10.0 (le n°3 à 40 min) est oublié : 37.
      final ancien = ReglagesExercicesDestiny.depuisJson({
        'moments_destiny_min': [10, 22, 40],
      });
      expect(ancien.momentsDestinyMin, [10, 22, 37]);
    });

    test('les exercices ne touchent pas à la régie : pas d\'ambiance', () {
      final regie = ValeursRegieSon()..maintienDestiny = 15;
      final v = valeursPourExercice(regie, ReglagesExercicesDestiny()..fondMinute = 0.05);
      expect(v.fluide, isTrue);
      expect(v.maintienOuverture, 20);
      expect(v.maintienDestiny, 20);
      expect(v.descenteFond, 10);
      expect(v.niveauFond, [0.05, 0.05, 0.05, 0.05]);
      expect(v.ambianceApresMusique, isFalse);
      expect(regie.maintienDestiny, 15, reason: 'la régie du spectacle est intacte');
      expect(v.boucle, isFalse);
      expect(valeursPourExercice(regie, ReglagesExercicesDestiny()).niveauFond, [0, 0, 0, 0]);
      // Le long form : 5 % de fond, en boucle jusqu'au DESTINY suivant.
      final lf = valeursPourExercice(regie, ReglagesExercicesDestiny(), longForm: true);
      expect(lf.niveauFond, [0.05, 0.05, 0.05, 0.05]);
      expect(lf.boucle, isTrue);
    });
  });

  group('l\'exercice minuté', () {
    test('la musique de l\'acte tient 20 s, descend en 10 s jusqu\'à 0 %, puis s\'arrête', () async {
      final x = exercice(ExerciceDestiny.duo, acte: 2);
      await x.seance.lancer();
      await laisserTourner();
      final musique = x.lecteurs[BusSon.musique]!;
      final chemin = resoudreMusique(m, x.seance.pack.index, 'casino', 2).chemin!;
      expect(x.journal.first, 'musique:jouer:$chemin', reason: 'la musique de l\'acte choisi');
      final c = musique.courbe;
      expect(volumeA(c, 0), closeTo(1, 1e-9), reason: 'tout de suite à 100 %');
      expect(volumeA(c, 19.9), closeTo(1, 1e-9));
      expect(volumeA(c, 25), closeTo(0.5, 0.02));
      expect(volumeA(c, 30.01), 0);
      expect(x.journal.last, 'musique:arreter');
    });

    test('sans musique (acte 0) : aucune musique ne part, le chrono tourne et la cloche sonne', () async {
      final x = exercice(ExerciceDestiny.duo, acte: 0, dureeS: 2);
      await x.seance.lancer();
      await laisserTourner();
      expect(x.journal.where((j) => j.startsWith('musique:jouer:')), isEmpty);
      expect(x.seance.enCours, isTrue);
      x.seance.tic();
      x.seance.tic();
      await laisserTourner();
      expect(x.seance.fini, isTrue);
      expect(x.journal.where((j) => j.contains('Cloche')), hasLength(1));
    });

    test('à zéro, la cloche sonne une fois', () async {
      final x = exercice(ExerciceDestiny.duo, dureeS: 3);
      await x.seance.lancer();
      await laisserTourner();
      for (var i = 0; i < 3; i++) {
        x.seance.tic();
      }
      await laisserTourner();
      expect(x.seance.fini, isTrue);
      final cloches = x.journal.where((j) => j.startsWith('stinger:jouer:') && j.contains('Cloche')).toList();
      expect(cloches, hasLength(1));
      x.seance.tic();
      await laisserTourner();
      expect(x.journal.where((j) => j.contains('Cloche')), hasLength(1));
    });

    test('pack pas réimporté : sans la cloche, rien ne sonne (aucun bruitage à la place), avec un message', () async {
      final sansCloche = fichiersDuManifeste(m).where((f) => !f.contains('Cloche')).toList();
      final x = exercice(ExerciceDestiny.duo, dureeS: 1, fichiers: sansCloche);
      await x.seance.lancer();
      x.seance.tic();
      await laisserTourner();
      expect(x.journal.where((j) => j.startsWith('stinger')), isEmpty);
      expect(x.seance.packIncomplet, isTrue);
    });

    test('les lieux tournent : tous passent avant qu\'un seul revienne, même après un redémarrage', () async {
      SharedPreferences.setMockInitialValues({});
      final lieux = [for (final l in m.lieux.values) (id: l.id, nom: l.nom)];
      final passes = <String>[];
      var tour = TourDesLieux();
      for (var i = 0; i < lieux.length; i++) {
        if (i == 15) {
          await laisserTourner();
          tour = TourDesLieux();
          await tour.charger();
        }
        passes.add(tour.tirer(lieux, sauf: passes.lastOrNull)!);
      }
      expect(passes.toSet(), hasLength(40));
      // Le tour recommence, sans redonner le dernier lieu.
      expect(tour.tirer(lieux, sauf: passes.last), isNot(passes.last));
    });

    test('Nouveau lieu : un autre lieu, et ça repart', () async {
      final x = exercice(ExerciceDestiny.duo);
      await x.seance.lancer();
      await x.seance.nouveauLieu();
      await laisserTourner();
      expect(x.seance.lieuId, isNot('casino'));
      expect(x.seance.reste, 120);
    });
  });

  group('le long form', () {
    test(
        'les trois DESTINY, comme au spectacle : le danger (Il enferme), le rire DESTINY2 (Il envahit), '
        'le Storm puis les survivants (Il tue) ; rien n\'est dit, aucun bruitage', () async {
      final x = exercice(ExerciceDestiny.longForm, dureeS: 360, protagonistes: 5);
      final rituels = <RituelExercice>[];
      x.seance.auRituel = rituels.add;
      expect(x.seance.moments, [80, 176, 296]);
      await x.seance.lancer();
      await laisserTourner();
      // Acte 1 : 20 s, puis 10 s jusqu'à 5 %, et elle continue.
      final musique = x.lecteurs[BusSon.musique]!;
      expect(volumeA(musique.courbe, 31), closeTo(0.05, 1e-9));
      expect(x.journal, isNot(contains('musique:arreter')));

      for (var s = 0; s < 80; s++) {
        x.seance.tic();
      }
      await laisserTourner();
      expect(x.seance.destinyFaits, 1);
      expect(x.seance.danger, isNotNull);
      expect(rituels.single.annonce.niveau, PalierId.enferme);
      expect(rituels.single.annonce.danger, x.seance.danger!.name);
      expect(x.journal, contains('destiny:jouer:${AudioService.stormAsset}'));

      x.journal.clear();
      await x.seance.destinyMaintenant();
      await laisserTourner();
      expect(rituels.last.annonce.niveau, PalierId.envahit);
      expect(x.journal.firstWhere((j) => j.startsWith('destiny:jouer:')), startsWith('destiny:jouer:Bruitages/Destiny 2 '));
      final acte3 = resoudreMusique(m, x.seance.pack.index, 'casino', 3).chemin!;
      expect(x.journal, contains('musique:jouer:$acte3'));

      x.journal.clear();
      unawaited(x.seance.destinyMaintenant());
      await laisserTourner();
      final n = x.seance.survivants!;
      expect(n, inInclusiveRange(1, 3));
      expect(rituels.last.annonce.niveau, PalierId.tue);
      expect(rituels.last.annonce.survivants, n);
      expect(rituels.last.momentChiffre, isNotNull);
      expect(x.journal, contains(startsWith('stinger:jouer:Bruitages/Survivants $n - ')));
      expect(x.seance.destinyFaits, 3);
      expect(x.seance.prochainDestiny, isNull);
      expect(x.journal.where((j) => j.startsWith('bruitage') || j.contains('_to_delete')), isEmpty);
    });

    test('les survivants du long form : 1, 2 ou 3, jamais tous les protagonistes', () async {
      for (var p = 2; p <= 8; p++) {
        for (var graine = 0; graine < 20; graine++) {
          final x = exercice(ExerciceDestiny.longForm, dureeS: 360, protagonistes: p, graine: graine);
          await x.seance.lancer();
          for (var i = 0; i < 3; i++) {
            unawaited(x.seance.destinyMaintenant());
            await laisserTourner();
          }
          final n = x.seance.survivants!;
          expect(n, inInclusiveRange(1, 3));
          expect(n, lessThan(p));
        }
      }
    });

    test('à la fin : le fondu de fin, pas de cloche', () async {
      final x = exercice(ExerciceDestiny.longForm, dureeS: 360);
      await x.seance.lancer();
      for (var s = 0; s < 360; s++) {
        x.seance.tic();
        if (s % 40 == 0) await laisserTourner();
      }
      await laisserTourner();
      expect(x.seance.fini, isTrue);
      expect(x.seance.destinyFaits, 3);
      expect(x.journal.where((j) => j.contains('Cloche')), isEmpty);
    });
  });
}
