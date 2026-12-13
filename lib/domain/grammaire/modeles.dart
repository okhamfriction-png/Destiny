/// Modèle typé de la grammaire de Destiny.
///
/// Tous les textes viennent de `assets/data/destiny_grammaire.json` : aucun
/// texte de grammaire n'est écrit dans le code. Ces classes ne font que
/// porter les données, sans logique d'affichage.
library;

import '../minuteur/reglage_minuteur.dart';

export '../minuteur/reglage_minuteur.dart';

/// Les trois niveaux du danger, un par DESTINY. L'acte 1 se joue sans
/// danger ; le DESTINY n°1 l'amène au niveau 1 (acte 2), le n°2 au niveau 2
/// (acte 3), le n°3 au niveau 3 (acte 4).
///
/// Leurs libellés sont écrits ici, et seulement ici : pour les renommer,
/// c'est cette liste qu'on change.
enum PalierId {
  /// DESTINY n°1 : le danger arrive, on ne peut plus sortir.
  enferme('Il enferme'),

  /// DESTINY n°2 : le danger entre dans le lieu.
  envahit('Il envahit'),

  /// DESTINY n°3 : l'appli annonce le nombre de survivants.
  tue('Il tue');

  const PalierId(this.nom);

  /// Le libellé affiché (jamais dit à voix haute).
  final String nom;

  /// Numéro du niveau, de 1 à 3 : c'est aussi le numéro du DESTINY qui
  /// l'amène.
  int get numero => index + 1;

  /// L'acte qu'il ouvre (2 à 4).
  int get acte => numero + 1;

  /// Le niveau à partir de son numéro (1 à 3).
  static PalierId deNumero(int n) => PalierId.values[(n - 1).clamp(0, PalierId.values.length - 1)];

  /// Le niveau du danger pendant l'acte [acte] (1 à 4) : aucun à l'acte 1.
  static PalierId? pourActe(int acte) => acte < 2 ? null : deNumero(acte - 1);

  /// Le niveau à partir de son identifiant texte (`enferme`…). L'ancien
  /// identifiant du niveau 2, `manifeste` (2.8.0), est encore lu.
  static PalierId? depuisTexte(String? id) {
    if (id == 'manifeste') return envahit;
    for (final p in PalierId.values) {
      if (p.name == id) return p;
    }
    return null;
  }

  /// La valeur de ce niveau dans une table de données (clé `enferme`,
  /// `envahit` ou `tue` ; l'ancienne clé `manifeste` est encore lue).
  Object? dans(Map<dynamic, dynamic> table) => table[name] ?? (this == envahit ? table['manifeste'] : null);
}

/// Le nombre d'actes d'un spectacle (trois DESTINY entre eux).
const int kNombreActes = 4;

/// Remplace, dans un texte des fichiers de données, `{niveau_1}` à
/// `{niveau_3}` par les libellés de [PalierId] (« Il enferme »…), et
/// `{niveau_1_bas}` à `{niveau_3_bas}` par les mêmes en minuscule (« il
/// enferme »). Les fichiers n'écrivent ainsi jamais ces libellés en dur.
String avecNiveaux(String texte) {
  if (!texte.contains('{niveau_')) return texte;
  var s = texte;
  for (final p in PalierId.values) {
    s = s
        .replaceAll('{niveau_${p.numero}}', p.nom)
        .replaceAll('{niveau_${p.numero}_bas}', p.nom.substring(0, 1).toLowerCase() + p.nom.substring(1));
  }
  return s;
}

/// Les trois familles d'archétypes.
enum FamilleId {
  tient,
  interprete,
  fissure;

  static FamilleId? depuisTexte(String? id) {
    for (final f in FamilleId.values) {
      if (f.name == id) return f;
    }
    return null;
  }
}

/// Statut de départ d'un animal.
enum Statut {
  haut,
  neutre,
  bas;

  static Statut depuisTexte(String? s) {
    for (final v in Statut.values) {
      if (v.name == s) return v;
    }
    return Statut.neutre;
  }
}

/// Une famille : tient le groupe, interprète le danger, fissure le groupe.
class Famille {
  const Famille({
    required this.id,
    required this.nom,
    required this.couleur,
    required this.couleurClaire,
    required this.idee,
    required this.pourquoi,
  });

  final FamilleId id;
  final String nom;

  /// Couleur au format `#RRGGBB`.
  final String couleur;
  final String couleurClaire;
  final String idee;
  final String pourquoi;
}

/// Un archétype : la conviction du personnage sur le danger.
class Archetype {
  const Archetype({
    required this.id,
    required this.nom,
    required this.famille,
    required this.ceQuIlFait,
    required this.montee,
    required this.animalIds,
  });

  /// Identifiant venu du fichier (`leader`, `tyran`…).
  final String id;
  final String nom;
  final FamilleId famille;
  final String ceQuIlFait;

  /// Ce que fait l'archétype à chaque niveau du danger.
  final Map<PalierId, String> montee;

  /// Les trois animaux de l'archétype.
  final List<String> animalIds;

  String monteeA(PalierId p) => montee[p] ?? '';
}

/// Un animal : le vêtement et la posture d'un archétype.
class Animal {
  const Animal({
    required this.id,
    required this.nom,
    required this.archetypeId,
    required this.statutDepart,
    required this.port,
    required this.posture,
    required this.replique,
    required this.sourceReplique,
    this.repliqueKids = '',
    this.sourceRepliqueKids = '',
    this.repliqueAdulteSeulement = false,
    this.exempleVouloir = '',
    this.exempleVouloirKids = '',
    this.temperament = '',
    this.niveauxCorps = const {},
    this.ancienMoteur = '',
    this.ancienneIntention = '',
  });

  final String id;
  final String nom;
  final String archetypeId;
  final Statut statutDepart;
  final String port;
  final String posture;

  /// La réplique propre à cet animal.
  final String replique;

  /// L'œuvre d'où vient la réplique. À n'afficher que dans la fiche détaillée.
  final String sourceReplique;

  /// La réplique pour jouer avec des enfants, et son œuvre.
  final String repliqueKids;
  final String sourceRepliqueKids;

  /// Vrai si la réplique ordinaire est réservée aux adultes.
  final bool repliqueAdulteSeulement;

