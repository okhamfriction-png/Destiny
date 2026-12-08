import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/roles/roles.dart';

/// Un tirage gardé dans l'historique de la séance.
class EntreeHistoriqueRoles {
  EntreeHistoriqueRoles(this.tirage, this.date);

  TirageRoles tirage;
  final DateTime date;
}

/// L'historique des tirages de la séance (tant que l'appli est ouverte) :
/// consultable et effaçable. Il sert aussi à ne pas retirer un prénom des
/// trois derniers tirages.
class HistoriqueRoles extends ChangeNotifier {
  static HistoriqueRoles instance = HistoriqueRoles();

  final List<EntreeHistoriqueRoles> _entrees = [];

  /// Les tirages, le plus récent d'abord.
  List<EntreeHistoriqueRoles> get entrees => List.unmodifiable(_entrees);

  EntreeHistoriqueRoles ajouter(TirageRoles t) {
    final e = EntreeHistoriqueRoles(t, DateTime.now());
    _entrees.insert(0, e);
    notifyListeners();
    return e;
  }

  void mettreAJour(EntreeHistoriqueRoles e, TirageRoles t) {
    e.tirage = t;
    notifyListeners();
  }

  /// Les prénoms des trois derniers tirages (sauf [sauf]).
  Set<String> prenomsRecents({EntreeHistoriqueRoles? sauf}) => {
        for (final e in _entrees.where((e) => !identical(e, sauf)).take(3))
          for (final r in e.tirage.roles) r.prenom,
      };

  void effacer() {
    _entrees.clear();
    notifyListeners();
  }
}

/// Les rôles d'un exercice, d'une impro libre ou d'un spectacle : le tirage,
/// les relances d'un seul élément, le verrou une fois le jeu lancé.
class RolesController extends ChangeNotifier {
  RolesController({
    required BanqueRoles banque,
    int nombre = 2,
    Random? hasard,
    HistoriqueRoles? historique,
  })  : _tireur = TireurRoles(banque, hasard: hasard),
        _historique = historique ?? HistoriqueRoles.instance,
        _genres = List.filled(nombre.clamp(1, 8), GenreDemande.peuImporte);

  final TireurRoles _tireur;
  final HistoriqueRoles _historique;
  EntreeHistoriqueRoles? _entree;

  BanqueRoles get banque => _tireur.banque;

  TirageRoles _tirage = TirageRoles.vide;
  TirageRoles get tirage => _tirage;

  List<GenreDemande> _genres;
  List<GenreDemande> get genres => List.unmodifiable(_genres);
  int get nombre => _genres.length;

  String _lieu = '';
  String get lieu => _lieu;
  List<String> _metiers = const [];

  /// Les duos imposés (la distribution par duels du spectacle).
  List<(int, int)>? duos;

  bool _verrouille = false;

  /// Verrouillés dès que le minuteur (ou l'acte 1) est lancé.
  bool get verrouille => _verrouille;

  /// Le lieu et ses métiers ; on retire tout.
  void definirLieu(String nom, List<String> metiers) {
    if (_verrouille) return;
    _lieu = nom;
    _metiers = metiers;
    tirer();
  }

  void changerNombre(int n) {
    if (_verrouille) return;
    final m = n.clamp(1, 8);
    if (m == _genres.length) return;
    _genres = [for (var i = 0; i < m; i++) i < _genres.length ? _genres[i] : GenreDemande.peuImporte];
    tirer();
  }

  /// Le genre du prénom de [i] : on retire son prénom.
  void changerGenre(int i, GenreDemande g) {
    if (_verrouille || i >= _genres.length) return;
    _genres = [..._genres]..[i] = g;
    if (!_tirage.estVide && i < _tirage.roles.length) {
      _maj(_tireur.relancerPrenom(_tirage, i, g, prenomsExclus: _exclus()));
    } else {
      notifyListeners();
    }
  }

  Set<String> _exclus() => _historique.prenomsRecents(sauf: _entree);

  /// Tout le tirage. [force] : même verrouillé (un nouveau tour qui retire
  /// les rôles).
  void tirer({bool force = false}) {
    if (_verrouille && !force) return;
    _entree = null;
    _tirage = _tireur.tirer(
      lieu: _lieu,
      metiers: _metiers,
      genres: _genres,
      duos: duos,
      prenomsExclus: _historique.prenomsRecents(),
    );
    _entree = _historique.ajouter(_tirage);
    notifyListeners();
  }

  void relancerPrenom(int i) {
    if (_verrouille || i >= _tirage.roles.length) return;
    _maj(_tireur.relancerPrenom(_tirage, i, _genres[i], prenomsExclus: _exclus()));
  }

  void relancerMetier(int i) {
    if (_verrouille || i >= _tirage.roles.length) return;
    _maj(_tireur.relancerMetier(_tirage, i, _metiers));
  }

  void relancerLien(int k) {
    if (_verrouille || k >= _tirage.liens.length) return;
    _maj(_tireur.relancerLien(_tirage, k));
  }

  /// Remplace le tirage (rôles donnés par le public, ou repris d'une
  /// session).
  void remplacer(TirageRoles t) {
    if (_verrouille) return;
    _tirage = t;
    if (t.roles.isNotEmpty && t.roles.length != _genres.length) {
      _genres = [for (var i = 0; i < t.roles.length; i++) i < _genres.length ? _genres[i] : GenreDemande.peuImporte];
    }
    notifyListeners();
  }

  void _maj(TirageRoles t) {
    _tirage = t;
    final e = _entree;
    if (e != null) _historique.mettreAJour(e, t);
    notifyListeners();
  }

  void verrouiller() {
    if (_verrouille) return;
    _verrouille = true;
    notifyListeners();
  }

  void deverrouiller() {
    if (!_verrouille) return;
    _verrouille = false;
    notifyListeners();
  }
}
