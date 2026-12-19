/// Les données de Destiny Note : les entrées datées, la prochaine séance, les
/// règles en vigueur, le journal des décisions et les modèles WhatsApp. En
/// Dart pur : l'outil `tool/destiny_notes.dart` s'en sert aussi.
library;

/// Les types d'entrée, dans l'ordre des filtres.
enum TypeNote {
  repetition('repetition', 'Répétition', 'Répétitions'),
  spectacle('spectacle', 'Spectacle', 'Spectacles'),
  seanceMarkJane('seance_mark_jane', 'Séance Mark Jane', 'Séances Mark Jane'),
  decision('decision', 'Décision', 'Décisions'),
  regie('regie', 'Régie', 'Régie'),
  troupe('troupe', 'Troupe', 'Troupe'),
  promo('promo', 'Promo', 'Promo'),
  idee('idee', 'Idée', 'Idées');

  const TypeNote(this.id, this.libelle, this.pluriel);

  final String id;
  final String libelle;
  final String pluriel;

  static TypeNote depuis(String? id) =>
      TypeNote.values.firstWhere((t) => t.id == id, orElse: () => TypeNote.idee);
}

List<String> _liste(Object? x) => [for (final e in (x as List?) ?? const []) '$e'];

/// Une entrée datée (`entries/AAAA-MM-JJ_type_slug.enc`).
class EntreeNote {
  const EntreeNote({
    required this.id,
    required this.date,
    required this.type,
    required this.titre,
    this.resume = '',
    this.contenuMd = '',
    this.whatsapp = '',
    this.tags = const [],
    this.personnes = const [],
    required this.creeLe,
    required this.misAJourLe,
  });

  final String id;

  /// AAAA-MM-JJ.
  final String date;
  final TypeNote type;
  final String titre;

  /// Deux lignes, pour le fil.
  final String resume;

  /// Le compte rendu complet, en markdown, avec les minutages.
  final String contenuMd;

  /// Le texte prêt à coller dans le groupe WhatsApp de la troupe.
  final String whatsapp;
  final List<String> tags;
  final List<String> personnes;
  final String creeLe;
  final String misAJourLe;

  /// Le fichier de l'entrée, dans `notes/`.
  String get fichier => 'entries/$id.enc';

  factory EntreeNote.depuisJson(Map<String, dynamic> j) => EntreeNote(
        id: j['id'] as String,
        date: j['date'] as String? ?? '',
        type: TypeNote.depuis(j['type'] as String?),
        titre: j['titre'] as String? ?? '',
        resume: j['resume'] as String? ?? '',
        contenuMd: j['contenu_md'] as String? ?? '',
        whatsapp: j['whatsapp'] as String? ?? '',
        tags: _liste(j['tags']),
        personnes: _liste(j['personnes']),
        creeLe: j['cree_le'] as String? ?? j['date'] as String? ?? '',
        misAJourLe: j['mis_a_jour_le'] as String? ?? j['cree_le'] as String? ?? '',
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'date': date,
        'type': type.id,
        'titre': titre,
        'resume': resume,
        'contenu_md': contenuMd,
        'whatsapp': whatsapp,
        'tags': tags,
        'personnes': personnes,
        'cree_le': creeLe,
        'mis_a_jour_le': misAJourLe,
      };

  /// La ligne de l'index (`index.enc`).
  ResumeNote get resumeIndex => ResumeNote(
        id: id,
        date: date,
        type: type,
        titre: titre,
        resume: resume,
        tags: tags,
        personnes: personnes,
        fichier: fichier,
        misAJour: misAJourLe,
      );

  /// Corrigée le [jour] : la date de création reste.
  EntreeNote copie({
    String? date,
    TypeNote? type,
    String? titre,
    String? resume,
    String? contenuMd,
    String? whatsapp,
    List<String>? tags,
    List<String>? personnes,
    required String jour,
  }) =>
      EntreeNote(
        id: id,
        date: date ?? this.date,
        type: type ?? this.type,
        titre: titre ?? this.titre,
        resume: resume ?? this.resume,
        contenuMd: contenuMd ?? this.contenuMd,
        whatsapp: whatsapp ?? this.whatsapp,
        tags: tags ?? this.tags,
        personnes: personnes ?? this.personnes,
        creeLe: creeLe,
        misAJourLe: jour,
      );
}

/// Une ligne de l'index : de quoi afficher le fil sans tout déchiffrer.
class ResumeNote {
  const ResumeNote({
    required this.id,
    required this.date,
    required this.type,
    required this.titre,
    this.resume = '',
    this.tags = const [],
    this.personnes = const [],
    required this.fichier,
    this.misAJour = '',
  });

  final String id;
  final String date;
  final TypeNote type;
  final String titre;
  final String resume;
  final List<String> tags;
  final List<String> personnes;
  final String fichier;
  final String misAJour;

