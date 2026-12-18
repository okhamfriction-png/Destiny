/// Les exercices de la troupe, modifiables sans republier l'appli.
///
/// Le fichier `donnees/exercices.json` de la branche `destiny-story-data`
/// (public, en clair) s'ajoute au carnet livré avec l'appli :
///
/// ```json
/// {
///   "exercices": [
///     {"id": "le_miroir", "nom": "Le miroir", "consigne": "…", "duree": 300,
///      "place": "echauffer/corps_voix", "travaille": ["corps", "ecoute"],
///      "explication": {"but": "…", "joueurs": "…", "etapes": ["…"], "astuce": "…"}}
///   ],
///   "retires": ["un_id"]
/// }
/// ```
///
/// Un exercice dont l'id existe déjà le remplace (même ceux de la grammaire) ;
/// un nouveau va dans `place` (« catégorie/sous-catégorie »). Les `retires`
/// disparaissent du menu.
library;

/// Le fichier, dans le dossier `donnees/` de la branche de données.
const kFichierExercicesPerso = 'exercices.json';

/// Le carnet livré ([base], le JSON de `assets/data/exercices.json`) avec les
/// [ajouts] de la troupe. Rien d'illisible ne bloque : on l'ignore.
Map<String, dynamic> fusionnerCarnet(Map<String, dynamic> base, Map<String, dynamic>? ajouts) {
  if (ajouts == null) return base;
  final exercices = [for (final e in base['exercices'] as List? ?? const []) if (e is Map) Map<String, dynamic>.from(e)];
  final rangement = _copie(base['rangement']) as Map<String, dynamic>? ?? <String, dynamic>{};
  final categories = [for (final c in rangement['categories'] as List? ?? const []) if (c is Map<String, dynamic>) c];
  List<Map<String, dynamic>> sous(Map<String, dynamic> c) =>
      [for (final s in c['sous_categories'] as List? ?? const []) if (s is Map<String, dynamic>) s];
  List<dynamic> places(Map<String, dynamic> s) => (s['exercices'] as List?) ?? (s['exercices'] = <dynamic>[]);

  Map<String, dynamic>? trouver(String place) {
    final morceaux = place.split('/');
    for (final c in categories) {
      if (c['id'] != morceaux.first) continue;
      final ss = sous(c);
      if (ss.isEmpty) return null;
      if (morceaux.length < 2) return ss.first;
      for (final s in ss) {
        if (s['id'] == morceaux[1]) return s;
      }
      return ss.first;
    }
    return null;
  }

  Map<String, dynamic>? placeActuelle(String id) {
    for (final c in categories) {
      for (final s in sous(c)) {
        for (final p in places(s)) {
          if (p is Map && p['id'] == id) return p as Map<String, dynamic>;
        }
      }
    }
    return null;
  }

  void retirerPlace(String id) {
    for (final c in categories) {
      for (final s in sous(c)) {
        places(s).removeWhere((p) => p is Map && p['id'] == id);
      }
    }
  }

  final nouveaux = <String>[];
  for (final brut in ajouts['exercices'] as List? ?? const []) {
    if (brut is! Map) continue;
    final e = Map<String, dynamic>.from(brut);
    final id = e['id'];
    if (id is! String || id.isEmpty) continue;
    final dejaLa = exercices.any((x) => x['id'] == id) || _dansLaGrammaire(base, id);
    // Un nouvel exercice a besoin d'un nom ; une modification, non.
    if (!dejaLa && e['nom'] is! String) continue;
    final place = e.remove('place');
    final travaille = e.remove('travaille');
    if (!dejaLa) e['consigne'] ??= '';
    final i = exercices.indexWhere((x) => x['id'] == id);
    if (i >= 0) {
      final avant = exercices[i]['explication'], apres = e['explication'];
      exercices[i] = {
        ...exercices[i],
        ...e,
        if (avant is Map && apres is Map) 'explication': {...avant, ...apres},
      };
    } else {
      exercices.add(e);
      if (!_dansLaGrammaire(base, id)) nouveaux.add(id);
    }
    final actuelle = placeActuelle(id);
    final cible = place is String ? trouver(place) : null;
    final competences = travaille is List ? [for (final x in travaille) if (x is String) x] : null;
    if (cible != null) {
      retirerPlace(id);
      places(cible).add({'id': id, 'travaille': competences ?? (actuelle?['travaille'] as List?) ?? const []});
    } else if (actuelle != null && competences != null) {
      actuelle['travaille'] = competences;
    } else if (actuelle == null) {
      // Sans place : avec les échauffements si c'en est un.
      final c = '${e['categorie'] ?? ''}'.toLowerCase();
      final defaut = trouver(c.contains('chauff') ? 'echauffer' : '');
      if (defaut != null) places(defaut).add({'id': id, 'travaille': competences ?? const []});
    }
  }
  final retires = [for (final x in ajouts['retires'] as List? ?? const []) if (x is String) x];
  for (final id in retires) {
    retirerPlace(id);
  }
  exercices.removeWhere((x) => retires.contains(x['id']));
  rangement['retires'] = retires;
  rangement['ajouts'] = nouveaux;
  rangement['favoris_de_depart'] = [
    for (final x in rangement['favoris_de_depart'] as List? ?? const []) if (!retires.contains(x)) x,
  ];
  return {...base, 'exercices': exercices, 'rangement': rangement};
}

