// Destiny Note en ligne de commande : les notes privées de Marouene, chiffrées
// sur la branche orpheline `destiny-story-data`.
//
//   dart run tool/destiny_notes.dart init    crée la branche, crypto.json et canari.enc
//   dart run tool/destiny_notes.dart pull    déchiffre tout dans .destiny_notes/
//   dart run tool/destiny_notes.dart push [-m "notes: CR répète du 22/11"]
//                                            chiffre .destiny_notes/ et pousse
//
// L'agenda, d'une commande (pull, modification, push) — pour Marouene ou une
// conversation à qui il dit « mets-le dans l'appli » :
//   dart run tool/destiny_notes.dart agenda          les séances à venir et passées
//   dart run tool/destiny_notes.dart seance --date 2026-12-20 [--type repetition|spectacle]
//       [--heure "14 h – 17 h"] [--lieu "Salle Vilar"] [--objectif "…"] [--ouverture "…"]
//       [--echauffement "Le miroir · 5 min"]… [--exercice "Duo · 2 min"]…
//       [--organisation "…"]… [--preparer "…"]… [--dire "…"]… [--distribution "…"] [--devise "…"]
//   --dire : ce que le meneur a à dire (« ! » devant : important ; « Prénom : … » pour quelqu'un).
//       [--remplacer]   (sans lui, échauffements, exercices… s'ajoutent à ceux déjà prévus)
//       [--retirer]     (retire la séance de l'agenda)
//   Sans --type : le jour habituel décide (le dimanche : répétition ; le vendredi : spectacle).
//   Échauffements et exercices sont de VRAIS exercices du catalogue (son id ou son nom, avec ou
//   sans durée : --exercice bascule_de_statut, --exercice "La bascule de statut · 15 min") :
//   pendant la répète, on les ouvre d'un appui. Un exercice absent du catalogue est refusé ;
//   on le crée d'abord, avec sa règle : dart run tool/destiny_donnees.dart exercice --nom "…" …
//
// Le mot de passe est lu SEULEMENT dans la variable d'environnement
// DESTINY_NOTES_PASSWORD. Il n'est jamais écrit, affiché ni journalisé.
// Rien n'est jamais supprimé de la branche : l'historique reste.
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:destiny/domain/exercices/exercices_perso.dart';
import 'package:destiny/domain/notes/chiffrement_notes.dart';
import 'package:destiny/domain/notes/exercices_de_seance.dart';
import 'package:destiny/domain/notes/notes.dart';
import 'package:destiny/domain/notes/notes_a_dire.dart';

const _branche = 'destiny-story-data';
const _local = '.destiny_notes';
const _empreintes = '$_local/.dernier_pull.json';

Future<void> main(List<String> args) async {
  if (!File('pubspec.yaml').existsSync() || !Directory('.git').existsSync() && !File('.git').existsSync()) {
    _stop('Lance l\'outil depuis la racine du dépôt DestinyStory.');
  }
  final commande = args.isEmpty ? '' : args.first;
  switch (commande) {
    case 'init':
      await _init();
    case 'pull':
      await _pull(force: args.contains('--force'));
    case 'push':
      final i = args.indexOf('-m');
      await _push(i >= 0 && i + 1 < args.length ? args[i + 1] : null);
    case 'agenda':
      await _pull();
      _montrerAgenda(_lireAgenda(), catalogue: await _catalogue());
    case 'seance':
      await _seance(args.skip(1).toList());
    default:
      stdout.writeln('Usage : dart run tool/destiny_notes.dart init | pull [--force] | push [-m "message"] | agenda | seance …\n'
          '(le détail en tête de tool/destiny_notes.dart)');
      exit(64);
  }
}

Never _stop(String message) {
  stderr.writeln(message);
  exit(1);
}

String _motDePasse() {
  final m = Platform.environment['DESTINY_NOTES_PASSWORD'];
  if (m == null || m.isEmpty) {
    _stop('La variable DESTINY_NOTES_PASSWORD n\'est pas définie.\n'
        'Marouene la définit lui-même, dans son terminal, sans l\'écrire dans un fichier :\n'
        '  read -s DESTINY_NOTES_PASSWORD && export DESTINY_NOTES_PASSWORD\n'
        'ou, une fois pour toutes, dans le trousseau macOS :\n'
        '  security add-generic-password -a "\$USER" -s destiny-notes -w\n'
        'puis : DESTINY_NOTES_PASSWORD="\$(security find-generic-password -s destiny-notes -w)" dart run tool/destiny_notes.dart …');
  }
  return m;
}

