import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../domain/grammaire/modeles.dart';
import '../roles/roles_controller.dart';

/// La conduite d'un exercice, pour le coach : l'étape en cours, les
/// archétypes tirés (secrets ou annoncés), le danger caché puis révélé, et
/// l'outil de l'exercice (niveaux, ralenti, statuts, réactions imposées).
///
/// Partagée entre la fiche et l'écran du minuteur. Les archétypes et les
/// dangers viennent de la grammaire, quels qu'ils soient.
class ConduiteExercice extends ChangeNotifier {
  ConduiteExercice({
    required this.exercice,
    required List<Archetype> archetypes,
    required List<DangerGrammaire> dangers,
    Map<String, List<String>> banques = const {},
    this.roles,
    Random? hasard,
  })  : _archetypes = archetypes,
        _dangers = dangers,
        _banques = banques,
        _rng = hasard ?? Random(),
        _nombre = roles?.nombre ?? exercice.nbJoueurs.clamp(1, RolesController.nombreMax) {
    roles?.addListener(_suivreRoles);
    _bpm = exercice.metronome?.bpm ?? 0;
    tirerArchetypes();
    _tirerDanger();
    _tirerBanques();
    _tirerInfoSecrete();
  }

  final ExerciceGrammaire exercice;

  /// Les rôles de l'exercice : leur nombre de joueurs et leurs prénoms.
  final RolesController? roles;

  final List<Archetype> _archetypes;
  final List<DangerGrammaire> _dangers;
  final Map<String, List<String>> _banques;
  final Random _rng;

  int _nombre;
  int get nombre => _nombre;

  /// Le lieu de l'exercice, pour le rappeler sur le minuteur.
  String lieu = '';

  int _tour = 1;
  int get tour => _tour;

  bool _verrouille = false;
  bool get verrouille => _verrouille;

  @override
  void dispose() {
    roles?.removeListener(_suivreRoles);
    super.dispose();
  }

  void _suivreRoles() {
    if (roles!.nombre != _nombre) changerNombre(roles!.nombre);
  }

  /// Le nombre de joueurs : chacun garde son archétype, les nouveaux en
  /// reçoivent un autre.
  void changerNombre(int n) {
    final m = n.clamp(1, RolesController.nombreMax);
    if (_verrouille || m == _nombre) return;
    _nombre = m;
    _secretOuvert = null;
    if (_tires.length > m) _tires = _tires.sublist(0, m);
    while (_avecArchetypes && _tires.length < m) {
      final libres = _libres();
      if (libres.isEmpty) break;
      _tires = [..._tires, _auHasard(libres)];
    }
    _ordreAvant = _ordreApres = null;
    _reactions = const [];
    _niveaux.clear();
    notifyListeners();
  }

  T _auHasard<T>(List<T> l) => l[_rng.nextInt(l.length)];

  // ------------------------------------------------------------- étapes

  int _etape = 0;

  /// L'étape en cours, à partir de 0.
  int get etape => _etape;
  bool get premiereEtape => _etape == 0;
  bool get derniereEtape => _etape >= exercice.etapes.length - 1;

  void etapeSuivante() => _allerEtape(_etape + 1);
  void etapePrecedente() => _allerEtape(_etape - 1);

  void _allerEtape(int i) {
    if (exercice.etapes.isEmpty) return;
    _etape = i.clamp(0, exercice.etapes.length - 1);
    notifyListeners();
  }

  // -------------------------------------------------------------- A et B

  /// Le joueur A et le joueur B (ils s'inversent à chaque tour si
  /// l'exercice le veut).
  int get joueurA => exercice.inverseParTour && _tour.isEven ? 1 : 0;
  int get joueurB => 1 - joueurA;

  // -------------------------------------------------------- info secrète

  String _info = '';

  /// Vrai si B reçoit une info secrète (« Le maître et le serviteur »).
  bool get avecInfoSecrete => exercice.infoSecrete.isNotEmpty;

  /// Vrai si une info est tirée, cachée ou non.
  bool get infoTiree => _info.isNotEmpty;