/// Un exercice de la grammaire est déjà rangé dans le menu de l'appli.
bool _dansLaGrammaire(Map<String, dynamic> base, String id) {
  for (final c in (base['rangement'] as Map?)?['categories'] as List? ?? const []) {
    for (final s in (c as Map)['sous_categories'] as List? ?? const []) {
      for (final p in (s as Map)['exercices'] as List? ?? const []) {
        if (p is Map && p['id'] == id) return true;
      }
    }
  }
  return false;
}

Object? _copie(Object? x) => switch (x) {
      Map() => {for (final e in x.entries) '${e.key}': _copie(e.value)},
      List() => [for (final v in x) _copie(v)],
      _ => x,
    };

/// Un identifiant lisible tiré d'un nom (« Le miroir » → `le_miroir`).
String idDepuisNom(String nom) {
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i', //
    'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'œ': 'oe', 'æ': 'ae',
  };
  final b = StringBuffer();
  for (final r in nom.toLowerCase().split('')) {
    b.write(accents[r] ?? r);
  }
  final id = b.toString().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return id.isEmpty ? 'exercice' : id;
}

/// Les ajouts, avec [exercice] ajouté ou remplacé (même id) et retiré des
/// `retires`.
Map<String, dynamic> avecExercice(Map<String, dynamic>? ajouts, Map<String, dynamic> exercice) {
  final a = ajouts ?? const <String, dynamic>{};
  final id = exercice['id'];
  return {
    ...a,
    'exercices': [
      for (final e in a['exercices'] as List? ?? const []) if (e is Map && e['id'] != id) e,
      exercice,
    ],
    'retires': [for (final x in a['retires'] as List? ?? const []) if (x != id) x],
  };
}

/// Les ajouts, sans la modification de l'exercice [id] (il redevient celui
/// de l'appli), et [retire] s'il faut le cacher.
Map<String, dynamic> sansExercice(Map<String, dynamic>? ajouts, String id, {bool retire = false}) {
  final a = ajouts ?? const <String, dynamic>{};
  return {
    ...a,
    'exercices': [for (final e in a['exercices'] as List? ?? const []) if (e is Map && e['id'] != id) e],
    'retires': [
      for (final x in a['retires'] as List? ?? const []) if (x != id) x,
      if (retire) id,
    ],
  };
}

/// Ce qui ne va pas dans un fichier d'ajouts (vide : il est bon).
List<String> verifierAjouts(Map<String, dynamic> ajouts, Map<String, dynamic> base) {
  final erreurs = <String>[];
  final vus = <String>{};
  final placesValides = <String>{
    for (final c in (base['rangement'] as Map?)?['categories'] as List? ?? const [])
      if (c is Map) ...[
        '${c['id']}',
        for (final s in c['sous_categories'] as List? ?? const []) if (s is Map) '${c['id']}/${s['id']}',
      ],
  };
  final competences = <String>{
    for (final c in (base['rangement'] as Map?)?['competences'] as List? ?? const []) if (c is Map) '${c['id']}',
  };
  for (final (i, e) in (ajouts['exercices'] as List? ?? const []).indexed) {
    final ou = 'exercices[$i]';
    if (e is! Map) {
      erreurs.add('$ou : pas un objet');
      continue;
    }
    final id = e['id'];
    if (id is! String || !RegExp(r'^[a-z0-9_]+$').hasMatch(id)) erreurs.add('$ou : id manquant ou pas en minuscules_sans_accents');
    if (id is String && !vus.add(id)) erreurs.add('$ou : id « $id » en double');
    final connu = id is String &&
        ((base['exercices'] as List? ?? const []).any((x) => x is Map && x['id'] == id) || _dansLaGrammaire(base, id));
    if (!connu && (e['nom'] is! String || (e['nom'] as String).trim().isEmpty)) erreurs.add('$ou : nom manquant');
    if (e['duree'] != null && e['duree'] is! num) erreurs.add('$ou : duree en secondes (un nombre)');
    final place = e['place'];
    if (place != null && (place is! String || !placesValides.contains(place))) {
      erreurs.add('$ou : place « $place » inconnue (au choix : ${placesValides.where((p) => p.contains('/')).join(', ')})');
    }
    for (final c in e['travaille'] as List? ?? const []) {
      if (!competences.contains(c)) erreurs.add('$ou : compétence « $c » inconnue (au choix : ${competences.join(', ')})');
    }
  }
  return erreurs;
}
