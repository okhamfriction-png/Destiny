/// Le rangement du menu Exercices : quelques grandes catégories, dans l'ordre
/// d'une répétition, chacune découpée en sous-catégories. Tout vient de
/// `exercices.json` (`rangement`) : ranger un exercice ailleurs ne touche pas
/// au code.
library;

/// Ce que travaille un exercice (Écoute, Spontanéité, Statut…).
class CompetenceExercice {
  const CompetenceExercice({required this.id, required this.nom});

  final String id;
  final String nom;
}

/// La place d'un exercice : son identifiant (du carnet ou de la grammaire) et
/// ce qu'il travaille, le principal d'abord.
class PlaceExercice {
  const PlaceExercice({required this.id, this.travaille = const []});

  final String id;
  final List<String> travaille;
}

class SousCategorieExercices {
  const SousCategorieExercices({
    required this.id,
    required this.nom,
    this.resume = '',
    this.theme,
    this.exercices = const [],
  });

  final String id;
  final String nom;
  final String resume;

  /// Le thème de la grammaire dont on peut lire le principe ici.
  final String? theme;
  final List<PlaceExercice> exercices;
}

class CategorieExercices {
  const CategorieExercices({required this.id, required this.nom, this.resume = '', this.sousCategories = const []});

  final String id;
  final String nom;
  final String resume;
  final List<SousCategorieExercices> sousCategories;
}

class RangementExercices {
  const RangementExercices({
    this.competences = const [],
    this.categories = const [],
    this.favorisDeDepart = const [],
    this.retires = const [],
    this.ajouts = const [],
    this.supprimes = const [],
    this.fusionnes = const {},
  });

  final List<CompetenceExercice> competences;
  final List<CategorieExercices> categories;

  /// Les favoris tant que personne n'y a touché.
  final List<String> favorisDeDepart;

  /// Les exercices que la troupe a retirés du menu.
  final List<String> retires;

  /// Les exercices que la troupe a ajoutés (absents de l'appli).
  final List<String> ajouts;

  /// Les exercices que l'appli ne propose plus (le long form, 2.31.0).
  final List<String> supprimes;

  /// Les exercices fondus dans un autre (« À la manière de » → le Duo, avec
  /// son option) : une séance qui les cite ouvre celui qui les a repris.
  final Map<String, String> fusionnes;

  /// Ni dans le menu, ni dans « Autres ».
  bool horsMenu(String id) => retires.contains(id) || supprimes.contains(id) || fusionnes.containsKey(id);

  static const vide = RangementExercices();

  /// Lit le rangement ; une entrée illisible est ignorée, jamais bloquante.
  factory RangementExercices.depuisJson(Object? json) {
    if (json is! Map) return vide;
    String s(Map<dynamic, dynamic> j, String k) => j[k] is String ? j[k] as String : '';
    List<T> liste<T>(Object? l, T Function(Map<dynamic, dynamic>) f) => [
          for (final x in l is List ? l : const <Object?>[])
            if (x is Map && s(x, 'id').isNotEmpty) f(x),
        ];
    List<String> textes(Object? l) => [for (final x in l is List ? l : const <Object?>[]) if (x is String) x];
    return RangementExercices(
      favorisDeDepart: textes(json['favoris_de_depart']),
      retires: textes(json['retires']),
      ajouts: textes(json['ajouts']),
      supprimes: textes(json['supprimes']),
      fusionnes: {
        if (json['fusionnes'] case final Map<dynamic, dynamic> f)
          for (final e in f.entries)
            if (e.key is String && e.value is String) e.key as String: e.value as String,
      },
      competences: liste(json['competences'], (j) => CompetenceExercice(id: s(j, 'id'), nom: s(j, 'nom'))),
      categories: liste(
        json['categories'],
        (j) => CategorieExercices(
          id: s(j, 'id'),
          nom: s(j, 'nom'),
          resume: s(j, 'resume'),
          sousCategories: liste(
            j['sous_categories'],
            (x) => SousCategorieExercices(
              id: s(x, 'id'),
              nom: s(x, 'nom'),
              resume: s(x, 'resume'),
              theme: x['theme'] is String ? x['theme'] as String : null,
              exercices:
                  liste(x['exercices'], (e) => PlaceExercice(id: s(e, 'id'), travaille: textes(e['travaille']))),
            ),
          ),
        ),
      ),
    );
  }
}
