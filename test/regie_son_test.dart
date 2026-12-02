import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/son/conduite_son.dart';
import 'package:destiny/application/son/lecteur_son.dart';
import 'package:destiny/application/son/pack_audio.dart';
import 'package:destiny/application/son/reglages_regie_son.dart';
import 'package:destiny/domain/son/manifeste_audio.dart';
import 'package:destiny/domain/son/nfc.dart';
import 'package:destiny/domain/son/resolution_son.dart';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_test/flutter_test.dart';

late ManifesteAudio m;

/// Le dossier « Bruitages » du NAS, à plat (2 décembre 2026) : les sons des
/// rituels et la musique d'entrée à la racine, la copie du Storm, la musique
/// d'avant-spectacle (régie seulement), et les anciens bruitages rangés dans
/// « _to_delete ».
const List<String> kBruitagesDuNas = [
  'Bruitages/00 - Avant-spectacle - House of the Rising Sun.mp3',
  'Bruitages/00 - Musique Destiny.mp3',
  'Bruitages/Cloche de fin d\'exercice.mp3',
  'Bruitages/Destiny 1 et 3 - DestinyStorm.mp3',
  'Bruitages/Destiny 2 Thriller B5.mp3',
  'Bruitages/Destiny 2 Thriller B6.mp3',
  'Bruitages/Survivants 1 - Un seul survivra.mp3',
  'Bruitages/Survivants 2 - Deux survivront.mp3',
  'Bruitages/Survivants 3 - Trois survivront.mp3',
  'Bruitages/_to_delete/ALARME - Alarme générique/1 - CRYO-SFX-Alarm.ogg',
  'Bruitages/_to_delete/REVEAL - Stingers de révélation du danger/1 - Stinger.ogg',
];

/// Les fichiers du pack tel qu'il est sur le NAS : les musiques que décrit
/// le manifeste, et le dossier « Bruitages ».
List<String> fichiersDuManifeste(ManifesteAudio m) => {
      for (final l in m.lieux.values) ...[for (final x in l.musiques.values) x.fichier],
      ...kBruitagesDuNas,
    }.toList();

/// La forme NFD d'un texte (é → e + accent combinant), comme macOS l'écrit.
String nfd(String s) => s
    .replaceAll('É', 'É')
    .replaceAll('é', 'é')
    .replaceAll('è', 'è')
    .replaceAll('ê', 'ê')
    .replaceAll('ô', 'ô')
    .replaceAll('î', 'î');

/// Un lecteur qui note ce qu'on lui demande ; sa fin se déclenche à la main.
class LecteurFactice extends LecteurSon {
  LecteurFactice(this.bus, this.journal);

  final BusSon bus;
  final List<String> journal;
  SourceSon? _enCours;
  double _volume = 1;
  Completer<void> _fin = Completer<void>()..complete();
  Duration? dureeConnue;

  @override
  SourceSon? get enCours => _enCours;

  @override
  double get volume => _volume;

  @override
  Future<void> get fin => _fin.future;

  /// La dernière piste lancée tourne en boucle.
  bool enBoucle = false;

  @override
  Future<void> jouer(SourceSon source, {double volume = 1, bool boucle = false}) async {
    if (!_fin.isCompleted) _fin.complete();
    _fin = Completer<void>();
    _enCours = source;
    _volume = volume;
    enBoucle = boucle;
    journal.add('${bus.name}:jouer:${source.chemin}');
    notifyListeners();
  }

  /// Chaque volume réglé, dans l'ordre (fondus et atténuation).
  final List<double> volumes = [];

  @override
  Future<void> regler(double volume) async {
    _volume = volume;
    volumes.add(volume);
  }

  @override
  Future<void> arreter() async {
    if (_enCours != null) journal.add('${bus.name}:arreter');
    _enCours = null;
    if (!_fin.isCompleted) _fin.complete();
  }

  bool _pause = false;

  @override
  bool get enPause => _pause;

  @override
  Future<void> pause() async {
    if (_enCours == null) return;
    _pause = true;
    journal.add('${bus.name}:pause');
  }

  @override
  Future<void> reprendre() async {
    if (!_pause) return;
    _pause = false;
    journal.add('${bus.name}:reprendre');
  }

  /// La piste arrive à sa fin naturelle.
  void finir() {
    _enCours = null;
    if (!_fin.isCompleted) _fin.complete();
  }

  @override
  Future<Duration?> duree() async => dureeConnue;
}

/// La régie d'avant la 2.7.0 : maintien 15 s (30 s à l'ouverture), descente
/// en 3 s vers 40 % ; en fluide, le fond en boucle. Les tests des séquences
/// la gardent ; les valeurs d'aujourd'hui ont leur propre test.
ValeursRegieSon ancienneRegie({bool fluide = false}) => ValeursRegieSon()
  ..musiqueApresDestiny = false
  ..maintienDestiny = 15
  ..maintienOuverture = 30
  ..descenteFond = 3
  ..niveauFond = [0.4, 0.4, 0.4, 0.4]
  ..volumeActe = [0.7, 0.7, 0.7, 0.7]
  ..boucle = fluide;

/// Aucun bruitage dans le journal : ni voie de bruitage (il n'y en a plus),
/// ni ancien code, ni REVEAL, ni rien de « _to_delete ».
bool sansBruitage(List<String> journal) =>
    !journal.any((e) => e.contains('_to_delete') || e.contains('REVEAL') || e.startsWith('bruitage'));

