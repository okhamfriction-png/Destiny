import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Les exercices favoris, gardés sur l'appareil, dans l'ordre où on les a
/// ajoutés, ou celui qu'on leur a donné. Tant qu'on n'a touché à rien, ce sont ceux de départ.
class FavorisExercicesStore extends ChangeNotifier {
  FavorisExercicesStore();

  static FavorisExercicesStore instance = FavorisExercicesStore();

  static const String _cle = 'exercices_favoris_v1';

  List<String> _ids = [];
  Future<void>? _chargement;

  List<String> get ids => List.unmodifiable(_ids);
  bool contient(String id) => _ids.contains(id);

  /// Lit les favoris ; [depart] sert à la toute première ouverture.
  Future<void> charger({List<String> depart = const []}) => _chargement ??= _lire(depart);

  Future<void> _lire(List<String> depart) async {
    List<String>? lus;
    try {
      lus = (await SharedPreferences.getInstance()).getStringList(_cle);
    } catch (_) {}
    _ids = [...lus ?? depart];
    notifyListeners();
  }

  /// Déplace le favori [id] juste avant [avant] (ou tout à la fin).
  Future<void> deplacer(String id, {String? avant}) async {
    await charger();
    if (!contient(id) || id == avant) return;
    final reste = [for (final x in _ids) if (x != id) x];
    final ou = avant == null ? -1 : reste.indexOf(avant);
    reste.insert(ou < 0 ? reste.length : ou, id);
    if (listEquals(reste, _ids)) return;
    _ids = reste;
    notifyListeners();
    await _garder();
  }

  /// Ajoute l'exercice aux favoris, ou l'en retire.
  Future<void> basculer(String id) async {
    await charger();
    _ids = contient(id) ? [for (final x in _ids) if (x != id) x] : [..._ids, id];
    notifyListeners();
    await _garder();
  }

  Future<void> _garder() async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(_cle, _ids);
    } catch (_) {}
  }
}
