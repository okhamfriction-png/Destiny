/// Le réglage d'un minuteur : la durée d'un tour, le nombre de tours, la
/// pause entre deux tours, et une alerte visuelle régulière (0 : aucune).
class ReglageMinuteur {
  const ReglageMinuteur({required this.dureeS, this.tours = 1, this.pauseS = 0, this.alerteS = 0, this.toursFixes = false});

  final int dureeS;
  final int tours;
  final int pauseS;

  /// Toutes les [alerteS] secondes, le minuteur affiche le temps restant en
  /// grand (« La bombe à retardement »).
  final int alerteS;

  /// Les tours font la structure de l'exercice (tour 1, 2, 3) : une étape de
  /// séance plus longue ne les multiplie pas.
  final bool toursFixes;

  /// Les préréglages rapides.
  static const List<int> prereglages = [30, 60, 90, 120, 180, 300, 600, 1200];

  static const ReglageMinuteur parDefaut = ReglageMinuteur(dureeS: 180);

  static const int dureeMax = 3 * 60 * 60;
  static const int toursMax = 20;
  static const int pauseMax = 60;

  ReglageMinuteur copie({int? dureeS, int? tours, int? pauseS, int? alerteS}) => ReglageMinuteur(
        dureeS: (dureeS ?? this.dureeS).clamp(5, dureeMax),
        tours: (tours ?? this.tours).clamp(1, toursMax),
        pauseS: (pauseS ?? this.pauseS).clamp(0, pauseMax),
        alerteS: alerteS ?? this.alerteS,
        toursFixes: toursFixes,
      );

  /// La durée totale, pauses comprises.
  int get totalS => dureeS * tours + pauseS * (tours - 1);

  /// Le même minuteur pour une étape de séance de [minutes] : la durée d'un
  /// tour ne change pas, le nombre de tours s'ajuste, pauses comprises. Les
  /// tours de l'exercice restent s'ils remplissent déjà l'étape.
  ReglageMinuteur pourMinutes(int minutes) {
    final total = minutes * 60;
    if (toursFixes) return this;
    if (dureeS * tours <= total && dureeS * (tours + 1) + pauseS * tours > total) return this;
    if (dureeS > total) return copie(dureeS: total, tours: 1);
    return copie(tours: (total + pauseS) ~/ (dureeS + pauseS));
  }

  static ReglageMinuteur? depuisJson(Object? j) {
    if (j is! Map) return null;
    final d = (j['duree_s'] as num?)?.toInt();
    if (d == null || d <= 0) return null;
    return ReglageMinuteur(
      dureeS: d,
      tours: ((j['tours'] as num?)?.toInt() ?? 1).clamp(1, toursMax),
      pauseS: ((j['pause_s'] as num?)?.toInt() ?? 0).clamp(0, pauseMax),
      alerteS: (j['alerte_s'] as num?)?.toInt() ?? 0,
      toursFixes: j['tours_fixes'] == true,
    );
  }

  Map<String, dynamic> versJson() => {
        'duree_s': dureeS,
        'tours': tours,
        'pause_s': pauseS,
        if (alerteS > 0) 'alerte_s': alerteS,
        if (toursFixes) 'tours_fixes': true,
      };

  @override
  bool operator ==(Object other) =>
      other is ReglageMinuteur &&
      other.dureeS == dureeS &&
      other.tours == tours &&
      other.pauseS == pauseS &&
      other.alerteS == alerteS &&
      other.toursFixes == toursFixes;

  @override
  int get hashCode => Object.hash(dureeS, tours, pauseS, alerteS, toursFixes);
}

/// « 2:05 », « 12:00 ».
String formatMinuteur(int secondes) {
  final s = secondes < 0 ? 0 : secondes;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final r = s % 60;
  final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
  return '${h > 0 ? '$h:' : ''}$mm:${r.toString().padLeft(2, '0')}';
}
