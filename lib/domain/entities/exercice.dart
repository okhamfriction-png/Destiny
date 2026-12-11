import '../exercices/rangement.dart';
import '../minuteur/reglage_minuteur.dart';

/// L'explication d'un exercice, pour qui ne le connaît pas : à quoi il sert,
/// comment on le joue, un exemple joué, ce qu'il faut éviter et une astuce.
class ExplicationExercice {
  const ExplicationExercice({
    required this.but,
    required this.etapes,
    this.joueurs = '',
    this.exemple = const [],
    this.exemples = const [],
    this.aEviter = const [],
    this.astuce = '',
    this.variante = '',
  });

  final String but;
  final String joueurs;
  final List<String> etapes;

  /// L'exemple joué, ligne par ligne : « Nom | réplique », ou une didascalie.
  final List<String> exemple;

  /// Des exemples en une phrase (exercices de la grammaire).
  final List<String> exemples;
  final List<String> aEviter;
  final String astuce;
  final String variante;

  static ExplicationExercice? depuisJson(Object? j) {
    if (j is! Map) return null;
    String s(String k) => j[k] as String? ?? '';
    List<String> l(String k) => [for (final x in j[k] as List? ?? const []) if (x is String) x];
    return ExplicationExercice(
      but: s('but'),
      joueurs: s('joueurs'),
      etapes: l('etapes'),
      exemple: l('exemple'),
      aEviter: l('a_eviter'),
      astuce: s('astuce'),
    );
  }
}

/// Un exercice d'échauffement ou un jeu de théâtre court, venu du carnet
/// `exercices.json` (les thèmes d'avant la grammaire : Échauffement, Statut,
/// Spontanéité, Écoute, Dialogue, Imagination).
class Exercice {
  const Exercice({
    required this.id,
    required this.nom,
    required this.consigne,
    required this.duree,
    required this.categorie,
    this.minuteur,
    this.explication,
  });

  final String id;
  final String nom;

  /// Consigne courte (une à deux phrases).
  final String consigne;

  /// Durée conseillée, en secondes.
  final int duree;

  /// Le thème : Échauffement, Statut, Spontanéité, Écoute, Dialogue, Imagination.
  final String categorie;

  /// Le minuteur prérempli ; null : [duree], en un seul tour.
  final ReglageMinuteur? minuteur;

  /// L'explication détaillée ; null : la consigne suffit.
  final ExplicationExercice? explication;

  ReglageMinuteur get reglageMinuteur => minuteur ?? ReglageMinuteur(dureeS: duree);

  factory Exercice.fromJson(Map<String, dynamic> json) => Exercice(
        id: json['id'] as String,
        nom: json['nom'] as String,
        consigne: json['consigne'] as String,
        duree: (json['duree'] as num?)?.toInt() ?? 120,
        categorie: json['categorie'] as String? ?? 'Imagination',
        minuteur: ReglageMinuteur.depuisJson(json['minuteur']),
        explication: ExplicationExercice.depuisJson(json['explication']),
      );
}

/// Le carnet d'exercices : les exercices d'avant la grammaire, les principes
/// d'impro (un par jour), les virelangues, et le rangement du menu (celui des
/// exercices de la grammaire compris).
class CarnetExercices {
  const CarnetExercices({
    this.exercices = const [],
    this.principes = const [],
    this.virelangues = const [],
    this.rangement = RangementExercices.vide,
  });

  final List<Exercice> exercices;
  final List<String> principes;
  final List<String> virelangues;
  final RangementExercices rangement;

  static const vide = CarnetExercices();

  /// Lit le carnet ; une entrée illisible est ignorée, jamais bloquante.
  factory CarnetExercices.depuisJson(Map<String, dynamic> json) {
    final exercices = <Exercice>[];
    for (final e in json['exercices'] as List? ?? const []) {
      try {
        exercices.add(Exercice.fromJson(e as Map<String, dynamic>));
      } catch (_) {}
    }
    List<String> textes(Object? l) => [for (final x in l as List? ?? const []) if (x is String) x];
    return CarnetExercices(
      exercices: exercices,
      principes: textes(json['principes']),
      virelangues: textes(json['virelangues']),
      rangement: RangementExercices.depuisJson(json['rangement']),
    );
  }

  /// Le principe du jour : le même toute la journée, un autre le lendemain.
  String principeDuJour(DateTime jour) {
    if (principes.isEmpty) return '';
    final n = DateTime(jour.year, jour.month, jour.day).difference(DateTime(2020)).inDays;
    return principes[n % principes.length];
  }
}

/// Les durées en minutes lues dans une durée de la grammaire
/// (« 5 à 10 min » → [5, 10] ; « 30 min avant de jouer » → [30]).
/// Sans nombre lisible : [5].
List<int> minutesDuree(String duree) {
  final n = <int>[];
  for (final m in RegExp(r'\d+').allMatches(duree)) {
    final v = int.parse(m.group(0)!);
    if (v > 0 && v <= 90 && !n.contains(v)) n.add(v);
  }
  return n.isEmpty ? const [5] : n;
}
