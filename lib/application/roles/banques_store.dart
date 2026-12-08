import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/roles/roles.dart';

/// Les banques de l'appli (`assets/data/roles.json`), plus ce que
/// l'utilisateur y a ajouté depuis l'écran « Banques » (gardé sur
/// l'appareil). Les métiers sont dans les lieux (l'éditeur des lieux).
class BanquesStore extends ChangeNotifier {
  BanquesStore();

  static BanquesStore instance = BanquesStore();

  static const String asset = 'assets/data/roles.json';
  static const String _cle = 'banques_ajouts_v1';

  Map<String, dynamic> _json = const {};
  Map<String, List<String>> _ajouts = {};
  BanqueRoles _banque = BanqueRoles.vide;
  bool _charge = false;
  Future<void>? _chargement;

  BanqueRoles get banque => _banque;
  bool get charge => _charge;

  /// Les identifiants des banques des exercices (`emotions`, `objets`…),
  /// dans l'ordre du fichier.
  List<String> get banquesExercices => [for (final k in (_json['banques'] as Map? ?? const {}).keys) '$k'];

  /// Charge le fichier et les ajouts (une seule fois).
  Future<void> charger({AssetBundle? bundle}) => _chargement ??= _charger(bundle ?? rootBundle);

  Future<void> _charger(AssetBundle bundle) async {
    try {
      _json = Map<String, dynamic>.from(jsonDecode(await bundle.loadString(asset)) as Map);
    } catch (_) {
      _json = const {};
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_cle);
      if (brut != null) {
        _ajouts = {
          for (final e in (jsonDecode(brut) as Map).entries) '${e.key}': [for (final x in e.value as List) '$x'],
        };
      }
    } catch (_) {}
    _reconstruire();
  }

  /// Pour les tests : le fichier déjà lu.
  @visibleForTesting
  void chargerDepuis(Map<String, dynamic> json, {Map<String, List<String>> ajouts = const {}}) {
    _json = json;
    _ajouts = {for (final e in ajouts.entries) e.key: [...e.value]};
    _chargement = Future.value();
    _reconstruire();
  }

  void _reconstruire() {
    _banque = BanqueRoles.depuisJson(_json, ajouts: _ajouts);
    _charge = true;
    notifyListeners();
  }

  /// Ce que l'utilisateur a ajouté à la banque [cle].
  List<String> ajoutsDe(String cle) => List.unmodifiable(_ajouts[cle] ?? const <String>[]);

  /// Le contenu de la banque [cle] : `prenoms.feminins`, `relations.amis`,
  /// `metiers_generiques`, `banques.emotions`…
  List<String> contenu(String cle) {
    final b = _banque;
    if (cle.startsWith('banques.')) return b.banques[cle.substring(8)] ?? const [];
    if (cle.startsWith('relations.')) {
      final t = TypeRelation.depuisTexte(cle.substring(10));
      return [for (final m in b.relations[t] ?? const <ModeleRelation>[]) m.texte];
    }
    return switch (cle) {
      'prenoms.feminins' => b.prenomsFeminins,
      'prenoms.masculins' => b.prenomsMasculins,
      'prenoms.mixtes' => b.prenomsMixtes,
      'metiers_generiques' => b.metiersGeneriques,
      _ => const [],
    };
  }

  Future<void> ajouter(String cle, String valeur) async {
    final v = valeur.trim();
    if (v.isEmpty || contenu(cle).contains(v)) return;
    _ajouts = {..._ajouts, cle: [...?_ajouts[cle], v]};
    _reconstruire();
    await _sauver();
  }

  Future<void> retirer(String cle, String valeur) async {
    final l = _ajouts[cle];
    if (l == null || !l.contains(valeur)) return;
    _ajouts = {..._ajouts, cle: [...l]..remove(valeur)};
    _reconstruire();
    await _sauver();
  }

  Future<void> _sauver() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cle, jsonEncode(_ajouts));
    } catch (_) {}
  }
}
