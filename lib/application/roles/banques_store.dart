import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/roles/roles.dart';

/// Les banques de l'appli : `roles.json` (prénoms, rôles de secours,
/// banques des exercices) et `roles_evenements.json` (relations, situations
/// de chaque paire de rôles), plus ce que l'utilisateur a changé depuis
/// l'écran « Banques » (gardé sur l'appareil). Les rôles d'un lieu sont dans
/// le catalogue des lieux.
class BanquesStore extends ChangeNotifier {
  BanquesStore();

  static BanquesStore instance = BanquesStore();

  static const String asset = 'assets/data/roles.json';
  static const String assetEvenements = 'assets/data/roles_evenements.json';

  /// Les ajouts de la 2.11, relus une fois.
  static const String _cleAncienne = 'banques_ajouts_v1';
  static const String _cle = 'banques_v2';

  Map<String, dynamic> _json = const {};
  Map<String, dynamic> _evenements = const {};
  Map<String, List<String>> _ajouts = {};
  Map<String, List<String>> _retraits = {};
  List<ModeleRelation> _relations = [];
  Map<String, Map<String, String>> _situations = {};
  BanqueRoles _banque = BanqueRoles.vide;
  bool _charge = false;
  Future<void>? _chargement;

  BanqueRoles get banque => _banque;
  bool get charge => _charge;

  /// Les identifiants des banques des exercices (`emotions`, `objets`…),
  /// dans l'ordre du fichier.
  List<String> get banquesExercices => [for (final k in (_json['banques'] as Map? ?? const {}).keys) '$k'];

  /// Charge les fichiers et les changements (une seule fois).
  Future<void> charger({AssetBundle? bundle}) => _chargement ??= _charger(bundle ?? rootBundle);

