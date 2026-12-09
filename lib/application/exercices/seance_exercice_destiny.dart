import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../roles/roles_controller.dart';
import '../../domain/entities/danger.dart';
import '../../domain/exercices/exercices_destiny.dart';
import '../../domain/grammaire/modeles.dart' show PalierId;
import '../../domain/troupe/annonce_destiny.dart';
import '../../domain/son/resolution_son.dart';
import '../son/conduite_son.dart';
import '../son/lecteur_son.dart';
import '../son/pack_audio.dart';
import '../son/reglages_regie_son.dart';

/// Les réglages des exercices Destiny, gardés sur l'appareil. Ils ne
/// changent rien à la régie du spectacle.
class ReglagesExercicesDestinyStore extends ChangeNotifier {
  ReglagesExercicesDestinyStore([ReglagesExercicesDestiny? valeurs]) : _v = valeurs ?? ReglagesExercicesDestiny();

  static const String _cle = 'exercices_destiny_v1';

  ReglagesExercicesDestiny _v;
  ReglagesExercicesDestiny get v => _v;

  Future<void> charger() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_cle);
      if (brut != null) _v = ReglagesExercicesDestiny.depuisJson(jsonDecode(brut) as Map<String, dynamic>);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> modifier(void Function(ReglagesExercicesDestiny v) f) async {
    f(_v);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cle, jsonEncode(_v.versJson()));
    } catch (_) {}
  }

  /// « Valeurs par défaut ».
  Future<void> remettre() => modifier((_) => _v = ReglagesExercicesDestiny());
}

/// Les valeurs de régie d'un exercice Destiny : celles du spectacle (volume
/// de chaque acte, repli famille), avec l'enchaînement fluide, le maintien,
/// la descente et le niveau de fond des exercices, sans ambiance.
ValeursRegieSon valeursPourExercice(ValeursRegieSon regie, ReglagesExercicesDestiny r, {bool longForm = false}) {
  final fond = longForm ? r.fondLongForm : r.fondMinute;
  return ValeursRegieSon.depuisJson(regie.versJson())
    ..packActif = true
    ..fluide = true
    ..maintienOuverture = r.maintienS
    ..maintienDestiny = r.maintienS
    ..descenteFond = r.descenteS
    ..niveauFond = [fond, fond, fond, fond]
    ..musiqueActe = [true, true, true, true]
    ..ambianceApresMusique = false
    ..chevauchement = 0
    // Le long form : la musique tourne au fond jusqu'au DESTINY suivant.
    ..boucle = longForm;
}

/// Un DESTINY du long form à montrer à l'écran (le rituel) : l'annonce, et
/// au n°3 le moment où « Il tue » et le chiffre arrivent.
typedef RituelExercice = ({AnnonceDestiny annonce, Future<void>? momentChiffre});

/// Les réglages que lit la conduite d'un exercice : recalculés au lancement.
class _ReglagesConduiteExercice extends ReglagesRegieSon {
  _ReglagesConduiteExercice(this._valeurs);

  ValeursRegieSon _valeurs;

  @override
  ValeursRegieSon get v => _valeurs;

  void remplacer(ValeursRegieSon v) => _valeurs = v;
}

/// Un lieu proposé pour un exercice.
typedef LieuExercice = ({String id, String nom});

/// Un exercice Destiny en cours : le chrono, la musique du lieu (par la
/// conduite son, en enchaînement fluide), la cloche de fin, et pour le long
/// form les trois DESTINY (les mêmes rituels qu'au spectacle : aucune
/// parole, aucun bruitage, aucun bouton).
class SeanceExerciceDestiny extends ChangeNotifier {
  SeanceExerciceDestiny({
    required this.exercice,
    required this.pack,
    required ValeursRegieSon regie,
    required this.reglages,
    required this.lieux,
    required String lieuId,
    required this.dureeS,
    this.acte = 1,
    int protagonistes = 4,
    List<int>? momentsDestinyS,
    this.dangers = const [],
    this.auRituel,
    bool Function()? muet,
    VoidCallback? avantMusique,
    LecteurSon Function(BusSon bus)? fabrique,
    Future<void> Function(Duration)? attendre,
    Random? hasard,
    this.minuteur = true,
    this.roles,
    this.rolesDuLieu,
  })  : _regie = regie,
        _lieuId = lieuId,
        protagonistes = protagonistes.clamp(2, 8),
        _hasard = hasard ?? Random() {
    moments = momentsDestinyS ??
        momentsAuProrata(reglages.momentsDestinyMin, reglages.dureeDe(ExerciceDestiny.longForm), dureeS);
    _reglagesConduite = _ReglagesConduiteExercice(_valeurs());
    conduite = ConduiteSon(
      pack: pack,
      reglages: _reglagesConduite,
      muet: muet,
      avantMusique: avantMusique,
      fabrique: fabrique,
      attendre: attendre,
      hasard: _hasard,
      // Sans pack : l'ambiance embarquée du lieu.
      choixSansPack: (_) => 'lieu',
    );
    _reste = dureeS;
  }

