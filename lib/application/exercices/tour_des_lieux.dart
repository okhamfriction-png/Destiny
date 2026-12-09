import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'seance_exercice_destiny.dart' show LieuExercice;

/// Les lieux des exercices Destiny tournent : chacun passe une fois avant
/// qu'un lieu revienne, d'un exercice à l'autre et d'un jour à l'autre (la
/// liste des lieux déjà joués est gardée sur l'appareil).
class TourDesLieux {
  TourDesLieux();

  static TourDesLieux instance = TourDesLieux();

  static const String _cle = 'tour_des_lieux_v1';

  final Set<String> _vus = {};

  /// Les lieux déjà passés dans ce tour.
  Set<String> get vus => Set.unmodifiable(_vus);

  Future<void> charger() async {
    try {
      final brut = (await SharedPreferences.getInstance()).getString(_cle);
      if (brut != null) _vus.addAll((jsonDecode(brut) as List).cast<String>());
    } catch (_) {}
  }

  /// Un lieu au hasard parmi ceux qui ne sont pas encore passés, jamais
  /// [sauf] (le lieu en cours) s'il y en a d'autres. Quand tous sont passés,
  /// le tour recommence.
  String? tirer(List<LieuExercice> lieux, {String? sauf, Random? hasard}) {
    if (lieux.isEmpty) return null;
    final autres = lieux.length > 1 ? [for (final l in lieux) if (l.id != sauf) l] : lieux;
    var choix = [for (final l in autres) if (!_vus.contains(l.id)) l];
    if (choix.isEmpty) {
      _vus.clear();
      choix = autres;
    }
    final id = choix[(hasard ?? Random()).nextInt(choix.length)].id;
    noter(id);
    return id;
  }

  /// [id] est passé (aussi quand on l'a choisi à la main).
  void noter(String id) {
    _vus.add(id);
    _enregistrer();
  }

  Future<void> _enregistrer() async {
    try {
      await (await SharedPreferences.getInstance()).setString(_cle, jsonEncode(_vus.toList()));
    } catch (_) {}
  }
}