  /// La réplique à afficher : la version kids en mode kids.
  String repliquePour({bool kids = false}) => kids && repliqueKids.isNotEmpty ? repliqueKids : replique;

  String sourcePour({bool kids = false}) => kids && sourceRepliqueKids.isNotEmpty ? sourceRepliqueKids : sourceReplique;

  /// Un exemple de vouloir dans la manière de cet animal (« Je veux que mon
  /// frère signe ce soir… ») : un exemple à adapter, jamais une consigne.
  final String exempleVouloir;

  /// L'exemple de vouloir pour jouer avec des enfants.
  final String exempleVouloirKids;

  /// L'exemple à afficher : en mode kids, seulement l'exemple kids (vide s'il
  /// manque : jamais l'exemple adulte devant des enfants).
  String exempleVouloirPour({bool kids = false}) => kids ? exempleVouloirKids : exempleVouloir;

  /// Tempérament (venu des données des animaux de l'appli).
  final String temperament;

  /// Comment le corps de l'animal joue chaque niveau du danger.
  final Map<PalierId, String> niveauxCorps;

  /// Ancien moteur de l'animal. Obsolète : conservé, jamais affiché.
  @Deprecated('Grammaire 1.x : remplacé par l\'archétype et le vouloir.')
  final String ancienMoteur;

  /// Ancienne intention de l'animal. Obsolète : conservée, jamais affichée.
  @Deprecated('Grammaire 1.x : remplacée par l\'archétype et le vouloir.')
  final String ancienneIntention;

  String corpsA(PalierId p) => niveauxCorps[p] ?? '';

  /// Chemin de l'image de l'animal dans l'appli.
  String get image => 'assets/images/archetypes/$id.jpg';

  /// Le même animal, avec d'autres exemples de vouloir (null : inchangé).
  Animal avecExemples({String? adulte, String? kids}) => Animal(
        id: id,
        nom: nom,
        archetypeId: archetypeId,
        statutDepart: statutDepart,
        port: port,
        posture: posture,
        replique: replique,
        sourceReplique: sourceReplique,
        repliqueKids: repliqueKids,
        sourceRepliqueKids: sourceRepliqueKids,
        repliqueAdulteSeulement: repliqueAdulteSeulement,
        exempleVouloir: adulte ?? exempleVouloir,
        exempleVouloirKids: kids ?? exempleVouloirKids,
        temperament: temperament,
        niveauxCorps: niveauxCorps,
        // ignore: deprecated_member_use_from_same_package
        ancienMoteur: ancienMoteur,
        // ignore: deprecated_member_use_from_same_package
        ancienneIntention: ancienneIntention,
      );
}

/// Un niveau du danger (commun à tous les dangers). Son libellé vient de
/// [PalierId.nom].
class Palier {
  const Palier({
    required this.id,
    required this.ambiance,
    required this.etatArchetype,
  });

  final PalierId id;
  final String ambiance;

  String get nom => id.nom;
  int get acte => id.acte;

  /// Ce que fait l'archétype à ce palier (« dort », « il éclate »…).
  final String etatArchetype;

  int get numero => id.numero;
}

/// Un acte du spectacle.
class Acte {
  const Acte({
    required this.numero,
    required this.palier,
    required this.ambiance,
    required this.consignes,
  });

  final int numero;

  /// Le niveau du danger pendant cet acte (null à l'acte 1 : pas de danger).
  final PalierId? palier;
  final String ambiance;
  final List<String> consignes;
}

/// Une règle d'or.
class RegleDOr {
  const RegleDOr({required this.titre, required this.texte, this.id = ''});

  /// L'identifiant stable de la règle (« danger_regie »), pour la retrouver
  /// sans dépendre de son rang.
  final String id;
  final String titre;
  final String texte;
}

/// Le rituel Destiny, entre deux actes.
class RituelDestiny {
  const RituelDestiny({
    required this.quand,
    required this.quiDeclenche,
    required this.sequence,
    required this.reprise,
    required this.premierFige,
    this.suite = const [],
    this.pendantDestiny = '',
    this.questionsIntro = '',
    this.questions = const {},
    this.musiqueMax = '',
    this.musiqueDescend = '',
    this.acte1 = '',
  });

  final String quand;
  final String quiDeclenche;
  final List<String> sequence;
  final String reprise;
  final String premierFige;

  /// Ce que la régie son enchaîne : la musique du nouvel acte qui monte, son
  /// maximum, puis la musique qui redescend.
  final List<String> suite;

  /// Pendant le son Destiny : le ralenti, le glissement vers l'archétype.
  final String pendantDestiny;

  /// « Chacun se pose une question en silence : »
  final String questionsIntro;

  /// La question de chacun avant l'acte (2 à 4).
  final Map<int, String> questions;

  /// Quand la musique est au maximum : le jeu muet.
  final String musiqueMax;

  /// Quand la musique redescend : on parle.
  final String musiqueDescend;

  /// À l'acte 1 : poser l'enjeu, sans tension.
  final String acte1;
}

/// Combien de duels complets, et d'archétypes seuls, pour un nombre de
/// joueurs.
class CompositionDistribution {
  const CompositionDistribution({required this.joueurs, required this.duels, required this.seuls});

  final int joueurs;

  /// Les duels complets : un archétype et son adversaire.
  final int duels;

  /// Les archétypes seuls, sans leur adversaire (0 ou 1).
  final int seuls;
}

/// Un exemple de distribution : deux duels à 4, un archétype de plus à 5,
/// son adversaire à 6.
class ExempleDistribution {
  const ExempleDistribution({
    required this.aQuatre,
    required this.plusACinq,
    required this.plusASix,
  });

  /// Les deux duels, à la suite (« alarmiste, dénégateur, leader, tyran »).
  final List<String> aQuatre;
  final String plusACinq;
  final String plusASix;

