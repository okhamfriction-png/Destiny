/// Les exercices Destiny du menu Exercices : deux exercices minutés sur la
/// musique d'un lieu (Duo, Trio) et le long form, avec
/// ses trois DESTINY. Et le tirage du danger, au DESTINY n°1.
///
/// Ce fichier ne contient que des règles, sans son ni écran : elles se
/// testent seules.
library;

import 'dart:math';

import '../grammaire/modeles.dart' show PalierId;
import '../entities/danger.dart';

/// Les trois exercices de la section Destiny (le Trio et le Long form,
/// retirés en 2.7.1, sont revenus en 2.10.0 ; l'Impro filée en duo, doublon
/// du Duo, est partie en 2.18.0 : ses « Change » et « Switch » sont dans
/// l'aide du Duo).
enum ExerciceDestiny {
  duo(joueurs: 2, idCarnet: 'destiny_duo'),
  trio(joueurs: 3, idCarnet: 'destiny_trio'),
  longForm(joueurs: 4, idCarnet: 'destiny_long_form');

  const ExerciceDestiny({required this.joueurs, required this.idCarnet});

  /// Le nombre de joueurs (le long form : par défaut, de 2 à 8).
  final int joueurs;

  /// L'identifiant de l'exercice dans `exercices.json` (sa consigne).
  final String idCarnet;

  /// Un exercice minuté (court, sur la musique d'un lieu) ; sinon, le long
  /// form et ses trois DESTINY.
  bool get minute => this != longForm;
}

/// Les durées proposées d'office dans un exercice : 2 min, 3 min, puis
/// « Libre » pour toute autre durée.
const List<int> kDureesProposeesS = [120, 180];

/// Les réglages des exercices Destiny. Ils ne touchent pas à ceux de la
/// régie du spectacle.
class ReglagesExercicesDestiny {
  ReglagesExercicesDestiny();

  /// La musique tient son volume tant de secondes…
  double maintienS = 20;

  /// …puis descend en tant de secondes…
  double descenteS = 10;

  /// …jusqu'à ce niveau (0 à 1) : 0 pour les exercices minutés (elle
  /// s'arrête)…
  double fondMinute = 0;

  /// …et 5 % pour le long form, aux quatre actes.
  double fondLongForm = 0.05;

  /// La durée par défaut de chaque exercice, en secondes.
  Map<ExerciceDestiny, int> dureesS = {
    ExerciceDestiny.duo: 120,
    ExerciceDestiny.trio: 480,
    ExerciceDestiny.longForm: 45 * 60,
  };

  /// Les moments des trois DESTINY du long form, en minutes, pour sa durée
  /// par défaut (45 min) : 10, 22 et 37 (le n°3 était à 40 avant la 2.10.0).
  List<double> momentsDestinyMin = [...kMomentsDestinyMin];

  int dureeDe(ExerciceDestiny e) => dureesS[e] ?? ReglagesExercicesDestiny().dureesS[e]!;

  Map<String, dynamic> versJson() => {
        'maintien_s': maintienS,
        'descente_s': descenteS,
        'fond_minute': fondMinute,
        'fond_long_form_v2': fondLongForm,
        'durees_s': {for (final e in dureesS.entries) e.key.name: e.value},
        // « _v3 » : le DESTINY n°3 passe de 40 à 37 min (2.10.0).
        'moments_destiny_min_v3': momentsDestinyMin,
      };

  /// Lit des réglages enregistrés ; une valeur absente ou illisible garde sa
  /// valeur par défaut.
  static ReglagesExercicesDestiny depuisJson(Map<String, dynamic> j) {
    final r = ReglagesExercicesDestiny();
    double d(String cle, double defaut, double mini, double maxi) =>
        ((j[cle] as num?)?.toDouble() ?? defaut).clamp(mini, maxi);
    r
      ..maintienS = d('maintien_s', r.maintienS, 0, 600)
      ..descenteS = d('descente_s', r.descenteS, 0, 120)
      ..fondMinute = d('fond_minute', r.fondMinute, 0, 1)
      ..fondLongForm = d('fond_long_form_v2', r.fondLongForm, 0, 1);
    final durees = j['durees_s'];
    if (durees is Map) {
      for (final e in ExerciceDestiny.values) {
        final v = durees[e.name];
        if (v is num && v >= 10) r.dureesS[e] = v.toInt();
      }
    }
    final moments = j['moments_destiny_min_v3'];
    if (moments is List && moments.length == 3 && moments.every((x) => x is num && x > 0)) {
      r.momentsDestinyMin = [for (final x in moments) (x as num).toDouble()];
    }
    return r;
  }
}