Future<String> _git(List<String> args, {String? dans, bool tolerer = false}) async {
  final r = await Process.run('git', args, workingDirectory: dans);
  if (r.exitCode != 0 && !tolerer) _stop('git ${args.first} a échoué :\n${r.stderr}');
  return (r.stdout as String).trim();
}

Future<bool> _brancheDistanteExiste() async =>
    (await _git(['ls-remote', '--heads', 'origin', _branche])).isNotEmpty;

Future<void> _recuperer() async {
  await _git(['fetch', '-q', 'origin', '$_branche:refs/remotes/origin/$_branche']);
}

Future<SecretKey> _cle(Map<String, Object?> parametres, String canari) async {
  final cle = await ChiffrementNotes.deriverCle(_motDePasse(), parametres);
  if (!await ChiffrementNotes.verifierCanari(cle, canari)) _stop('Mot de passe incorrect : le canari ne se déchiffre pas.');
  return cle;
}

Future<void> _init() async {
  _motDePasse();
  if (await _brancheDistanteExiste()) _stop('La branche $_branche existe déjà sur GitHub : rien à initialiser.');
  final tmp = await Directory.systemTemp.createTemp('destiny_notes_');
  try {
    await _git(['worktree', 'add', '-q', '--detach', tmp.path, 'HEAD']);
    await _git(['checkout', '-q', '--orphan', _branche], dans: tmp.path);
    await _git(['rm', '-rfq', '.'], dans: tmp.path);
    final sel = ChiffrementNotes.nouveauSel();
    final parametres = ChiffrementNotes.parametres(sel);
    final cle = await ChiffrementNotes.deriverCle(_motDePasse(), parametres);
    Directory('${tmp.path}/notes/entries').createSync(recursive: true);
    File('${tmp.path}/notes/crypto.json').writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(parametres)}\n');
    File('${tmp.path}/notes/canari.enc').writeAsStringSync(await ChiffrementNotes.canari(cle));
    await _git(['add', 'notes'], dans: tmp.path);
    await _git(['commit', '-q', '-m', 'notes: création de Destiny Note (chiffré)'], dans: tmp.path);
    await _git(['-c', 'http.postBuffer=524288000', 'push', '-q', 'origin', 'HEAD:refs/heads/$_branche'], dans: tmp.path);
    stdout.writeln('Branche $_branche créée et poussée (crypto.json + canari.enc).');
  } finally {
    await _git(['worktree', 'remove', '--force', tmp.path], tolerer: true);
    await _git(['branch', '-q', '-D', _branche], tolerer: true);
  }
}

Future<String> _empreinte(String texte) async =>
    base64.encode((await Sha256().hash(utf8.encode(texte))).bytes);

Future<Map<String, String>> _lireEmpreintes() async {
  final f = File(_empreintes);
  if (!f.existsSync()) return {};
  return (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>).cast<String, String>();
}

