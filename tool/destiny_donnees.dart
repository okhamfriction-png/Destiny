// Les exercices de la troupe, sans republier l'appli : le fichier en clair
// `donnees/exercices.json` de la branche `destiny-story-data`. L'appli le lit
// à chaque lancement (voir lib/domain/exercices/exercices_perso.dart).
//
// Pour Marouene, ou une conversation à qui il dit « ajoute-le dans l'appli » :
//
//   dart run tool/destiny_donnees.dart liste
//       tous les exercices du menu : id · nom · rangé dans · durée
//   dart run tool/destiny_donnees.dart places
//       où ranger un exercice, et ce qu'il peut travailler
//   dart run tool/destiny_donnees.dart exercice --nom "Le miroir" --place echauffer/corps_voix \
//       --minutes 5 --consigne "…" --but "…" --joueurs "Par deux" \
//       --etape "…" --etape "…" --astuce "…" --travaille corps,ecoute
//       ajoute l'exercice, puis pousse. S'il existe déjà (même --id ou même nom), l'outil
//       refuse : regarde-le d'abord (montrer <id>) — une autre conversation l'a peut-être créé.
//       Pour le modifier quand même, ajoute --modifier : seuls les champs donnés changent.
//   dart run tool/destiny_donnees.dart retirer <id>     le cache du menu
//   dart run tool/destiny_donnees.dart remettre <id>    annule une modification ou un retrait
//   dart run tool/destiny_donnees.dart montrer <id>     le JSON de l'exercice
//
// À la main : pull, modifier .destiny_donnees/exercices.json, puis push.
//   dart run tool/destiny_donnees.dart pull | verifier | push [-m "message"]
//
// Pas de mot de passe : ces données ne sont pas secrètes (le dépôt est public).
// Rien de privé ici : les notes de la troupe restent dans tool/destiny_notes.dart.

import 'dart:convert';
import 'dart:io';

import 'package:destiny/domain/exercices/exercices_perso.dart';

const _branche = 'destiny-story-data';
const _local = '.destiny_donnees';
const _fichier = '$_local/$kFichierExercicesPerso';
const _distant = 'donnees/$kFichierExercicesPerso';

Future<void> main(List<String> args) async {
  if (!File('pubspec.yaml').existsSync()) _stop('Lance l\'outil depuis la racine du dépôt DestinyStory.');
  final commande = args.isEmpty ? '' : args.first;
  final reste = args.skip(1).toList();
  switch (commande) {
    case 'liste':
      await _liste();
    case 'places':
      _places();
    case 'pull':
      await _pull();
    case 'verifier':
      _verifier(_lireLocal());
      stdout.writeln('$_fichier est bon.');
    case 'push':
      final i = reste.indexOf('-m');
      await _push(i >= 0 && i + 1 < reste.length ? reste[i + 1] : null);
    case 'exercice':
      await _exercice(reste);
    case 'retirer' || 'remettre':
      if (reste.isEmpty) _stop('Usage : $commande <id>');
      await _pull();
      final a = sansExercice(_lireLocal(), reste.first, retire: commande == 'retirer');
      _verifier(a);
      _ecrireLocal(a);
      await _push('donnees: exercice ${reste.first} ${commande == 'retirer' ? 'retiré' : 'remis comme dans l\'appli'}');
    case 'montrer':
      if (reste.isEmpty) _stop('Usage : montrer <id>');
      await _pull(silencieux: true);
      final carnet = fusionnerCarnet(_base(), _lireLocal());
      final e = (carnet['exercices'] as List).cast<Map>().where((x) => x['id'] == reste.first).firstOrNull;
      if (e == null) _stop('${reste.first} : pas dans le carnet (les exercices de la grammaire se modifient avec « exercice --id … »).');
      stdout.writeln(const JsonEncoder.withIndent('  ').convert(e));
    default:
      stdout.writeln('Usage : dart run tool/destiny_donnees.dart liste | places | exercice … | retirer <id> | '
          'remettre <id> | montrer <id> | pull | verifier | push [-m "message"]\n'
          '(le détail en tête de tool/destiny_donnees.dart)');
      exit(64);
  }
}

