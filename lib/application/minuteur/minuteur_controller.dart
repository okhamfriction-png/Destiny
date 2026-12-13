import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/minuteur/reglage_minuteur.dart';
import '../exercices/conduite_exercice.dart';
import '../roles/roles_controller.dart';

/// Où en est le minuteur : prêt à partir, un tour en cours, la pause entre
/// deux tours, ou fini.
enum PhaseMinuteur { pret, jeu, pause, fini }

/// L'étape suivante d'une séance, proposée quand le minuteur a fini.
class SuiteSeance {
  const SuiteSeance({required this.libelle, required this.ouvrir});

  final String libelle;
  final void Function() ouvrir;
}

/// La musique qui accompagne un exercice : elle part, s'arrête et reprend
/// avec le chrono.
abstract interface class MusiqueMinuteur {
  void demarrer();
  void pause();
  void reprendre();
  void arreter();
}

/// Le minuteur unique de l'appli : tous les exercices et le minuteur libre
/// passent par lui. Il continue quand on change d'écran (la pastille
/// flottante le montre partout).
///
/// Le temps est compté sur l'horloge (et non en additionnant des
/// secondes) : un écran mis en veille ou un onglet en arrière-plan ne le
/// retarde pas.
class MinuteurController extends ChangeNotifier {
  MinuteurController({DateTime Function()? horloge, this.periodique = true}) : _horloge = horloge ?? DateTime.now;

  /// Le minuteur de l'appli.
  static MinuteurController instance = MinuteurController();

  final DateTime Function() _horloge;

  /// Faux dans les tests : on appelle [rafraichir] à la main.
  final bool periodique;

  /// La cloche de fin d'exercice, jouée à la fin de chaque tour. Aucun
  /// autre son.
  Future<void> Function()? cloche;

  ReglageMinuteur _reglage = ReglageMinuteur.parDefaut;
  ReglageMinuteur get reglage => _reglage;

  /// L'exercice en cours (vide : le minuteur libre).
  String titre = '';

  /// Les appels du coach de l'exercice, en pense-bête.
  List<String> appels = const [];

  /// Les rôles de l'exercice : verrouillés tant que le minuteur tourne.
  RolesController? roles;

  /// La conduite de l'exercice (étapes, archétypes, danger, outil du coach) :
  /// ses archétypes se verrouillent avec les rôles.
  ConduiteExercice? conduite;

  /// Appelé une fois par nouveau tour (à partir du 2e) : dès la pause qui le
  /// précède, pour que le duo suivant lise sa carte avant de jouer.
  void Function(int tour)? auNouveauTour;

  /// Les duos jouent l'un après l'autre : à chaque tour, la carte du duo
  /// suivant passe en avant.
  bool duosAlternes = false;

  /// Le dernier tour préparé (rôles retirés, duo mis en avant).
  int _tourPrepare = 1;

  /// L'exercice suivant de la séance en cours.
  SuiteSeance? suite;

  /// La musique de l'exercice (la musique d'un acte, sur le lieu tiré).
  MusiqueMinuteur? musique;

  PhaseMinuteur _phase = PhaseMinuteur.pret;
  PhaseMinuteur get phase => _phase;

  bool _enPause = false;

  /// Arrêté par l'utilisateur (pause), en jeu ou entre deux tours.
  bool get enPause => _enPause;

  int _tour = 1;
  int get tour => _tour;

  int _resteMs = ReglageMinuteur.parDefaut.dureeS * 1000;
  DateTime? _fin;
  Timer? _timer;

  int _ecrans = 0;

  /// Le nombre d'écrans du minuteur ouverts (la pastille se cache alors).
  int get ecransOuverts => _ecrans;

  /// Un écran du minuteur s'ouvre ou se ferme (après la frame en cours).
  void ecranOuvert(bool ouvert) {
    _ecrans = (_ecrans + (ouvert ? 1 : -1)).clamp(0, 99);
    notifyListeners();
  }

  /// Les secondes qui restent dans la phase (tour ou pause).
  int get reste => (_resteMs / 1000).ceil();

  /// En jeu ou entre deux tours (même en pause) : la pastille se montre.
  bool get actif => _phase == PhaseMinuteur.jeu || _phase == PhaseMinuteur.pause;

  /// Le temps passe.
  bool get tourne => actif && !_enPause;

  /// Les secondes jouées dans le tour en cours.
  int get ecouleTour => _phase == PhaseMinuteur.jeu ? _reglage.dureeS - reste : 0;

  /// 0 : normal ; 1 : les 30 dernières secondes ; 2 : les 10 dernières.
  int get urgence {
    if (_phase != PhaseMinuteur.jeu) return 0;
    if (reste <= 10) return 2;
    if (reste <= 30) return 1;
    return 0;
  }

  /// Vrai pendant 3 s toutes les [ReglageMinuteur.alerteS] secondes (le
  /// temps restant s'affiche alors en grand).
  bool get alerte {
    final a = _reglage.alerteS;
    if (a <= 0 || _phase != PhaseMinuteur.jeu) return false;
    final e = ecouleTour;
    return e > 0 && e % a < 3 && reste > 0;
  }