  factory ResumeNote.depuisJson(Map<String, dynamic> j) => ResumeNote(
        id: j['id'] as String,
        date: j['date'] as String? ?? '',
        type: TypeNote.depuis(j['type'] as String?),
        titre: j['titre'] as String? ?? '',
        resume: j['resume'] as String? ?? '',
        tags: _liste(j['tags']),
        personnes: _liste(j['personnes']),
        fichier: j['fichier'] as String? ?? 'entries/${j['id']}.enc',
        misAJour: j['mis_a_jour'] as String? ?? '',
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'date': date,
        'type': type.id,
        'titre': titre,
        'resume': resume,
        'tags': tags,
        'personnes': personnes,
        'fichier': fichier,
        'mis_a_jour': misAJour,
      };

  /// La recherche plein texte du fil (titre, résumé, tags, personnes).
  bool correspond(String requete) {
    final q = normaliserRecherche(requete);
    if (q.isEmpty) return true;
    final texte = normaliserRecherche([titre, resume, date, type.libelle, ...tags, ...personnes].join(' '));
    return q.split(' ').where((m) => m.isNotEmpty).every(texte.contains);
  }
}

/// L'index, de la plus récente à la plus ancienne.
List<ResumeNote> trierIndex(Iterable<ResumeNote> index) =>
    [...index]..sort((a, b) {
        final d = b.date.compareTo(a.date);
        return d != 0 ? d : b.id.compareTo(a.id);
      });

/// Minuscules, sans accents : « Répète » trouve « repete ».
String normaliserRecherche(String s) {
  const accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', 'ó': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ú': 'u', 'ÿ': 'y', 'œ': 'oe', 'æ': 'ae', '’': "'",
  };
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    b.write(accents[c] ?? c);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Une séance prévue plus tard (le calendrier sous la prochaine séance) :
/// les répétitions avec leur salle, et les spectacles.
class SeanceAVenir {
  const SeanceAVenir({required this.date, this.heure = '', this.lieu = '', this.type = TypeNote.repetition});

  final String date;
  final String heure;
  final String lieu;
  final TypeNote type;

  factory SeanceAVenir.depuisJson(Map<String, dynamic> j) => SeanceAVenir(
        date: j['date'] as String? ?? '',
        heure: j['heure'] as String? ?? '',
        lieu: j['lieu'] as String? ?? '',
        type: TypeNote.depuis(j['type'] as String? ?? 'repetition'),
      );

  Map<String, Object?> versJson() => {'date': date, 'heure': heure, 'lieu': lieu, 'type': type.id};
}

/// La prochaine séance (`prochaine_seance.enc`).
class ProchaineSeance {
  const ProchaineSeance({
    this.id = '',
    required this.date,
    this.echauffements = const [],
    this.heure = '',
    this.lieu = '',
    this.type = TypeNote.repetition,
    this.objectif = '',
    this.ouverture = '',
    this.organisation = const [],
    this.retourTitre = '',
    this.retourMd = '',
    this.deroule = const [],
    this.distribution = '',
    this.aPreparer = const [],
    this.aDire = const [],
    this.prochainSpectacle = '',
    this.devise = '',
    this.contenuMd = '',
    this.whatsapp = '',
    this.misAJourLe = '',
    this.suivantes = const [],
  });

  /// Son identifiant dans l'agenda (il reste quand on change la date).
  final String id;

  /// AAAA-MM-JJ.
  final String date;

  /// Les échauffements, un par ligne (« Le miroir · 5 min »).
  final List<String> echauffements;

  /// L'identifiant, ou à défaut la date et le type.
  String get cle => id.isNotEmpty ? id : '${date}_${type.id}';

  /// Les séances d'après, dans l'ordre : quand celle-ci est passée, la
  /// première prend sa place.
  final List<SeanceAVenir> suivantes;

  /// « 14 h – 17 h ».
  final String heure;
  final String lieu;

  /// Répétition ou spectacle.
  final TypeNote type;
  final String objectif;

  /// Par quoi on commence (le tour de cercle).
  final String ouverture;

  /// L'organisation de la séance (qui joue, comment), une idée par ligne.
  final List<String> organisation;

  /// Le retour sur le dernier spectacle : son titre (« Retour sur le
  /// spectacle du 19 ») et son texte en markdown.
  final String retourTitre;
  final String retourMd;

  /// Les exercices (le déroulé), une étape par ligne (avec son minutage s'il y en a un).
  final List<String> deroule;
  final String distribution;
  final List<String> aPreparer;

  /// Ce que le meneur a à dire à la troupe, une note par ligne (voir
  /// `notes_a_dire.dart` : chacune prend son icône d'après ce qu'elle dit).
  final List<String> aDire;