  final ExerciceDestiny exercice;
  final PackAudio pack;
  final ReglagesExercicesDestiny reglages;
  final List<LieuExercice> lieux;

  /// Le long form : les dangers où tirer celui du DESTINY n°1.
  final List<Danger> dangers;

  /// Le long form : appelé à chaque DESTINY, pour montrer le rituel.
  void Function(RituelExercice rituel)? auRituel;

  /// La durée totale, en secondes.
  final int dureeS;

  /// L'acte dont la musique accompagne un exercice minuté (1 à 4).
  final int acte;

  /// Le long form : le nombre de protagonistes (2 à 8).
  final int protagonistes;

  /// Le long form : les moments des trois DESTINY, en secondes.
  late List<int> moments;

  /// Le long form : les rôles tirés à la préparation, figés dès l'acte 1.
  final RolesController? roles;

  /// Les rôles d'un lieu, d'après son nom (pour « Nouveau lieu »).
  final List<String> Function(String nom)? rolesDuLieu;

  bool get longForm => exercice == ExerciceDestiny.longForm;

  /// Faux dans les tests : le temps avance par [tic].
  final bool minuteur;

  final ValeursRegieSon _regie;
  final Random _hasard;
  late final _ReglagesConduiteExercice _reglagesConduite;
  late final ConduiteSon conduite;

  ValeursRegieSon _valeurs() => valeursPourExercice(_regie, reglages, longForm: longForm);

  String _lieuId;
  String get lieuId => _lieuId;
  String get nomLieu => lieux.firstWhere((l) => l.id == _lieuId, orElse: () => (id: _lieuId, nom: _lieuId)).nom;

  int _reste = 0;

  /// Le temps qui reste, en secondes.
  int get reste => _reste;

  /// Le temps écoulé, en secondes.
  int get ecoule => dureeS - _reste;

  bool _lance = false;
  bool _enPause = false;
  bool _fini = false;
  bool get lance => _lance;
  bool get enPause => _enPause;
  bool get fini => _fini;
  bool get enCours => _lance && !_enPause && !_fini;

  /// La cloche de fin manque au pack (pack pas encore réimporté) : rien n'a
  /// sonné.
  bool _packIncomplet = false;
  bool get packIncomplet => _packIncomplet;

  // ----------------------------------------------------------- long form

  int _destinyFaits = 0;

  /// Le nombre de DESTINY déjà tombés (0 à 3).
  int get destinyFaits => _destinyFaits;

  /// L'instant du DESTINY suivant (null : les trois sont passés).
  int? get prochainDestiny => _destinyFaits < 3 && _destinyFaits < moments.length ? moments[_destinyFaits] : null;

  Danger? _danger;
  int? _survivants;

  /// Le danger tiré au DESTINY n°1.
  Danger? get danger => _danger;

  /// Le nombre de survivants tiré au DESTINY n°3.
  int? get survivants => _survivants;

  /// La dernière annonce (pour l'écran et les tests).
  AnnonceDestiny? derniereAnnonce;

  Timer? _timer;

  // ------------------------------------------------------------ commandes

  /// Lance l'exercice : la musique de l'acte (l'acte 1 en long form) et le
  /// chrono.
  Future<void> lancer() async {
    _timer?.cancel();
    _reglagesConduite.remplacer(_valeurs());
    roles?.verrouiller();
    _reste = dureeS;
    _lance = true;
    _enPause = false;
    _fini = false;
    _destinyFaits = 0;
    _danger = null;
    _survivants = null;
    derniereAnnonce = null;
    conduite.preparer(lieuId: _lieuId, dangerId: '', acte: 1);
    _demarrerMinuteur();
    notifyListeners();
    await conduite.ouverture(acte: longForm ? 1 : acte);
  }

  void _demarrerMinuteur() {
    _timer?.cancel();
    if (minuteur) _timer = Timer.periodic(const Duration(seconds: 1), (_) => tic());
  }

  /// Une seconde de plus : le DESTINY du moment (long form), puis la fin.
  void tic() {
    if (!enCours) return;
    _reste = max(0, _reste - 1);
    final p = prochainDestiny;
    if (longForm && p != null && ecoule >= p && _reste > 0) unawaited(destinyMaintenant());
    if (_reste == 0) unawaited(_terminer());
    notifyListeners();
  }