  /// Les archétypes de l'exemple pour [joueurs]. À 3 : un des deux duels
  /// et un archétype seul (celui de 5, de 6, puis ceux de l'autre duel),
  /// le premier trio que [accepte] retient (les trois couleurs).
  List<String> pour(int joueurs, {bool Function(List<String>)? accepte}) {
    // À deux : le premier duel de l'exemple.
    if (joueurs <= 2) return aQuatre.take(2).toList();
    if (joueurs <= 3) {
      final duels = [aQuatre.take(2).toList(), aQuatre.skip(2).take(2).toList()];
      for (final (i, duel) in duels.indexed) {
        for (final seul in [plusACinq, plusASix, ...duels[1 - i]]) {
          final trio = [...duel, seul];
          if (accepte == null || accepte(trio)) return trio;
        }
      }
      return [...duels.first, plusACinq];
    }
    return [
      ...aQuatre,
      if (joueurs >= 5) plusACinq,
      if (joueurs >= 6) plusASix,
    ];
  }
}

/// Deux archétypes qui s'opposent dans leur réflexe : mis ensemble en scène,
/// ils font naître le conflit tout seuls.
class Duel {
  const Duel({
    required this.premier,
    required this.second,
    required this.sur,
    required this.enjeu,
    this.reflexes = const {},
  });

  final String premier;
  final String second;

  /// Sur quoi ils s'opposent (« qui commande »).
  final String sur;

  /// Les deux réflexes (« sauver le groupe, ou se faire obéir »).
  final String enjeu;

  /// Le réflexe de chacun, vu de lui (« veut sauver le groupe »).
  final Map<String, String> reflexes;

  List<String> get archetypes => [premier, second];

  /// Le réflexe d'un des deux archétypes.
  String reflexe(String id) => reflexes[id] ?? '';

  bool contient(String id) => id == premier || id == second;

  /// L'autre archétype du duel.
  String adversaire(String id) => id == premier ? second : premier;

  /// Les deux archétypes sont dans la distribution.
  bool completDans(Iterable<String> ids) => ids.contains(premier) && ids.contains(second);
}

/// Les règles de distribution.
class RegleDistribution {
  const RegleDistribution({
    required this.regle,
    required this.compositions,
    required this.exemples,
    required this.aSix,
    this.duels = const [],
  });

  final String regle;
  final List<CompositionDistribution> compositions;
  final List<ExempleDistribution> exemples;
  final String aSix;

  /// Les quatre duels : chaque archétype a son adversaire.
  final List<Duel> duels;

  /// Le duel de l'archétype, s'il en a un.
  Duel? duelDe(String archetypeId) {
    for (final d in duels) {
      if (d.contient(archetypeId)) return d;
    }
    return null;
  }

  /// Les duels complets d'une distribution, dans l'ordre du fichier.
  List<Duel> duelsComplets(Iterable<String> ids) => [
        for (final d in duels)
          if (d.completDans(ids)) d,
      ];

  CompositionDistribution? pour(int joueurs) {
    for (final c in compositions) {
      if (c.joueurs == joueurs) return c;
    }
    return null;
  }
}

/// Une des trois cartes vouloir / besoin / prix à payer.
class CartePersonnage {
  const CartePersonnage({
    required this.titre,
    required this.sousTitre,
    required this.texte,
    required this.exemple,
  });

  final String titre;
  final String sousTitre;
  final String texte;
  final String exemple;
}

/// Un moment du tableau acte par acte (Dire, Fixer, Bloquer, Nommer, Choisir).
class GesteActe {
  const GesteActe({
    required this.moment,
    required this.verbe,
    required this.consigne,
  });

  final String moment;
  final String verbe;
  final String consigne;
}

/// Un exemple des « six directions ».
class Direction {
  const Direction({
    required this.archetypeId,
    required this.personnage,
    required this.besoin,
    required this.acte1Veut,
    required this.acte1Blessure,
    required this.acte2,
    required this.acte3,
    required this.acte4,
  });

  final String archetypeId;
  final String personnage;
  final String besoin;
  final String acte1Veut;
  final String acte1Blessure;
  final String acte2;
  final String acte3;
  final String acte4;
}

/// L'échauffement d'archétype.
class Echauffement {
  const Echauffement({
    required this.quand,
    required this.questions,
    required this.limite,
  });

  final String quand;
  final List<String> questions;
  final String limite;
}

/// La partie « personnage » de la grammaire : les six couches et leur
/// pédagogie.
class PedagogiePersonnage {
  const PedagogiePersonnage({
    required this.couches,
    required this.phraseCle,
    required this.piege,
    required this.chaine,
    required this.detecterPasJouer,
    required this.troisCartes,
    required this.acteParActe,
    required this.sixDirections,
    required this.echauffement,
    this.vouloirTests = const [],
    this.vouloirMethode = '',
    this.planterPourPayer = '',
    this.vouloirAvoue = '',
  });

  /// Les trois tests d'un bon vouloir.
  final List<String> vouloirTests;

  /// Comment trouver son vouloir (du grand objectif à ce qu'on veut de
  /// l'autre, maintenant).
  final String vouloirMethode;

  /// Planter pour payer : ce qui est posé à l'acte 1 revient à l'acte 4.
  final String planterPourPayer;

  /// La nuance du vouloir avoué : le vouloir contre le masque.
  final String vouloirAvoue;

  final List<String> couches;
  final String phraseCle;
  final String piege;
  final List<String> chaine;
  final String detecterPasJouer;
  final List<CartePersonnage> troisCartes;
  final List<GesteActe> acteParActe;
  final List<Direction> sixDirections;
  final Echauffement echauffement;
}

/// Un danger tel que décrit dans la grammaire.
class DangerGrammaire {
  const DangerGrammaire({
    required this.id,
    required this.nom,
    required this.paliers,
    this.kids = false,
    this.tueKids = '',
  });

  final String id;
  final String nom;
  final Map<PalierId, String> paliers;

  /// Jouable avec des enfants.
  final bool kids;

  /// Le niveau « Il tue » en mode kids : personne ne meurt.
  final String tueKids;

  /// Les trois textes, dans l'ordre des niveaux.
  List<String> get textes => [for (final p in PalierId.values) paliers[p] ?? ''];

  /// Les trois textes, avec le niveau « Il tue » kids en mode kids.
  List<String> textesPour({bool kids = false}) => [
        for (final p in PalierId.values)
          kids && p == PalierId.tue && tueKids.isNotEmpty ? tueKids : paliers[p] ?? '',
      ];
}

/// Un lieu tel que décrit dans la grammaire.
class LieuGrammaire {
  const LieuGrammaire({
    required this.id,
    required this.nom,
    required this.espaces,
    required this.roles,
    this.kids = false,
    this.figurants = const [],
  });