/// Les fichiers en clair de .destiny_notes/ (chemin relatif à notes/, sans .json).
Map<String, File> _fichiersLocaux() {
  final dossier = Directory('$_local/notes');
  if (!dossier.existsSync()) return {};
  return {
    for (final f in dossier.listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.json'))
        f.path.substring(dossier.path.length + 1, f.path.length - '.json'.length): f,
  };
}

Future<void> _pull({bool force = false}) async {
  if (!await _brancheDistanteExiste()) _stop('La branche $_branche n\'existe pas encore : lance d\'abord « init ».');
  await _recuperer();
  const ref = 'origin/$_branche';
  // Des modifications locales pas encore poussées ? On ne les écrase pas.
  final avant = await _lireEmpreintes();
  if (!force) {
    for (final e in _fichiersLocaux().entries) {
      final connue = avant[e.key];
      if (connue == null || connue != await _empreinte(e.value.readAsStringSync())) {
        _stop('.destiny_notes/notes/${e.key}.json a été modifié depuis le dernier pull : '
            'lance d\'abord « push » (ou « pull --force » pour l\'écraser).');
      }
    }
  }
  final parametres = jsonDecode(await _git(['show', '$ref:notes/crypto.json'])) as Map<String, dynamic>;
  final cle = await _cle(parametres, await _git(['show', '$ref:notes/canari.enc']));
  final noms = (await _git(['ls-tree', '-r', '--name-only', ref, 'notes/'])).split('\n');
  final empreintes = <String, String>{};
  var n = 0;
  for (final nom in noms) {
    if (!nom.endsWith('.enc') || nom == 'notes/canari.enc') continue;
    final texte = await ChiffrementNotes.dechiffrer(cle, await _git(['show', '$ref:$nom']));
    final rel = nom.substring('notes/'.length, nom.length - '.enc'.length);
    final f = File('$_local/notes/$rel.json')..parent.createSync(recursive: true);
    f.writeAsStringSync(texte.endsWith('\n') ? texte : '$texte\n');
    empreintes[rel] = await _empreinte(f.readAsStringSync());
    n++;
  }
  File(_empreintes)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(jsonEncode(empreintes));
  stdout.writeln('$n fichiers déchiffrés dans $_local/notes/.');
}

/// L'index, reconstruit depuis les entrées.
Future<void> _reconstruireIndex() async {
  final entrees = <ResumeNote>[];
  final dossier = Directory('$_local/notes/entries');
  if (dossier.existsSync()) {
    for (final f in dossier.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      entrees.add(EntreeNote.depuisJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>).resumeIndex);
    }
  }
  final index = {
    'entrees': [for (final r in trierIndex(entrees)) r.versJson()],
    'mis_a_jour_le': DateTime.now().toIso8601String().substring(0, 10),
  };
  final f = File('$_local/notes/index.json')..parent.createSync(recursive: true);
  final ancien = f.existsSync() ? jsonDecode(f.readAsStringSync()) as Map<String, dynamic> : null;
  // La date seule ne justifie pas une réécriture.
  if (ancien != null && jsonEncode(ancien['entrees']) == jsonEncode(index['entrees'])) return;
  f.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(index)}\n');
}

Future<void> _push(String? message) async {
  if (!await _brancheDistanteExiste()) _stop('La branche $_branche n\'existe pas encore : lance d\'abord « init ».');
  if (_fichiersLocaux().isEmpty) _stop('Rien dans $_local/notes/ : lance d\'abord « pull ».');
  // Chaque entrée doit se relire.
  for (final e in _fichiersLocaux().entries.where((e) => e.key.startsWith('entries/'))) {
    final j = jsonDecode(e.value.readAsStringSync()) as Map<String, dynamic>;
    if ('entries/${j['id']}' != e.key) _stop('${e.value.path} : son id (${j['id']}) ne correspond pas au nom du fichier.');
  }
  await _reconstruireIndex();
  await _recuperer();
  final tmp = await Directory.systemTemp.createTemp('destiny_notes_');
  try {
    await _git(['worktree', 'add', '-q', '--detach', tmp.path, 'origin/$_branche']);
    final parametres = jsonDecode(File('${tmp.path}/notes/crypto.json').readAsStringSync()) as Map<String, dynamic>;
    final cle = await _cle(parametres, File('${tmp.path}/notes/canari.enc').readAsStringSync());
    var changes = 0;
    for (final e in _fichiersLocaux().entries) {
      final texte = e.value.readAsStringSync();
      jsonDecode(texte); // JSON valide, sinon on s'arrête.
      final cible = File('${tmp.path}/notes/${e.key}.enc');
      if (cible.existsSync()) {
        final distant = await ChiffrementNotes.dechiffrer(cle, cible.readAsStringSync());
        if (distant.trim() == texte.trim()) continue;
      }
      cible.parent.createSync(recursive: true);
      cible.writeAsStringSync(await ChiffrementNotes.chiffrer(cle, texte));
      changes++;
    }
    if (changes == 0) {
      stdout.writeln('Rien de nouveau à pousser.');
      return;
    }
    await _git(['add', 'notes'], dans: tmp.path);
    final m = message ?? 'notes: mise à jour du ${DateTime.now().toIso8601String().substring(0, 10)}';
    await _git(['commit', '-q', '-m', m], dans: tmp.path);
    await _git(['-c', 'http.postBuffer=524288000', 'push', '-q', 'origin', 'HEAD:refs/heads/$_branche'], dans: tmp.path);
    final empreintes = await _lireEmpreintes();
    for (final e in _fichiersLocaux().entries) {
      empreintes[e.key] = await _empreinte(e.value.readAsStringSync());
    }
    File(_empreintes).writeAsStringSync(jsonEncode(empreintes));
    stdout.writeln('$changes fichier(s) chiffré(s) et poussé(s) sur $_branche : « $m ».');
  } finally {
    await _git(['worktree', 'remove', '--force', tmp.path], tolerer: true);
  }
}