Never _stop(String message) {
  stderr.writeln(message);
  exit(1);
}

Future<String> _git(List<String> args, {String? dans, bool tolerer = false}) async {
  final r = await Process.run('git', args, workingDirectory: dans);
  if (r.exitCode != 0 && !tolerer) _stop('git ${args.first} a échoué :\n${r.stderr}');
  return (r.stdout as String).trim();
}

Map<String, dynamic> _base() => jsonDecode(File('assets/data/exercices.json').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _lireLocal() {
  final f = File(_fichier);
  if (!f.existsSync()) return {'exercices': <Object>[], 'retires': <Object>[]};
  final texte = f.readAsStringSync();
  if (texte.trim().isEmpty) return {'exercices': <Object>[], 'retires': <Object>[]};
  try {
    return jsonDecode(texte) as Map<String, dynamic>;
  } on FormatException catch (e) {
    _stop('$_fichier n\'est pas du JSON valide : ${e.message}');
  }
}

void _ecrireLocal(Map<String, dynamic> a) {
  File(_fichier)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(a)}\n');
}

void _verifier(Map<String, dynamic> a) {
  final erreurs = verifierAjouts(a, _base());
  if (erreurs.isNotEmpty) _stop('Le fichier ne va pas :\n- ${erreurs.join('\n- ')}');
}

Future<void> _pull({bool silencieux = false}) async {
  await _git(['fetch', '-q', 'origin', '$_branche:refs/remotes/origin/$_branche']);
  final texte = await _git(['show', 'origin/$_branche:$_distant'], tolerer: true);
  if (texte.isEmpty) {
    if (!File(_fichier).existsSync()) _ecrireLocal({'exercices': <Object>[], 'retires': <Object>[]});
  } else {
    File(_fichier)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(texte.endsWith('\n') ? texte : '$texte\n');
  }
  if (!silencieux) stdout.writeln('$_fichier : à jour.');
}

Future<void> _push(String? message) async {
  final a = _lireLocal();
  _verifier(a);
  await _git(['fetch', '-q', 'origin', '$_branche:refs/remotes/origin/$_branche']);
  final tmp = await Directory.systemTemp.createTemp('destiny_donnees_');
  try {
    await _git(['worktree', 'add', '-q', '--detach', tmp.path, 'origin/$_branche']);
    final cible = File('${tmp.path}/$_distant');
    final texte = '${const JsonEncoder.withIndent('  ').convert(a)}\n';
    if (cible.existsSync() && cible.readAsStringSync() == texte) {
      stdout.writeln('Rien de nouveau à pousser.');
      return;
    }
    cible
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(texte);
    await _git(['add', _distant], dans: tmp.path);
    final m = message ?? 'donnees: exercices de la troupe';
    await _git(['commit', '-q', '-m', m], dans: tmp.path);
    await _git(['push', '-q', 'origin', 'HEAD:refs/heads/$_branche'], dans: tmp.path);
    stdout.writeln('Poussé sur $_branche : « $m ». La troupe l\'aura au prochain lancement de l\'appli.');
  } finally {
    await _git(['worktree', 'remove', '--force', tmp.path], tolerer: true);
  }
}

/// Les exercices de la grammaire : id → titre, durée en secondes.
Map<String, (String, int)> _grammaire() {
  final g = jsonDecode(File('assets/data/destiny_grammaire.json').readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final e in g['exercices'] as List? ?? const [])
      if (e is Map && e['id'] is String)
        e['id'] as String: (
          '${e['titre'] ?? e['id']}',
          ((e['minuteur'] as Map?)?['duree_s'] as num?)?.toInt() ?? 0,
        ),
  };
}

