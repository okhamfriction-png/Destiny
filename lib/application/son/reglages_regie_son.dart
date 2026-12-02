import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Un repère de la courbe de volume d'un acte : à [secondes] du début de la
/// musique, elle est à [volume] (0 à 1). Entre deux repères, le volume
/// change en ligne droite.
class PointVolume {
  PointVolume(this.secondes, this.volume);

  double secondes;
  double volume;

  Map<String, dynamic> versJson() => {'s': secondes, 'v': volume};

  static PointVolume? depuisJson(Object? j) {
    if (j is! Map) return null;
    final s = (j['s'] as num?)?.toDouble();
    final v = (j['v'] as num?)?.toDouble();
    return s == null || v == null ? null : PointVolume(s, v.clamp(0.0, 1.0));
  }
}

/// Les valeurs de la régie son du spectacle. Les listes de 4 vont de l'acte 1
/// à l'acte 4 ; les durées sont en secondes, les volumes de 0 à 1.
class ValeursRegieSon {
  ValeursRegieSon();

  /// La conduite son automatique, quand le pack est importé.
  bool packActif = true;

  /// L'enchaînement « fluide » (par défaut) : le son Destiny et la musique de
  /// l'acte suivant se chevauchent. Sinon, « classique » : une étape après
  /// l'autre (le son Destiny, puis la musique, puis l'ambiance du lieu).
  bool fluide = true;

  /// Fluide : la musique du nouvel acte monte pendant les [monteeDestiny]
  /// dernières secondes du son Destiny et arrive à son maximum à sa fin.
  double monteeDestiny = 10;

  /// Fluide : la musique du nouvel acte attend la fin du son Destiny (le
  /// rire va jusqu'au bout), puis monte en [monteeDestiny] secondes. Sans :
  /// elle monte pendant ses dernières secondes, par-dessus le rire.
  bool musiqueApresDestiny = true;

  /// Fluide : le maximum tient tant de secondes après le Destiny (jeu muet).
  double maintienDestiny = 20;

  /// Fluide : à l'ouverture, la musique de l'acte 1 tient son maximum tant de
  /// secondes.
  double maintienOuverture = 20;

  /// Fluide : la descente vers le niveau de fond, en secondes.
  double descenteFond = 10;

  /// Fluide : le niveau de fond de chaque acte (0 à 1), sous les voix.
  List<double> niveauFond = [0.05, 0.05, 0.05, 0.05];

  /// Fluide : la musique de l'acte précédent sort en fondu sous le Destiny.
  double sortieSousDestiny = 2;

  // Musique.
  List<bool> musiqueActe = [true, true, true, true];
  List<double> volumeActe = [1.0, 1.0, 1.0, 1.0];
  List<double> fonduEntree = [3, 5, 5, 5];
  double fonduSortie = 2;

  /// La courbe de volume de chaque acte : partie du volume de l'acte, la
  /// musique passe par ces repères…
  List<List<PointVolume>> courbes = [
    for (var i = 0; i < 4; i++) [PointVolume(30, 0.5)],
  ];

  /// …et arrive à 0 % à la fin du morceau, où elle s'arrête.
  List<bool> finAZero = [true, true, true, true];
  bool repliFamille = true;

  /// La musique tourne en boucle (sinon elle s'arrête à la fin du morceau).
  bool boucle = false;

  /// Plus de courbe : la musique reste à son volume (tests, ou au choix).
  void sansCourbes() {
    courbes = [for (var i = 0; i < 4; i++) <PointVolume>[]];
    finAZero = [false, false, false, false];
  }

  /// La musique de l'échauffement, lancée avec son minuteur : « aucune »,
  /// « lieu » (l'ambiance du lieu), « acte1 » (la musique de l'acte 1 du
  /// pack) ou le chemin d'une piste de la bibliothèque.
  String musiqueEchauffement = 'aucune';
  double volumeEchauffement = 0.6;

  /// Lancer la suite tant de secondes avant la fin du son Destiny (0 : on
  /// attend sa fin).
  double chevauchement = 0;

  /// Après la musique d'un acte, l'ambiance du lieu en
  /// fond, en boucle, à ce volume, jusqu'au Destiny suivant.
  bool ambianceApresMusique = true;
  double volumeAmbiance = 0.15;
  // Fin du spectacle.
  bool conclusionFinChrono = false;
  bool coupureFinChrono = false;
  double fonduFin = 8;

