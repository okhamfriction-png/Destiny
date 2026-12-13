import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:destiny/application/exercices/musique_exercice.dart';
import 'package:destiny/application/exercices/seance_exercice_destiny.dart';
import 'package:destiny/application/minuteur/minuteur_controller.dart';
import 'package:destiny/application/son/conduite_son.dart';
import 'package:destiny/application/son/pack_audio.dart';
import 'package:destiny/application/son/reglages_regie_son.dart';
import 'package:destiny/domain/exercices/exercices_destiny.dart';
import 'package:destiny/domain/minuteur/reglage_minuteur.dart';
import 'package:destiny/domain/son/manifeste_audio.dart';
import 'package:destiny/domain/son/resolution_son.dart';
import 'package:flutter_test/flutter_test.dart';

import 'regie_son_test.dart' show LecteurFactice, fichiersDuManifeste;

class Horloge {
  DateTime t = DateTime(2026, 12, 13, 14);
  DateTime call() => t;
  void avancer(int s) => t = t.add(Duration(seconds: s));
}

/// La musique d'un exercice, menée par le chrono : rien sans acte, la
/// musique de l'acte choisi au départ, en pause et reprise avec lui,
/// coupée à la remise à zéro et à la fin.
void main() {
  late ManifesteAudio m;
  setUpAll(() {
    m = ManifesteAudio.depuisJson(
        jsonDecode(File('assets/data/destiny_audio.json').readAsStringSync()) as Map<String, dynamic>);
  });

  ({MusiqueExercice musique, List<String> journal}) creer() {
    final journal = <String>[];
    final musique = MusiqueExercice(
      pack: PackAudio.pourTests(m, IndexPack(fichiersDuManifeste(m))),
      valeurs: () => valeursPourExercice(ValeursRegieSon(), ReglagesExercicesDestiny()),
      fabrique: (b) => LecteurFactice(b, journal),
      // Le temps ne passe pas : la musique reste dans ses 20 premières
      // secondes, à plein volume (ensuite, comme dans Duo, elle descend et
      // s'arrête).
      attendre: (d) => d >= const Duration(seconds: 1) ? Completer<void>().future : Future<void>.value(),
    );
    return (musique: musique, journal: journal);
  }

  Future<void> laisserJouer() => Future<void>.delayed(Duration.zero);

  test('sans acte : le chrono part, aucune musique', () async {
    final (:musique, :journal) = creer();
    musique.lieuId = m.lieux.keys.first;
    final chrono = MinuteurController(periodique: false)..preparer(const ReglageMinuteur(dureeS: 60), musique: musique);
    chrono.demarrer();
    await laisserJouer();
    expect(musique.active, isFalse);
    expect(journal.where((x) => x.startsWith('${BusSon.musique.name}:jouer')), isEmpty);
    chrono.remettreAZero();
  });

  test('l\'acte 2 sur le lieu : elle part, se met en pause, repart et s\'arrête avec le chrono', () async {
    final (:musique, :journal) = creer();
    musique
      ..lieuId = m.lieux.keys.first
      ..acte = 2;
    final h = Horloge();
    final chrono = MinuteurController(horloge: h.call, periodique: false)
      ..preparer(const ReglageMinuteur(dureeS: 60), musique: musique);
    chrono.demarrer();
    await laisserJouer();
    expect(musique.joue, isTrue);
    expect(musique.conduite.lieuId, m.lieux.keys.first);
    expect(journal.where((x) => x.startsWith('musique:jouer')), isNotEmpty);
    chrono.mettreEnPause();
    await laisserJouer();
    expect(journal.last, 'musique:pause');
    chrono.reprendre();
    await laisserJouer();
    // Elle repart (puis, comme dans Duo, redescend : la pause a coupé son maximum).
    expect(journal.sublist(journal.lastIndexOf('musique:pause')), contains('musique:reprendre'));
    chrono.remettreAZero();
    await laisserJouer();
    expect(musique.joue, isFalse);

    // Jusqu'au bout : la musique s'arrête à la fin du chrono.
    chrono.demarrer();
    await laisserJouer();
    expect(musique.joue, isTrue);
    h.avancer(61);
    chrono.rafraichir();
    await laisserJouer();
    expect(chrono.phase, PhaseMinuteur.fini);
    expect(musique.joue, isFalse);
  });

  test('un autre exercice prend le minuteur : la musique du premier s\'arrête', () async {
    final (:musique, journal: _) = creer();
    musique
      ..lieuId = m.lieux.keys.first
      ..acte = 1;
    final chrono = MinuteurController(periodique: false)..preparer(const ReglageMinuteur(dureeS: 60), musique: musique);
    chrono.demarrer();
    await laisserJouer();
    expect(musique.joue, isTrue);
    chrono.preparer(const ReglageMinuteur(dureeS: 30), titre: 'Autre');
    expect(musique.joue, isFalse);
    expect(chrono.musique, isNull);
  });
}