String _aujourdhui() => DateTime.now().toIso8601String().substring(0, 10);

/// L'agenda déchiffré ; avant lui, la prochaine séance et ses « suivantes ».
AgendaNotes _lireAgenda() {
  final f = File('$_local/notes/agenda.json');
  if (f.existsSync()) return AgendaNotes.depuisJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  final ancienne = File('$_local/notes/prochaine_seance.json');
  return AgendaNotes.depuisAncienne(ancienne.existsSync()
      ? ProchaineSeance.depuisJson(jsonDecode(ancienne.readAsStringSync()) as Map<String, dynamic>)
      : null);
}

/// Le catalogue d'exercices de l'appli : le carnet et la grammaire publiés,
/// plus les exercices de la troupe (`donnees/exercices.json`).
Future<Map<String, ExerciceCatalogue>> _catalogue() async {
  Future<String> montrer(String chemin) async {
    final r = await Process.run('git', ['show', chemin]);
    return r.exitCode == 0 ? r.stdout as String : '';
  }

  Map<String, dynamic> json(String texte, String repli) =>
      jsonDecode(texte.trim().isEmpty ? File(repli).readAsStringSync() : texte) as Map<String, dynamic>;
  final base = json(await montrer('HEAD:assets/data/exercices.json'), 'assets/data/exercices.json');
  final grammaire = json(await montrer('HEAD:assets/data/destiny_grammaire.json'), 'assets/data/destiny_grammaire.json');
  final troupe = await montrer('origin/$_branche:donnees/exercices.json');
  final ajouts = troupe.trim().isEmpty ? null : jsonDecode(troupe) as Map<String, dynamic>;
  final carnet = fusionnerCarnet(base, ajouts);
  _repris = exercicesRepris(carnet, grammaire);
  return catalogueExercices(carnet, grammaire);
}

/// Les exercices fondus dans un autre (« À la manière de » → le Duo), lus
/// avec le catalogue.
Map<String, String> _repris = const {};

/// Les lignes qui ne sont pas des exercices du catalogue.
List<String> _horsCatalogue(ProchaineSeance s, Map<String, ExerciceCatalogue> catalogue) => [
      for (final l in [...s.echauffements, ...s.deroule])
        if (chercherAuCatalogue(catalogue, l, repris: _repris) == null) l,
    ];

void _montrerAgenda(AgendaNotes a, {Map<String, ExerciceCatalogue>? catalogue}) {
  final jour = _aujourdhui();
  String ligne(ProchaineSeance s) {
    final quoi = [
      if (s.echauffements.isNotEmpty) '${s.echauffements.length} échauffement(s)',
      if (s.deroule.isNotEmpty) '${s.deroule.length} exercice(s)',
    ];
    return '- ${s.date} · ${s.type.libelle}${s.heure.isEmpty ? '' : ' · ${s.heure}'}${s.lieu.isEmpty ? '' : ' · ${s.lieu}'}'
        '${quoi.isEmpty ? ' · à programmer' : ' · ${quoi.join(', ')}'}';
  }

  stdout.writeln('À venir :');
  for (final s in a.aVenir(jour)) {
    stdout.writeln(ligne(s));
    for (final l in catalogue == null ? const <String>[] : _horsCatalogue(s, catalogue)) {
      stdout.writeln('    ⚠ pas dans le catalogue : « $l » — à créer (destiny_donnees.dart exercice) ou à retirer');
    }
  }
  stdout.writeln('\nHistorique :');
  for (final s in a.passees(jour).take(10)) {
    stdout.writeln(ligne(s));
  }
  stdout.writeln('\nRépétitions le ${nomDuJour(a.jourRepetition)}, spectacles le ${nomDuJour(a.jourSpectacle)}.');
}