  Future<void> _terminer() async {
    _timer?.cancel();
    _fini = true;
    notifyListeners();
    if (longForm) {
      // Le long form : tout s'éteint en fondu.
      await conduite.fonduFin();
    } else {
      await conduite.stopTout();
      await sonnerCloche();
    }
  }

  /// Pause : le chrono s'arrête et la musique se met en pause avec lui.
  Future<void> pause() async {
    if (!enCours) return;
    _timer?.cancel();
    _enPause = true;
    notifyListeners();
    await conduite.pause();
  }

  /// Reprise : le chrono et la musique repartent où ils en étaient.
  Future<void> reprendre() async {
    if (!_lance || _fini || !_enPause) return;
    _enPause = false;
    _demarrerMinuteur();
    notifyListeners();
    await conduite.reprendre();
  }

  /// Arrêter : tout s'arrête, on revient à la préparation.
  Future<void> arreter() async {
    _timer?.cancel();
    _lance = false;
    _enPause = false;
    _fini = false;
    notifyListeners();
    await conduite.stopTout();
  }

  /// Relancer, sur le même lieu.
  Future<void> relancer() async {
    await conduite.stopTout();
    await lancer();
  }

  /// Un autre lieu, au hasard, puis on relance. Avec des rôles (le long
  /// form), tout est retiré et l'on attend : on les annonce avant l'acte 1.
  Future<void> nouveauLieu() async {
    _lieuId = tirerLieu(lieux, sauf: _lieuId, hasard: _hasard) ?? _lieuId;
    final r = roles;
    if (r != null) {
      final arret = arreter();
      r
        ..deverrouiller()
        ..definirLieu(nomLieu, rolesDuLieu?.call(nomLieu) ?? const []);
      _reste = dureeS;
      notifyListeners();
      await arret;
      return;
    }
    notifyListeners();
    if (_lance) await relancer();
  }

  /// Le DESTINY suivant du long form, tout de suite (bouton « DESTINY
  /// maintenant »), ou à son moment. Comme au spectacle : n°1 le Storm et
  /// le danger tiré (« Il enferme ») ; n°2 le rire DESTINY2 (« Il envahit ») ;
  /// n°3 le Storm, puis les survivants (« Il tue » et le chiffre). Rien n'est
  /// dit, aucun bruitage, l'exercice continue tout seul.
  Future<void> destinyMaintenant() async {
    if (!longForm || !_lance || _fini || _destinyFaits >= 3) return;
    final numero = ++_destinyFaits;
    final niveau = PalierId.deNumero(numero);
    if (numero == 1) _danger = tirerDanger(dangers, hasard: _hasard).danger;
    if (numero == 3) _survivants = tirerSurvivants(protagonistes, hasard: _hasard);
    final annonce = AnnonceDestiny(
      niveau: niveau,
      danger: numero == 1 ? _danger?.name ?? '' : '',
      survivants: numero == 3 ? _survivants : null,
    );
    derniereAnnonce = annonce;
    final chiffre = Completer<void>();
    void auxSurvivants() {
      if (!chiffre.isCompleted) chiffre.complete();
    }

    notifyListeners();
    auRituel?.call((annonce: annonce, momentChiffre: annonce.survivants == null ? null : chiffre.future));
    await conduite.destiny(numero, survivants: annonce.survivants, auxSurvivants: auxSurvivants);
  }

  // ---------------------------------------------------------------- sons

  /// La cloche de fin d'exercice, une fois (sans son fichier : rien, et on
  /// le signale).
  Future<void> sonnerCloche() async {
    final r = _resoudre(kCodeCloche);
    if (r == null) {
      _packIncomplet = true;
      notifyListeners();
      return;
    }
    await conduite.jouerEffet(SourcePack(r.chemin, titre: pack.manifeste?.sons[kCodeCloche]?.nom ?? kCodeCloche));
  }

  SonResolu? _resoudre(String code) {
    final m = pack.manifeste;
    if (m == null || !pack.disponible) return null;
    return resoudreCode(m, pack.index, code, hasard: _hasard);
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(conduite.stopTout());
    conduite.dispose();
    super.dispose();
  }
}

/// Un lieu au hasard dans [lieux], autre que [sauf] s'il y en a d'autres.
String? tirerLieu(List<LieuExercice> lieux, {String? sauf, Random? hasard}) {
  if (lieux.isEmpty) return null;
  final choix = lieux.length > 1 ? lieux.where((l) => l.id != sauf).toList() : lieux;
  return choix[(hasard ?? Random()).nextInt(choix.length)].id;
}