  final String id;
  final String nom;
  final List<String> espaces;
  final List<String> roles;

  /// Jouable avec des enfants.
  final bool kids;

  /// Trois figurants prêts à jouer : un aide, un témoin (ou assimilé), une
  /// victime (ou assimilée).
  final List<FigurantPret> figurants;
}

/// Mode d'un personnage non joueur.
enum ModePnj {
  /// Neutre, ou du côté des protagonistes.
  figurant,

  /// Au service du méchant.
  sbire;

  static ModePnj depuisTexte(String? s) => s == 'sbire' ? ModePnj.sbire : ModePnj.figurant;
}

/// Un figurant prêt à jouer, attaché à un lieu.
class FigurantPret {
  const FigurantPret({
    required this.id,
    required this.nom,
    required this.type,
    required this.archetypeId,
    required this.animalId,
    required this.veut,
    required this.vientDe,
    required this.sait,
    this.mode = ModePnj.figurant,
  });

  /// Identifiant stable : `<lieu>.<rang>` (ex. `aquarium.0`).
  final String id;
  final String nom;

  /// Type de figurant (`temoin`, `aide`…).
  final String type;
  final String archetypeId;
  final String animalId;
  final String veut;
  final String vientDe;

  /// Ce qu'il sait ou apporte.
  final String sait;
  final ModePnj mode;
}

/// Un type de figurant (inspiré des « bystanders » de Monster of the Week).
class TypeFigurant {
  const TypeFigurant({
    required this.id,
    required this.nom,
    required this.ceQuIlEst,
    required this.veut,
    required this.commentLeJouer,
    required this.sertA,
  });

  final String id;
  final String nom;
  final String ceQuIlEst;
  final String veut;
  final String commentLeJouer;
  final String sertA;
}

/// Les règles des figurants : les deux modes, les huit types, les règles.
class ReglesFigurants {
  const ReglesFigurants({
    required this.modes,
    this.spectacle = '',
    required this.types,
    required this.regles,
    required this.parLieu,
    required this.inspiration,
  });

  /// Texte de chaque mode.
  final Map<ModePnj, String> modes;

  /// Le figurant du spectacle (un personnage du décor, sans lien), à côté
  /// des deux modes du jeu de rôle.
  final String spectacle;
  final List<TypeFigurant> types;
  final List<RegleDOr> regles;
  final String parLieu;
  final String inspiration;

  TypeFigurant? type(String id) {
    for (final t in types) {
      if (t.id == id) return t;
    }
    return null;
  }
}

/// Un sbire d'un grand méchant : jouable, avec un archétype et un animal des
/// comédiens.
class Sbire {
  const Sbire({
    required this.id,
    required this.nom,
    required this.archetypeId,
    required this.animalId,
    required this.veut,
    required this.vientDe,
    required this.fait,
    this.kids = false,
  });

  final String id;
  final String nom;
  final String archetypeId;
  final String animalId;
  final String veut;
  final String vientDe;

  /// Ce qu'il fait pour son maître.
  final String fait;
  final bool kids;

  ModePnj get mode => ModePnj.sbire;
}

/// Un grand méchant de saison.
class Mechant {
  const Mechant({
    required this.id,
    required this.nom,
    required this.archetypeId,
    required this.animal,
    required this.inspiration,
    required this.posture,
    required this.histoire,
    required this.veut,
    required this.besoin,
    required this.faille,
    required this.cible,
    required this.offreAuTraitre,
    required this.sbires,
    this.kids = false,
    this.versionKids = '',
    this.failleKids = '',
  });

  final String id;
  final String nom;

  /// Même archétype que le protagoniste qu'il vise (son reflet).
  final String archetypeId;

  /// Son animal à lui, hors des 24 des comédiens.
  final String animal;
  final String inspiration;
  final String posture;
  final String histoire;
  final String veut;
  final String besoin;
  final String faille;
  final String cible;
  final String offreAuTraitre;
  final List<Sbire> sbires;
  final bool kids;
  final String versionKids;
  final String failleKids;

  /// L'histoire à montrer : la version kids en mode kids.
  String histoirePour({bool kids = false}) => kids && versionKids.isNotEmpty ? versionKids : histoire;

  String faillePour({bool kids = false}) => kids && failleKids.isNotEmpty ? failleKids : faille;
}

/// Le registre de la série : la mémoire de ce qui a été joué.
class RegistreSerie {
  const RegistreSerie({
    required this.principe,
    required this.categories,
    required this.suggestion,
  });

  final String principe;
  final List<String> categories;
  final String suggestion;
}

/// Épisode, saison, série.
class ReglesSerie {
  const ReglesSerie({
    required this.episode,
    required this.saison,
    required this.serie,
    required this.reglesDuMechant,
    required this.registre,
  });

  final String episode;
  final String saison;
  final String serie;
  final List<String> reglesDuMechant;
  final RegistreSerie registre;
}

/// Le mode kids.
class ModeKids {
  const ModeKids({
    required this.sigleTexte,
    required this.sigleFond,
    required this.sigleTexteCouleur,
    required this.principe,
    required this.regles,
    required this.pouvoirsExemples,
    required this.pouvoirRegle,
    required this.ilTue,
    required this.dureeEpisodeMinutes,
    required this.mechantIds,
    required this.dangerIds,
    required this.lieuxAdultesSeulement,
  });

  final String sigleTexte;
  final String sigleFond;
  final String sigleTexteCouleur;
  final String principe;
  final List<RegleDOr> regles;
  final List<String> pouvoirsExemples;
  final String pouvoirRegle;
  final String ilTue;

  /// Durée d'un épisode kids : de [0] à [1] minutes.
  final List<int> dureeEpisodeMinutes;
  final List<String> mechantIds;
  final List<String> dangerIds;
  final List<String> lieuxAdultesSeulement;
}

/// Catégorie d'œuvre de référence.
enum CategorieOeuvre {
  serieRoman,
  theatre,
  cinema;

  static CategorieOeuvre depuisTexte(String? s) => switch (s) {
        'theatre' => CategorieOeuvre.theatre,
        'cinema' => CategorieOeuvre.cinema,
        _ => CategorieOeuvre.serieRoman,
      };
}

