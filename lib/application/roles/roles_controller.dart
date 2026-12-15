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

  /// Les relations des trois derniers tirages.
  Set<String> relationsRecentes() => {
        for (final e in _entrees.take(3))
          for (final d in e.tirage.duos)
            if (d.relation case final r?) r.id,
      };

  void effacer() {
    _entrees.clear();
    notifyListeners();
  }
}

/// Les rôles d'un exercice, d'une impro libre, d'un long form ou d'un
/// spectacle : le tirage, les relances d'un seul élément, le verrou une fois
/// le jeu lancé. Les joueurs vont par duos, dans l'ordre : 1 et 2, 3 et 4…
class RolesController extends ChangeNotifier {
  RolesController({
    required BanqueRoles banque,
    int nombre = 2,
    bool avecSituation = false,
    Random? hasard,
    HistoriqueRoles? historique,
  })  : _tireur = TireurRoles(banque, hasard: hasard),
        _historique = historique ?? HistoriqueRoles.instance,
        _avecSituation = avecSituation,
        _genres = List.filled(nombre.clamp(1, nombreMax), GenreDemande.peuImporte),
        _origines = List.filled(nombre.clamp(1, nombreMax), OriginePrenom.occidental);

  static const int nombreMax = 8;

  final TireurRoles _tireur;
  final HistoriqueRoles _historique;
  EntreeHistoriqueRoles? _entree;

  BanqueRoles get banque => _tireur.banque;

  TirageRoles _tirage = TirageRoles.vide;
  TirageRoles get tirage => _tirage;

  List<GenreDemande> _genres;
  List<GenreDemande> get genres => List.unmodifiable(_genres);
  int get nombre => _genres.length;

  /// L'origine du prénom de chaque comédien : occidental par défaut.
  List<OriginePrenom> _origines;
  List<OriginePrenom> get origines => List.unmodifiable(_origines);

  void _ajusterOrigines() => _origines = [
        for (var i = 0; i < _genres.length; i++) i < _origines.length ? _origines[i] : OriginePrenom.occidental,
      ];

  String _lieu = '';
  String get lieu => _lieu;
  List<String> _roles = const [];

  /// Vrai si chaque duo reçoit la situation de sa paire de rôles.
  bool _avecSituation;
  bool get avecSituation => _avecSituation;

  /// Vrai si on joue avec une situation et que ce lieu n'en a aucune (un
  /// lieu tapé à la main) : à inventer.
  bool get lieuSansSituation => _avecSituation && _lieu.isNotEmpty && !banque.aDesSituations(_lieu);

  /// Le duo qui joue, quand ils passent l'un après l'autre (null : tous).
  int? _duoActif;
  int? get duoActif => _duoActif != null && _duoActif! < _tirage.duos.length ? _duoActif : null;

  void mettreEnAvant(int? duo) {
    if (_duoActif == duo) return;
    _duoActif = duo;
    notifyListeners();
  }

  bool _verrouille = false;

  /// Verrouillés dès que le minuteur (ou l'acte 1) est lancé.
  bool get verrouille => _verrouille;

  /// Le lieu et ses rôles ; on retire tout. [force] : même verrouillé (un
  /// nouveau tour qui change de lieu).
  void definirLieu(String nom, List<String> roles, {bool force = false}) {
    if (_verrouille && !force) return;
    _lieu = nom;
    _roles = roles;
    tirer(force: force);
  }

  /// Le lieu et ses rôles d'un tirage déjà fait (repris d'une session) :
  /// rien n'est retiré.
  void reprendreLieu(String nom, List<String> roles) {
    _lieu = nom;
    _roles = roles;
  }

  void changerNombre(int n) {
    if (_verrouille) return;
    final m = n.clamp(1, nombreMax);
    if (m == _genres.length) return;
    _genres = [for (var i = 0; i < m; i++) i < _genres.length ? _genres[i] : GenreDemande.peuImporte];
    _ajusterOrigines();
    tirer();
  }

  /// Le nombre de comédiens, sans rien retirer.
  void ajusterNombre(int n) {
    if (_verrouille) return;
    final m = n.clamp(1, nombreMax);
    _genres = [for (var i = 0; i < m; i++) i < _genres.length ? _genres[i] : GenreDemande.peuImporte];
  }

  /// Avec ou sans situation de départ.
  void changerSituation(bool avec) {
    if (_verrouille || _avecSituation == avec) return;
    _avecSituation = avec;
    _maj(_tireur.avecSituations(_tirage, avec));
  }

  /// Les situations apparaissent en cours de jeu (au tour 2 du crescendo) :
  /// les duos, les rôles et le lieu ne bougent pas.
  void revelerSituations() {
    if (_avecSituation) return;
    _avecSituation = true;
    _maj(_tireur.avecSituations(_tirage, true));
  }

  /// Les situations se cachent de nouveau (l'exercice recommence).
  void masquerSituations() {
    if (!_avecSituation) return;
    _avecSituation = false;
    _maj(_tireur.avecSituations(_tirage, false));
  }

  /// Le genre du prénom de [i] : on retire son prénom (et son rôle, s'il ne
  /// va pas avec).
  void changerGenre(int i, GenreDemande g) {
    if (_verrouille || i >= _genres.length) return;
    _genres = [..._genres]..[i] = g;
    if (i < _tirage.roles.length) {
      relancerPrenom(i);
    } else {
      notifyListeners();
    }
  }

  /// L'origine du prénom de [i] : on retire son prénom.
  void changerOrigine(int i, OriginePrenom o) {
    if (_verrouille || i >= _origines.length || _origines[i] == o) return;
    _origines = [..._origines]..[i] = o;
    if (i < _tirage.roles.length) {
      relancerPrenom(i);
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
      roles: _roles,
      genres: _genres,
      origines: _origines,
      situation: _avecSituation,
      prenomsExclus: _historique.prenomsRecents(),
      relationsExclues: _historique.relationsRecentes(),
    );
    _entree = _historique.ajouter(_tirage);
    notifyListeners();
  }

  void relancerPrenom(int i) {
    if (_verrouille || i >= _tirage.roles.length) return;
    _maj(_tireur.relancerPrenom(_tirage, i, _genres[i],
        origine: i < _origines.length ? _origines[i] : OriginePrenom.occidental,
        roles: _roles, situation: _avecSituation, prenomsExclus: _exclus()));
  }

  void relancerRole(int i) {
    if (_verrouille || i >= _tirage.roles.length) return;
    _maj(_tireur.relancerRole(_tirage, i, _roles, situation: _avecSituation));
  }

  void relancerRelation(int duo) {
    if (_verrouille || duo >= _tirage.duos.length) return;
    _maj(_tireur.relancerRelation(_tirage, duo));
  }

  void relancerSituation(int duo) {
    if (_verrouille || !_avecSituation || duo >= _tirage.duos.length) return;
    _maj(_tireur.relancerSituation(_tirage, duo, _roles));
  }

  /// Remplace le tirage (repris d'une session).
  void remplacer(TirageRoles t) {
    if (_verrouille) return;
    _tirage = t;
    if (_lieu.isEmpty) _lieu = t.lieu;
    if (t.roles.isNotEmpty && t.roles.length != _genres.length) {
      _genres = [for (var i = 0; i < t.roles.length; i++) i < _genres.length ? _genres[i] : GenreDemande.peuImporte];
      _ajusterOrigines();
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