Future<void> _seance(List<String> args) async {
  final valeurs = <String, String>{};
  final listes = <String, List<String>>{};
  var remplacer = false, retirer = false;
  const simples = {'date', 'type', 'heure', 'lieu', 'objectif', 'ouverture', 'distribution', 'devise', 'spectacle'};
  const multiples = {'echauffement', 'exercice', 'organisation', 'preparer', 'dire'};
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a == '--remplacer') {
      remplacer = true;
      continue;
    }
    if (a == '--retirer') {
      retirer = true;
      continue;
    }
    if (!a.startsWith('--') || i + 1 >= args.length) _stop('Option incomprise : $a');
    final k = a.substring(2), v = args[++i];
    if (simples.contains(k)) {
      valeurs[k] = v;
    } else if (multiples.contains(k)) {
      (listes[k] ??= []).add(v);
    } else {
      _stop('Option inconnue : $a');
    }
  }
  final date = valeurs['date'];
  if (date == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) || DateTime.tryParse(date) == null) {
    _stop('--date AAAA-MM-JJ est obligatoire (ex. --date 2026-12-20).');
  }
  await _pull();
  // Les échauffements et les exercices : de vrais exercices du catalogue.
  if (listes['dire'] case final l?) listes['dire'] = [for (final x in l) ...lignesADire(x)];
  final catalogue = await _catalogue();
  final inconnus = <String>[];
  for (final cle in const ['echauffement', 'exercice']) {
    final l = listes[cle];
    if (l == null) continue;
    listes[cle] = [
      for (final v in l)
        if (chercherAuCatalogue(catalogue, v, repris: _repris) case final e?)
          ligneDuCatalogue(e, duree: dureeDeLigne(v))
        else
          (inconnus..add(v)).last,
    ];
  }
  if (inconnus.isNotEmpty) {
    _stop('Pas dans le catalogue d\'exercices : ${inconnus.map((x) => '« $x »').join(', ')}.\n'
        'Une séance ne prend que de vrais exercices, qu\'on ouvre d\'un appui pendant la répète.\n'
        'Crée-le d\'abord, avec sa règle, puis relance cette commande :\n'
        '  dart run tool/destiny_donnees.dart exercice --nom "…" --place … --minutes … --consigne "…" '
        '--but "…" --joueurs "…" --etape "…" --etape "…" --astuce "…" --travaille …\n'
        '  dart run tool/destiny_donnees.dart push -m "donnees: …"\n'
        '(dart run tool/destiny_donnees.dart liste pour voir le catalogue, places pour les places.)');
  }
  var agenda = _lireAgenda();
  final jour = DateTime.parse(date).weekday;
  final type = switch (valeurs['type']) {
    'spectacle' => TypeNote.spectacle,
    'repetition' || 'répétition' => TypeNote.repetition,
    null => jour == agenda.jourSpectacle ? TypeNote.spectacle : TypeNote.repetition,
    final t => _stop('--type : repetition ou spectacle (pas « $t »).'),
  };
  final existante = agenda.seances.where((s) => s.date == date && s.type == type).firstOrNull;
  if (retirer) {
    if (existante == null) _stop('Pas de ${type.libelle.toLowerCase()} le $date dans l\'agenda.');
    agenda = agenda.sans(existante.cle, jour: _aujourdhui());
  } else {
    final base = existante ?? agenda.nouvelle(type, _aujourdhui(), date: date);
    List<String> fusion(List<String> avant, String cle) =>
        listes[cle] == null ? avant : (remplacer ? listes[cle]! : [...avant, ...listes[cle]!.where((x) => !avant.contains(x))]);
    final j = {
      ...base.versJson(),
      'id': base.cle,
      'type': type.id,
      if (valeurs['heure'] != null) 'heure': valeurs['heure'],
      if (valeurs['lieu'] != null) 'lieu': valeurs['lieu'],
      if (valeurs['objectif'] != null) 'objectif': valeurs['objectif'],
      if (valeurs['ouverture'] != null) 'ouverture': valeurs['ouverture'],
      if (valeurs['distribution'] != null) 'distribution': valeurs['distribution'],
      if (valeurs['devise'] != null) 'devise': valeurs['devise'],
      if (valeurs['spectacle'] != null) 'prochain_spectacle': valeurs['spectacle'],
      'echauffements': fusion(base.echauffements, 'echauffement'),
      'deroule': fusion(base.deroule, 'exercice'),
      'organisation': fusion(base.organisation, 'organisation'),
      'a_preparer': fusion(base.aPreparer, 'preparer'),
      'a_dire': fusion(base.aDire, 'dire'),
      'mis_a_jour_le': _aujourdhui(),
    };
    agenda = agenda.avec(ProchaineSeance.depuisJson(j), jour: _aujourdhui());
  }
  File('$_local/notes/agenda.json')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(agenda.versJson())}\n');
  await _push(retirer
      ? 'notes: séance du $date retirée'
      : 'notes: ${type.libelle.toLowerCase()} du $date${existante == null ? ' programmée' : ' modifiée'}');
  _montrerAgenda(agenda, catalogue: catalogue);
}