  Future<void> _charger(AssetBundle bundle) async {
    Future<Map<String, dynamic>> lire(String chemin) async {
      try {
        return Map<String, dynamic>.from(jsonDecode(await bundle.loadString(chemin)) as Map);
      } catch (_) {
        return const {};
      }
    }

    _json = await lire(asset);
    _evenements = await lire(assetEvenements);
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_cle);
      if (brut != null) {
        _lireChangements(jsonDecode(brut) as Map);
      } else if (prefs.getString(_cleAncienne) case final ancien?) {
        _ajouts = _reprendre211(_listes(jsonDecode(ancien)));
      }
    } catch (_) {}
    _reconstruire();
  }

  static Map<String, List<String>> _listes(Object? j) => {
        for (final e in (j as Map? ?? const {}).entries) '${e.key}': [for (final x in e.value as List) '$x'],
      };

  /// Les ajouts de la 2.11 : deux banques ont changé de nom ; une relation
  /// tapée d'un seul tenant n'a pas les formes qu'il faut maintenant.
  static Map<String, List<String>> _reprendre211(Map<String, List<String>> a) => {
        for (final e in a.entries)
          if (!e.key.startsWith('relations.'))
            switch (e.key) {
              'metiers_generiques' => 'roles_secours',
              'banques.evenements' => 'banques.evenements_scene',
              final k => k,
            }: e.value,
      };

  void _lireChangements(Map<dynamic, dynamic> j) {
    _ajouts = _listes(j['ajouts']);
    _retraits = _listes(j['retraits']);
    _relations = [
      for (final r in (j['relations'] as List? ?? const []))
        if (ModeleRelation.depuisJson(r) case final ModeleRelation m) m,
    ];
    _situations = {
      for (final l in (j['situations'] as Map? ?? const {}).entries)
        '${l.key}': {for (final p in (l.value as Map).entries) '${p.key}': '${p.value}'},
    };
  }

  /// Pour les tests : les fichiers déjà lus.
  @visibleForTesting
  void chargerDepuis(Map<String, dynamic> json, Map<String, dynamic> evenements,
      {Map<String, List<String>> ajouts = const {}}) {
    _json = json;
    _evenements = evenements;
    _ajouts = {for (final e in ajouts.entries) e.key: [...e.value]};
    _retraits = {};
    _relations = [];
    _situations = {};
    _chargement = Future.value();
    _reconstruire();
  }

  void _reconstruire() {
    _banque = BanqueRoles.depuisJson(
      _json,
      _evenements,
      changements: ChangementsBanques(
          ajouts: _ajouts, retraits: _retraits, relations: _relations, situations: _situations),
    );
    _charge = true;
    notifyListeners();
  }

  Future<void> _appliquer() async {
    _reconstruire();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _cle,
          jsonEncode({
            'ajouts': _ajouts,
            'retraits': _retraits,
            'relations': [for (final r in _relations) r.versJson()],
            'situations': _situations,
          }));
    } catch (_) {}
  }

  /// Le contenu de la banque [cle] : `prenoms.feminins`, `roles_secours`,
  /// `roles_feminins`, `banques.emotions`…
  List<String> contenu(String cle) {
    final b = _banque;
    if (cle.startsWith('banques.')) return b.banques[cle.substring(8)] ?? const [];
    return switch (cle) {
      'prenoms.feminins' => b.prenomsFeminins,
      'prenoms.masculins' => b.prenomsMasculins,
      'prenoms.mixtes' => b.prenomsMixtes,
      'roles_secours' => b.rolesSecours,
      'roles_feminins' => b.rolesFeminins,
      _ => const [],
    };
  }

  /// Vrai si la banque [cle] n'est plus celle de l'appli.
  bool modifiee(String cle) => (_ajouts[cle]?.isNotEmpty ?? false) || (_retraits[cle]?.isNotEmpty ?? false);

  Future<void> ajouter(String cle, String valeur) async {
    final v = valeur.trim();
    if (v.isEmpty || contenu(cle).contains(v)) return;
    // Un élément de l'appli qu'on avait retiré revient à sa place.
    if (_retraits[cle]?.contains(v) ?? false) {
      _retraits = {..._retraits, cle: [..._retraits[cle]!]..remove(v)};
    } else {
      _ajouts = {..._ajouts, cle: [...?_ajouts[cle], v]};
    }
    await _appliquer();
  }

  Future<void> retirer(String cle, String valeur) async {
    if (!contenu(cle).contains(valeur)) return;
    if (_ajouts[cle]?.contains(valeur) ?? false) {
      _ajouts = {..._ajouts, cle: [..._ajouts[cle]!]..remove(valeur)};
    } else {
      _retraits = {..._retraits, cle: [...?_retraits[cle], valeur]};
    }
    await _appliquer();
  }

  /// Remplace [ancien] par [nouveau].
  Future<void> modifier(String cle, String ancien, String nouveau) async {
    final v = nouveau.trim();
    if (v.isEmpty || v == ancien) return;
    await retirer(cle, ancien);
    await ajouter(cle, v);
  }

  /// La banque telle que livrée avec l'appli.
  Future<void> retablir(String cle) async {
    _ajouts = {..._ajouts}..remove(cle);
    _retraits = {..._retraits}..remove(cle);
    await _appliquer();
  }

  // ---------------------------------------------------------- relations

  /// Ajoute [r], ou remplace celle du même identifiant.
  Future<void> enregistrerRelation(ModeleRelation r) async {
    _relations = [for (final x in _relations) if (x.id != r.id) x, r];
    await _appliquer();
  }

  Future<void> retirerRelation(String id) async {
    _relations = [for (final x in _relations) if (x.id != id) x];
    _retraits = {..._retraits, 'relations': {...?_retraits['relations'], id}.toList()};
    await _appliquer();
  }

  bool get relationsModifiees => _relations.isNotEmpty || (_retraits['relations']?.isNotEmpty ?? false);

  Future<void> retablirRelations() async {
    _relations = [];
    _retraits = {..._retraits}..remove('relations');
    await _appliquer();
  }

  // ---------------------------------------------------------- situations

  /// Écrit la situation d'une paire de rôles d'un lieu.
  Future<void> ecrireSituation(String lieu, String r1, String r2, String texte) async {
    final l = cleLieu(lieu);
    _situations = {..._situations, l: {...?_situations[l], clePaire(r1, r2): texte.trim()}};
    await _appliquer();
  }

  /// Un lieu change de nom : ses situations le suivent.
  Future<void> renommerLieu(String ancien, String nouveau) async {
    final (a, n) = (cleLieu(ancien), cleLieu(nouveau));
    final m = _banque.situations[a];
    if (a == n || m == null || m.isEmpty) return;
    _situations = {
      ..._situations,
      n: {for (final e in m.entries) e.key: e.value.texte, ...?_situations[n]},
    };
    await _appliquer();
  }

  /// Un rôle d'un lieu change de nom : ses situations le suivent.
  Future<void> renommerRole(String lieu, String ancien, String nouveau, List<String> autres) async {
    final l = cleLieu(lieu);
    final reprises = {
      for (final r in autres)
        if (r != ancien && r != nouveau)
          if (_banque.situation(lieu, ancien, r) case final String s when s.isNotEmpty) clePaire(nouveau, r): s,
    };
    if (reprises.isEmpty) return;
    _situations = {..._situations, l: {...?_situations[l], ...reprises}};
    await _appliquer();
  }
}