/// Les moments des trois DESTINY du long form par défaut, en minutes.
const List<double> kMomentsDestinyMin = [10, 22, 37];

/// Les moments des trois DESTINY (en secondes) pour une durée totale de
/// [dureeS] : ceux de [momentsMin] (prévus pour [dureeReferenceS]) ramenés au
/// prorata, dans l'ordre, chacun dans la durée.
List<int> momentsAuProrata(List<double> momentsMin, int dureeReferenceS, int dureeS) {
  final ratio = dureeReferenceS <= 0 ? 1.0 : dureeS / dureeReferenceS;
  final sortie = <int>[];
  for (final m in momentsMin) {
    var s = (m * 60 * ratio).round();
    if (sortie.isNotEmpty && s <= sortie.last) s = sortie.last + 1;
    sortie.add(s.clamp(1, dureeS > 1 ? dureeS - 1 : 1));
  }
  return sortie;
}

/// Les trois types de danger. Le rire du DESTINY n°2 est le même pour les
/// trois ([kCodeDestiny2]).
enum TypeDanger {
  catastrophe('Catastrophe'),
  thriller('Thriller'),
  survie('Survie');

  const TypeDanger(this.style);

  /// Le style des dangers de ce type, dans `dangers.json`.
  final String style;

  /// Le type d'un style de `dangers.json` (null : un autre style). L'ancien
  /// « Survie / Dilemme » est lu comme « Survie ».
  static TypeDanger? deStyle(String style) {
    final s = style.toLowerCase();
    if (s.contains('catastrophe')) return catastrophe;
    if (s.contains('thriller')) return thriller;
    if (s.contains('survie') || s.contains('dilemme')) return survie;
    return null;
  }
}

/// Le code du rire du DESTINY n°2, le même quel que soit le type du danger
/// (les fichiers « Destiny 2 … » du pack).
const String kCodeDestiny2 = 'DESTINY2';

/// Le code de la musique d'entrée (« 00 - Musique Destiny »), quand la
/// troupe entre en scène, avant le choix du lieu.
const String kCodeEntree = 'INTRO_DESTINY';

/// Le code du fichier des [n] survivants (1 à 3) : « Un seul survivra »,
/// « Deux survivront », « Trois survivront ».
String codeSurvivants(int n) => 'SURVIVANTS_$n';

/// Le code de la cloche de fin d'exercice.
const String kCodeCloche = 'FIN_EXERCICE';

/// Le danger du spectacle (DESTINY n°1) : un type au hasard, puis un danger
/// jouable de ce type (actif, trois niveaux, kids si besoin). Si le type n'a
/// aucun danger, un danger jouable d'un autre type, et son type. [type]
/// impose le type ; [sauf] écarte un danger.
({TypeDanger type, Danger? danger}) tirerDanger(
  List<Danger> dangers, {
  bool kids = false,
  TypeDanger? type,
  String? sauf,
  Random? hasard,
}) {
  final h = hasard ?? Random();
  final jouables = [
    for (final d in dangers)
      if (d.actif && d.paliers.length == PalierId.values.length && (!kids || d.kids)) d,
  ];
  final t = type ?? TypeDanger.values[h.nextInt(TypeDanger.values.length)];
  Danger? piocher(List<Danger> liste) {
    if (liste.isEmpty) return null;
    final autres = liste.length > 1 ? liste.where((d) => d.id != sauf).toList() : liste;
    return autres[h.nextInt(autres.length)];
  }

  final duType = piocher([
    for (final d in jouables)
      if (TypeDanger.deStyle(d.style) == t) d,
  ]);
  if (duType != null || type != null) return (type: t, danger: duType);
  final autre = piocher(jouables);
  return (type: autre == null ? t : TypeDanger.deStyle(autre.style) ?? t, danger: autre);
}