  /// « jeudi 3 décembre · Marouene, Gabriel, Elena… ».
  final String prochainSpectacle;
  final String devise;

  /// Le reste (l'ouverture, les lieux de départ…), en markdown.
  final String contenuMd;
  final String whatsapp;
  final String misAJourLe;

  factory ProchaineSeance.depuisJson(Map<String, dynamic> j) => ProchaineSeance(
        id: j['id'] as String? ?? '',
        date: j['date'] as String? ?? '',
        echauffements: _liste(j['echauffements']),
        heure: j['heure'] as String? ?? '',
        lieu: j['lieu'] as String? ?? '',
        type: TypeNote.depuis(j['type'] as String? ?? 'repetition'),
        objectif: j['objectif'] as String? ?? '',
        ouverture: j['ouverture'] as String? ?? '',
        organisation: _liste(j['organisation']),
        retourTitre: j['retour_titre'] as String? ?? '',
        retourMd: j['retour_md'] as String? ?? '',
        deroule: _liste(j['deroule']),
        distribution: j['distribution'] as String? ?? '',
        aPreparer: _liste(j['a_preparer']),
        aDire: _liste(j['a_dire']),
        prochainSpectacle: j['prochain_spectacle'] as String? ?? '',
        devise: j['devise'] as String? ?? '',
        contenuMd: j['contenu_md'] as String? ?? '',
        whatsapp: j['whatsapp'] as String? ?? '',
        misAJourLe: j['mis_a_jour_le'] as String? ?? '',
        suivantes: [
          for (final x in (j['suivantes'] as List?) ?? const []) SeanceAVenir.depuisJson(x as Map<String, dynamic>),
        ]..sort((a, b) => a.date.compareTo(b.date)),
      );

  /// La même séance avec un autre déroulé, corrigée le [jour].
  ProchaineSeance avecDeroule(List<String> lignes, {required String jour}) =>
      ProchaineSeance.depuisJson({...versJson(), 'deroule': lignes, 'mis_a_jour_le': jour});

  /// Les séances d'après qui ne sont pas encore passées au [jour] (AAAA-MM-JJ).
  List<SeanceAVenir> suivantesApres(String jour) => [for (final x in suivantes) if (x.date.compareTo(jour) >= 0) x];

  Map<String, Object?> versJson() => {
        if (id.isNotEmpty) 'id': id,
        'date': date,
        'heure': heure,
        'lieu': lieu,
        'type': type.id,
        if (echauffements.isNotEmpty) 'echauffements': echauffements,
        'objectif': objectif,
        'ouverture': ouverture,
        'organisation': organisation,
        'retour_titre': retourTitre,
        'retour_md': retourMd,
        'deroule': deroule,
        'distribution': distribution,
        'a_preparer': aPreparer,
        if (aDire.isNotEmpty) 'a_dire': aDire,
        'prochain_spectacle': prochainSpectacle,
        'devise': devise,
        'contenu_md': contenuMd,
        'whatsapp': whatsapp,
        'mis_a_jour_le': misAJourLe,
        'suivantes': [for (final x in suivantes) x.versJson()],
      };
}

/// Rien n'est programmé : ni échauffement, ni exercice, ni objectif.
extension ProgrammeSeance on ProchaineSeance {
  bool get programmee =>
      echauffements.isNotEmpty || deroule.isNotEmpty || objectif.isNotEmpty || ouverture.isNotEmpty || organisation.isNotEmpty;

  /// Les minutes annoncées dans les lignes (« Duo · 2 min », « Long form · 1 h »).
  int get minutes => minutesDesLignes([...echauffements, ...deroule]);
}

/// La somme des durées écrites dans les [lignes] : « 5 min », « 1 h », « 1 h 30 ».
int minutesDesLignes(Iterable<String> lignes) {
  var total = 0.0;
  for (final l in lignes) {
    final m = RegExp(r'(?:(\d+)\s*h(?:\s*(\d+))?|(\d+(?:[.,]\d+)?)\s*min)\s*$').firstMatch(l.trim());
    if (m == null) continue;
    if (m.group(3) != null) {
      total += double.parse(m.group(3)!.replaceAll(',', '.'));
    } else {
      total += int.parse(m.group(1)!) * 60 + int.parse(m.group(2) ?? '0');
    }
  }
  return total.round();
}

/// « 1 h 20 », « 45 min ».
String dureeLisibleMinutes(int minutes) {
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')}';
}

/// L'agenda de la troupe (`agenda.enc`) : toutes les séances, répétitions et
/// spectacles, programmées ou non. Celles dont le jour est passé forment
/// l'historique, sans rien recopier. Les répétitions tombent d'habitude le
/// dimanche, les spectacles le vendredi (modifiable).
class AgendaNotes {
  const AgendaNotes({
    this.seances = const [],
    this.jourRepetition = DateTime.sunday,
    this.jourSpectacle = DateTime.friday,
    this.misAJourLe = '',
  });

