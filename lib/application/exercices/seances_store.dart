import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/grammaire/modeles.dart';

/// Les séances d'exercices composées par l'utilisateur (gardées sur
/// l'appareil). Les séances prêtes à l'emploi viennent de la grammaire.
class SeancesStore extends ChangeNotifier {
  SeancesStore();

  static SeancesStore instance = SeancesStore();

  static const String _cle = 'seances_exercices_v1';

  List<SeanceExercices> _seances = [];
  bool _charge = false;

  List<SeanceExercices> get seances => List.unmodifiable(_seances);
  bool get charge => _charge;

  Future<void> charger() async {
    if (_charge) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_cle);
      if (brut != null) {
        _seances = [for (final x in jsonDecode(brut) as List) SeanceExercices.depuisJson(x)]
            .whereType<SeanceExercices>()
            .toList();
      }
    } catch (_) {}
    _charge = true;
    notifyListeners();
  }

  /// Enregistre [s] (nouvelle, ou à la place de celle du même id).
  Future<void> enregistrer(SeanceExercices s) async {
    final i = _seances.indexWhere((x) => x.id == s.id);
    _seances = [..._seances];
    if (i < 0) {
      _seances.add(s);
    } else {
      _seances[i] = s;
    }
    notifyListeners();
    await _sauver();
  }

  Future<void> supprimer(String id) async {
    _seances = _seances.where((x) => x.id != id).toList();
    notifyListeners();
    await _sauver();
  }

  Future<void> _sauver() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cle, jsonEncode([for (final s in _seances) s.versJson()]));
    } catch (_) {}
  }
}
