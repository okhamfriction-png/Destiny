import 'package:flutter/material.dart';

/// La console de la régie : toujours sombre, comme une vraie table de régie
/// dans le noir de la salle.
abstract final class Console {
  static const Color fond = Color(0xFF0B0B0D);
  static const Color panneau = Color(0xFF141417);
  static const Color pad = Color(0xFF1C1C21);
  static const Color padHaut = Color(0xFF26262D);
  static const Color trait = Color(0xFF2E2E36);
  static const Color texte = Color(0xFFEDEDEF);
  static const Color doux = Color(0xFF9B9BA4);
  static const Color or = Color(0xFFE6B446);
  static const Color bleuDestiny = Color(0xFF3D7BFF);
  static const Color rouge = Color(0xFFFF4D4D);
  static const Color vert = Color(0xFF3DDC84);
}

/// L'icône et la couleur d'un pad.
class StyleSon {
  const StyleSon(this.icone, this.couleur);

  final IconData icone;
  final Color couleur;
}

/// Le nom d'une émotion sans son numéro de variante (« Peur 2 » → « Peur »).
String emotionDe(String titre) => titre.replaceFirst(RegExp(r'\s*\d+\s*$'), '').trim();

const Map<String, StyleSon> _emotions = {
  'Joie': StyleSon(Icons.sentiment_very_satisfied_rounded, Color(0xFFFFD54F)),
  'Colère': StyleSon(Icons.sentiment_very_dissatisfied_rounded, Color(0xFFFF5252)),
  'Peur': StyleSon(Icons.mood_bad_rounded, Color(0xFFB388FF)),
  'Tristesse': StyleSon(Icons.water_drop_rounded, Color(0xFF64B5F6)),
  'Mystère': StyleSon(Icons.visibility_rounded, Color(0xFF9575CD)),
  'Tension': StyleSon(Icons.bolt_rounded, Color(0xFFFF9100)),
  'Surprise': StyleSon(Icons.priority_high_rounded, Color(0xFFFFEA00)),
  'Trahison': StyleSon(Icons.heart_broken_rounded, Color(0xFFE53935)),
  'Traque': StyleSon(Icons.directions_run_rounded, Color(0xFF66BB6A)),
  'Climax': StyleSon(Icons.whatshot_rounded, Color(0xFFFF6E40)),
  'Nostalgie': StyleSon(Icons.history_rounded, Color(0xFFD7B98E)),
  'Recueillement': StyleSon(Icons.self_improvement_rounded, Color(0xFF4DB6AC)),
  'Émerveillement': StyleSon(Icons.auto_awesome_rounded, Color(0xFFFFD180)),
};

/// Le style d'une piste « Émotions » (« Colère 2 » prend celui de la colère).
StyleSon styleEmotion(String titre) {
  final e = emotionDe(titre);
  return _emotions[e] ??
      _emotions.entries
          .firstWhere((x) => x.key.toLowerCase().substring(0, 4) == e.toLowerCase().padRight(4).substring(0, 4),
              orElse: () => const MapEntry('', StyleSon(Icons.music_note_rounded, Color(0xFFE6B446))))
          .value;
}

const Map<String, IconData> _ambiances = {
  'Blizzard': Icons.ac_unit_rounded,
  'Forêt': Icons.forest_rounded,
  'Grotte': Icons.terrain_rounded,
  'Marais': Icons.grass_rounded,
  'Navire': Icons.sailing_rounded,
  'Orage': Icons.thunderstorm_rounded,
  'Plage': Icons.beach_access_rounded,
  'Taverne': Icons.sports_bar_rounded,
  'Ville': Icons.location_city_rounded,
  'Volcan': Icons.volcano_rounded,
  'Égouts': Icons.plumbing_rounded,
};

StyleSon styleAmbiance(String titre) => StyleSon(_ambiances[titre] ?? Icons.landscape_rounded, const Color(0xFF4FC3F7));

const Map<String, IconData> _themes = {
  'Commencement': Icons.play_circle_rounded,
  'Conclusion': Icons.flag_rounded,
  'Ashen Oath': Icons.shield_moon_rounded,
  'Destiny Storm': Icons.flash_on_rounded,
};

StyleSon styleTheme(String titre) => StyleSon(_themes[titre] ?? Icons.music_note_rounded, Console.or);

const Map<String, IconData> _effets = {
  'storm': Icons.flash_on_rounded,
  'thunder': Icons.thunderstorm_rounded,
  'coin': Icons.monetization_on_rounded,
  'crack': Icons.broken_image_rounded,
  'shine': Icons.auto_awesome_rounded,
  'story': Icons.menu_book_rounded,
  'reveal': Icons.visibility_rounded,
  'dice': Icons.casino_rounded,
};

StyleSon styleEffet(String cle) => StyleSon(_effets[cle] ?? Icons.graphic_eq_rounded, const Color(0xFFFFB74D));