  final List<ProchaineSeance> seances;

  /// Le jour habituel (1 = lundi … 7 = dimanche).
  final int jourRepetition;
  final int jourSpectacle;
  final String misAJourLe;

  factory AgendaNotes.depuisJson(Map<String, dynamic> j) => AgendaNotes(
        seances: _trier([
          for (final x in (j['seances'] as List?) ?? const []) ProchaineSeance.depuisJson(x as Map<String, dynamic>),
        ]),
        jourRepetition: (j['jour_repetition'] as num?)?.toInt() ?? DateTime.sunday,
        jourSpectacle: (j['jour_spectacle'] as num?)?.toInt() ?? DateTime.friday,
        misAJourLe: j['mis_a_jour_le'] as String? ?? '',
      );

  /// Avant l'agenda : la prochaine séance et ses « séances suivantes ».
  factory AgendaNotes.depuisAncienne(ProchaineSeance? s) {
    if (s == null) return const AgendaNotes();
    final principale = ProchaineSeance.depuisJson({...s.versJson(), 'suivantes': const []});
    return AgendaNotes(seances: _trier([
      principale,
      for (final x in s.suivantes)
        if (!(x.date == s.date && x.type == s.type))
          ProchaineSeance(date: x.date, heure: x.heure, lieu: x.lieu, type: x.type),
    ]));
  }

  Map<String, Object?> versJson() => {
        'seances': [for (final x in seances) x.versJson()],
        'jour_repetition': jourRepetition,
        'jour_spectacle': jourSpectacle,
        'mis_a_jour_le': misAJourLe,
      };

  static List<ProchaineSeance> _trier(List<ProchaineSeance> l) {
    // Chacune a son identifiant ; pas deux fois la même.
    final vues = <String>{};
    final sorties = <ProchaineSeance>[];
    for (final x in l) {
      final avecId = x.id.isNotEmpty ? x : ProchaineSeance.depuisJson({...x.versJson(), 'id': x.cle});
      if (vues.add(avecId.id)) sorties.add(avecId);
    }
    return sorties..sort((a, b) {
        final d = a.date.compareTo(b.date);
        return d != 0 ? d : a.type.index.compareTo(b.type.index);
      });
  }

  /// À partir du [jour] (AAAA-MM-JJ), la plus proche d'abord.
  List<ProchaineSeance> aVenir(String jour) => [for (final x in seances) if (x.date.compareTo(jour) >= 0) x];

  /// L'historique : les séances passées, la plus récente d'abord.
  List<ProchaineSeance> passees(String jour) =>
      [for (final x in seances.reversed) if (x.date.compareTo(jour) < 0) x];

  /// La prochaine séance (d'un [type], si on le donne).
  ProchaineSeance? prochaine(String jour, {TypeNote? type}) {
    for (final x in aVenir(jour)) {
      if (type == null || x.type == type) return x;
    }
    return null;
  }

  ProchaineSeance? parId(String id) {
    for (final x in seances) {
      if (x.id == id) return x;
    }
    return null;
  }

  int jourDe(TypeNote type) => type == TypeNote.spectacle ? jourSpectacle : jourRepetition;