  /// L'info secrète, pour le joueur [i] seulement : B, et seulement quand il
  /// a ouvert sa carte.
  String? infoVisible(int i) => avecInfoSecrete && i == joueurB && _secretOuvert == i && _info.isNotEmpty ? _info : null;

  void _tirerInfoSecrete() {
    if (!avecInfoSecrete) return;
    final l = _banques[exercice.infoSecrete] ?? const [];
    final autres = [for (final x in l) if (x != _info) x];
    if (autres.isNotEmpty) _info = _auHasard(autres);
  }

  /// Une autre info, que B est seul à voir s'il a sa carte ouverte.
  void autreInfoSecrete() {
    _tirerInfoSecrete();
    notifyListeners();
  }

  // ----------------------------------------------------------- métronome

  int _bpm = 0;

  /// Le tempo du métronome, en battements par minute (0 : pas de métronome).
  int get bpm => _bpm;

  void changerBpm(int b) {
    final m = exercice.metronome;
    if (m == null) return;
    final n = b.clamp(m.min, m.max);
    if (n == _bpm) return;
    _bpm = n;
    notifyListeners();
  }

  // ---------------------------------------------------------- archétypes

  List<Archetype> _tires = const [];
  int? _secretOuvert;

  bool get _avecArchetypes => exercice.archetypes != ModeArchetypes.aucun;
  bool get secret => exercice.archetypes == ModeArchetypes.secret;

  /// Les archétypes tirés, un par joueur, tous différents. Pour l'affichage,
  /// passer par [archetypeVisible].
  List<Archetype> get archetypes => List.unmodifiable(_tires);

  /// Les joueurs qui reçoivent un archétype.
  List<int> get joueursAvecArchetype => !_avecArchetypes
      ? const []
      : exercice.archetypesPourB
          ? [joueurB]
          : [for (var i = 0; i < _tires.length; i++) i];

  /// Le joueur qui regarde sa carte en ce moment.
  int? get secretOuvert => _secretOuvert;

  /// L'archétype du joueur [i], s'il peut être montré : annoncé, ou secret
  /// et révélé par lui.
  Archetype? archetypeVisible(int i) {
    if (i >= _tires.length || !joueursAvecArchetype.contains(i)) return null;
    return secret && _secretOuvert != i ? null : _tires[i];
  }

  /// Vrai si le joueur [i] a une carte secrète : son archétype secret, ou
  /// l'info de B.
  bool aUnSecret(int i) => (secret && joueursAvecArchetype.contains(i)) || (avecInfoSecrete && i == joueurB);

  /// Le joueur [i] touche sa carte : il voit son archétype (ou son info), ou
  /// le cache. Une seule carte est ouverte à la fois.
  void toucherSecret(int i) {
    if (!aUnSecret(i)) return;
    _secretOuvert = _secretOuvert == i ? null : i;
    if (dangerPourB) _dangerRevele = false;
    notifyListeners();
  }

  /// Referme la carte ouverte.
  void cacherSecrets() {
    if (_secretOuvert == null) return;
    _secretOuvert = null;
    if (dangerPourB) _dangerRevele = false;
    notifyListeners();
  }

  List<Archetype> _libres() => [
        for (final a in _archetypes)
          if (!_tires.any((x) => x.id == a.id)) a,
      ];

  void _melanger() {
    if (!_avecArchetypes) return;
    final avant = exercice.archetypesPourB && _tires.length > joueurB ? _tires[joueurB].id : null;
    final l = [..._archetypes]..shuffle(_rng);
    // B ne retrouve pas l'archétype qu'on vient de jouer.
    if (avant != null && l.length > _nombre) l.removeWhere((a) => a.id == avant);
    _tires = l.take(_nombre).toList();
  }

  /// Tire tous les archétypes.
  void tirerArchetypes() {
    if (_verrouille) return;
    _melanger();
    _secretOuvert = null;
    notifyListeners();
  }