Future<void> _liste() async {
  await _pull(silencieux: true);
  final carnet = fusionnerCarnet(_base(), _lireLocal());
  final duCarnet = {for (final e in (carnet['exercices'] as List).cast<Map>()) e['id']: e};
  final grammaire = _grammaire();
  final ajouts = ((carnet['rangement'] as Map)['ajouts'] as List?)?.toSet() ?? const {};
  final modifies = {for (final e in (_lireLocal()['exercices'] as List).cast<Map>()) e['id']};
  for (final c in ((carnet['rangement'] as Map)['categories'] as List).cast<Map>()) {
    for (final s in (c['sous_categories'] as List).cast<Map>()) {
      stdout.writeln('\n## ${c['nom']} · ${s['nom']}   (place : ${c['id']}/${s['id']})');
      for (final p in (s['exercices'] as List).cast<Map>()) {
        final id = p['id'];
        final e = duCarnet[id];
        final g = grammaire[id];
        final nom = e?['nom'] ?? g?.$1 ?? id;
        final secondes = ((e?['minuteur'] as Map?)?['duree_s'] as num?)?.toInt() ?? (e?['duree'] as num?)?.toInt() ?? g?.$2 ?? 0;
        final marque = ajouts.contains(id) ? '  [ajouté]' : (modifies.contains(id) ? '  [modifié]' : '');
        stdout.writeln('- $id · $nom${secondes > 0 ? ' · ${(secondes / 60).toStringAsFixed(secondes % 60 == 0 ? 0 : 1)} min' : ''}$marque');
      }
    }
  }
  final retires = (_lireLocal()['retires'] as List?) ?? const [];
  if (retires.isNotEmpty) stdout.writeln('\nRetirés du menu : ${retires.join(', ')}');
  final rangement = carnet['rangement'] as Map;
  final fusionnes = (rangement['fusionnes'] as Map?) ?? const {};
  if (fusionnes.isNotEmpty) {
    stdout.writeln('\nFondus dans un autre (citer celui-ci dans une séance) :');
    for (final f in fusionnes.entries) {
      stdout.writeln('- ${f.key} → ${f.value}');
    }
  }
  final supprimes = (rangement['supprimes'] as List?) ?? const [];
  if (supprimes.isNotEmpty) stdout.writeln('\nSupprimés de l\'appli : ${supprimes.join(', ')}');
}

void _places() {
  final r = _base()['rangement'] as Map;
  stdout.writeln('Places (--place) :');
  for (final c in (r['categories'] as List).cast<Map>()) {
    for (final s in (c['sous_categories'] as List).cast<Map>()) {
      stdout.writeln('  ${c['id']}/${s['id']}   ${c['nom']} · ${s['nom']}');
    }
  }
  stdout.writeln('\nCe qu\'il travaille (--travaille a,b) :');
  stdout.writeln('  ${[for (final c in (r['competences'] as List).cast<Map>()) '${c['id']} (${c['nom']})'].join(', ')}');
}

