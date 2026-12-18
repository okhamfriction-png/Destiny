import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/exercices/exercices_perso.dart';
import '../../domain/notes/depot_notes.dart';

/// Les exercices de la troupe (`donnees/exercices.json`, branche
/// `destiny-story-data`) : lus au démarrage depuis l'appareil, puis
/// rafraîchis depuis GitHub. Tout le monde les voit ; seul l'accès admin
/// (ou une conversation, par `tool/destiny_donnees.dart`) les modifie.
class ExercicesPersoStore extends ChangeNotifier {
  ExercicesPersoStore({Future<String?> Function()? lecteur}) : _lecteur = lecteur ?? _lireGithub;

  static ExercicesPersoStore instance = ExercicesPersoStore();

  static const _cle = 'exercices_perso';
  static const url =
      'https://raw.githubusercontent.com/okhamfriction-png/Destiny/destiny-story-data/donnees/$kFichierExercicesPerso';

  final Future<String?> Function() _lecteur;
  Map<String, dynamic>? _ajouts;
  bool _charge = false;

  Map<String, dynamic>? get ajouts => _ajouts;

  /// Le nombre d'exercices ajoutés ou modifiés, et de retirés.
  int get nombreModifies => (_ajouts?['exercices'] as List?)?.length ?? 0;
  int get nombreRetires => (_ajouts?['retires'] as List?)?.length ?? 0;

  static Future<String?> _lireGithub() async {
    final r = await http
        .get(Uri.parse('$url?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}'))
        .timeout(const Duration(seconds: 8));
    if (r.statusCode == 404) return '';
    if (r.statusCode != 200) return null;
    return utf8.decode(r.bodyBytes);
  }

  /// Ce que l'appareil a gardé ; puis, sans attendre, la version en ligne.
  Future<void> charger() async {
    if (_charge) return;
    _charge = true;
    try {
      final brut = (await SharedPreferences.getInstance()).getString(_cle);
      if (brut != null && brut.isNotEmpty) _ajouts = jsonDecode(brut) as Map<String, dynamic>;
    } catch (_) {}
    unawaited(rafraichir());
  }

  /// Relit le fichier en ligne ; hors ligne, on garde ce qu'on a.
  Future<void> rafraichir() async {
    try {
      final brut = await _lecteur();
      if (brut == null) return;
      _recevoir(brut.trim().isEmpty ? null : jsonDecode(brut) as Map<String, dynamic>);
    } catch (_) {}
  }

  void _recevoir(Map<String, dynamic>? ajouts) {
    if (jsonEncode(ajouts) == jsonEncode(_ajouts)) return;
    _ajouts = ajouts;
    SharedPreferences.getInstance()
        .then((p) => ajouts == null ? p.remove(_cle) : p.setString(_cle, jsonEncode(ajouts)))
        .ignore();
    notifyListeners();
  }

  /// Modifie le fichier sur GitHub (accès admin) : on relit d'abord la
  /// dernière version, pour ne rien écraser de ce qu'une conversation a
  /// ajouté entre-temps.
  Future<void> modifier(
    DepotNotes depot,
    Map<String, dynamic> Function(Map<String, dynamic>? actuels) changement, {
    required String message,
  }) async {
    for (var essai = 0;; essai++) {
      final f = await depot.lire(kFichierExercicesPerso);
      final actuels = f == null || f.contenu.trim().isEmpty ? null : jsonDecode(f.contenu) as Map<String, dynamic>;
      final nouveaux = changement(actuels);
      try {
        await depot.ecrire(kFichierExercicesPerso, '${const JsonEncoder.withIndent('  ').convert(nouveaux)}\n',
            sha: f?.sha, message: message);
        _recevoir(nouveaux);
        return;
      } on ConflitSha {
        if (essai >= 2) rethrow;
      }
    }
  }
}