  /// Un autre archétype pour le joueur [i], que personne n'a.
  void relancerArchetype(int i) {
    if (_verrouille || i >= _tires.length) return;
    final libres = _libres();
    if (libres.isEmpty) return;
    _tires = [..._tires]..[i] = _auHasard(libres);
    notifyListeners();
  }

  // -------------------------------------------------------------- danger

  DangerGrammaire? _danger;
  bool _dangerRevele = false;
  final Set<String> _dangersVus = {};

  /// Le danger est réservé à B : il le révèle sur sa carte.
  bool get dangerPourB => exercice.danger && exercice.archetypesPourB;

  /// Vrai si un danger est tiré, caché ou non.
  bool get dangerTire => _danger != null;

  /// Le danger, seulement une fois révélé.
  DangerGrammaire? get danger => _dangerRevele ? _danger : null;

  void _tirerDanger() {
    _dangerRevele = false;
    if (!exercice.danger || _dangers.isEmpty) return;
    var restent = [for (final d in _dangers) if (!_dangersVus.contains(d.id)) d];
    if (restent.isEmpty) {
      _dangersVus.clear();
      restent = _dangers;
    }
    _danger = _auHasard(restent);
    _dangersVus.add(_danger!.id);
  }

  void revelerDanger() {
    // Le danger de B ne se révèle que sur sa carte ouverte.
    if (_danger == null || (dangerPourB && _secretOuvert != joueurB)) return;
    _dangerRevele = true;
    notifyListeners();
  }

  void cacherDanger() {
    _dangerRevele = false;
    notifyListeners();
  }

  /// Un autre danger, caché à son tour.
  void autreDanger() {
    _tirerDanger();
    notifyListeners();
  }

  // ------------------------------------------------------------- banques

  Map<String, String> _tirages = const {};

  /// Ce que l'appli propose d'office, par banque (la tâche, la raison).
  Map<String, String> get tirages => _tirages;

  void _tirerBanques() {
    if (!exercice.tirageAuto) return;
    for (final b in exercice.banques) {
      _tirerBanque(b);
    }
  }

  void _tirerBanque(String b) {
    final l = _banques[b] ?? const [];
    final autres = [for (final x in l) if (x != _tirages[b]) x];
    if (autres.isNotEmpty) _tirages = {..._tirages, b: _auHasard(autres)};
  }

  void relancerTirage(String banque) {
    _tirerBanque(banque);
    notifyListeners();
  }

  // ----------------------------------------------------------- réactions

  List<String> _reactions = const [];

  /// La réaction imposée à chaque joueur (vide : pas encore tirées).
  List<String> get reactions => _reactions;

  /// Tire une réaction par joueur, en les épuisant avant d'en répéter une.
  void tirerReactions() {
    final source = [for (final b in exercice.banques) ...?_banques[b]];
    if (source.isEmpty) return;
    final l = <String>[];
    while (l.length < _nombre) {
      l.addAll([...source]..shuffle(_rng));
    }
    _reactions = l.sublist(0, _nombre);
    notifyListeners();
  }

  // ------------------------------------------------------------- niveaux

  static const int niveauMax = 7;

  /// De combien on peut monter à chaque appel.
  static const int montee = 2;

  /// Le niveau de chacun ; la clé -1 est le niveau commun.
  final Map<int, int> _niveaux = {};
  bool _niveauxSepares = false;
  bool _saut = false;

  /// Un niveau différent pour chaque joueur (la variante).
  bool get niveauxSepares => _niveauxSepares;

  /// Le dernier appel montait de plus de [montee] niveaux.
  bool get sautTropGrand => _saut;

  int? niveau([int joueur = -1]) => _niveaux[joueur];

  void definirNiveau(int n, {int joueur = -1}) {
    final avant = _niveaux[joueur] ?? 1;
    _saut = n - avant > montee;
    _niveaux[joueur] = n.clamp(1, niveauMax);
    notifyListeners();
  }

