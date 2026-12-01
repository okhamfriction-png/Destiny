/// L'annonce d'un DESTINY : ce que l'appli affiche, et rien d'autre. Rien
/// n'est dit à voix haute : seuls les sons du rituel jouent (le Storm, le
/// rire du n°2, le fichier des survivants au n°3).
library;

import 'dart:math';

import '../grammaire/modeles.dart';

/// Ce qu'un DESTINY affiche :
/// - n°1 : le danger et « Il enferme » ;
/// - n°2 : « Il envahit » ;
/// - n°3 : « Il tue », puis le nombre de survivants.
class AnnonceDestiny {
  const AnnonceDestiny({required this.niveau, this.danger = '', this.survivants});

  /// Le niveau du danger que ce DESTINY amène.
  final PalierId niveau;

  /// Le nom du danger (DESTINY n°1).
  final String danger;

  /// Le nombre de survivants (DESTINY n°3 ; null : pas de tirage, la Série).
  final int? survivants;

  /// Le temps de l'annonce à l'écran : 10 s pour le danger, 5 s ensuite (au
  /// n°3, 5 s à partir du chiffre, qui arrive [kDelaiSurvivants] après le
  /// début du son Destiny).
  Duration get duree => niveau == PalierId.enferme ? kDureeAnnonceDanger : kDureeAnnonce;

  /// « Deux survivront. » : la phrase du fichier des survivants.
  static String phraseSurvivants(String Function(String cle, [Map<String, String> v]) t, int n) =>
      t('annonce.survivants_${n.clamp(1, kSurvivantsMax)}');

  /// Le petit titre, au-dessus de la phrase (vide : pas de titre). Au n°3,
  /// [chiffre] : le chiffre est à l'écran, « Il tue » passe en titre.
  String titre({bool chiffre = false}) => switch (niveau) {
        PalierId.enferme => danger.isEmpty ? '' : niveau.nom,
        PalierId.envahit => '',
        PalierId.tue => survivants != null && chiffre ? niveau.nom : '',
      };

  /// La phrase affichée en grand (au n°3, avant le chiffre : « Il tue »).
  String phrase(String Function(String cle, [Map<String, String> v]) t, {bool chiffre = false}) =>
      switch (niveau) {
        PalierId.enferme => danger.isEmpty ? niveau.nom : danger,
        PalierId.envahit => niveau.nom,
        PalierId.tue => survivants != null && chiffre ? phraseSurvivants(t, survivants!) : niveau.nom,
      };
}

/// L'annonce du danger (DESTINY n°1) reste 10 s, le temps de le lire.
const Duration kDureeAnnonceDanger = Duration(seconds: 10);

/// Les annonces des DESTINY n°2 et n°3 restent 5 s.
const Duration kDureeAnnonce = Duration(seconds: 5);

/// Au DESTINY n°3, le fichier des survivants part tant de temps après le
/// début du son Destiny, pendant le rire (sans attendre sa fin) ; l'écran
/// montre au même moment « Il tue » et le chiffre.
const Duration kDelaiSurvivants = Duration(seconds: 12);

/// Le nombre de survivants le plus haut qu'annonce le DESTINY n°3.
const int kSurvivantsMax = 3;

/// Les nombres de survivants possibles pour [protagonistes] joueurs : de 1 à
/// 3, et toujours moins que le nombre de protagonistes (à 2 : 1 ; à 3 : 1 ou
/// 2 ; à 4 et plus : 1, 2 ou 3). Vide sous 2 joueurs.
List<int> survivantsPossibles(int protagonistes) =>
    [for (var n = 1; n <= min(kSurvivantsMax, protagonistes - 1); n++) n];

/// Le nombre de survivants, tiré au hasard (null sous 2 joueurs).
int? tirerSurvivants(int protagonistes, {Random? hasard}) {
  final possibles = survivantsPossibles(protagonistes);
  if (possibles.isEmpty) return null;
  return possibles[(hasard ?? Random()).nextInt(possibles.length)];
}