/// Un personnage d'une œuvre de référence.
class PersonnageOeuvre {
  const PersonnageOeuvre({
    required this.archetypeId,
    required this.animalNom,
    required this.nom,
    required this.veut,
    required this.besoin,
    required this.faceAuDanger,
    required this.choix,
  });

  final String archetypeId;
  final String animalNom;
  final String nom;
  final String veut;
  final String besoin;
  final String faceAuDanger;
  final String choix;
}

/// Une œuvre de référence.
class Oeuvre {
  const Oeuvre({
    required this.categorie,
    required this.titre,
    required this.fiche,
    required this.pitch,
    required this.lieu,
    required this.groupe,
    required this.danger,
    required this.paliers,
    required this.personnages,
    required this.lecon,
  });

  final CategorieOeuvre categorie;
  final String titre;
  final String fiche;
  final String pitch;
  final String lieu;
  final String groupe;
  final String danger;
  final List<String> paliers;
  final List<PersonnageOeuvre> personnages;
  final String lecon;
}

/// Une scène de référence (les scènes de Tarantino).
class SceneReference {
  const SceneReference({
    required this.titre,
    required this.film,
    required this.lieu,
    required this.danger,
    required this.paliers,
    required this.lecon,
  });

  final String titre;
  final String film;
  final String lieu;
  final String danger;
  final List<String> paliers;
  final String lecon;
}

/// Un thème d'exercices venu de la grammaire (CROW, Lieu, Destiny).
class ThemeExercice {
  const ThemeExercice({
    required this.id,
    required this.nom,
    required this.sousTitre,
    required this.principe,
    required this.explication,
    this.questions = const [],
    this.acte = 0,
  });

  final String id;
  final String nom;
  final String sousTitre;
  final String principe;
  final String explication;

  /// L'acte que travaille le thème (1 : l'acte 1, où l'on tire des émotions
  /// légères), 0 sinon.
  final int acte;

  /// Les questions affichées en haut de chaque exercice du thème (les trois
  /// questions de l'enjeu).
  final List<String> questions;
}

/// Une règle de jeu : son titre, en une phrase, et ce qu'elle veut dire.
class RegleDeJeu {
  const RegleDeJeu({required this.titre, required this.texte});

  final String titre;
  final String texte;
}

/// Des règles tirées d'une répétition (« Règles du 13 décembre »), affichées
/// en haut des exercices de certains thèmes et dans l'aide d'une séance.
class ReglesDeJeu {
  const ReglesDeJeu({required this.id, required this.titre, required this.themes, required this.regles});

  final String id;
  final String titre;

  /// Les thèmes d'exercices en haut desquels elles s'affichent.
  final List<String> themes;
  final List<RegleDeJeu> regles;
}

/// Le métronome visuel d'un exercice : le tempo de départ et ses bornes, en
/// battements par minute.
class ReglageMetronome {
  const ReglageMetronome({this.bpm = 60, this.min = 40, this.max = 120});

  final int bpm;
  final int min;
  final int max;

  static ReglageMetronome? depuisJson(Object? j) {
    if (j is! Map) return null;
    final min = ((j['min'] as num?)?.toInt() ?? 40).clamp(10, 300);
    final max = ((j['max'] as num?)?.toInt() ?? 120).clamp(min, 300);
    return ReglageMetronome(bpm: ((j['bpm'] as num?)?.toInt() ?? 60).clamp(min, max), min: min, max: max);
  }
}

/// D'où vient le lieu d'un exercice : tiré par l'appli, choisi (par le
/// public), ou pas de lieu.
enum ModeLieu {
  tire,
  choisi,
  aucun;

  static ModeLieu depuisTexte(String? s) => switch (s) {
        'tire' => ModeLieu.tire,
        'choisi' => ModeLieu.choisi,
        _ => ModeLieu.aucun,
      };
}

/// Comment un exercice donne les archétypes : montrés à chacun en secret
/// (on passe le téléphone), annoncés sur la carte du joueur, ou aucun.
enum ModeArchetypes {
  secret,
  annonce,
  aucun;

  static ModeArchetypes depuisTexte(String? s) => switch (s) {
        'secret' => ModeArchetypes.secret,
        'annonce' => ModeArchetypes.annonce,
        _ => ModeArchetypes.aucun,
      };
}

/// L'outil du coach sur l'écran du minuteur : ce que ses appels déclenchent.
enum OutilCoach {
  aucun(''),

  /// Une réaction au stress imposée à chaque joueur.
  reactions('reactions'),

  /// La barre des niveaux, de 1 à 7.
  niveaux('niveaux'),

  /// « Entendre — Comprendre — Décider », en gros.
  troisTemps('trois_temps'),

  /// Les boutons « Ralenti » et « Normal ».
  ralenti('ralenti'),

  /// L'ordre des statuts, avant et après le danger.
  statut('statut');

  const OutilCoach(this.cle);

  final String cle;

  static OutilCoach depuisTexte(String? s) {
    for (final o in values) {
      if (o.cle == s) return o;
    }
    return aucun;
  }
}

/// Un exercice venu de la grammaire.
class ExerciceGrammaire {
  const ExerciceGrammaire({
    required this.id,
    required this.titre,
    required this.source,
    required this.duree,
    required this.joueurs,
    required this.notion,
    required this.but,
    required this.consignes,
    required this.exemples,
    required this.debrief,
    required this.variante,
    required this.themeId,
    this.cartesATirer = const [],
    this.minuteur = ReglageMinuteur.parDefaut,
    this.roles = false,
    this.lieu = ModeLieu.aucun,
    this.nbJoueurs = 2,
    this.banques = const [],
    this.appelsCoach = const [],
    this.contreExemples = const [],
    this.exempleJoue = const [],
    this.aideAppels = const [],
    this.situation = false,
    this.rolesParTour = false,
    this.lieuParTour = false,
    this.duosAlternes = false,
    this.etapes = const [],
    this.etapesDesTours = const [],
    this.archetypes = ModeArchetypes.aucun,
    this.archetypesPourB = false,
    this.danger = false,
    this.inverseParTour = false,
    this.outil = OutilCoach.aucun,
    this.reperes = const [],
    this.tourReactions = 0,
    this.tirageAuto = false,
    this.ceQuiCompte = '',
    this.metronome,
    this.nomsAB = const [],
    this.infoSecrete = '',
    this.questionEntreTours = '',
    this.questionApresTour = 1,
    this.situationAuTour = 0,
  });