  Map<String, dynamic> versJson() => {
        'pack_actif': packActif,
        'enchainement': fluide ? 'fluide' : 'classique',
        'montee_destiny': monteeDestiny,
        'musique_apres_destiny': musiqueApresDestiny,
        'maintien_destiny_v3': maintienDestiny,
        'maintien_ouverture_v3': maintienOuverture,
        'descente_fond_v3': descenteFond,
        'niveau_fond_v4': niveauFond,
        'sortie_sous_destiny': sortieSousDestiny,
        'musique_acte': musiqueActe,
        'volume_acte_v4': volumeActe,
        'fondu_entree': fonduEntree,
        'fondu_sortie': fonduSortie,
        'courbes': [
          for (final c in courbes) [for (final p in c) p.versJson()],
        ],
        'fin_a_zero': finAZero,
        'repli_famille': repliFamille,
        // « boucle_v2 » : avant la 2.2.0, la boucle était active par défaut.
        'boucle_v2': boucle,
        // « _v2 » : avant, l'ambiance du lieu partait avec l'échauffement.
        'musique_echauffement_v2': musiqueEchauffement,
        'ambiance_apres_musique': ambianceApresMusique,
        'volume_ambiance': volumeAmbiance,
        'volume_echauffement': volumeEchauffement,
        'chevauchement': chevauchement,
        'conclusion_fin_chrono': conclusionFinChrono,
        'coupure_fin_chrono': coupureFinChrono,
        'fondu_fin': fonduFin,
      };

  static List<T> _quatre<T>(Object? j, List<T> defaut, T Function(Object) f) {
    if (j is! List || j.length != 4) return defaut;
    try {
      return [for (final x in j) f(x as Object)];
    } catch (_) {
      return defaut;
    }
  }

  static ValeursRegieSon depuisJson(Map<String, dynamic> j) {
    final v = ValeursRegieSon();
    double d(String k, double defaut) => (j[k] as num?)?.toDouble() ?? defaut;
    bool b(String k, bool defaut) => j[k] as bool? ?? defaut;
    double nombre(Object x) => (x as num).toDouble();
    bool booleen(Object x) => x as bool;
    v
      ..packActif = b('pack_actif', v.packActif)
      ..fluide = (j['enchainement'] as String? ?? 'fluide') != 'classique'
      ..monteeDestiny = d('montee_destiny', v.monteeDestiny).clamp(3.0, 20.0)
      ..musiqueApresDestiny = b('musique_apres_destiny', v.musiqueApresDestiny)
      ..maintienDestiny = d('maintien_destiny_v3', v.maintienDestiny).clamp(0.0, 30.0)
      ..maintienOuverture = d('maintien_ouverture_v3', v.maintienOuverture).clamp(0.0, 60.0)
      ..descenteFond = d('descente_fond_v3', v.descenteFond).clamp(1.0, 10.0)
      ..niveauFond = _quatre(j['niveau_fond_v4'], v.niveauFond, (x) => nombre(x).clamp(0.0, 1.0))
      ..sortieSousDestiny = d('sortie_sous_destiny', v.sortieSousDestiny).clamp(0.5, 5.0)
      ..musiqueActe = _quatre(j['musique_acte'], v.musiqueActe, booleen)
      ..volumeActe = _quatre(j['volume_acte_v4'], v.volumeActe, nombre)
      ..fonduEntree = _quatre(j['fondu_entree'], v.fonduEntree, nombre)
      ..fonduSortie = d('fondu_sortie', v.fonduSortie)
      ..courbes = _quatre(
          j['courbes'],
          v.courbes,
          (x) => [
                for (final p in x as List)
                  if (PointVolume.depuisJson(p) case final q?) q
              ])
      ..finAZero = _quatre(j['fin_a_zero'], v.finAZero, booleen)
      ..repliFamille = b('repli_famille', v.repliFamille)
      ..boucle = b('boucle_v2', v.boucle)
      ..musiqueEchauffement = j['musique_echauffement_v2'] as String? ?? v.musiqueEchauffement
      ..ambianceApresMusique = b('ambiance_apres_musique', v.ambianceApresMusique)
      ..volumeAmbiance = d('volume_ambiance', v.volumeAmbiance)
      ..volumeEchauffement = d('volume_echauffement', v.volumeEchauffement)
      ..chevauchement = d('chevauchement', v.chevauchement)
      ..conclusionFinChrono = b('conclusion_fin_chrono', v.conclusionFinChrono)
      ..coupureFinChrono = b('coupure_fin_chrono', v.coupureFinChrono)
      ..fonduFin = d('fondu_fin', v.fonduFin);
    return v;
  }
}

/// Les réglages de la régie son du spectacle, gardés tant qu'on ne les change
/// pas (SharedPreferences, comme les autres réglages).
class ReglagesRegieSon extends ChangeNotifier {
  ReglagesRegieSon([ValeursRegieSon? valeurs]) : _v = valeurs ?? ValeursRegieSon();

  static const String _cle = 'regie_son_spectacle_v1';

  ValeursRegieSon _v;
  ValeursRegieSon get v => _v;

  Future<void> charger() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(_cle);
      if (brut != null) _v = ValeursRegieSon.depuisJson(jsonDecode(brut) as Map<String, dynamic>);
    } catch (_) {}
    notifyListeners();
  }

  /// Change une ou plusieurs valeurs, puis enregistre.
  Future<void> modifier(void Function(ValeursRegieSon v) f) async {
    f(_v);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cle, jsonEncode(_v.versJson()));
    } catch (_) {}
  }

  /// Revient aux valeurs de départ.
  Future<void> remettre() => modifier((v) => _v = ValeursRegieSon());
}