  /// Prépare le minuteur pour un exercice (ou le minuteur libre), arrêté.
  void preparer(
    ReglageMinuteur reglage, {
    String titre = '',
    List<String> appels = const [],
    RolesController? roles,
    ConduiteExercice? conduite,
    void Function(int tour)? auNouveauTour,
    bool duosAlternes = false,
    SuiteSeance? suite,
    MusiqueMinuteur? musique,
  }) {
    _arreterTimer();
    this.musique?.arreter();
    this.musique = musique;
    this.roles?.deverrouiller();
    this.conduite?.deverrouiller();
    this.titre = titre;
    this.appels = appels;
    this.roles = roles;
    this.conduite = conduite;
    this.auNouveauTour = auNouveauTour;
    this.duosAlternes = duosAlternes;
    this.suite = suite;
    _reglage = reglage;
    _remise();
    notifyListeners();
  }

  /// Change le réglage (seulement à l'arrêt).
  void regler(ReglageMinuteur r) {
    if (actif) return;
    _reglage = r;
    _remise();
    notifyListeners();
  }

  void _remise() {
    _phase = PhaseMinuteur.pret;
    _enPause = false;
    _tour = 1;
    _tourPrepare = 1;
    _resteMs = _reglage.dureeS * 1000;
    _fin = null;
    roles?.mettreEnAvant(duosAlternes ? 0 : null);
  }

  /// Prépare le tour [n] : les rôles retirés si l'exercice le veut, puis le
  /// duo qui va jouer.
  void _preparerTour(int n) {
    if (_tourPrepare >= n) return;
    _tourPrepare = n;
    auNouveauTour?.call(n);
    conduite?.preparerTour(n);
    final r = roles;
    if (duosAlternes && r != null && r.tirage.duos.isNotEmpty) {
      r.mettreEnAvant((n - 1) % r.tirage.duos.length);
    }
  }

  /// Lance le premier tour (ou relance après la fin). Les rôles se
  /// verrouillent.
  void demarrer() {
    if (actif) {
      if (_enPause) reprendre();
      return;
    }
    if (_phase == PhaseMinuteur.fini) conduite?.recommencer();
    _remise();
    _phase = PhaseMinuteur.jeu;
    roles?.verrouiller();
    conduite?.verrouiller();
    _fin = _horloge().add(Duration(milliseconds: _resteMs));
    _lancerTimer();
    musique?.demarrer();
    notifyListeners();
  }

  void mettreEnPause() {
    if (!tourne) return;
    _resteMs = _fin!.difference(_horloge()).inMilliseconds.clamp(0, 1 << 31);
    _enPause = true;
    _arreterTimer();
    musique?.pause();
    notifyListeners();
  }

  void reprendre() {
    if (!actif || !_enPause) return;
    _enPause = false;
    _fin = _horloge().add(Duration(milliseconds: _resteMs));
    _lancerTimer();
    musique?.reprendre();
    notifyListeners();
  }

  /// Remet à zéro (l'exercice est arrêté) : les rôles se déverrouillent.
  void remettreAZero() {
    _arreterTimer();
    musique?.arreter();
    _remise();
    roles?.deverrouiller();
    conduite
      ?..recommencer()
      ..deverrouiller();
    notifyListeners();
  }

  /// Passe au tour suivant tout de suite (ou finit, au dernier tour). Pas de
  /// cloche.
  void tourSuivant() {
    if (!actif) return;
    if (_tour >= _reglage.tours) {
      _finir();
    } else {
      _nouveauTour(_horloge());
    }
    notifyListeners();
  }

  /// Recalcule le temps restant et passe les étapes échues.
  void rafraichir() {
    if (!tourne || _fin == null) return;
    final maintenant = _horloge();
    var change = false;
    // Plusieurs étapes peuvent être échues (appli longtemps en arrière-plan).
    while (tourne && !maintenant.isBefore(_fin!)) {
      change = true;
      final finEchue = _fin!;
      if (_phase == PhaseMinuteur.jeu) {
        _sonner();
        if (_tour >= _reglage.tours) {
          _finir();
        } else if (_reglage.pauseS > 0) {
          _phase = PhaseMinuteur.pause;
          _fin = finEchue.add(Duration(seconds: _reglage.pauseS));
          _preparerTour(_tour + 1);
        } else {
          _nouveauTour(finEchue);
        }
      } else {
        _nouveauTour(finEchue);
      }
    }
    if (tourne) _resteMs = _fin!.difference(maintenant).inMilliseconds;
    if (change || tourne) notifyListeners();
  }

  void _nouveauTour(DateTime debut) {
    _tour++;
    _phase = PhaseMinuteur.jeu;
    _fin = debut.add(Duration(seconds: _reglage.dureeS));
    _resteMs = _fin!.difference(_horloge()).inMilliseconds;
    _preparerTour(_tour);
    conduite?.commencerTour(_tour);
  }

  void _finir() {
    musique?.arreter();
    _phase = PhaseMinuteur.fini;
    _enPause = false;
    _resteMs = 0;
    _fin = null;
    _arreterTimer();
    roles?.deverrouiller();
    conduite
      ?..finir()
      ..deverrouiller();
  }

  void _sonner() {
    final c = cloche;
    if (c != null) unawaited(c().catchError((Object _) {}));
  }

  void _lancerTimer() {
    _arreterTimer();
    if (periodique) _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => rafraichir());
  }

  void _arreterTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _arreterTimer();
    super.dispose();
  }
}