  final String id;
  final String titre;
  final String source;
  final String duree;
  final String joueurs;
  final String notion;
  final String but;
  final List<String> consignes;
  final List<String> exemples;
  final String debrief;
  final String variante;
  final String themeId;
  final List<String> cartesATirer;

  /// Le minuteur prérempli à l'ouverture de l'exercice.
  final ReglageMinuteur minuteur;

  /// Vrai si les rôles (prénom, rôle du lieu, relation du duo) sont tirés
  /// avec le lieu.
  final bool roles;

  /// Vrai si chaque duo reçoit aussi sa situation de départ.
  final bool situation;
  final ModeLieu lieu;

  /// Le nombre de joueurs par défaut pour le tirage des rôles (0 : tout le
  /// groupe, sans rôles).
  final int nbJoueurs;

  /// Les banques tirées sur l'écran de l'exercice (`emotions`, `objets`…).
  final List<String> banques;

  /// Ce que le coach crie pendant l'exercice (« Change ! »), en pense-bête.
  final List<String> appelsCoach;

  /// Ce que veut dire chaque appel, dans le même ordre (facultatif).
  final List<String> aideAppels;

  /// Ce qui ne marche pas.
  final List<String> contreExemples;

  /// Un exemple joué, ligne par ligne : « Nom | réplique », ou une didascalie.
  final List<String> exempleJoue;

  /// Les rôles sont retirés à chaque nouveau tour (on change de duo).
  final bool rolesParTour;

  /// Le lieu aussi est retiré à chaque tour.
  final bool lieuParTour;

  /// Les duos jouent l'un après l'autre : la carte de celui qui joue est
  /// mise en avant.
  final bool duosAlternes;

  /// Les étapes de l'exercice, dans l'ordre : affichées une par une pour
  /// animer sans relire la fiche.
  final List<String> etapes;

  /// L'étape (à partir de 1) où commence chaque tour ; un tour absent
  /// reprend à la première.
  final List<int> etapesDesTours;
  final ModeArchetypes archetypes;

  /// L'archétype et le danger sont seulement pour B (secrets).
  final bool archetypesPourB;

  /// Un danger de la grammaire est tiré, caché jusqu'à ce qu'on le révèle.
  final bool danger;

  /// Au tour suivant, A et B s'inversent.
  final bool inverseParTour;
  final OutilCoach outil;

  /// Les repères affichés avec l'outil (« Acte 2 : niveaux 2 à 3 »).
  final List<String> reperes;

  /// Le tour où les réactions sont imposées (0 : jamais tout seul).
  final int tourReactions;

  /// Les [banques] sont tirées d'office, à chaque tour.
  final bool tirageAuto;

  /// Ce qui compte vraiment, en une phrase (« aimer se tromper »).
  final String ceQuiCompte;

  /// Un métronome visuel, sans son, pour imposer le rythme.
  final ReglageMetronome? metronome;

  /// Le nom de A et de B (« Maître », « Serviteur ») ; vide : A et B.
  final List<String> nomsAB;

  /// La banque d'où vient l'info secrète de B, qu'il est seul à lire.
  final String infoSecrete;

  /// La question à observer pendant la pause entre deux tours, à partir de
  /// la fin du tour [questionApresTour].
  final String questionEntreTours;
  final int questionApresTour;

  /// Le tour du minuteur où la situation de chaque duo apparaît (0 : dès le
  /// tirage, si l'exercice en a une).
  final int situationAuTour;

  /// Vrai si l'exercice se conduit pas à pas (étapes, archétypes, danger).
  bool get conduit =>
      etapes.isNotEmpty || danger || archetypes != ModeArchetypes.aucun || infoSecrete.isNotEmpty || metronome != null;
}

/// Une étape de séance : un exercice et sa durée en minutes ; ou une étape
/// libre (« Échauffement libre », « Pause », « Débrief »), avec un titre et
/// une note pour le coach ; ou un choix du coach entre plusieurs suites.
class EtapeSeance {
  const EtapeSeance({
    this.exerciceId = '',
    required this.minutes,
    this.titre = '',
    this.note = '',
    this.choix = const [],
    this.exerciceLie = '',
    this.priorite = false,
  });

  /// L'exercice de la grammaire (vide : une étape libre ou un choix).
  final String exerciceId;
  final int minutes;

  /// Le titre d'une étape libre ou d'un choix.
  final String titre;

  /// Ce que le coach doit dire ou faire à cette étape.
  final String note;

  /// Les suites possibles : le coach en choisit une au moment d'y arriver.
  final List<ChoixEtape> choix;

  /// Un exercice du menu à ouvrir depuis l'étape libre (le Long form).
  final String exerciceLie;

  /// L'étape demande d'écrire la priorité pour le prochain spectacle.
  final bool priorite;

  bool get estExercice => exerciceId.isNotEmpty;
  bool get estChoix => choix.isNotEmpty;

  EtapeSeance copie({int? minutes}) => EtapeSeance(
        exerciceId: exerciceId,
        minutes: (minutes ?? this.minutes).clamp(1, 180),
        titre: titre,
        note: note,
        choix: choix,
        exerciceLie: exerciceLie,
        priorite: priorite,
      );

  Map<String, dynamic> versJson() => {
        if (exerciceId.isNotEmpty) 'exercice': exerciceId,
        'minutes': minutes,
        if (titre.isNotEmpty) 'titre': titre,
        if (note.isNotEmpty) 'note': note,
        if (choix.isNotEmpty) 'choix': [for (final c in choix) c.versJson()],
        if (exerciceLie.isNotEmpty) 'exercice_lie': exerciceLie,
        if (priorite) 'priorite': true,
      };

  static EtapeSeance? depuisJson(Object? j) {
    if (j is! Map) return null;
    final id = '${j['exercice'] ?? ''}';
    final titre = '${j['titre'] ?? ''}';
    if (id.isEmpty && titre.isEmpty) return null;
    return EtapeSeance(
      exerciceId: id,
      minutes: ((j['minutes'] as num?)?.toInt() ?? 5).clamp(1, 180),
      titre: titre,
      note: '${j['note'] ?? ''}',
      choix: [
        for (final c in (j['choix'] as List? ?? const []))
          if (ChoixEtape.depuisJson(c) case final ChoixEtape x) x,
      ],
      exerciceLie: '${j['exercice_lie'] ?? ''}',
      priorite: j['priorite'] == true,
    );
  }
}

