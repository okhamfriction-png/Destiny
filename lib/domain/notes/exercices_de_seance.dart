/// Les exercices d'une séance sont de vrais exercices : chaque ligne de
/// l'échauffement et du déroulé (« Duo · 2 min ») renvoie à un exercice du
/// catalogue, qu'on ouvre d'un appui pendant la répétition. Un exercice qui
/// n'existe pas encore se crée d'abord, avec sa règle.
library;

import 'notes.dart';

/// Un exercice du catalogue tel qu'une séance le cite.
typedef ExerciceCatalogue = ({String id, String nom, int secondes});

/// Le titre d'une ligne de séance, sans sa durée : « Duo · 2 min » → « Duo ».
String titreDeLigne(String ligne) {
  final i = ligne.lastIndexOf(' · ');
  return (i < 0 ? ligne : ligne.substring(0, i)).trim();
}

/// La durée d'une ligne de séance : « Duo · 2 min » → « 2 min ».
String dureeDeLigne(String ligne) {
  final i = ligne.lastIndexOf(' · ');
  return i < 0 ? '' : ligne.substring(i + 3).trim();
}

/// Le catalogue vu par les outils (sans Flutter) : le carnet déjà fusionné
/// avec les exercices de la troupe ([carnet], voir `fusionnerCarnet`) et les
/// exercices de la grammaire. Les exercices retirés du menu n'y sont pas.
Map<String, ExerciceCatalogue> catalogueExercices(
    Map<String, dynamic> carnet, Map<String, dynamic> grammaire) {
  final rangement = carnet['rangement'] as Map?;
  final retires = {
    ...(rangement?['retires'] as List? ?? const []),
    ...(rangement?['supprimes'] as List? ?? const []),
    ...((rangement?['fusionnes'] as Map?)?.keys ?? const []),
  };
  final out = <String, ExerciceCatalogue>{};
  for (final e in grammaire['exercices'] as List? ?? const []) {
    if (e is! Map || e['id'] is! String) continue;
    final id = e['id'] as String;
    out[id] = (
      id: id,
      nom: '${e['titre'] ?? id}',
      secondes: ((e['minuteur'] as Map?)?['duree_s'] as num?)?.toInt() ?? 0,
    );
  }
  for (final e in carnet['exercices'] as List? ?? const []) {
    if (e is! Map || e['id'] is! String) continue;
    final id = e['id'] as String;
    out[id] = (
      id: id,
      nom: '${e['nom'] ?? out[id]?.nom ?? id}',
      secondes: ((e['minuteur'] as Map?)?['duree_s'] as num?)?.toInt() ??
          (e['duree'] as num?)?.toInt() ??
          out[id]?.secondes ??
          0,
    );
  }
  out.removeWhere((id, _) => retires.contains(id));
  return out;
}

/// Les exercices fondus dans un autre (« À la manière de » → le Duo) : leur
/// id et leur ancien titre (sans accents ni majuscules) → l'id qui les a
/// repris.
Map<String, String> exercicesRepris(Map<String, dynamic> carnet, Map<String, dynamic> grammaire) {
  final f = (carnet['rangement'] as Map?)?['fusionnes'] as Map? ?? const {};
  final titres = <String, String>{
    for (final e in grammaire['exercices'] as List? ?? const [])
      if (e is Map && e['id'] is String) e['id'] as String: '${e['titre'] ?? ''}',
    for (final e in carnet['exercices'] as List? ?? const [])
      if (e is Map && e['id'] is String) e['id'] as String: '${e['nom'] ?? ''}',
  };
  return {
    for (final x in f.entries)
      if (x.key is String && x.value is String) ...{
        x.key as String: x.value as String,
        if (normaliserRecherche(titres[x.key] ?? '') case final t when t.isNotEmpty) t: x.value as String,
      },
  };
}

/// L'exercice que cite [texte] : son id (« bascule_de_statut ») ou son nom,
/// avec ou sans durée (« La bascule de statut · 15 min »), sans tenir compte
/// des accents ni des majuscules.
///
/// Un exercice fondu dans un autre ([repris], voir [exercicesRepris]) rend
/// celui qui l'a repris.
ExerciceCatalogue? chercherAuCatalogue(Map<String, ExerciceCatalogue> catalogue, String texte,
    {Map<String, String> repris = const {}}) {
  final brut = texte.trim();
  if (catalogue[brut] case final e?) return e;
  final avant = titreDeLigne(brut);
  if (catalogue[avant] case final e?) return e;
  final titre = normaliserRecherche(avant);
  if (titre.isEmpty) return null;
  for (final e in catalogue.values) {
    if (normaliserRecherche(e.nom) == titre) return e;
  }
  final cible = repris[brut] ?? repris[avant] ?? repris[titre];
  return cible == null ? null : catalogue[cible];
}

/// La durée lisible d'un exercice : « 15 min », « 2,5 min ».
String minutesLisibles(int secondes) {
  if (secondes <= 0) return '';
  final m = secondes / 60;
  return '${m == m.roundToDouble() ? m.round() : m.toStringAsFixed(1).replaceAll('.', ',')} min';
}

/// La ligne de séance d'un exercice du catalogue : son nom, puis la durée
/// demandée (« 20 min ») ou, à défaut, la sienne.
String ligneDuCatalogue(ExerciceCatalogue e, {String duree = ''}) =>
    ligneDeroule(e.nom, duree.trim().isEmpty ? minutesLisibles(e.secondes) : duree);
