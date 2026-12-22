import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/exercices/options_scene.dart';
import '../roles/banques_store.dart';

/// Le tour des styles « À la manière de » : un style ne revient qu'une fois
/// tous les autres passés (la sitcom revenait trop souvent). Gardé sur
/// l'appareil.
class TourDesStyles {
  TourDesStyles();

  static TourDesStyles instance = TourDesStyles();

  static const String _cle = 'tour_des_styles_v1';

  Set<String> _vus = {};
  bool _charge = false;

  Set<String> get vus => Set.unmodifiable(_vus);

  Future<void> charger() async {
    if (_charge) return;
    _charge = true;
    try {
      final brut = (await SharedPreferences.getInstance()).getString(_cle);
      if (brut != null) _vus = {...(jsonDecode(brut) as List).cast<String>()};
    } catch (_) {}
  }

  /// Un style pas encore passé, jamais l'un de [sauf] s'il y en a d'autres.
  String? tirer(List<String> styles, {Set<String> sauf = const {}, Random? hasard}) {
    final r = tirerStyle(styles, _vus, sauf: sauf, hasard: hasard);
    _vus = r.vus;
    _enregistrer();
    return r.style;
  }

  Future<void> _enregistrer() async {
    try {
      await (await SharedPreferences.getInstance()).setString(_cle, jsonEncode(_vus.toList()));
    } catch (_) {}
  }
}

/// Les codes de jeu de chaque style (`assets/data/styles.json`) : deux ou
/// trois repères, sous le bouton « ? ».
class CodesStyles {
  CodesStyles._();

  static final CodesStyles instance = CodesStyles._();

  Map<String, List<String>> _codes = const {};
  Future<void>? _chargement;

  /// Les codes d'un style (vide : pas de bouton « ? »).
  List<String> de(String style) => _codes[style] ?? _codes[style.toLowerCase()] ?? const [];

  Future<void> charger({AssetBundle? bundle}) => _chargement ??= () async {
        try {
          final j = jsonDecode(await (bundle ?? rootBundle).loadString('assets/data/styles.json')) as Map;
          _codes = {
            for (final e in ((j['codes'] as Map?) ?? const {}).entries)
              '${e.key}': [for (final x in e.value as List) '$x'],
          };
        } catch (_) {}
      }();

  @visibleForTesting
  void chargerDepuis(Map<String, List<String>> codes) {
    _codes = codes;
    _chargement = Future.value();
  }
}

/// L'option choisie pour une scène et ses styles tirés (un par comédien
/// pour « Un style chacun »). On relance un style, ou tous.
class StylesScene extends ChangeNotifier {
  StylesScene({required int joueurs, List<String>? styles, TourDesStyles? tour, Random? hasard})
      : _joueurs = joueurs,
        _source = styles,
        _tour = tour ?? TourDesStyles.instance,
        _hasard = hasard;

  final int _joueurs;
  final List<String>? _source;
  final TourDesStyles _tour;
  final Random? _hasard;

  OptionScene _option = OptionScene.classique;
  List<String> _styles = const [];

  OptionScene get option => _option;
  List<String> get styles => List.unmodifiable(_styles);

  /// Le style de la scène (le premier).
  String? get style => _styles.firstOrNull;

  List<String> get _banque => _source ?? BanquesStore.instance.contenu('banques.styles');

  void choisir(OptionScene o) {
    if (o == _option) return;
    _option = o;
    _styles = [];
    toutRelancer();
  }

  /// D'autres styles pour toute la scène (une nouvelle scène, ou « tout
  /// relancer »).
  void toutRelancer() {
    final n = _option.nombreStyles(_joueurs);
    final pris = <String>{..._styles};
    final nouveaux = <String>[];
    for (var i = 0; i < n; i++) {
      final s = _tour.tirer(_banque, sauf: {...pris, ...nouveaux}, hasard: _hasard);
      if (s != null) nouveaux.add(s);
    }
    _styles = nouveaux;
    notifyListeners();
  }

  /// Un autre style pour [i] (en pleine scène, « Le style change »).
  void relancer([int i = 0]) {
    if (i >= _styles.length) return toutRelancer();
    final s = _tour.tirer(_banque, sauf: {..._styles}, hasard: _hasard);
    if (s == null) return;
    _styles = [..._styles]..[i] = s;
    notifyListeners();
  }
}