/// Une suite possible d'une étape « au choix du coach » : son titre, et les
/// étapes qui prennent sa place.
class ChoixEtape {
  const ChoixEtape({required this.titre, this.resume = '', required this.etapes});

  final String titre;
  final String resume;
  final List<EtapeSeance> etapes;

  Map<String, dynamic> versJson() => {
        'titre': titre,
        if (resume.isNotEmpty) 'resume': resume,
        'etapes': [for (final e in etapes) e.versJson()],
      };

  static ChoixEtape? depuisJson(Object? j) {
    if (j is! Map) return null;
    final etapes = [
      for (final e in (j['etapes'] as List? ?? const []))
        if (EtapeSeance.depuisJson(e) case final EtapeSeance x) x,
    ];
    if (etapes.isEmpty) return null;
    return ChoixEtape(titre: '${j['titre'] ?? ''}', resume: '${j['resume'] ?? ''}', etapes: etapes);
  }
}

/// Une séance : une liste d'exercices à enchaîner dans l'ordre.
class SeanceExercices {
  const SeanceExercices({
    required this.id,
    required this.titre,
    required this.etapes,
    this.fournie = false,
    this.aide = '',
    this.regles = '',
  });

  final String id;
  final String titre;
  final List<EtapeSeance> etapes;

  /// Une séance livrée avec l'appli (on peut la copier, pas la modifier).
  final bool fournie;

  /// Ce qu'il faut savoir avant de commencer.
  final String aide;

  /// Les règles de jeu de la séance (identifiant de `regles_de_jeu`).
  final String regles;

  int get minutes => etapes.fold(0, (s, e) => s + e.minutes);

  /// La même séance, où le choix de l'étape [index] est fait : ses étapes
  /// prennent sa place.
  SeanceExercices avecChoix(int index, ChoixEtape choix) => SeanceExercices(
        id: id,
        titre: titre,
        etapes: [...etapes.take(index), ...choix.etapes, ...etapes.skip(index + 1)],
        fournie: fournie,
        aide: aide,
        regles: regles,
      );

  SeanceExercices copie({required String id, required String titre, List<EtapeSeance>? etapes}) => SeanceExercices(
        id: id,
        titre: titre,
        etapes: etapes ?? this.etapes,
        aide: aide,
        regles: regles,
      );

  Map<String, dynamic> versJson() => {
        'id': id,
        'titre': titre,
        if (aide.isNotEmpty) 'aide': aide,
        if (regles.isNotEmpty) 'regles': regles,
        'etapes': [for (final e in etapes) e.versJson()],
      };

  static SeanceExercices? depuisJson(Object? j, {bool fournie = false}) {
    if (j is! Map) return null;
    return SeanceExercices(
      id: '${j['id'] ?? ''}',
      titre: '${j['titre'] ?? ''}',
      etapes: [for (final e in (j['etapes'] as List? ?? const [])) EtapeSeance.depuisJson(e)]
          .whereType<EtapeSeance>()
          .toList(),
      fournie: fournie,
      aide: '${j['aide'] ?? ''}',
      regles: '${j['regles'] ?? ''}',
    );
  }
}

/// La direction artistique.
class DirectionArtistique {
  const DirectionArtistique({
    required this.couleurs,
    required this.policeTitres,
    required this.policeTexte,
    required this.statuts,
  });

  /// nuit, or, or_fonce, or_clair, creme, encre, trait, texte_doux,
  /// bleu_destiny → `#RRGGBB`.
  final Map<String, String> couleurs;
  final String policeTitres;
  final String policeTexte;

  /// Couleur de pastille par statut.
  final Map<Statut, String> statuts;
}

/// Toute la grammaire de Destiny, chargée depuis le fichier de données.
class Grammaire {
  Grammaire({
    required this.version,
    required this.nom,
    required this.promesse,
    required this.familles,
    required this.archetypes,
    required this.animaux,
    required this.paliers,
    required this.actes,
    required this.reglesDOr,
    required this.rituel,
    required this.distribution,
    required this.personnage,
    required this.dangers,
    required this.lieux,
    required this.oeuvres,
    required this.scenes,
    required this.exercices,
    required this.themesExercices,
    this.seancesExercices = const [],
    this.reglesDeJeu = const [],
    required this.obsolete,
    required this.directionArtistique,
    required this.serie,
    required this.mechants,
    required this.figurants,
    required this.modeKids,
  })  : _archetypesParId = {for (final a in archetypes) a.id: a},
        _animauxParId = {for (final a in animaux) a.id: a},
        _famillesParId = {for (final f in familles) f.id: f};

  final String version;
  final String nom;
  final String promesse;
  final List<Famille> familles;
  final List<Archetype> archetypes;
  final List<Animal> animaux;
  final List<Palier> paliers;
  final List<Acte> actes;
  final List<RegleDOr> reglesDOr;

  /// La règle d'or [id] (« danger_regie »), s'il y en a une.
  RegleDOr? regle(String id) {
    for (final r in reglesDOr) {
      if (r.id == id) return r;
    }
    return null;
  }

  final RituelDestiny rituel;
  final RegleDistribution distribution;
  final PedagogiePersonnage personnage;
  final List<DangerGrammaire> dangers;
  final List<LieuGrammaire> lieux;
  final List<Oeuvre> oeuvres;
  final List<SceneReference> scenes;
  final List<ExerciceGrammaire> exercices;
  final List<ThemeExercice> themesExercices;

  /// Les séances d'exercices prêtes à l'emploi.
  final List<SeanceExercices> seancesExercices;

  /// Les règles de jeu tirées des répétitions.
  final List<ReglesDeJeu> reglesDeJeu;