/// `exercice --nom … [--id …] [--place …] [--minutes …] [--consigne …] [--but …]
/// [--joueurs …] [--etape …]… [--astuce …] [--travaille a,b]`
Future<void> _exercice(List<String> args) async {
  final valeurs = <String, String>{};
  final etapes = <String>[];
  var modifier = false;
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a == '--modifier') {
      modifier = true;
      continue;
    }
    if (!a.startsWith('--') || i + 1 >= args.length) _stop('Option incomprise : $a');
    final v = args[++i];
    if (a == '--etape') {
      etapes.add(v);
    } else {
      valeurs[a.substring(2)] = v;
    }
  }
  const connues = {'id', 'nom', 'place', 'minutes', 'consigne', 'but', 'joueurs', 'astuce', 'travaille'};
  for (final k in valeurs.keys) {
    if (!connues.contains(k)) _stop('Option inconnue : --$k (au choix : ${connues.map((x) => '--$x').join(' ')} --etape)');
  }
  await _pull(silencieux: true);
  final ajouts = _lireLocal();
  final carnet = fusionnerCarnet(_base(), ajouts);
  final grammaire = _grammaire();
  final exercices = (carnet['exercices'] as List).cast<Map>();

  // L'exercice visé : par son id, sinon par son nom.
  var id = valeurs['id'];
  if (id == null && valeurs['nom'] != null) {
    final nom = valeurs['nom']!.toLowerCase();
    id = exercices.where((e) => '${e['nom']}'.toLowerCase() == nom).firstOrNull?['id'] as String? ??
        grammaire.entries.where((e) => e.value.$1.toLowerCase() == nom).firstOrNull?.key;
  }
  final existant = <String, dynamic>{
    ...?(ajouts['exercices'] as List).cast<Map>().where((e) => e['id'] == id).firstOrNull?.cast<String, dynamic>(),
  };
  final dansLAppli = id != null && (exercices.any((e) => e['id'] == id) || grammaire.containsKey(id));
  // Ne jamais écraser sans le vouloir ce qu'une autre conversation a écrit.
  if (!modifier && (dansLAppli || existant.isNotEmpty)) {
    final nom = exercices.where((x) => x['id'] == id).firstOrNull?['nom'] ?? grammaire[id]?.$1 ?? id;
    _stop('« $nom » ($id) existe déjà dans le catalogue : rien n\'est changé.\n'
        'Regarde-le : dart run tool/destiny_donnees.dart montrer $id\n'
        'Pour une séance, il suffit de le citer (--exercice $id).\n'
        'Pour le modifier quand même, relance avec --modifier : seuls les champs donnés changent.');
  }
  if (id == null || !dansLAppli && existant.isEmpty) {
    if (valeurs['nom'] == null) _stop('Un nouvel exercice a besoin de --nom.');
    id ??= idDepuisNom(valeurs['nom']!);
  }
  // Seulement ce qui change : le reste vient de l'appli (et suit ses mises à jour).
  final e = <String, dynamic>{...existant, 'id': id};
  if (valeurs['nom'] != null) e['nom'] = valeurs['nom'];
  if (valeurs['consigne'] != null) e['consigne'] = valeurs['consigne'];
  if (!dansLAppli) e['consigne'] ??= valeurs['but'] ?? '';
  if (valeurs['place'] != null) e['place'] = valeurs['place'];
  if (valeurs['minutes'] != null) {
    final m = double.tryParse(valeurs['minutes']!.replaceAll(',', '.'));
    if (m == null) _stop('--minutes : un nombre (ex. 5 ou 3,5).');
    e['duree'] = (m * 60).round();
    e['minuteur'] = {'duree_s': (m * 60).round(), 'tours': 1, 'pause_s': 0};
  }
  if (valeurs['travaille'] != null) {
    e['travaille'] = [for (final x in valeurs['travaille']!.split(',')) if (x.trim().isNotEmpty) x.trim()];
  }
  final explication = Map<String, dynamic>.from(e['explication'] as Map? ?? const {});
  if (valeurs['but'] != null) explication['but'] = valeurs['but'];
  if (valeurs['joueurs'] != null) explication['joueurs'] = valeurs['joueurs'];
  if (valeurs['astuce'] != null) explication['astuce'] = valeurs['astuce'];
  if (etapes.isNotEmpty) explication['etapes'] = etapes;
  if (explication.isNotEmpty) {
    if (!dansLAppli) {
      explication['but'] ??= e['consigne'];
      explication['etapes'] ??= <String>[];
    }
    e['explication'] = explication;
  }
  if (!dansLAppli && '${e['place'] ?? ''}'.startsWith('echauffer')) e['categorie'] ??= 'Échauffement';
  final nouveaux = avecExercice(ajouts, e);
  _verifier(nouveaux);
  _ecrireLocal(nouveaux);
  final nom = e['nom'] ?? exercices.where((x) => x['id'] == id).firstOrNull?['nom'] ?? grammaire[id]?.$1 ?? id;
  await _push('donnees: exercice « $nom »');
  stdout.writeln('${dansLAppli ? 'Modifié' : 'Ajouté'} : $id · $nom');
}
