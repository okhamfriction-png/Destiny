import 'dart:convert';

import '../application/exercices/exercices_perso_store.dart';
import '../application/notes/acces_admin.dart';
import '../application/notes/notes_controller.dart';
import '../domain/exercices/exercices_perso.dart';
import '../domain/notes/chiffrement_notes.dart';
import '../domain/notes/depot_notes.dart';
import '../domain/notes/notes.dart';
import '../infrastructure/datasources/cache_notes.dart';
import '../infrastructure/platform/coffre_secret.dart';

/// Un dépôt en mémoire, pour l'aperçu de Destiny Note (lib/main_apercu.dart) :
/// rien ne part sur GitHub.
class DepotApercu implements DepotNotes {
  final Map<String, FichierDistant> fichiers = {};
  var _n = 0;

  @override
  Future<FichierDistant?> lire(String chemin) async => fichiers[chemin];

  @override
  Future<String> ecrire(String chemin, String contenu, {String? sha, required String message}) async {
    final f = FichierDistant(contenu: contenu, sha: 'apercu${_n++}');
    fichiers[chemin] = f;
    return f.sha;
  }
}

/// Destiny Note ouvert sur des données d'essai, autour d'[aujourdhui] :
/// des séances passées (l'historique), la prochaine, d'autres à programmer.
Future<(AccesAdmin, NotesController)> notesDApercu({String? aujourdhui}) async {
  const motDePasse = 'apercu';
  final jour = aujourdhui ?? DateTime.now().toIso8601String().substring(0, 10);
  final depot = DepotApercu();
  final p = ChiffrementNotes.parametres(ChiffrementNotes.nouveauSel(), iterations: 1000);
  final cle = await ChiffrementNotes.deriverCle(motDePasse, p);
  depot.fichiers['crypto.json'] = FichierDistant(contenu: jsonEncode(p), sha: 'c');
  depot.fichiers['canari.enc'] = FichierDistant(contenu: await ChiffrementNotes.canari(cle), sha: 'k');
  Future<void> poser(String chemin, Map<String, Object?> json) async => depot.fichiers[chemin] =
      FichierDistant(contenu: await ChiffrementNotes.chiffrer(cle, jsonEncode(json)), sha: 's_$chemin');

  // Les jours, comptés depuis aujourd'hui, posés sur les dimanches et vendredis.
  String prochain(int jourSemaine, int semaines) {
    var d = jour;
    while (_jourSemaine(d) != jourSemaine) {
      d = decalerJour(d, 1);
    }
    return decalerJour(d, 7 * semaines);
  }

  final dimanche = prochain(DateTime.sunday, 0);
  final vendredi = prochain(DateTime.friday, 0);
  final seances = <ProchaineSeance>[
    ProchaineSeance(
      date: decalerJour(dimanche, -28),
      lieu: 'Salle Vilar',
      heure: '14 h – 17 h',
      objectif: 'Les lieux et la spontanéité.',
      echauffements: const ['Le huit compté · 2 min', 'La machine collective · 5 min'],
      deroule: const ['Duo · 2 min', 'Trio · 8 min', 'La bascule de statut · 15 min'],
    ),
    ProchaineSeance(
      date: decalerJour(dimanche, -21),
      lieu: 'Salle Vilar',
      heure: '14 h – 17 h',
      objectif: 'Le statut, haut et bas.',
      deroule: const ['La bascule de statut · 15 min', 'Duo · 2 min'],
    ),
    ProchaineSeance(
      date: decalerJour(vendredi, -14),
      type: TypeNote.spectacle,
      lieu: 'Le Petit Théâtre',
      heure: '20 h 30',
      distribution: 'Marouene, Gabriel, Elena, Inès',
    ),
    ProchaineSeance(
      date: decalerJour(dimanche, -14),
      lieu: 'Salle Claudel',
      heure: '14 h – 17 h',
      echauffements: const ['Le tac au tac · 5 min'],
      deroule: const ['CROW en deux répliques · 6 min', 'Les niveaux de danger · 20 min', 'Le crescendo · 4 min'],
    ),
    ProchaineSeance(
      date: decalerJour(dimanche, -7),
      lieu: 'Salle Vilar',
      heure: '14 h – 17 h',
      objectif: 'Faire monter le danger.',
      deroule: const ['La journée normale, avec une envie · 15 min', 'Le prix à payer à quatre · 20 min'],
    ),
    // La prochaine : programmée.
    ProchaineSeance(
      date: vendredi == jour ? jour : dimanche,
      type: vendredi == jour ? TypeNote.spectacle : TypeNote.repetition,
      lieu: vendredi == jour ? 'Le Petit Théâtre' : 'Salle Vilar',
      heure: vendredi == jour ? '20 h 30' : '14 h – 17 h',
      distribution: vendredi == jour ? 'Marouene, Gabriel, Elena, Inès' : '',
      ouverture: vendredi == jour ? '' : 'Vos retours sur le dernier spectacle 🙏',
      objectif: vendredi == jour ? 'Un début fun, des musiques par lieu.' : 'Les relations : des liens forts, tout de suite.',
      organisation: const ['On passe à quatre', 'Tout le monde peut jouer des figurants'],
      echauffements: const ['Le huit compté · 2 min', 'La machine collective · 5 min'],
      deroule: const ['Duo · 2 min', 'Trio · 8 min', 'La bascule de statut · 15 min', 'Le crescendo · 4 min'],
      aPreparer: const ['Une tenue noire', 'Vos retours écrits'],
      aDire: const [
        'Bravo pour vendredi, la salle était pleine',
        '! Ne jamais lâcher son partenaire',
        'Gabriel : plus de voix sur les entrées',
        'Penser aux places pour le spectacle du 9',
        'Qui peut venir plus tôt dimanche ?',
        'On garde 10 minutes pour le débrief',
      ],
    ),
    if (vendredi == jour)
      ProchaineSeance(
        date: dimanche,
        lieu: 'Salle Vilar',
        heure: '14 h – 17 h',
        objectif: 'Les relations : des liens forts, tout de suite.',
        echauffements: const ['Le huit compté · 2 min'],
        deroule: const ['Duo · 2 min', 'Trio · 8 min', 'Le prix à payer à quatre · 20 min'],
      ),
    ProchaineSeance(date: decalerJour(dimanche, 7), lieu: 'Salle Vilar', heure: '14 h – 17 h'),
    ProchaineSeance(
      date: decalerJour(vendredi, 21),
      type: TypeNote.spectacle,
      lieu: 'Le Petit Théâtre',
      heure: '20 h 30',
    ),
  ];
  var agenda = const AgendaNotes();
  for (final s in seances) {
    agenda = agenda.avec(s, jour: jour);
  }
  await poser(FichiersNotes.agenda, agenda.versJson());

  final entrees = <EntreeNote>[
    _entree(decalerJour(dimanche, -7), TypeNote.repetition, 'Notes de répète', 'Le danger monte mieux à trois. Garder les figurants.'),
    _entree(decalerJour(vendredi, -14), TypeNote.spectacle, '« Météorite »', 'Une météorite aux urgences : la salle a ri du début à la fin.'),
    _entree(decalerJour(dimanche, -14), TypeNote.repetition, 'Bilan court', 'Le long form tient 40 minutes sans s\'essouffler.'),
    _entree(decalerJour(dimanche, -16), TypeNote.decision, 'On passe à quatre', 'Quatre comédiens sur scène, des figurants par lieu.'),
    _entree(decalerJour(dimanche, -30), TypeNote.idee, 'Des lieux calmes au départ', 'Commencer par un lieu tranquille, puis faire monter.'),
  ];
  for (final e in entrees) {
    await poser(e.fichier, e.versJson());
  }
  await poser(FichiersNotes.index, {
    'entrees': [for (final e in entrees) e.resumeIndex.versJson()],
    'mis_a_jour_le': jour,
  });
  await poser(FichiersNotes.regles, const TexteNote(
    contenuMd: '- On arrive à l\'heure.\n- On dit oui, puis on construit.\n- Pas de téléphone sur scène.',
  ).versJson());
  await poser(FichiersNotes.journal, JournalDecisions(decisions: [
    Decision(date: decalerJour(dimanche, -16), titre: 'On passe à quatre', texte: 'Quatre comédiens, des figurants par lieu.'),
  ]).versJson());

  // Les exercices de la troupe : un ajouté, un modifié.
  final donnees = DepotApercu();
  donnees.fichiers[kFichierExercicesPerso] = FichierDistant(
    sha: 'd0',
    contenu: jsonEncode({
      'exercices': [
        {
          'id': 'la_statue_qui_parle',
          'nom': 'La statue qui parle',
          'consigne': "Une statue s'anime et raconte sa vie.",
          'duree': 240,
          'minuteur': {'duree_s': 240, 'tours': 1, 'pause_s': 0},
          'categorie': 'Échauffement',
          'place': 'echauffer/spontaneite',
          'travaille': ['spontaneite', 'personnage'],
          'explication': {
            'but': 'Partir de rien et trouver un personnage en dix secondes.',
            'joueurs': 'Un à la fois, devant le groupe',
            'etapes': ['Un joueur se fige.', 'Au clap, il parle.'],
          },
        },
        {
          'id': 'sept_huit',
          'explication': {'astuce': 'Plus fort à chaque tour.'},
        },
      ],
      'retires': <String>[],
    }),
  );
  ExercicesPersoStore.instance =
      ExercicesPersoStore(lecteur: () async => donnees.fichiers[kFichierExercicesPerso]?.contenu ?? '');
  await ExercicesPersoStore.instance.charger();

  final acces = AccesAdmin(
    coffre: CoffreMemoire(),
    fabriqueDepot: (_) => depot,
    fabriqueDonnees: (_) => donnees,
    deriver: (m, p) async => ChiffrementNotes.octetsDeLaCle(await ChiffrementNotes.deriverCle(m, p)),
  );
  await acces.deverrouiller(token: 'apercu', motDePasse: motDePasse);
  return (acces, NotesController(acces: acces, cache: CacheMemoire(), aujourdhui: () => jour));
}

int _jourSemaine(String iso) => DateTime.parse(iso).weekday;

EntreeNote _entree(String date, TypeNote type, String titre, String resume) => EntreeNote(
      id: idEntree(date, type, titre),
      date: date,
      type: type,
      titre: titre,
      resume: resume,
      contenuMd: resume,
      creeLe: date,
      misAJourLe: date,
    );