  /// Le premier jour habituel du [type] à partir du [jour] où rien de ce type
  /// n'est encore prévu.
  String prochaineDateLibre(TypeNote type, String jour) {
    var d = _jourIso(jour) ?? DateTime.now();
    final pris = {for (final x in seances) if (x.type == type) x.date};
    for (var i = 0; i < 800; i++) {
      final iso = _iso(d);
      if (d.weekday == jourDe(type) && !pris.contains(iso)) return iso;
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return _iso(d);
  }

  /// Une nouvelle séance du [type] : la date libre, l'heure et le lieu de la
  /// dernière du même type.
  ProchaineSeance nouvelle(TypeNote type, String jour, {String? date}) {
    ProchaineSeance? derniere;
    for (final x in seances) {
      if (x.type == type) derniere = x;
    }
    final quand = date ?? prochaineDateLibre(type, jour);
    return ProchaineSeance(
      id: '${quand}_${type.id}_${DateTime.now().microsecondsSinceEpoch}',
      date: quand,
      type: type,
      heure: derniere?.heure ?? '',
      lieu: derniere?.lieu ?? '',
    );
  }

  /// La même, avec [s] ajoutée ou remplacée (même identifiant).
  AgendaNotes avec(ProchaineSeance s, {String? jour}) {
    final propre = ProchaineSeance.depuisJson({...s.versJson(), 'id': s.cle, 'suivantes': const []});
    return AgendaNotes(
      seances: _trier([for (final x in seances) if (x.id != propre.id) x, propre]),
      jourRepetition: jourRepetition,
      jourSpectacle: jourSpectacle,
      misAJourLe: jour ?? misAJourLe,
    );
  }

  AgendaNotes sans(String id, {String? jour}) => AgendaNotes(
        seances: [for (final x in seances) if (x.id != id) x],
        jourRepetition: jourRepetition,
        jourSpectacle: jourSpectacle,
        misAJourLe: jour ?? misAJourLe,
      );

  AgendaNotes avecJours({int? repetition, int? spectacle, String? jour}) => AgendaNotes(
        seances: seances,
        jourRepetition: repetition ?? jourRepetition,
        jourSpectacle: spectacle ?? jourSpectacle,
        misAJourLe: jour ?? misAJourLe,
      );
}

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// « dimanche », « lundi »… (1 = lundi).
String nomDuJour(int jour) => _jours[(jour - 1).clamp(0, 6)];

/// « 20 déc. » : pour les petites cartes.
String dateAbregee(String iso) {
  final d = _jourIso(iso);
  if (d == null) return iso;
  return '${d.day == 1 ? '1er' : d.day} ${moisAbrege(d.month)}';
}

/// « déc. » (1-12).
String moisAbrege(int mois) => const [
      'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.', //
    ][(mois - 1).clamp(0, 11)];

/// Le jour [iso] décalé de [jours] jours.
String decalerJour(String iso, int jours) {
  final d = _jourIso(iso) ?? DateTime.now();
  return _iso(DateTime(d.year, d.month, d.day + jours));
}

/// Le nombre de jours entre [depuis] et [iso] (0 : le même jour).
int joursEntre(String depuis, String iso) {
  final a = _jourIso(depuis), b = _jourIso(iso);
  if (a == null || b == null) return 0;
  return DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

/// Le mois de [iso] : année, mois (1-12).
({int annee, int mois}) moisDe(String iso) {
  final d = _jourIso(iso) ?? DateTime.now();
  return (annee: d.year, mois: d.month);
}

/// « Décembre » (1-12).
String nomDuMois(int mois) {
  final m = _mois[(mois - 1).clamp(0, 11)];
  return '${m[0].toUpperCase()}${m.substring(1)}';
}

/// L'AAAA-MM-JJ d'un jour.
String isoDe(int annee, int mois, int jour) => _iso(DateTime(annee, mois, jour));

/// Le jour de la semaine (1 = lundi) d'un AAAA-MM-JJ.
int jourSemaine(String iso) => (_jourIso(iso) ?? DateTime.now()).weekday;

/// Un texte daté en markdown : les règles en vigueur.
class TexteNote {
  const TexteNote({required this.contenuMd, this.misAJourLe = ''});

  final String contenuMd;
  final String misAJourLe;

  factory TexteNote.depuisJson(Map<String, dynamic> j) =>
      TexteNote(contenuMd: j['contenu_md'] as String? ?? '', misAJourLe: j['mis_a_jour_le'] as String? ?? '');

  Map<String, Object?> versJson() => {'contenu_md': contenuMd, 'mis_a_jour_le': misAJourLe};
}

/// Une décision du journal. Remplacée, elle reste, avec la date et ce qui
/// la remplace.
class Decision {
  const Decision({required this.date, required this.titre, this.texte = '', this.remplaceeLe = '', this.remplaceePar = ''});

  final String date;
  final String titre;
  final String texte;
  final String remplaceeLe;
  final String remplaceePar;

  bool get enVigueur => remplaceeLe.isEmpty;

  factory Decision.depuisJson(Map<String, dynamic> j) => Decision(
        date: j['date'] as String? ?? '',
        titre: j['titre'] as String? ?? '',
        texte: j['texte'] as String? ?? '',
        remplaceeLe: j['remplacee_le'] as String? ?? '',
        remplaceePar: j['remplacee_par'] as String? ?? '',
      );

  Map<String, Object?> versJson() => {
        'date': date,
        'titre': titre,
        'texte': texte,
        if (remplaceeLe.isNotEmpty) 'remplacee_le': remplaceeLe,
        if (remplaceePar.isNotEmpty) 'remplacee_par': remplaceePar,
      };
}

/// Le journal des décisions, de la plus ancienne à la plus récente.
class JournalDecisions {
  const JournalDecisions({this.decisions = const [], this.misAJourLe = ''});

  final List<Decision> decisions;
  final String misAJourLe;

  factory JournalDecisions.depuisJson(Map<String, dynamic> j) => JournalDecisions(
        decisions: [
          for (final d in (j['decisions'] as List?) ?? const []) Decision.depuisJson(d as Map<String, dynamic>),
        ]..sort((a, b) => a.date.compareTo(b.date)),
        misAJourLe: j['mis_a_jour_le'] as String? ?? '',
      );

  Map<String, Object?> versJson() => {
        'decisions': [for (final d in decisions) d.versJson()],
        'mis_a_jour_le': misAJourLe,
      };
}

/// Les trois modèles WhatsApp, chacun avec son allure, reconnaissable au
/// premier coup d'œil : 🎭 l'annonce d'une répète, 📝 le compte rendu d'une
/// répète, 🌟 le compte rendu d'un spectacle.
class ModelesWhatsApp {
  const ModelesWhatsApp({
    this.compteRenduRepetition = modeleCompteRenduRepetition,
    this.compteRenduSpectacle = modeleCompteRenduSpectacle,
    this.prochaineSeance = modeleProchaineSeance,
  });

  final String compteRenduRepetition;
  final String compteRenduSpectacle;
  final String prochaineSeance;

  /// Le modèle de compte rendu qui va avec le type de la note.
  String compteRenduPour(TypeNote type) => type == TypeNote.spectacle ? compteRenduSpectacle : compteRenduRepetition;

  factory ModelesWhatsApp.depuisJson(Map<String, dynamic> j) => ModelesWhatsApp(
        compteRenduRepetition: j['compte_rendu_repetition'] as String? ?? modeleCompteRenduRepetition,
        compteRenduSpectacle: j['compte_rendu_spectacle'] as String? ?? modeleCompteRenduSpectacle,
        prochaineSeance: j['prochaine_seance'] as String? ?? modeleProchaineSeance,
      );

  Map<String, Object?> versJson() => {
        'compte_rendu_repetition': compteRenduRepetition,
        'compte_rendu_spectacle': compteRenduSpectacle,
        'prochaine_seance': prochaineSeance,
      };
}

/// 🎭 L'annonce de la répète (son programme).
const String modeleProchaineSeance = '''🎭 *Destiny — répète du {jour date}*
🕑 {heure} · 📍 {lieu}

🗣️ *On commence par un tour de cercle*
{tour de cercle}

🎯 *Ce qu'on travaille*
{objectif}

🧩 *L'organisation*
• {organisation}

🔥 *L'échauffement*
• {échauffement}

🗓️ *Les exercices*
1️⃣ {étape}
2️⃣ {étape}
3️⃣ {étape}

🎒 *À préparer*
• {à préparer}

🎬 *Prochain spectacle*
{date}

{devise}
À {jour} ! 🔥''';

/// 📝 Le compte rendu d'une répète (et des autres notes).
const String modeleCompteRenduRepetition = '''📝 *Destiny — CR · {type} du {date}*

💪 *Ce qu'on a travaillé*
• {travail 1}
• {travail 2}

✨ *Ce qui a marché*
• {point 1}
• {point 2}

🎯 *À retravailler*
• {axe 1}
• {axe 2}

📅 *Prochain rendez-vous*
{jour date} · {heure} · {lieu}

{phrase de motivation}
À {jour} ! 🔥''';

/// 🌟 Le compte rendu d'un spectacle.
const String modeleCompteRenduSpectacle = '''🌟🎬 *DESTINY — CR DU SPECTACLE DU {date}* 🎬🌟

👏 *Merci !*
{merci}

✨ *Ce qui a marché*
• {point 1}
• {point 2}
• {point 3}

🔧 *Ce qu'on améliore*
• {axe 1}
• {axe 2}

🙋‍♂️ *Ce que je prends pour moi*
• {pour moi}

📅 *Prochain rendez-vous*
{jour date} · {heure} · {lieu}

{phrase de motivation}
À {jour} ! 🔥''';

const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

DateTime? _jourIso(String iso) => DateTime.tryParse(iso.length >= 10 ? iso.substring(0, 10) : iso);

/// « dimanche 22 novembre ».
String jourEtDate(String iso) {
  final d = _jourIso(iso);
  return d == null ? iso : '${_jours[d.weekday - 1]} ${d.day == 1 ? '1er' : d.day} ${_mois[d.month - 1]}';
}

/// « dimanche ».
String jourDeLaSemaine(String iso) {
  final d = _jourIso(iso);
  return d == null ? '' : _jours[d.weekday - 1];
}

/// « 19/11 ».
String dateCourte(String iso) {
  final d = _jourIso(iso);
  return d == null ? iso : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

/// « Décembre 2026 » : l'en-tête d'un mois du fil.
String moisEtAnnee(String iso) {
  final d = _jourIso(iso);
  if (d == null) return iso;
  final m = _mois[d.month - 1];
  return '${m[0].toUpperCase()}${m.substring(1)} ${d.year}';
}

/// La ligne d'un exercice dans le déroulé : « Duo · 2 min ».
String ligneDeroule(String titre, [String duree = '']) => duree.trim().isEmpty ? titre.trim() : '${titre.trim()} · ${duree.trim()}';

/// Vrai si la [ligne] du déroulé est l'exercice [titre] (avec ou sans durée).
bool estLigneDe(String ligne, String titre) {
  final l = normaliserRecherche(ligne), t = normaliserRecherche(titre);
  return t.isNotEmpty && (l == t || l.startsWith('$t ·'));
}

/// Le déroulé après le choix des favoris : ceux de [retires] s'en vont, ceux
/// d'[ajoutes] (titre et durée) arrivent à la fin, sans doublon. Les autres
/// lignes ne bougent pas.
List<String> derouleAvecExercices(
  List<String> deroule, {
  List<({String titre, String duree})> ajoutes = const [],
  List<String> retires = const [],
}) {
  final garde = [for (final l in deroule) if (!retires.any((t) => estLigneDe(l, t))) l];
  return [
    ...garde,
    for (final e in ajoutes)
      if (!garde.any((l) => estLigneDe(l, e.titre))) ligneDeroule(e.titre, e.duree),
  ];
}

/// Les chiffres-touches des listes numérotées.
const _touches = ['1️⃣', '2️⃣', '3️⃣', '4️⃣', '5️⃣', '6️⃣', '7️⃣', '8️⃣', '9️⃣', '🔟'];

/// Remplit un modèle WhatsApp.
///
/// - `{nom}` prend la valeur texte de [valeurs] ;
/// - une liste ([listes]) remplace les lignes qui se suivent avec `{nom}` ou
///   `{nom N}` (« • {point 1} », « 2️⃣ {étape} ») : une ligne par élément, en
///   gardant la puce de la première, et la numérotation 1️⃣ 2️⃣ 3️⃣ ;
/// - ce qui n'a pas de valeur reste tel quel (`{occasion}`), à compléter à la
///   main avant de copier.
String remplirModele(String modele, {Map<String, String> valeurs = const {}, Map<String, List<String>> listes = const {}}) {
  final lignes = modele.split('\n');
  final sortie = <String>[];
  var i = 0;
  while (i < lignes.length) {
    final ligne = lignes[i];
    final cle = _cleDeListe(ligne, listes.keys);
    if (cle == null) {
      sortie.add(_remplacer(ligne, valeurs));
      i++;
      continue;
    }
    // Le bloc de lignes de la même liste.
    var fin = i;
    while (fin < lignes.length && _cleDeListe(lignes[fin], listes.keys) == cle) {
      fin++;
    }
    final motif = RegExp('\\{${RegExp.escape(cle)}( \\d+)?\\}');
    final m = motif.firstMatch(ligne)!;
    var prefixe = ligne.substring(0, m.start);
    final suffixe = ligne.substring(m.end);
    final numerote = _touches.any((t) => prefixe.startsWith(t));
    final elements = listes[cle]!;
    for (final (n, e) in elements.indexed) {
      if (numerote) prefixe = '${_touches[n.clamp(0, _touches.length - 1)]} ';
      sortie.add(_remplacer('$prefixe$e$suffixe', valeurs));
    }
    i = fin;
  }
  return sortie.join('\n');
}

String? _cleDeListe(String ligne, Iterable<String> cles) {
  for (final c in cles) {
    if (RegExp('\\{${RegExp.escape(c)}( \\d+)?\\}').hasMatch(ligne)) return c;
  }
  return null;
}

String _remplacer(String ligne, Map<String, String> valeurs) => ligne.replaceAllMapped(
      RegExp(r'\{([^{}]+)\}'),
      (m) {
        final v = valeurs[m.group(1)];
        return v == null || v.isEmpty ? m.group(0)! : v;
      },
    );

/// Le texte WhatsApp de la prochaine séance, tiré du modèle. Une partie
/// (« *🧩 L'organisation* » et ses lignes) dont le champ est vide disparaît.
String whatsappSeance(ProchaineSeance s, String modele) {
  final valeurs = {
    'jour date': jourEtDate(s.date),
    'heure': s.heure,
    'lieu': s.lieu,
    'tour de cercle': s.ouverture,
    'objectif': s.objectif,
    'date': s.prochainSpectacle,
    'distribution, si elle est annoncée': s.distribution,
    'devise': s.devise,
    'jour': jourDeLaSemaine(s.date),
  };
  // Un modèle sans partie « échauffement » les met en tête des exercices.
  final avecEchauffement = modele.contains('{échauffement');
  final listes = {
    'organisation': s.organisation,
    'échauffement': s.echauffements,
    'étape': avecEchauffement ? s.deroule : [...s.echauffements, ...s.deroule],
    'à préparer': s.aPreparer,
  };
  final vides = {
    for (final e in valeurs.entries)
      if (e.value.isEmpty) e.key,
    for (final e in listes.entries)
      if (e.value.isEmpty) e.key,
  };
  // Les parties (sauf l'en-tête) qui commencent par un titre « 🎯 *…* » et
  // dont un champ est vide.
  final titre = RegExp(r'^(\S+\s+)?\*[^*]+\*$');
  final parties = modele.split('\n\n').indexed.where((x) {
    final (i, p) = x;
    if (i == 0 || !titre.hasMatch(p.split('\n').first.trim())) return true;
    return !vides.any((c) => RegExp('\\{${RegExp.escape(c)}( \\d+)?\\}').hasMatch(p));
  }).map((x) => x.$2);
  // Et les lignes qui ne sont qu'un champ vide (« {devise} »).
  final lignes = parties.join('\n\n').split('\n').where((l) => !vides.contains(RegExp(r'^\{(.+)\}$').firstMatch(l.trim())?.group(1)));
  return remplirModele(lignes.join('\n'), valeurs: valeurs, listes: listes)
      .replaceAll(' · {distribution, si elle est annoncée}', '');
}

/// Le retour sur le dernier spectacle, à part, au style 🌟 des comptes
/// rendus de spectacle.
String whatsappRetour(ProchaineSeance s) {
  final titre = s.retourTitre.isEmpty ? 'Retour sur le dernier spectacle' : s.retourTitre;
  return '🌟🎬 *DESTINY — ${titre.toUpperCase()}* 🎬🌟\n\n${markdownVersWhatsApp(s.retourMd)}';
}

/// Du markdown simple vers la syntaxe WhatsApp : **gras** → *gras*,
/// titres → *gras*, puces - → •, sous-puces → ◦.
String markdownVersWhatsApp(String md) {
  final sortie = <String>[];
  for (var l in md.trim().split('\n')) {
    final titre = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(l);
    if (titre != null) {
      sortie.add('*${titre.group(1)!.replaceAll('**', '').replaceAll('*', '')}*');
      continue;
    }
    final puce = RegExp(r'^(\s*)[-*+]\s+(.*)$').firstMatch(l);
    if (puce != null) l = '${puce.group(1)!.isEmpty ? '•' : '   ◦'} ${puce.group(2)}';
    l = l.replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => '\u0000${m.group(1)}\u0000');
    l = l.replaceAllMapped(RegExp(r'(?<![\w*])\*([^*\s][^*]*?)\*(?![\w*])'), (m) => '_${m.group(1)}_');
    sortie.add(l.replaceAll('\u0000', '*'));
  }
  return sortie.join('\n');
}

/// Le texte WhatsApp d'un compte rendu, tiré du modèle : la date, le type et
/// le prochain rendez-vous (la prochaine séance) ; le reste se complète à la
/// main.
String whatsappCompteRendu(EntreeNote e, String modele, {ProchaineSeance? suivante}) => remplirModele(
      modele,
      valeurs: {
        'type': e.type == TypeNote.repetition ? 'répète' : e.type.libelle.toLowerCase(),
        'date': dateCourte(e.date),
        if (suivante != null) ...{
          'jour date': jourEtDate(suivante.date),
          'heure': suivante.heure,
          'lieu': suivante.lieu,
          'jour': jourDeLaSemaine(suivante.date),
        },
      },
    );

/// L'aperçu WhatsApp : des morceaux de texte, en gras (`*…*`) ou en
/// italique (`_…_`).
class MorceauWhatsApp {
  const MorceauWhatsApp(this.texte, {this.gras = false, this.italique = false});

  final String texte;
  final bool gras;
  final bool italique;
}

List<MorceauWhatsApp> morceauxWhatsApp(String texte) {
  final morceaux = <MorceauWhatsApp>[];
  final motif = RegExp(r'\*([^*\n]+)\*|_([^_\n]+)_');
  var position = 0;
  for (final m in motif.allMatches(texte)) {
    if (m.start > position) morceaux.add(MorceauWhatsApp(texte.substring(position, m.start)));
    if (m.group(1) != null) {
      morceaux.add(MorceauWhatsApp(m.group(1)!, gras: true));
    } else {
      morceaux.add(MorceauWhatsApp(m.group(2)!, italique: true));
    }
    position = m.end;
  }
  if (position < texte.length) morceaux.add(MorceauWhatsApp(texte.substring(position)));
  return morceaux;
}

/// Un identifiant d'entrée : `AAAA-MM-JJ_type_slug`.
String idEntree(String date, TypeNote type, String titre) {
  final slug = normaliserRecherche(titre)
      .replaceAll(RegExp(r"[^a-z0-9]+"), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final court = slug.length > 40 ? slug.substring(0, 40).replaceAll(RegExp(r'-+$'), '') : slug;
  return '${date}_${type.id}_${court.isEmpty ? 'note' : court}';
}