  void separerNiveaux(bool oui) {
    if (_niveauxSepares == oui) return;
    _niveauxSepares = oui;
    _saut = false;
    // Chacun part du niveau commun.
    final commun = _niveaux[-1];
    if (oui && commun != null) {
      for (var i = 0; i < _nombre; i++) {
        _niveaux[i] = commun;
      }
    }
    notifyListeners();
  }

  // ------------------------------------------------------------- ralenti

  bool _ralenti = false;
  bool get ralenti => _ralenti;

  void mettreAuRalenti(bool oui) {
    if (_ralenti == oui) return;
    _ralenti = oui;
    notifyListeners();
  }

  // ------------------------------------------------------------- statuts

  List<int>? _ordreAvant;
  List<int>? _ordreApres;

  /// Les joueurs du statut le plus haut au plus bas, à l'acte 1.
  List<int> get ordreAvant => List.unmodifiable(_ordreAvant ?? [for (var i = 0; i < _nombre; i++) i]);

  /// L'ordre après le danger ; null tant que celui de l'acte 1 n'est pas
  /// validé.
  List<int>? get ordreApres => _ordreApres == null ? null : List.unmodifiable(_ordreApres!);

  /// Déplace une carte de [de] à [vers] (sa place une fois posée).
  void deplacerStatut(int de, int vers) {
    final l = [...(_ordreApres ?? ordreAvant)];
    l.insert(vers.clamp(0, l.length - 1), l.removeAt(de));
    if (_ordreApres == null) {
      _ordreAvant = l;
    } else {
      _ordreApres = l;
    }
    notifyListeners();
  }

  void validerOrdreAvant() {
    _ordreAvant = [...ordreAvant];
    _ordreApres = [...ordreAvant];
    notifyListeners();
  }

  void reprendreOrdreAvant() {
    _ordreApres = null;
    notifyListeners();
  }

  // --------------------------------------------------------- le minuteur

  void verrouiller() {
    _verrouille = true;
    _secretOuvert = null;
    if (dangerPourB) _dangerRevele = false;
    notifyListeners();
  }

  void deverrouiller() {
    if (!_verrouille) return;
    _verrouille = false;
    notifyListeners();
  }

  /// Dès la pause qui précède le tour [n] : un nouveau danger, caché ; A et
  /// B s'inversent, et le nouveau B a de quoi lire sa carte.
  void preparerTour(int n) {
    _tour = n;
    _ralenti = false;
    _niveaux.clear();
    _saut = false;
    _secretOuvert = null;
    if (exercice.archetypesPourB) _melanger();
    _tirerDanger();
    _tirerBanques();
    _tirerInfoSecrete();
    if (exercice.situationAuTour > 0 && n >= exercice.situationAuTour) roles?.revelerSituations();
    _reactions = const [];
    if (exercice.tourReactions == n) tirerReactions();
    notifyListeners();
  }

  /// Le tour [n] commence : son étape, et l'ordre des statuts à refaire (il
  /// reste affiché pendant la pause).
  void commencerTour(int n) {
    final l = exercice.etapesDesTours;
    _etape = exercice.etapes.isEmpty ? 0 : ((n <= l.length ? l[n - 1] : 1) - 1).clamp(0, exercice.etapes.length - 1);
    _secretOuvert = null;
    if (dangerPourB) _dangerRevele = false;
    _ordreAvant = _ordreApres ?? _ordreAvant;
    _ordreApres = null;
    notifyListeners();
  }

  /// La fin : on revient à la vitesse normale, le reste se lit encore.
  void finir() {
    _ralenti = false;
    notifyListeners();
  }

  /// Remis à zéro : on repart du premier tour, avec un danger caché.
  void recommencer() {
    _etape = 0;
    if (_dangerRevele || _tour > 1) _tirerDanger();
    _tour = 1;
    _secretOuvert = null;
    _ralenti = false;
    _niveaux.clear();
    _saut = false;
    _reactions = const [];
    _ordreAvant = _ordreApres = null;
    if (exercice.situationAuTour > 1) roles?.masquerSituations();
    notifyListeners();
  }
}
