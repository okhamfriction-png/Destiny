/// Les options du Duo et du Trio : la même scène en musique, jouée d'une
/// autre façon. Elles remplacent les exercices qui n'étaient qu'un duo avec
/// une consigne en plus (« À la manière de », « Un style chacun »,
/// « Changement de genre », « Le doublage »… fondus en 2.31.0).
library;

import 'dart:math';

enum OptionScene {
  /// La scène telle quelle.
  classique,

  /// Toute la scène dans un style tiré (« À la manière de… une sitcom »).
  maniere,

  /// Chaque comédien a son style ; l'histoire reste la même.
  styleChacun,

  /// Le coach change de style en pleine scène (« À la manière de… ! ») :
  /// mêmes personnages, même histoire.
  styleChange,

  /// Deux autres comédiens font les voix, dans le style tiré ; les acteurs
  /// bougent les lèvres.
  doublage;

  /// L'option tire au moins un style.
  bool get avecStyle => this != classique;

  /// Combien de styles sont tirés pour [joueurs] comédiens.
  int nombreStyles(int joueurs) => switch (this) {
        classique => 0,
        styleChacun => max(1, joueurs),
        _ => 1,
      };

  static OptionScene depuis(String? nom) =>
      OptionScene.values.where((o) => o.name == nom).firstOrNull ?? classique;
}

/// Un style au hasard parmi [styles] qui ne sont pas dans [vus], jamais l'un
/// de [sauf] s'il en reste d'autres. Rend le style et les vus après lui :
/// quand tous sont passés, le tour recommence (sans le dernier joué).
({String? style, Set<String> vus}) tirerStyle(List<String> styles, Set<String> vus,
    {Set<String> sauf = const {}, Random? hasard}) {
  if (styles.isEmpty) return (style: null, vus: vus);
  final autres = [for (final s in styles) if (!sauf.contains(s)) s];
  final base = autres.isEmpty ? styles : autres;
  var choix = [for (final s in base) if (!vus.contains(s)) s];
  var apres = {...vus};
  if (choix.isEmpty) {
    apres = {};
    choix = base;
  }
  final s = choix[(hasard ?? Random()).nextInt(choix.length)];
  return (style: s, vus: apres..add(s));
}