/// Laisse tourner les tâches en attente (les fondus des tests sont immédiats).
Future<void> laisserTourner() async {
  for (var i = 0; i < 400; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Le temps d'un testWidgets, en secondes : l'instant où chaque entrée du
/// journal est apparue.
class Chrono {
  Chrono(this.journal);

  final List<String> journal;
  double t = 0;
  final List<double> instants = [];

  DateTime maintenant() => DateTime(2026).add(Duration(milliseconds: (t * 1000).round()));

  void _noter() {
    while (instants.length < journal.length) {
      instants.add(t);
    }
  }

  /// Avance de [secondes], par pas de 100 ms.
  Future<void> avancer(WidgetTester tester, double secondes) async {
    await tester.pump();
    _noter();
    for (var i = 0; i < (secondes * 10).round(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
      t += 0.1;
      _noter();
    }
  }

  /// L'instant de la première entrée qui commence par [debut] (null : aucune).
  double? quand(String debut) {
    final i = journal.indexWhere((e) => e.startsWith(debut));
    return i < 0 ? null : instants[i];
  }
}

/// Une conduite branchée sur des lecteurs factices. Les attentes sont
/// immédiates, sauf le délai de sécurité : on attend vraiment la fin des sons.
({ConduiteSon conduite, Map<BusSon, LecteurFactice> lecteurs, List<String> journal}) conduiteDeTest({
  List<String>? fichiers,
  ValeursRegieSon? valeurs,
  bool Function()? muet,
  bool vraiTemps = false,
  String Function(int acte)? choixSansPack,
  bool fluide = false,
  DateTime Function()? maintenant,
}) {
  // Par défaut, l'enchaînement classique : ces tests gardent la séquence
  // d'avant le mode fluide, à l'identique.
  final v = (valeurs ?? (ancienneRegie(fluide: fluide)..sansCourbes()))..fluide = fluide;
  final journal = <String>[];
  final lecteurs = <BusSon, LecteurFactice>{};
  final conduite = ConduiteSon(
    pack: PackAudio.pourTests(m, IndexPack(fichiers ?? fichiersDuManifeste(m))),
    // L'atténuation progressive coupe la musique tout de suite quand les
    // attentes sont immédiates : elle a son propre test.
    reglages: ReglagesRegieSon(v),
    muet: muet,
    fabrique: (b) => lecteurs[b] = LecteurFactice(b, journal),
    // vraiTemps : les vrais délais (Future.delayed), menés par l'horloge d'un
    // testWidgets.
    attendre:
        vraiTemps ? null : (d) => d >= const Duration(seconds: 60) ? Completer<void>().future : Future<void>.value(),
    hasard: Random(1),
    choixSansPack: choixSansPack,
    maintenant: maintenant,
  );
  return (conduite: conduite, lecteurs: lecteurs, journal: journal);
}

void main() {
  setUpAll(() {
    m = ManifesteAudio.depuisJson(
        jsonDecode(File('assets/data/destiny_audio.json').readAsStringSync()) as Map<String, dynamic>);
  });

  group('manifeste', () {
    test('se lit en entier : les 40 lieux, la musique d\'entrée et les sons des rituels, plus aucun bruitage', () {
      expect(m.version, 4);
      expect(m.lieux, hasLength(40));
      expect(m.sons.keys, unorderedEquals([
        'INTRO_DESTINY',
        'DESTINY2',
        'SURVIVANTS_1',
        'SURVIVANTS_2',
        'SURVIVANTS_3',
        'FIN_EXERCICE',
      ]));
      final lieux = (jsonDecode(File('assets/data/locations.json').readAsStringSync())['locations'] as List)
          .map((x) => x['id'] as String)
          .toSet();
      expect(m.lieux.keys.toSet().difference(lieux), isEmpty);
      final brut = jsonDecode(File('assets/data/destiny_audio.json').readAsStringSync()) as Map<String, dynamic>;
      expect(brut.keys, isNot(contains('dangers')));
      expect(brut.keys, isNot(contains('reveal')));
      expect(brut.keys, isNot(contains('sons_vides_et_remplacements')));
      // Les musiques sont toutes en MP3.
      for (final l in m.lieux.values) {
        for (final x in l.musiques.values) {
          expect(x.fichier, endsWith('.mp3'), reason: l.id);
        }
      }
    });
  });

  group('NFC', () {
    test('recompose les noms venus de macOS', () {
      expect(nfc('Église'), 'Église');
      expect(nfc('Aéroport'), 'Aéroport');
      expect(nfc('Église'), 'Église');
      expect(nfc(''), '');
    });
  });

  group('résolution d\'une musique', () {
    test('musique propre : le nom attendu', () {
      final r = resoudreMusique(m, IndexPack(fichiersDuManifeste(m)), 'eglise', 2);
      expect(r.origine, OrigineMusique.nomAttendu);
      expect(r.chemin, endsWith('Destiny Acte 2 - 40 - Église.mp3'));
      expect(r.propre, isTrue);
    });

    test('nom en NFD sur le disque : retrouvé, et le chemin réel est rendu', () {
      final chemins = [for (final c in fichiersDuManifeste(m)) nfd(c)];
      final r = resoudreMusique(m, IndexPack(chemins), 'eglise', 1);
      expect(r.origine, OrigineMusique.nomAttendu);
      expect(r.chemin, nfd('Musiques Destiny/Mystère - Église/Destiny Intro 40 - Église.mp3'));
    });

    test('lieu sans musique propre : celle de sa famille', () {
      final r = resoudreMusique(m, IndexPack(fichiersDuManifeste(m)), 'aeroport', 3);
      expect(r.origine, OrigineMusique.famille);
      expect(r.chemin, contains('Avion en vol'));
      // Sans repli sur la famille : silence.
      expect(resoudreMusique(m, IndexPack(fichiersDuManifeste(m)), 'aeroport', 3, repliFamille: false).chemin, isNull);
    });

    test('une musique propre déposée plus tard est prise d\'office, où qu\'elle soit', () {
      final r = resoudreMusique(
        m,
        IndexPack([...fichiersDuManifeste(m), 'Musiques Destiny/Nouveautés/Destiny Acte 3 - 03 - Aéroport.mp3']),
        'aeroport',
        3,
      );
      expect(r.origine, OrigineMusique.nomAttendu);
      expect(r.chemin, 'Musiques Destiny/Nouveautés/Destiny Acte 3 - 03 - Aéroport.mp3');
    });

    test('le nom attendu en .m4a (téléchargé de Suno) vaut le .mp3, le .mp3 passe avant', () {
      const m4a = 'Musiques Destiny/Transports - Aéroport/Destiny Acte 3 - 03 - Aéroport.m4a';
      final r = resoudreMusique(m, IndexPack([...fichiersDuManifeste(m), m4a]), 'aeroport', 3);
      expect(r.origine, OrigineMusique.nomAttendu);
      expect(r.chemin, m4a);
      const mp3 = 'Musiques Destiny/Nouveautés/Destiny Acte 3 - 03 - Aéroport.mp3';
      expect(resoudreMusique(m, IndexPack([...fichiersDuManifeste(m), m4a, mp3]), 'aeroport', 3).chemin, mp3);
    });

    test('fichier absent : silence, sans plantage', () {
      expect(resoudreMusique(m, IndexPack.vide, 'eglise', 1).chemin, isNull);
      expect(resoudreMusique(m, IndexPack(fichiersDuManifeste(m)), 'lieu_inconnu', 1).chemin, isNull);
      expect(resoudreMusique(m, IndexPack(fichiersDuManifeste(m)), 'eglise', 9).chemin, isNull);
    });
  });

  group('les sons des rituels', () {
    test('reconnus par le début de leur nom, à la racine de « Bruitages », sans tenir compte des majuscules', () {
      final idx = IndexPack(fichiersDuManifeste(m));
      // Un seul rire pour le DESTINY n°2 : tous les « Destiny 2 … », quel que
      // soit le nom du type (« Thriller » n'est que leur nom).
      expect(candidatsSon(m, idx, 'DESTINY2'),
          ['Bruitages/Destiny 2 Thriller B5.mp3', 'Bruitages/Destiny 2 Thriller B6.mp3']);
      expect(candidatsSon(m, IndexPack(['Bruitages/Destiny 2 Catastrophe A1.mp3']), 'DESTINY2'), hasLength(1));
      expect(candidatsSon(m, idx, 'INTRO_DESTINY'), ['Bruitages/00 - Musique Destiny.mp3']);
      for (var n = 1; n <= 3; n++) {
        expect(candidatsSon(m, idx, 'SURVIVANTS_$n'), [startsWith('Bruitages/Survivants $n - ')]);
      }
      expect(candidatsSon(m, idx, 'FIN_EXERCICE'), ['Bruitages/Cloche de fin d\'exercice.mp3']);
      expect(candidatsSon(m, IndexPack(['Bruitages/destiny 2 THRILLER z.mp3']), 'DESTINY2'), hasLength(1));
      // Rien ne prend la copie du Storm, la musique d'avant-spectacle, ni ce
      // qui est rangé dans un sous-dossier.
      final pris = {for (final c in m.sons.keys) ...candidatsSon(m, idx, c)};
      expect(pris, isNot(contains('Bruitages/Destiny 1 et 3 - DestinyStorm.mp3')));
      expect(pris.where((c) => c.contains('Avant-spectacle')), isEmpty);
      expect(pris.where((c) => c.contains('_to_delete')), isEmpty);
      expect(candidatsSon(m, IndexPack(['Bruitages/Rires/Destiny 2 Thriller A1.mp3']), 'DESTINY2'), isEmpty);
      // Les anciens codes par type n'existent plus.
      for (final ancien in ['DESTINY2_CATASTROPHE', 'DESTINY2_THRILLER', 'DESTINY2_SURVIE']) {
        expect(m.sons, isNot(contains(ancien)));
      }
    });

    test('plusieurs fichiers : un au hasard ; aucun : rien', () {
      final idx = IndexPack(fichiersDuManifeste(m));
      final tires = {
        for (var i = 0; i < 30; i++) resoudreCode(m, idx, 'DESTINY2', hasard: Random(i))!.chemin,
      };
      expect(tires, {'Bruitages/Destiny 2 Thriller B5.mp3', 'Bruitages/Destiny 2 Thriller B6.mp3'});
      expect(resoudreCode(m, IndexPack.vide, 'SURVIVANTS_1'), isNull);
      expect(resoudreCode(m, idx, 'ALARME'), isNull, reason: 'les anciens codes n\'existent plus');
    });
  });

  group('import et bilan', () {
    test('l\'import lit « Bruitages » à plat, ignore « _to_delete » et préfère le MP3 au .m4a', () {
      expect(cheminDansPack(m, 'Spectacle/Musiques Destiny/Mystère - Église/a.mp3'),
          'Musiques Destiny/Mystère - Église/a.mp3');
      // Les sons des rituels, à la racine de « Bruitages », reconnus par leur nom.
      expect(cheminDansPack(m, '/Volumes/X/Spectacle/Bruitages/Destiny 2 Thriller B5.mp3'),
          'Bruitages/Destiny 2 Thriller B5.mp3');
      expect(cheminDansPack(m, 'Spectacle/Bruitages/Survivants 2 - Deux survivront.mp3'),
          'Bruitages/Survivants 2 - Deux survivront.mp3');
      expect(cheminDansPack(m, 'Spectacle/Bruitages/Cloche de fin d\'exercice.mp3'),
          'Bruitages/Cloche de fin d\'exercice.mp3');
      expect(cheminDansPack(m, 'Spectacle/Bruitages/00 - Musique Destiny.mp3'), 'Bruitages/00 - Musique Destiny.mp3');
      // Pas la copie du Storm, ni la musique d'avant-spectacle, ni un ancien
      // bruitage, ni « _to_delete ».
      expect(cheminDansPack(m, 'Spectacle/Bruitages/Destiny 1 et 3 - DestinyStorm.mp3'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/00 - Avant-spectacle - House of the Rising Sun.mp3'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/ALARME - a/1 - x.ogg'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/_to_delete/ALARME - a/1 - x.ogg'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/_to_delete/Destiny 2 Thriller A1.mp3'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Musiques Destiny/_to_delete/Destiny Intro 40 - Église.mp3'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/Sonniss GDC 2026/pack.ogg'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/Bruitages_Destiny.md'), isNull);
      expect(cheminDansPack(m, 'Spectacle/8 Octobre 2026/rush.mp3'), isNull);
      expect(cheminDansPack(m, '__MACOSX/Bruitages/._Destiny 2 Thriller B5.mp3'), isNull);
      expect(cheminDansPack(m, 'Spectacle/Bruitages/../../etc/Survivants 1.mp3'), isNull);
      // Le MP3 passe avant son double .m4a, dans le même dossier.
      const mp3 = 'Musiques Destiny/Mystère - Église/Destiny Intro 40 - Église.mp3';
      const m4a = 'Musiques Destiny/Mystère - Église/Destiny Intro 40 - Église.m4a';
      const seul = 'Musiques Destiny/Mystère - Église/Autre.m4a';
      expect(sansDoublonsMp3([m4a, mp3, seul]), [mp3, seul]);
      expect(IndexPack([m4a, mp3]).chemins, [mp3]);
      expect(resoudreMusique(m, IndexPack([m4a, mp3]), 'eglise', 1).chemin, mp3);
      // Un ancien chemin en .m4a du manifeste retrouve son MP3.
      expect(IndexPack([mp3]).trouver(m4a), mp3);
    });

    test('le bilan du pack du NAS : les lieux, et les sept sons des rituels', () {
      final b = BilanPack.calculer(m, IndexPack(fichiersDuManifeste(m)));
      expect(b.lieuxPropres.length + b.lieuxFamille.length, 40);
      expect(b.lieuxSansMusique, isEmpty);
      expect(b.sons['DESTINY2'], 2);
      expect(b.sons['INTRO_DESTINY'], 1);
      expect(b.sons['SURVIVANTS_3'], 1);
      expect(b.sonsManquants, isEmpty);
      final sansRires = BilanPack.calculer(
          m, IndexPack([for (final c in fichiersDuManifeste(m)) if (!c.contains('Destiny 2 ')) c]));
      expect(sansRires.sonsManquants, ['DESTINY2']);
    });
  });

  group('réglages de la régie son', () {
    test('aller-retour en JSON, valeurs par défaut de la spec ; les anciens réglages de bruitage sont oubliés', () {
      final v = ValeursRegieSon();
      expect(v.courbes.map((c) => [for (final p in c) (p.secondes, p.volume)]), everyElement([(30.0, 0.5)]));
      expect(v.finAZero, [true, true, true, true]);
      v.courbes[1] = [PointVolume(20, 0.6), PointVolume(90, 0.3)];
      v.volumeActe = [0.5, 0.6, 0.7, 0.8];
      final j = v.versJson();
      for (final cle in ['bruitage_auto_v3', 'bruitage_fin_musique_v3', 'reveal_acte_v3', 'volume_bruitage', 'son_destiny']) {
        expect(j, isNot(contains(cle)));
      }
      final w = ValeursRegieSon.depuisJson(jsonDecode(jsonEncode(j)) as Map<String, dynamic>);
      expect(w.volumeActe, [0.5, 0.6, 0.7, 0.8]);
      expect([for (final p in w.courbes[1]) (p.secondes, p.volume)], [(20.0, 0.6), (90.0, 0.3)]);
      // Une sauvegarde de la 2.8.0 se relit, sans ses bruitages.
      final ancienne = ValeursRegieSon.depuisJson({
        'bruitage_auto_v3': [true, true, true, true],
        'reveal_acte_v3': [true, true, true, true],
        'son_destiny': 'thunder',
        'volume_acte_v4': [0.9, 0.9, 0.9, 0.9],
      });
      expect(ancienne.volumeActe, [0.9, 0.9, 0.9, 0.9]);
      expect(ancienne.versJson(), isNot(contains('bruitage_auto_v3')));
    });
  });

  group('l\'enchaînement fluide', () {
    test('les réglages : fluide par défaut, gardés en JSON, bornés ; une ancienne sauvegarde passe en fluide', () {
      final defaut = ValeursRegieSon();
      expect(defaut.fluide, isTrue);
      // 2.7.0 : 20 s à 100 %, puis 10 s de descente jusqu'à 5 %.
      expect((defaut.monteeDestiny, defaut.maintienDestiny, defaut.maintienOuverture, defaut.descenteFond),
          (10, 20, 20, 10));
      expect(defaut.niveauFond, [0.05, 0.05, 0.05, 0.05]);
      expect(defaut.volumeActe, [1, 1, 1, 1]);
      expect(defaut.boucle, isFalse, reason: 'au fond jusqu\'à la fin de la musique');
      // Une sauvegarde d'avant la 2.7.0 (anciennes clés) prend les nouvelles
      // valeurs.
      final avant = ValeursRegieSon.depuisJson({
        'maintien_destiny': 15,
        'maintien_ouverture': 30,
        'descente_fond': 3,
        'niveau_fond': [0.4, 0.4, 0.4, 0.4],
      });
      expect((avant.maintienDestiny, avant.maintienOuverture, avant.descenteFond), (20, 20, 10));
      expect(avant.niveauFond, [0.05, 0.05, 0.05, 0.05]);
      expect(defaut.sortieSousDestiny, 2);
      final v = ValeursRegieSon()
        ..fluide = false
        ..monteeDestiny = 12
        ..maintienDestiny = 20
        ..maintienOuverture = 45
        ..descenteFond = 4
        ..niveauFond = [0.3, 0.35, 0.4, 0.45]
        ..sortieSousDestiny = 1.5;
      final j = jsonDecode(jsonEncode(v.versJson())) as Map<String, dynamic>;
      expect(j['enchainement'], 'classique');
      final w = ValeursRegieSon.depuisJson(j);
      expect(w.fluide, isFalse);
      expect((w.monteeDestiny, w.maintienDestiny, w.maintienOuverture, w.descenteFond), (12, 20, 45, 4));
      expect(w.niveauFond, [0.3, 0.35, 0.4, 0.45]);
      expect(w.sortieSousDestiny, 1.5);
      // Une sauvegarde d'avant (sans ces clés) : les valeurs par défaut, en fluide.
      expect(ValeursRegieSon.depuisJson({'pack_actif': true}).fluide, isTrue);
      // Hors plage : ramené dans la plage.
      final hors = ValeursRegieSon.depuisJson({'montee_destiny': 60, 'sortie_sous_destiny': 0});
      expect((hors.monteeDestiny, hors.sortieSousDestiny), (20, 0.5));
    });

    /// L'acte 2 joue (en fluide, au fond), puis DESTINY 2 ouvre l'acte 3 ; le
    /// son Destiny dure [destinyS] secondes.
    Future<({ConduiteSon conduite, Map<BusSon, LecteurFactice> lecteurs, List<String> journal, Chrono chrono})> acte3(
        WidgetTester tester,
        {double destinyS = 22,
        ValeursRegieSon? valeurs,
        int numero = 2,
        int? survivants,
        VoidCallback? auxSurvivants}) async {
      late Chrono chrono;
      final t = conduiteDeTest(
          valeurs: valeurs ?? ancienneRegie(fluide: true),
          fluide: true,
          vraiTemps: true,
          maintenant: () => chrono.maintenant());
      chrono = Chrono(t.journal);
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme', acte: numero);
      unawaited(t.conduite.musiqueActe(numero));
      await chrono.avancer(tester, 3);
      t.journal.clear();
      chrono.instants.clear();
      chrono.t = 0;
      t.lecteurs[BusSon.destiny]!.dureeConnue = Duration(milliseconds: (destinyS * 1000).round());
      unawaited(t.conduite.destiny(numero, survivants: survivants, auxSurvivants: auxSurvivants));
      return (conduite: t.conduite, lecteurs: t.lecteurs, journal: t.journal, chrono: chrono);
    }

    testWidgets(
        'DESTINY 2 (acte 3) : Destiny à 0, l\'ancienne musique sort en 2 s, la nouvelle monte de T − 10 s à T, '
        'au maximum à T, sans bruitage ni REVEAL, jeu muet 15 s, descente en 3 s, puis le fond en boucle', (tester) async {
      final t = await acte3(tester);
      final c = t.chrono;
      final musique = t.lecteurs[BusSon.musique]!;
      await c.avancer(tester, 1);
      // Le DESTINY n°2 : le rire DESTINY2 (le même pour tous les types).
      expect(t.journal.first, startsWith('destiny:jouer:Bruitages/Destiny 2 '));
      expect(c.quand('destiny:jouer'), 0);
      expect(t.conduite.phase, PhaseFluide.destiny);
      expect(t.conduite.resteDePhase!.inMilliseconds / 1000, closeTo(21, 0.3));
      // L'ancienne musique sort en fondu sous le Destiny, en 2 s.
      expect(musique.volume, closeTo(0.35, 0.06));
      await c.avancer(tester, 2);
      expect(c.quand('musique:arreter'), closeTo(2, 0.2));
      // T − 10 s = 12 s : la musique de l'acte 3 part à 0 et monte.
      await c.avancer(tester, 14);
      expect(c.quand('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 3'), closeTo(12, 0.2));
      expect(musique.enBoucle, isTrue);
      expect(musique.volume, closeTo(0.7 * 5 / 10, 0.05), reason: 'à mi-montée (17 s)');
      expect(t.journal.where((e) => e.startsWith('stinger')), isEmpty);
      // T = 22 s : maximum ; rien d'autre ne part (ni bruitage, ni REVEAL).
      await c.avancer(tester, 5.1);
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      expect(t.conduite.resteDePhase!.inMilliseconds / 1000, closeTo(15, 0.3));
      await c.avancer(tester, 0.5);
      expect(musique.volume, closeTo(0.7, 0.02), reason: 'plus d\'atténuation sous un bruitage');
      expect(t.journal.where((e) => e.startsWith('stinger')), isEmpty);
      await c.avancer(tester, 13);
      expect(musique.volume, closeTo(0.7, 0.02));
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      // T + 15 s = 37 s : la descente, en 3 s, vers le fond (0,4).
      await c.avancer(tester, 1.5);
      expect(t.conduite.phase, PhaseFluide.fond);
      // Le compte à rebours de la descente (3 s), puis le fond jusqu'au
      // Destiny suivant.
      expect(t.conduite.resteDePhase!.inMilliseconds / 1000, inInclusiveRange(0.1, 3));
      expect(musique.volume, closeTo(0.7 - 0.3 * 0.5 / 3, 0.05));
      await c.avancer(tester, 4);
      expect(musique.volume, closeTo(0.4, 1e-6));
      expect(t.conduite.resteDePhase, Duration.zero);
      expect(musique.actif, isTrue);
      expect(musique.enBoucle, isTrue);
      expect(t.conduite.etape, EtapeConduite.repos);
      // Ni courbe, ni bruitage, ni ambiance du lieu.
      await c.avancer(tester, 30);
      expect(musique.volume, closeTo(0.4, 1e-6));
      expect(t.journal.where((e) => e.contains('ambiences')), isEmpty);
      expect(sansBruitage(t.journal), isTrue);
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    testWidgets(
        'par défaut, le rire va jusqu\'au bout : la musique de l\'acte part à la fin du son Destiny (T), '
        'monte en 10 s, tient 15 s, puis descend', (tester) async {
      final t = await acte3(tester, valeurs: ancienneRegie(fluide: true)..musiqueApresDestiny = true);
      final c = t.chrono;
      final musique = t.lecteurs[BusSon.musique]!;
      // Pendant tout le son Destiny (22 s), pas de nouvelle musique.
      await c.avancer(tester, 21.5);
      expect(t.journal.where((e) => e.contains('Destiny Acte 3')), isEmpty);
      expect(t.conduite.phase, PhaseFluide.destiny);
      // T = 22 s : elle part à 0, seule.
      await c.avancer(tester, 1);
      expect(c.quand('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 3'), closeTo(22, 0.2));
      expect(sansBruitage(t.journal), isTrue);
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      expect(t.conduite.resteDePhase!.inMilliseconds / 1000, closeTo(24.5, 0.4), reason: '10 s de montée + 15 s');
      // T + 10 s + 15 s = 47 s : la descente vers le fond.
      await c.avancer(tester, 24);
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      await c.avancer(tester, 1.5);
      expect(t.conduite.phase, PhaseFluide.fond);
      await c.avancer(tester, 4);
      expect(musique.volume, closeTo(0.4, 1e-6));
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    testWidgets('DESTINY 1 (acte 2) : le Storm, la musique de l\'acte 2, et rien d\'autre', (tester) async {
      final t = await acte3(tester, numero: 1);
      await t.chrono.avancer(tester, 60);
      expect(t.journal.where((e) => e.startsWith('stinger')), isEmpty);
      expect(sansBruitage(t.journal), isTrue);
      expect(t.chrono.quand('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 2'), closeTo(12, 0.2));
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    testWidgets(
        'DESTINY 3 (acte 4) : le Storm, et 12 s après son début, pendant le rire, le fichier des survivants ; '
        'l\'écran est prévenu à ce moment-là ; la musique de l\'acte 4 suit la règle habituelle', (tester) async {
      double? prevenu;
      late Chrono c;
      final t = await acte3(tester, numero: 3, survivants: 2, auxSurvivants: () => prevenu = c.t);
      c = t.chrono;
      await c.avancer(tester, 11.5);
      expect(t.journal.where((e) => e.startsWith('stinger')), isEmpty);
      expect(prevenu, isNull);
      await c.avancer(tester, 1);
      expect(c.quand('stinger:jouer:Bruitages/Survivants 2 - Deux survivront.mp3'), closeTo(12, 0.2));
      expect(prevenu, closeTo(12, 0.2));
      expect(t.lecteurs[BusSon.destiny]!.actif, isTrue, reason: 'le rire du Storm continue dessous');
      // T = 22 s : la musique de l'acte 4 au maximum, puis jeu muet.
      await c.avancer(tester, 10);
      expect(t.lecteurs[BusSon.musique]!.volume, closeTo(0.7, 0.02), reason: 'au maximum');
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      // Puis la règle habituelle : elle tient, puis redescend.
      await c.avancer(tester, 20);
      expect(t.conduite.phase, PhaseFluide.fond);
      expect(sansBruitage(t.journal), isTrue);
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    testWidgets('un son Destiny plus court que la montée : la musique part avec lui, au maximum à sa fin',
        (tester) async {
      final t = await acte3(tester, destinyS: 4);
      final musique = t.lecteurs[BusSon.musique]!;
      await t.chrono.avancer(tester, 0.5);
      expect(t.chrono.quand('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 3'), 0);
      expect(t.journal.indexWhere((e) => e.startsWith('musique:jouer')),
          greaterThan(t.journal.indexWhere((e) => e.startsWith('destiny:jouer'))),
          reason: 'le Destiny part d\'abord');
      await t.chrono.avancer(tester, 1.5);
      expect(musique.volume, closeTo(0.35, 0.05), reason: 'mi-montée à 2 s');
      await t.chrono.avancer(tester, 2.1);
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      expect(sansBruitage(t.journal), isTrue);
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    testWidgets('ouverture : la musique de l\'acte 1 tout de suite au maximum, 30 s, puis le fond en 3 s, en boucle',
        (tester) async {
      late Chrono c;
      final t =
          conduiteDeTest(
              valeurs: ancienneRegie(fluide: true), fluide: true, vraiTemps: true, maintenant: () => c.maintenant());
      c = Chrono(t.journal);
      final musique = t.lecteurs[BusSon.musique]!;
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      unawaited(t.conduite.ouverture());
      await c.avancer(tester, 0.2);
      expect(t.journal, ['musique:jouer:Musiques Destiny/Mystère - Église/Destiny Intro 40 - Église.mp3']);
      expect(musique.volume, closeTo(0.7, 1e-9));
      expect(musique.enBoucle, isTrue);
      expect(t.conduite.phase, PhaseFluide.jeuMuet);
      expect(t.conduite.resteDePhase!.inMilliseconds / 1000, closeTo(29.8, 0.3));
      await c.avancer(tester, 29.6);
      expect(musique.volume, closeTo(0.7, 1e-9));
      await c.avancer(tester, 1.7);
      expect(t.conduite.phase, PhaseFluide.fond);
      expect(musique.volume, closeTo(0.7 - 0.3 * 1.5 / 3, 0.05));
      await c.avancer(tester, 3);
      expect(musique.volume, closeTo(0.4, 1e-6));
      // Aucun bruitage à l'acte 1.
      await c.avancer(tester, 60);
      expect(t.journal.where((e) => e.contains('ambiences')), isEmpty);
      expect(sansBruitage(t.journal), isTrue);
      expect(musique.actif, isTrue);
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    for (final (nom, apres) in [
      ('pendant le Destiny, avant la musique', 5.0),
      ('pendant la montée', 15.0),
      ('pendant le jeu muet', 23.0),
      ('pendant la descente', 38.0),
    ]) {
      testWidgets('annuler $nom : plus rien ne part, la musique ne remonte pas', (tester) async {
        final t = await acte3(tester);
        final musique = t.lecteurs[BusSon.musique]!;
        await t.chrono.avancer(tester, apres);
        await t.conduite.annulerSequence();
        final entrees = t.journal.length;
        final volume = musique.volume;
        final reglages = musique.volumes.length;
        await t.chrono.avancer(tester, 60);
        expect(t.journal.sublist(entrees).where((e) => e.contains(':jouer')), isEmpty);
        expect(musique.volumes.sublist(reglages).where((x) => x > volume + 1e-9), isEmpty);
        expect(t.conduite.phase, PhaseFluide.aucune);
        expect(t.conduite.etape, EtapeConduite.repos);
        expect(t.lecteurs[BusSon.destiny]!.actif || t.lecteurs[BusSon.stinger]!.actif, isFalse);
        await t.conduite.stopTout();
        await tester.pump(const Duration(seconds: 120));
      });
    }

    testWidgets('un nouveau Destiny pendant une séquence la remplace, sans son orphelin', (tester) async {
      final t = await acte3(tester, numero: 1);
      await t.chrono.avancer(tester, 14);
      t.lecteurs[BusSon.destiny]!.dureeConnue = const Duration(seconds: 22);
      unawaited(t.conduite.destiny(2));
      await t.chrono.avancer(tester, 40);
      // Une seule musique de l'acte 3, et aucun bruitage.
      expect(t.journal.where((e) => e.startsWith('musique:jouer') && e.contains('Acte 3')), hasLength(1));
      expect(sansBruitage(t.journal), isTrue);
      expect(t.conduite.acte, 3);
      expect(t.conduite.phase, PhaseFluide.fond);
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });

    testWidgets('un réglage changé pendant la séquence vaut pour la suivante', (tester) async {
      final t = await acte3(tester);
      await t.chrono.avancer(tester, 1);
      t.conduite.reglages.v.monteeDestiny = 4;
      await t.chrono.avancer(tester, 12);
      expect(t.chrono.quand('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 3'), closeTo(12, 0.2));
      await t.conduite.stopTout();
      await tester.pump(const Duration(seconds: 120));
    });
  });

  group('la conduite', () {
    test('ouverture : la musique de l\'acte 1, puis à sa fin l\'ambiance du lieu à 15 %, sans bruitage', () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      expect(t.conduite.active, isTrue);
      await t.conduite.ouverture();
      await laisserTourner();
      expect(t.journal, ['musique:jouer:Musiques Destiny/Mystère - Église/Destiny Intro 40 - Église.mp3']);
      expect(t.lecteurs[BusSon.musique]!.volume, closeTo(0.7, 1e-9));
      t.lecteurs[BusSon.musique]!.finir();
      await laisserTourner();
      expect(t.journal.last, 'musique:jouer:audio/ambiences/eglise.m4a');
      expect(t.lecteurs[BusSon.musique]!.volume, closeTo(0.15, 1e-9));
      expect(t.lecteurs[BusSon.musique]!.actif, isTrue);
      expect(sansBruitage(t.journal), isTrue);
    });

    test('une musique coupée par la régie (Stop) n\'appelle pas l\'ambiance', () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      await t.conduite.ouverture();
      await laisserTourner();
      await t.conduite.stopTout();
      await laisserTourner();
      expect(t.journal.where((e) => e.contains('ambiences')), isEmpty);
    });

    test('DESTINY 2 (acte 3) : sortie, son Destiny, la musique, puis à sa fin l\'ambiance ; ni REVEAL ni bruitage',
        () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme', acte: 2);
      await t.conduite.musiqueActe(2);
      await laisserTourner();
      t.journal.clear();

      final fini = t.conduite.destiny(2);
      await laisserTourner();
      expect(t.journal, ['musique:arreter', startsWith('destiny:jouer:Bruitages/Destiny 2 ')]);
      t.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      await fini;
      expect(t.journal.last, startsWith('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 3'));
      expect(t.conduite.acte, 3);
      expect(t.conduite.acteEnCours, 3);
      t.lecteurs[BusSon.musique]!.finir();
      await laisserTourner();
      expect(t.journal.last, 'musique:jouer:audio/ambiences/eglise.m4a');
      expect(t.journal.where((e) => e.startsWith('stinger')), isEmpty);
      expect(sansBruitage(t.journal), isTrue);
    });

    test('DESTINY 2 : le même rire pour les trois types de danger, à la place du Storm', () async {
      final dangers = (jsonDecode(File('assets/data/dangers.json').readAsStringSync())['dangers'] as List)
          .cast<Map<String, dynamic>>();
      for (final type in ['Catastrophe', 'Thriller', 'Survie']) {
        final d = dangers.firstWhere((x) => x['style'] == type);
        final t = conduiteDeTest();
        t.conduite.preparer(lieuId: 'eglise', dangerId: d['id'] as String, acte: 2);
        final fini = t.conduite.destiny(2);
        await laisserTourner();
        expect(t.journal, [startsWith('destiny:jouer:Bruitages/Destiny 2 ')], reason: type);
        t.lecteurs[BusSon.destiny]!.finir();
        await laisserTourner();
        await fini;
      }
      // Aux n°1 et n°3 : le Storm.
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      unawaited(t.conduite.destiny(1));
      await laisserTourner();
      expect(t.journal.last, 'destiny:jouer:audio/DestinyStorm.wav');
      // Le pack n'a aucun rire : le Storm.
      final sans = conduiteDeTest(fichiers: [for (final c in fichiersDuManifeste(m)) if (!c.contains('Destiny 2 ')) c]);
      sans.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme', acte: 2);
      unawaited(sans.conduite.destiny(2));
      await laisserTourner();
      expect(sans.journal.last, 'destiny:jouer:audio/DestinyStorm.wav');
    });

    test('la musique d\'entrée : le nouveau fichier, en entier, coupée en fondu au choix du lieu', () async {
      final t = conduiteDeTest();
      expect(await t.conduite.jouerEntree(), isTrue);
      await laisserTourner();
      expect(t.journal, ['musique:jouer:Bruitages/00 - Musique Destiny.mp3']);
      expect(t.conduite.entreeEnCours, isTrue);
      expect(t.lecteurs[BusSon.musique]!.enBoucle, isFalse);
      // On passe au choix du lieu : elle sort en fondu, puis s'arrête.
      await t.conduite.couperEntree();
      await laisserTourner();
      expect(t.journal.last, 'musique:arreter');
      expect(t.lecteurs[BusSon.musique]!.volumes.last, lessThan(0.01), reason: 'en fondu');
      expect(t.conduite.entreeEnCours, isFalse);
      // Couper sans entrée ne touche pas à la musique d'un acte.
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      await t.conduite.musiqueActe(1);
      await laisserTourner();
      await t.conduite.couperEntree();
      expect(t.lecteurs[BusSon.musique]!.actif, isTrue);
      // Sans le fichier : rien, et on le dit.
      final sans = conduiteDeTest(fichiers: [for (final c in fichiersDuManifeste(m)) if (!c.contains('00 - Musique')) c]);
      expect(await sans.conduite.jouerEntree(), isFalse);
      expect(sans.journal, isEmpty);
    });

    test('DESTINY 3 (acte 4) : le Storm, les survivants pendant son rire, puis la musique de l\'acte 4 après les deux',
        () async {
      for (var n = 1; n <= 3; n++) {
        var prevenu = 0;
        final t = conduiteDeTest();
        t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme', acte: 3);
        final fini = t.conduite.destiny(3, survivants: n, auxSurvivants: () => prevenu++);
        await laisserTourner();
        // Les attentes du test sont immédiates : les 12 s sont déjà passées.
        expect(t.journal.sublist(t.journal.length - 2),
            ['destiny:jouer:audio/DestinyStorm.wav', startsWith('stinger:jouer:Bruitages/Survivants $n - ')]);
        expect(t.conduite.etape, EtapeConduite.survivants);
        expect(prevenu, 1);
        t.lecteurs[BusSon.stinger]!.finir();
        await laisserTourner();
        expect(t.journal.last, isNot(startsWith('musique:jouer')), reason: 'le rire du Storm n\'est pas fini');
        t.lecteurs[BusSon.destiny]!.finir();
        await laisserTourner();
        await fini;
        expect(t.journal.last, startsWith('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 4'));
        expect(sansBruitage(t.journal), isTrue);
      }
    });

    test('DESTINY 3 sans le fichier des survivants : rien n\'est dit, l\'écran est prévenu, la musique suit', () async {
      var prevenu = 0;
      final t = conduiteDeTest(fichiers: [for (final c in fichiersDuManifeste(m)) if (!c.contains('Survivants')) c]);
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme', acte: 3);
      final fini = t.conduite.destiny(3, survivants: 2, auxSurvivants: () => prevenu++);
      await laisserTourner();
      t.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      await fini;
      expect(prevenu, 1);
      expect(t.journal.where((e) => e.startsWith('stinger')), isEmpty);
      expect(t.journal.last, startsWith('musique:jouer:Musiques Destiny/Mystère - Église/Destiny Acte 4'));
      expect(await t.conduite.jouerSurvivants(2), isFalse);
    });

    test(
        'le spectacle en entier, avec le pack : à chaque acte sa musique puis l\'ambiance ; aucun bruitage, '
        'à aucun acte, acte 4 compris ; les survivants seulement au n°3', () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      final musique = t.lecteurs[BusSon.musique]!;
      Future<void> acte(int n) async {
        if (n == 1) {
          unawaited(t.conduite.ouverture());
        } else {
          unawaited(t.conduite.destiny(n - 1, survivants: n == 4 ? 1 : null));
          await laisserTourner();
          t.lecteurs[BusSon.destiny]!.finir();
          await laisserTourner();
          if (n == 4) t.lecteurs[BusSon.stinger]!.finir();
        }
        await laisserTourner();
        final attendu = m.lieux['eglise']!.musiques[n]!.fichier;
        expect(musique.enCours?.chemin, endsWith(attendu.split('/').last), reason: 'la musique de l\'acte $n');
        musique.finir();
        await laisserTourner();
        expect(t.conduite.ambianceEnCours, isTrue);
      }

      for (var n = 1; n <= 4; n++) {
        await acte(n);
      }
      expect(t.conduite.acte, 4);
      expect(sansBruitage(t.journal), isTrue);
      expect(t.journal.where((e) => e.startsWith('stinger:jouer')),
          ['stinger:jouer:Bruitages/Survivants 1 - Un seul survivra.mp3']);
      expect(t.journal.where((e) => e.startsWith('destiny:jouer')), [
        'destiny:jouer:audio/DestinyStorm.wav',
        startsWith('destiny:jouer:Bruitages/Destiny 2 Thriller'),
        'destiny:jouer:audio/DestinyStorm.wav',
      ]);
      // Laisser tourner encore : rien ne part tout seul (pas de bruitage de fin).
      await laisserTourner();
      expect(sansBruitage(t.journal), isTrue);
    });

    test('pour chacun des 40 lieux, les quatre actes ont chacun leur musique, et ce n\'est jamais l\'ambiance', () {
      final t = conduiteDeTest();
      for (final lieu in m.lieux.keys) {
        t.conduite.preparer(lieuId: lieu, dangerId: 'siege_arme');
        final chemins = [for (var a = 1; a <= 4; a++) t.conduite.sourceActe(a)?.chemin];
        expect(chemins, everyElement(isNotNull), reason: lieu);
        expect(chemins.toSet(), hasLength(4), reason: '$lieu : $chemins');
        expect(chemins[0], contains('Intro'), reason: lieu);
        for (var a = 2; a <= 4; a++) {
          expect(chemins[a - 1], contains('Acte $a'), reason: '$lieu, acte $a');
        }
        expect(chemins, everyElement(isNot(contains('ambiences'))), reason: lieu);
      }
    });

    test('sans pack : la même conduite avec les musiques des réglages et l\'ambiance du lieu, sans bruitage', () async {
      const choix = ['music/01_commencement.m4a', 'aucune', 'lieu', 'music/02_conclusionainsique.m4a'];
      final t = conduiteDeTest(fichiers: const [], choixSansPack: (a) => choix[a - 1]);
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      expect(t.conduite.active, isFalse);
      final musique = t.lecteurs[BusSon.musique]!;

      // Acte 1 : le Commencement, puis l'ambiance à 15 %.
      await t.conduite.ouverture();
      await laisserTourner();
      expect(t.journal, ['musique:jouer:music/01_commencement.m4a']);
      expect(t.conduite.acteEnCours, 1);
      expect(t.conduite.ambianceEnCours, isFalse);
      musique.finir();
      await laisserTourner();
      expect(t.journal.last, 'musique:jouer:audio/ambiences/eglise.m4a');
      expect(musique.volume, closeTo(0.15, 1e-9));
      expect(t.conduite.ambianceEnCours, isTrue);
      expect(t.conduite.acteEnCours, isNull, reason: 'un seul pad allumé : l\'ambiance');

      // Acte 2 (« aucune ») : l'ambiance sort, le son Destiny, l'ambiance revient.
      t.journal.clear();
      unawaited(t.conduite.destiny(1));
      await laisserTourner();
      expect(t.journal, ['musique:arreter', 'destiny:jouer:audio/DestinyStorm.wav']);
      t.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      expect(t.journal.sublist(2), ['musique:jouer:audio/ambiences/eglise.m4a']);

      // Acte 3 (« lieu ») : l'ambiance du lieu comme musique, à 70 %, puis en fond.
      t.journal.clear();
      unawaited(t.conduite.destiny(2));
      await laisserTourner();
      t.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      expect(t.journal.last, 'musique:jouer:audio/ambiences/eglise.m4a');
      expect(musique.volume, closeTo(0.7, 1e-9));
      expect(t.conduite.acteEnCours, 3);
      musique.finir();
      await laisserTourner();
      expect(musique.volume, closeTo(0.15, 1e-9));

      // Acte 4 : la Conclusion.
      t.journal.clear();
      unawaited(t.conduite.destiny(3));
      await laisserTourner();
      t.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      expect(t.journal.last, 'musique:jouer:music/02_conclusionainsique.m4a');
      expect(t.conduite.acteEnCours, 4);
      expect(t.journal.where((e) => e.startsWith('bruitage') || e.startsWith('stinger')), isEmpty);
    });

    test('annuler pendant le son Destiny : plus rien ne part, rien ne reste', () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      final fini = t.conduite.destiny(1);
      await laisserTourner();
      await t.conduite.annulerSequence();
      t.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      await fini;
      expect(t.journal.where((e) => e.startsWith('musique:jouer')), isEmpty);
      expect(t.journal.last, 'destiny:arreter');
      expect(t.lecteurs.values.every((l) => !l.actif), isTrue);
      expect(t.conduite.etape, EtapeConduite.repos);
    });

    test('son coupé : la conduite ne joue rien ; pack désactivé : pas de musique du pack', () async {
      final coupe = conduiteDeTest(muet: () => true);
      coupe.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      await coupe.conduite.ouverture();
      await coupe.conduite.destiny(3, survivants: 2);
      expect(await coupe.conduite.jouerSurvivants(2), isFalse);
      await coupe.conduite.jouerCloche();
      expect(coupe.journal, isEmpty);

      final inactif = conduiteDeTest(
          valeurs: ValeursRegieSon()
            ..sansCourbes()
            ..packActif = false);
      inactif.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      expect(inactif.conduite.active, isFalse);
      final fini = inactif.conduite.destiny(2);
      await laisserTourner();
      inactif.lecteurs[BusSon.destiny]!.finir();
      await laisserTourner();
      await fini;
      expect(inactif.journal.where((e) => e.startsWith('stinger') || e.contains('Musiques')), isEmpty);

      final sansPack = conduiteDeTest(fichiers: const []);
      sansPack.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      expect(sansPack.conduite.active, isFalse);
    });

    testWidgets('courbe de volume : 70 % au départ, 50 % à 30 s, puis 0 % à la fin du morceau, où elle s\'arrête',
        (tester) async {
      expect(ValeursRegieSon().boucle, isFalse, reason: 'les musiques s\'arrêtent à la fin');
      final t = conduiteDeTest(valeurs: ancienneRegie(), vraiTemps: true);
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      final musique = t.lecteurs[BusSon.musique]!;
      // La musique de l'acte 1 de l'église dure 115,2 s (manifeste).
      unawaited(t.conduite.musiqueActe(1));
      Future<void> aller(double secondes) async {
        for (var i = 0; i < secondes * 4; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
      }

      // Fondu d'entrée fini (2 s) : sur la droite de 70 % (0 s) à 50 % (30 s).
      await aller(3);
      expect(musique.volume, closeTo(0.7 - 0.2 * 3 / 30, 0.01));
      await aller(27);
      expect(musique.volume, closeTo(0.5, 0.01));
      // À mi-chemin entre 30 s et la fin : 25 %.
      await aller((115.2 - 30) / 2);
      expect(musique.volume, closeTo(0.25, 0.02));
      await aller(50);
      expect(musique.actif, isFalse);
      expect(t.journal.last, 'musique:arreter');
      expect(musique.volumes.last, lessThan(0.01));
    });

    test('sans courbe, la musique reste à son volume', () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      await t.conduite.musiqueActe(1);
      await laisserTourner();
      expect(t.lecteurs[BusSon.musique]!.actif, isTrue);
      expect(t.lecteurs[BusSon.musique]!.volume, closeTo(0.7, 1e-9));
    });

    test('« Fondu de fin » éteint tout puis arrête', () async {
      final t = conduiteDeTest();
      t.conduite.preparer(lieuId: 'eglise', dangerId: 'siege_arme');
      await t.conduite.musiqueActe(1);
      await t.conduite.fonduFin();
      expect(t.lecteurs.values.every((l) => !l.actif), isTrue);
      expect(t.journal.last, 'musique:arreter');
    });
  });
}