  /// Les règles [id], s'il y en a.
  ReglesDeJeu? regles(String id) {
    for (final r in reglesDeJeu) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Les règles à afficher en haut des exercices du thème [themeId].
  List<ReglesDeJeu> reglesDuTheme(String themeId) => [for (final r in reglesDeJeu) if (r.themes.contains(themeId)) r];

  /// L'exercice [id], s'il existe.
  ExerciceGrammaire? exercice(String id) {
    for (final e in exercices) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Le thème d'exercices [id], s'il existe.
  ThemeExercice? themeExercice(String id) {
    for (final t in themesExercices) {
      if (t.id == id) return t;
    }
    return null;
  }

  final List<String> obsolete;
  final DirectionArtistique directionArtistique;
  final ReglesSerie serie;
  final List<Mechant> mechants;
  final ReglesFigurants figurants;
  final ModeKids modeKids;

  final Map<String, Archetype> _archetypesParId;
  final Map<String, Animal> _animauxParId;
  final Map<FamilleId, Famille> _famillesParId;

  /// L'identifiant de l'archétype qui porte le danger.
  static const String alarmisteId = 'alarmiste';

  /// L'identifiant du leader (facultatif dans la distribution).
  static const String leaderId = 'leader';

  /// La même grammaire, avec les exemples de vouloir changés en mode admin
  /// ([surcharges] : « lion » pour l'adulte, « lion.kids » pour les enfants).
  Grammaire avecExemplesVouloir(Map<String, String> surcharges) {
    if (surcharges.isEmpty) return this;
    return Grammaire(
      version: version,
      nom: nom,
      promesse: promesse,
      familles: familles,
      archetypes: archetypes,
      animaux: [
        for (final a in animaux) a.avecExemples(adulte: surcharges[a.id], kids: surcharges['${a.id}.kids']),
      ],
      paliers: paliers,
      actes: actes,
      reglesDOr: reglesDOr,
      rituel: rituel,
      distribution: distribution,
      personnage: personnage,
      dangers: dangers,
      lieux: lieux,
      oeuvres: oeuvres,
      scenes: scenes,
      exercices: exercices,
      themesExercices: themesExercices,
      seancesExercices: seancesExercices,
      reglesDeJeu: reglesDeJeu,
      obsolete: obsolete,
      directionArtistique: directionArtistique,
      serie: serie,
      mechants: mechants,
      figurants: figurants,
      modeKids: modeKids,
    );
  }

  Archetype? archetype(String id) => _archetypesParId[id];
  Animal? animal(String id) => _animauxParId[id];
  Famille famille(FamilleId id) => _famillesParId[id]!;

  /// La famille d'un archétype.
  Famille familleDe(Archetype a) => famille(a.famille);

  /// L'archétype d'un animal.
  Archetype? archetypeDeLAnimal(String animalId) {
    final a = _animauxParId[animalId];
    return a == null ? null : _archetypesParId[a.archetypeId];
  }

  /// Les trois animaux d'un archétype.
  List<Animal> animauxDe(String archetypeId) => [
        for (final id in _archetypesParId[archetypeId]?.animalIds ?? const [])
          if (_animauxParId[id] != null) _animauxParId[id]!,
      ];

  /// Les archétypes d'une famille, dans l'ordre du fichier.
  List<Archetype> archetypesDe(FamilleId f) => [
        for (final a in archetypes)
          if (a.famille == f) a
      ];

  Palier palier(PalierId id) => paliers.firstWhere((p) => p.id == id);

  /// L'animal qui porte ce nom (« Souris »), ou null.
  Animal? animalNomme(String nom) {
    final cle = normaliser(nom);
    for (final a in animaux) {
      if (normaliser(a.nom) == cle) return a;
    }
    return null;
  }

  Mechant? mechant(String id) {
    for (final m in mechants) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Les méchants « reflets » d'un archétype : ceux qui visent un
  /// protagoniste de cet archétype. En mode kids, seulement les méchants kids.
  List<Mechant> mechantsReflets(String archetypeId, {bool kids = false}) => [
        for (final m in mechants)
          if (m.archetypeId == archetypeId && (!kids || m.kids)) m,
      ];

  /// Le sbire qui porte cet identifiant, avec son maître.
  ({Mechant mechant, Sbire sbire})? sbire(String id) {
    for (final m in mechants) {
      for (final s in m.sbires) {
        if (s.id == id) return (mechant: m, sbire: s);
      }
    }
    return null;
  }

  /// Le danger de la grammaire qui porte ce nom (comparaison sans casse ni
  /// accents), ou null.
  DangerGrammaire? dangerNomme(String nom) {
    final cle = normaliser(nom);
    for (final d in dangers) {
      if (normaliser(d.nom) == cle) return d;
    }
    return null;
  }

  /// Le lieu de la grammaire qui porte ce nom, ou null.
  LieuGrammaire? lieuNomme(String nom) {
    final cle = normaliser(nom);
    for (final l in lieux) {
      if (normaliser(l.nom) == cle) return l;
    }
    return null;
  }

  /// Les personnages d'œuvres qui ont cet archétype, avec leur œuvre.
  List<({Oeuvre oeuvre, PersonnageOeuvre personnage})> modelesDe(String archetypeId) => [
        for (final o in oeuvres)
          for (final p in o.personnages)
            if (p.archetypeId == archetypeId) (oeuvre: o, personnage: p),
      ];

  /// L'exemple des six directions pour cet archétype, s'il existe.
  Direction? directionDe(String archetypeId) {
    for (final d in personnage.sixDirections) {
      if (d.archetypeId == archetypeId) return d;
    }
    return null;
  }

  /// Découpe un texte en mots normalisés (« D'argent ! » → [d, argent]).
  static List<String> normaliserMots(String s) => [
        for (final m in s.toLowerCase().split(RegExp(r"[^a-z0-9àâäáçéèêëîïíôöóùûüúÿœæ]+")))
          if (normaliser(m).isNotEmpty) normaliser(m),
      ];

  /// Minuscules, sans accents ni ponctuation : sert à rapprocher deux noms.
  static String normaliser(String s) {
    const accents = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'á': 'a',
      'ç': 'c',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'í': 'i',
      'ô': 'o',
      'ö': 'o',
      'ó': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ú': 'u',
      'ÿ': 'y',
      'œ': 'oe',
      'æ': 'ae',
    };
    final buf = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final r = accents[ch] ?? ch;
      if (RegExp(r'[a-z0-9]').hasMatch(r) || r.length > 1) buf.write(r);
    }
    return buf.toString();
  }
}
