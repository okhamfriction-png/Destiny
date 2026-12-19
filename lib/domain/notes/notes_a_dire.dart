/// Les notes « à dire » d'une séance : ce que le meneur a à dire à la troupe.
///
/// On les tape comme elles viennent (ou on les colle d'un message) ; elles se
/// mettent au propre toutes seules : une note par ligne, sans les puces tapées
/// à la main, et chacune reçoit son genre (son icône et sa couleur dans
/// l'appli) d'après ce qu'elle dit.
library;

/// Ce que dit une note.
enum GenreNote {
  /// « ! Ne pas lâcher le partenaire », « Attention aux entrées ».
  important,

  /// « Qui vient vendredi ? ».
  question,

  /// « Bravo pour samedi », « Merci Elena ».
  bravo,

  /// « Penser aux places », « Spectacle vendredi 20 h ».
  rappel,

  /// « Gabriel : plus de voix ».
  personne,

  /// Le reste.
  simple,
}

/// Une note lue : son genre, à qui elle s'adresse (« Gabriel »), son texte.
typedef NoteADire = ({GenreNote genre, String qui, String texte});

final _puce = RegExp(r'^\s*(?:[-*•·–—>✓✔☐☑]+|\d+\s*[.)]|\[[ xX]?\])\s*');

/// Une note sans la puce tapée à la main (« - », « • », « 1. », « [ ] »).
String sansPuce(String ligne) {
  var l = ligne.trim();
  while (true) {
    final m = _puce.firstMatch(l);
    if (m == null || m.end == 0) return l;
    l = l.substring(m.end).trim();
  }
}

/// Un texte tapé ou collé : une note par ligne, au propre, sans lignes vides.
List<String> lignesADire(String texte) => [
      for (final l in texte.split('\n'))
        if (sansPuce(l) case final x when x.isNotEmpty) x,
    ];

String _sansAccents(String s) {
  const de = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
  const en = 'aaaaaaceeeeiiiinooooouuuuyyoa';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : en[i]);
  }
  return b.toString();
}

bool _contient(String bas, List<String> mots) => mots.any((m) => RegExp('(^|[^a-z])$m').hasMatch(bas));

const _motsImportant = ['important', 'attention', 'surtout', 'urgent', 'imperatif', 'interdit', 'jamais', 'obligatoire'];
const _motsBravo = ['bravo', 'merci', 'felicit', 'super ', 'genial', 'top ', 'chapeau', 'magnifique', 'excellent'];
const _motsRappel = [
  'rappel', 'penser', 'pensez', 'oubliez', 'oublier', 'n\'oubli', 'spectacle', 'date', 'lundi', 'mardi', 'mercredi',
  'jeudi', 'vendredi', 'samedi', 'dimanche', 'demain', 'semaine', 'heure', 'rdv', 'rendez-vous', 'apporter', 'ramener',
];

/// « La salle : … », « Pour tous : … » ne s'adressent à personne.
const _pasDesPrenoms = {
  'la', 'le', 'les', 'l', 'un', 'une', 'des', 'du', 'de', 'on', 'nous', 'vous', 'je', 'j', 'il', 'elle', 'ils', 'elles',
  'tout', 'tous', 'toutes', 'ce', 'cet', 'cette', 'ces', 'pour', 'avec', 'apres', 'avant', 'ici', 'objectif', 'but',
  'consigne', 'retour', 'debrief', 'exercice', 'scene',
};

/// « Gabriel : … », « @Elena … » : à qui s'adresse la note.
final _qui = RegExp(r"^@?([A-ZÀ-Ý][\p{L}'’-]+(?: [A-ZÀ-Ý][\p{L}'’-]+)?)\s*:\s*(.+)$", unicode: true);
final _arobase = RegExp(r"^@([\p{L}'’-]+)[\s,:]+(.+)$", unicode: true);

/// Lit une note : son genre, à qui elle s'adresse, son texte au propre.
NoteADire lireNote(String ligne) {
  var texte = sansPuce(ligne);
  var important = false;
  if (texte.startsWith('!')) {
    important = true;
    texte = texte.replaceFirst(RegExp(r'^!+\s*'), '');
  }
  final bas = ' ${_sansAccents(texte)} ';
  // « Important : … », « Rappel : … » ne sont pas des prénoms.
  final m = _arobase.firstMatch(texte) ?? _qui.firstMatch(texte);
  final mot = m == null ? '' : _sansAccents(m.group(1)!);
  final premier = mot.split(RegExp(r"[ '’]")).first;
  final estUnMot = _pasDesPrenoms.contains(premier) ||
      _contient(' $mot ', [..._motsImportant, ..._motsBravo, ..._motsRappel, 'question', 'note', 'idee']);
  final qui = m != null && !estUnMot ? m.group(1)! : '';
  if (qui.isNotEmpty) texte = m!.group(2)!.trim();
  final genre = important || _contient(bas, _motsImportant)
      ? GenreNote.important
      : texte.endsWith('?')
          ? GenreNote.question
          : _contient(bas, _motsBravo)
              ? GenreNote.bravo
              : qui.isNotEmpty
                  ? GenreNote.personne
                  : _contient(bas, _motsRappel)
                      ? GenreNote.rappel
                      : GenreNote.simple;
  if (texte.isNotEmpty) texte = texte[0].toUpperCase() + texte.substring(1);
  return (genre: genre, qui: qui, texte: texte);
}
