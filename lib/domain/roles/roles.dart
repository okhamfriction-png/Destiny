import 'dart:math';

import '../grammaire/modeles.dart' show Grammaire;

/// Le genre demandé pour un comédien : un prénom féminin, masculin, ou peu
/// importe.
enum GenreDemande { feminin, masculin, peuImporte }

/// L'origine du prénom tiré pour un comédien : occidental par défaut ;
/// « peuImporte » mélange toutes les banques.
enum OriginePrenom { occidental, maghrebin, africain, asiatique, peuImporte }

/// Les types de relation : toujours un lien fort et simple entre deux
/// personnes du même lieu. La famille, une amitié de toujours, ou un lien
/// de travail qui compte (le mentor, le premier chef) : le rôle dit le
/// statut d'aujourd'hui, la relation dit ce qui les attache. Le couple n'en
/// est pas un : il peut naître du jeu, il n'est jamais tiré.
enum TypeRelation {
  famille,
  amis,
  travail;

  static TypeRelation? depuisTexte(String? s) {
    for (final t in values) {
      if (t.name == s) return t;
    }
    return null;
  }
}

/// « de Anaïs » → « d'Anaïs », « que Anaïs » → « qu'Anaïs ».
String elider(String s) => s.replaceAllMapped(
      RegExp(r"(^|[\s(])([dq]u?)e (?=[AEIOUYÉÈÊÀÂÎÏÔÛaeiouyéèêàâîïôû])"),
      (m) => "${m[1]}${m[2]}'",
    );

/// Une relation précise entre deux personnes : ce qu'est [a] pour [b], ce
/// qu'est [b] pour [a], chacun au féminin (`F`) et au masculin (`M`).
class ModeleRelation {
  const ModeleRelation({required this.id, required this.type, required this.a, required this.b, this.phrases});

  final String id;
  final TypeRelation type;
  final Map<String, String> a;
  final Map<String, String> b;

  /// Les phrases d'annonce écrites à la main, quand la tournure habituelle
  /// (« Julie est la mère de Kevin ») ne tombe pas juste : côté `a` ou `b`,
  /// puis `F` ou `M`. `{nom}` et `{autre}` sont remplacés.
  final Map<String, Map<String, String>>? phrases;

  static Map<String, String> _formes(Object? v) =>
      v is Map ? {for (final e in v.entries) '${e.key}': '${e.value}'.trim()} : const {};

  static ModeleRelation? depuisJson(Object? j, {Object? phrases}) {
    if (j is! Map) return null;
    final type = TypeRelation.depuisTexte('${j['type']}');
    final a = _formes(j['a']);
    final b = _formes(j['b']);
    if (type == null || a.isEmpty) return null;
    return ModeleRelation(
      id: '${j['id'] ?? ''}',
      type: type,
      a: a,
      b: b.isEmpty ? a : b,
      phrases: phrases is Map ? {for (final e in phrases.entries) '${e.key}': _formes(e.value)} : null,
    );
  }

  Map<String, dynamic> versJson() => {'id': id, 'type': type.name, 'a': a, 'b': b};

  /// La relation vue d'un côté : « mère », « père », « fille », « fils ».
  String forme({required bool coteA, required bool feminin}) {
    final cote = coteA ? a : b;
    return cote[feminin ? 'F' : 'M'] ?? cote.values.first;
  }

  /// En quelques mots : « mère ou père · fille ou fils ».
  String get resume {
    String cote(Map<String, String> m) => {for (final v in m.values) v}.join(' ou ');
    final x = cote(a), y = cote(b);
    return x == y ? x : '$x · $y';
  }

  /// « Julie est la mère de Kevin. » (sans le point).
  String phrase({required bool coteA, required bool feminin, required String nom, required String autre}) {
    final g = feminin ? 'F' : 'M';
    final ecrite = phrases?[coteA ? 'a' : 'b']?[g] ?? (_symetrique ? phrases?['a']?[g] : null);
    if (ecrite != null) return elider(ecrite.replaceAll('{nom}', nom).replaceAll('{autre}', autre));
    var f = forme(coteA: coteA, feminin: feminin);
    // La précision entre parenthèses passe à la fin de la phrase.
    var precision = '';
    final p = f.indexOf(' (');
    if (p > 0) {
      precision = f.substring(p);
      f = f.substring(0, p);
    }
    final voyelle = RegExp(r'^[aeiouyéèêàâîïôûAEIOUYÉÈÊÀÂÎÏÔÛ]').hasMatch(f);
    final article = voyelle ? "l'" : (feminin ? 'la ' : 'le ');
    return elider('$nom est $article$f de $autre$precision');
  }

  bool get _symetrique => a['F'] == b['F'] && a['M'] == b['M'];
}

/// Le féminin d'un rôle : d'abord les exceptions du fichier (rôle entier,
/// puis premier mot), sinon la règle habituelle sur le premier mot.
String femininRole(String role, {Map<String, String> mots = const {}, Map<String, String> roles = const {}}) {
  final r = roles[role];
  if (r != null) return r;
  final i = role.indexOf(' ');
  final mot = i < 0 ? role : role.substring(0, i);
  final reste = i < 0 ? '' : role.substring(i);
  return '${_femininMot(mot, mots)}$reste';
}

String _femininMot(String w, Map<String, String> mots) {
  final e = mots[w];
  if (e != null) return e;
  final l = w.toLowerCase();
  String sans(int n) => w.substring(0, w.length - n);
  if (l.endsWith('teur')) return '${sans(4)}trice';
  if (l.endsWith('eur')) return '${sans(3)}euse';
  if (l.endsWith('er')) return '${sans(2)}ère';
  if (l.endsWith('ien') || l.endsWith('on')) return '${w}ne';
  if (l.endsWith('é')) return '${w}e';
  if (l.endsWith('ent') || l.endsWith('ant') || l.endsWith('and')) return '${w}e';
  if (l.endsWith('ais') || l.endsWith('ois')) return '${w}e';
  if (l.endsWith('el')) return '${w}le';
  return w;
}

/// La clé d'un lieu dans les situations : son nom, sans accents ni
/// majuscules (le catalogue et la grammaire n'ont pas toujours le même
/// identifiant pour un même lieu).
String cleLieu(String nom) => Grammaire.normaliser(nom);

/// La clé d'une paire de rôles, la même dans les deux ordres.
String clePaire(String r1, String r2) {
  final x = r1.trim().toLowerCase(), y = r2.trim().toLowerCase();
  return x.compareTo(y) <= 0 ? '$x|$y' : '$y|$x';
}

/// Une situation de départ : deux rôles d'un lieu, et ce qui arrive
/// aujourd'hui entre eux.
class SituationPaire {
  const SituationPaire(this.role1, this.role2, this.texte);

  final String role1;
  final String role2;
  final String texte;
}

/// Ce que l'utilisateur a changé depuis l'écran « Banques », par-dessus les
/// fichiers de l'appli.
class ChangementsBanques {
  const ChangementsBanques({
    this.ajouts = const {},
    this.retraits = const {},
    this.relations = const [],
    this.situations = const {},
  });

  /// Les éléments ajoutés, par banque.
  final Map<String, List<String>> ajouts;

  /// Les éléments de l'appli retirés (ou remplacés), par banque. Pour
  /// `relations`, ce sont des identifiants.
  final Map<String, List<String>> retraits;

  /// Les relations ajoutées, ou modifiées (même identifiant).
  final List<ModeleRelation> relations;

  /// Les situations écrites ou réécrites : lieu ([cleLieu]), paire
  /// ([clePaire]), texte.
  final Map<String, Map<String, String>> situations;
}

/// Les banques : les prénoms, les relations, les situations des lieux, les
/// rôles de secours, et ce que tirent les exercices (émotions, objets…).
/// Lues dans `roles.json` et `roles_evenements.json`, plus ce que
/// l'utilisateur a changé depuis l'appli.
class BanqueRoles {
  const BanqueRoles({
    required this.prenomsFeminins,
    required this.prenomsMasculins,
    required this.prenomsMixtes,
    required this.relations,
    required this.rolesSecours,
    this.rolesFeminins = const [],
    this.situations = const {},
    this.femininsMots = const {},
    this.femininsRoles = const {},
    this.banques = const {},
    this.niveaux = const {},
    this.originesPrenoms = const {},
  });

  final List<String> prenomsFeminins;
  final List<String> prenomsMasculins;
  final List<String> prenomsMixtes;
  final List<ModeleRelation> relations;

  /// Les rôles d'un lieu tapé à la main.
  final List<String> rolesSecours;

  /// Les rôles au nom féminin (« mariée », « ouvreuse ») : toujours un
  /// prénom féminin.
  final List<String> rolesFeminins;

  /// Les situations, par lieu ([cleLieu]) puis par paire ([clePaire]).
  final Map<String, Map<String, SituationPaire>> situations;
  final Map<String, String> femininsMots;
  final Map<String, String> femininsRoles;

  /// Les banques des exercices, par identifiant (`emotions`, `objets`…).
  final Map<String, List<String>> banques;

  /// Le niveau de chaque élément d'une banque graduée (`emotions` : `leger`,
  /// `moyen` ou `fort`), par banque. Un élément ajouté à la main n'en a pas.
  final Map<String, Map<String, String>> niveaux;

  /// L'origine de chaque prénom qui n'est pas occidental (`prenoms.origines`
  /// de `roles.json`) ; un prénom absent, ou ajouté à la main, est
  /// occidental.
  final Map<String, OriginePrenom> originesPrenoms;

  OriginePrenom origineDe(String prenom) => originesPrenoms[prenom] ?? OriginePrenom.occidental;

  /// Les prénoms d'un genre (mixtes compris) et d'une origine ; toute la
  /// banque si cette origine n'en a aucun.
  List<String> prenomsDe({required bool feminin, OriginePrenom origine = OriginePrenom.occidental}) {
    final base = [...(feminin ? prenomsFeminins : prenomsMasculins), ...prenomsMixtes];
    if (origine == OriginePrenom.peuImporte) return base;
    final filtres = [for (final p in base) if (origineDe(p) == origine) p];
    return filtres.isEmpty ? base : filtres;
  }

  /// Le niveau de [element] dans la banque [banque] (vide : sans niveau).
  String niveauDe(String banque, String element) => niveaux[banque]?[element] ?? '';

  static const BanqueRoles vide = BanqueRoles(
    prenomsFeminins: [],
    prenomsMasculins: [],
    prenomsMixtes: [],
    relations: [],
    rolesSecours: [],
  );

  /// [j] : `roles.json` ; [e] : `roles_evenements.json`.
  factory BanqueRoles.depuisJson(
    Map<String, dynamic> j,
    Map<String, dynamic> e, {
    ChangementsBanques changements = const ChangementsBanques(),
  }) {
    // Un élément de banque est un texte, ou `{nom, niveau}` (banque graduée).
    List<String> ls(Object? v) => [for (final x in (v as List? ?? const [])) x is Map ? '${x['nom'] ?? ''}' : '$x'];
    List<String> avec(List<String> base, String cle) {
      final retires = changements.retraits[cle] ?? const <String>[];
      final gardes = [for (final x in base) if (!retires.contains(x)) x];
      return [
        ...gardes,
        for (final x in changements.ajouts[cle] ?? const <String>[])
          if (!gardes.contains(x)) x,
      ];
    }

    final prenoms = Map<String, dynamic>.from(j['prenoms'] as Map? ?? const {});
    final phrases = j['phrases_relations'] as Map? ?? const {};
    final perso = {for (final r in changements.relations) r.id: r};
    final retirees = changements.retraits['relations'] ?? const <String>[];
    final deLAppli = [
      for (final x in ((e['relations'] as Map?)?['liste'] as List? ?? const []))
        if (ModeleRelation.depuisJson(x, phrases: phrases[(x as Map)['id']]) case final ModeleRelation m) m,
    ];
    final relations = [
      for (final m in deLAppli)
        if (perso[m.id] case final ModeleRelation p) p else if (!retirees.contains(m.id)) m,
      for (final r in changements.relations)
        if (!deLAppli.any((m) => m.id == r.id)) r,
    ];

    final situations = <String, Map<String, SituationPaire>>{};
    for (final l in (e['lieux'] as List? ?? const [])) {
      final m = <String, SituationPaire>{};
      for (final v in ((l as Map)['evenements'] as List? ?? const [])) {
        final paire = ls((v as Map)['roles']);
        if (paire.length == 2) {
          m[clePaire(paire[0], paire[1])] = SituationPaire(paire[0], paire[1], '${v['evenement']}');
        }
      }
      situations[cleLieu('${l['nom']}')] = m;
    }
    for (final l in changements.situations.entries) {
      final m = situations.putIfAbsent(l.key, () => {});
      for (final p in l.value.entries) {
        final [r1, r2] = p.key.split('|');
        if (p.value.trim().isEmpty) {
          m.remove(p.key);
        } else {
          m[p.key] = SituationPaire(m[p.key]?.role1 ?? r1, m[p.key]?.role2 ?? r2, p.value.trim());
        }
      }
    }

    final fem = Map<String, dynamic>.from(j['feminins'] as Map? ?? const {});
    Map<String, String> ms(Object? v) => {for (final x in (v as Map? ?? const {}).entries) '${x.key}': '${x.value}'};
    final banques = Map<String, dynamic>.from(j['banques'] as Map? ?? const {});
    return BanqueRoles(
      prenomsFeminins: avec(ls(prenoms['feminins']), 'prenoms.feminins'),
      prenomsMasculins: avec(ls(prenoms['masculins']), 'prenoms.masculins'),
      prenomsMixtes: avec(ls(prenoms['mixtes']), 'prenoms.mixtes'),
      originesPrenoms: {
        for (final o in OriginePrenom.values)
          for (final p in ls((prenoms['origines'] as Map?)?[o.name])) p: o,
      },
      relations: relations,
      rolesSecours: avec(ls(j['roles_secours']), 'roles_secours'),
      rolesFeminins: avec([...ls(e['roles_feminins']), ...ls(j['roles_feminins'])], 'roles_feminins'),
      situations: situations,
      femininsMots: ms(fem['mots']),
      femininsRoles: ms(fem['roles']),
      banques: {
        for (final x in banques.entries) x.key: avec(ls(x.value), 'banques.${x.key}'),
      },
      niveaux: {
        for (final x in banques.entries)
          if (x.value is List && (x.value as List).any((e) => e is Map && e['niveau'] != null))
            x.key: {
              for (final e in x.value as List)
                if (e is Map && e['niveau'] != null) '${e['nom']}': '${e['niveau']}',
            },
      },
    );
  }

  /// Le rôle au féminin.
  String feminin(String role) =>
      estFeminin(role) ? role : femininRole(role, mots: femininsMots, roles: femininsRoles);

  /// Vrai si le nom du rôle est déjà féminin.
  bool estFeminin(String role) => rolesFeminins.contains(role);

  List<ModeleRelation> relationsDe(TypeRelation t) => [for (final r in relations) if (r.type == t) r];

  /// Vrai si l'appli (ou l'utilisateur) a écrit des situations pour ce lieu.
  bool aDesSituations(String lieu) => situations[cleLieu(lieu)]?.isNotEmpty ?? false;

  /// La situation de deux rôles d'un lieu, quel que soit leur ordre ; vide
  /// s'il n'y en a pas.
  String situation(String lieu, String r1, String r2) =>
      situations[cleLieu(lieu)]?[clePaire(r1, r2)]?.texte ?? '';

  /// Les paires de rôles de ce lieu qui n'ont pas encore de situation.
  List<(String, String)> pairesSansSituation(String lieu, List<String> roles) => [
        for (final (a, b) in pairesDe(roles))
          if (situation(lieu, a, b).isEmpty) (a, b),
      ];

  /// Le genre le plus probable d'un prénom donné par le public (null : mixte
  /// ou inconnu).
  bool? genreDe(String prenom) {
    final p = Grammaire.normaliser(prenom);
    if (p.isEmpty) return null;
    bool dans(List<String> l) => l.any((x) => Grammaire.normaliser(x) == p);
    if (dans(prenomsFeminins)) return true;
    if (dans(prenomsMasculins)) return false;
    return null;
  }
}

/// Toutes les paires d'une liste de rôles (8 rôles : 28 paires).
List<(String, String)> pairesDe(List<String> roles) => [
      for (var i = 0; i < roles.length; i++)
        for (var j = i + 1; j < roles.length; j++) (roles[i], roles[j]),
    ];

/// Le rôle d'un comédien : son prénom et sa place dans le lieu.
class RoleTire {
  const RoleTire({required this.prenom, required this.feminin, required this.role, this.roleAffiche = ''});

  final String prenom;

  /// Le genre du personnage (pour accorder le rôle et la relation).
  final bool feminin;

  /// Le rôle tel qu'écrit dans le lieu.
  final String role;

  /// Le rôle accordé (au féminin si besoin) ; vide : [role].
  final String roleAffiche;

  static const RoleTire aucun = RoleTire(prenom: '', feminin: false, role: '');

  String get roleAccorde => roleAffiche.isEmpty ? role : roleAffiche;

  /// Accorde [role] au genre, avec les règles de [banque].
  static RoleTire accorde(BanqueRoles banque, {required String prenom, required bool feminin, required String role}) {
    final a = feminin ? banque.feminin(role) : role;
    return RoleTire(prenom: prenom, feminin: feminin, role: role, roleAffiche: a == role ? '' : a);
  }

  Map<String, dynamic> versJson() => {
        'prenom': prenom,
        'feminin': feminin,
        'role': role,
        if (roleAffiche.isNotEmpty) 'role_affiche': roleAffiche,
      };

  /// Lit aussi les tirages de la 2.11 (`metier`).
  factory RoleTire.depuisJson(Map<String, dynamic> j) => RoleTire(
        prenom: '${j['prenom'] ?? ''}',
        feminin: j['feminin'] as bool? ?? false,
        role: '${j['role'] ?? j['metier'] ?? ''}',
        roleAffiche: '${j['role_affiche'] ?? j['metier_affiche'] ?? ''}',
      );
}

/// Un duo : les joueurs 1 et 2, 3 et 4, 5 et 6. Une seule relation, et une
/// situation de départ si on joue avec.
class DuoTire {
  const DuoTire({this.type, this.relation, this.premierEstA = true, this.situation = ''});

  /// Famille ou amis (null : le public ne l'a pas encore dit).
  final TypeRelation? type;

  /// La relation précise (null au spectacle quand le public a choisi le
  /// type : c'est le comédien qui la dit).
  final ModeleRelation? relation;

  /// Vrai si le premier du duo tient le côté `a` de la relation.
  final bool premierEstA;

  final String situation;

  DuoTire copie({TypeRelation? type, ModeleRelation? relation, bool? premierEstA, String? situation}) => DuoTire(
        type: type ?? this.type,
        relation: relation ?? this.relation,
        premierEstA: premierEstA ?? this.premierEstA,
        situation: situation ?? this.situation,
      );

  Map<String, dynamic> versJson() => {
        if (type != null) 'type': type!.name,
        if (relation != null)
          'relation': {...relation!.versJson(), if (relation!.phrases != null) 'phrases': relation!.phrases},
        'premier_est_a': premierEstA,
        if (situation.isNotEmpty) 'situation': situation,
      };

  factory DuoTire.depuisJson(Map<String, dynamic> j) {
    final r = j['relation'];
    return DuoTire(
      type: TypeRelation.depuisTexte(j['type'] as String?),
      relation: r is Map ? ModeleRelation.depuisJson(r, phrases: r['phrases']) : null,
      premierEstA: j['premier_est_a'] as bool? ?? true,
      situation: '${j['situation'] ?? ''}',
    );
  }
}

/// Un tirage complet : le lieu, un rôle par comédien, et un duo pour deux
/// comédiens. Rien ne relie deux duos : ce lien naît dans le jeu.
class TirageRoles {
  const TirageRoles({required this.lieu, required this.roles, required this.duos, this.parPublic = false});

  final String lieu;
  final List<RoleTire> roles;

  /// Le duo k : les joueurs 2k et 2k + 1.
  final List<DuoTire> duos;

  /// Donné par le public (au spectacle), pas tiré.
  final bool parPublic;

  static const TirageRoles vide = TirageRoles(lieu: '', roles: [], duos: []);

  bool get estVide => roles.isEmpty;

  /// Le joueur seul, quand ils sont en nombre impair.
  int? get seul => roles.length.isOdd ? roles.length - 1 : null;

  /// La phrase de la relation du duo [k], du premier ou du second ; null
  /// sans relation précise.
  String? phraseRelation(int k, {bool dePremier = true}) {
    final r = duos[k].relation;
    if (r == null) return null;
    final moi = roles[2 * k + (dePremier ? 0 : 1)];
    final autre = roles[2 * k + (dePremier ? 1 : 0)];
    return r.phrase(
      coteA: dePremier == duos[k].premierEstA,
      feminin: moi.feminin,
      nom: moi.prenom,
      autre: autre.prenom,
    );
  }

  TirageRoles copie({List<RoleTire>? roles, List<DuoTire>? duos}) =>
      TirageRoles(lieu: lieu, roles: roles ?? this.roles, duos: duos ?? this.duos, parPublic: parPublic);

  Map<String, dynamic> versJson() => {
        'lieu': lieu,
        'roles': [for (final r in roles) r.versJson()],
        'duos': [for (final d in duos) d.versJson()],
        if (parPublic) 'par_public': true,
      };

  /// Un tirage de la 2.11 garde ses prénoms et ses rôles ; ses relations
  /// (collègues, liens entre les duos) ne sont pas reprises.
  factory TirageRoles.depuisJson(Map<String, dynamic>? j) {
    if (j == null) return vide;
    List<Map<String, dynamic>> ms(Object? v) =>
        [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final roles = [for (final r in ms(j['roles'])) RoleTire.depuisJson(r)];
    final duos = [for (final d in ms(j['duos'])) DuoTire.depuisJson(d)];
    return TirageRoles(
      lieu: '${j['lieu'] ?? ''}',
      roles: roles,
      duos: [for (var k = 0; k < roles.length ~/ 2; k++) k < duos.length ? duos[k] : const DuoTire()],
      parPublic: j['par_public'] as bool? ?? false,
    );
  }
}

/// Le tirage : des prénoms sans doublon (et pas ceux des derniers tirages),
/// des rôles tous différents, une relation par duo, et la situation de la
/// paire de rôles si on la demande.
class TireurRoles {
  TireurRoles(this.banque, {Random? hasard}) : _rng = hasard ?? Random();

  final BanqueRoles banque;
  final Random _rng;

  T _un<T>(List<T> l) => l[_rng.nextInt(l.length)];

  /// Un tirage complet pour [genres].length comédiens.
  TirageRoles tirer({
    required String lieu,
    required List<String> roles,
    required List<GenreDemande> genres,
    List<OriginePrenom> origines = const [],
    bool situation = false,
    Set<String> prenomsExclus = const {},
    Set<String> relationsExclues = const {},
  }) {
    final choisis = _roles(roles, genres);
    final pris = <String>{};
    final tires = <RoleTire>[];
    for (var i = 0; i < genres.length; i++) {
      final feminin = _genre(genres[i], choisis[i]);
      final prenom = _prenom(feminin, pris, prenomsExclus, i < origines.length ? origines[i] : OriginePrenom.occidental);
      pris.add(prenom);
      tires.add(RoleTire.accorde(banque, prenom: prenom, feminin: feminin, role: choisis[i]));
    }
    final duos = <DuoTire>[];
    for (var k = 0; k < tires.length ~/ 2; k++) {
      final prises = {...relationsExclues, for (final d in duos) if (d.relation case final r?) r.id};
      duos.add(_relation(sauf: prises).copie(
          situation: situation ? banque.situation(lieu, tires[2 * k].role, tires[2 * k + 1].role) : ''));
    }
    return TirageRoles(lieu: lieu, roles: tires, duos: duos);
  }

  /// Un autre prénom pour [i], du genre demandé. Si le genre demandé ne va
  /// pas avec le rôle (masculin, et « mariée »), le rôle change aussi.
  TirageRoles relancerPrenom(
    TirageRoles t,
    int i,
    GenreDemande genre, {
    OriginePrenom origine = OriginePrenom.occidental,
    List<String> roles = const [],
    bool situation = false,
    Set<String> prenomsExclus = const {},
  }) {
    var role = t.roles[i].role;
    if (genre == GenreDemande.masculin && banque.estFeminin(role)) {
      role = _autreRole(t, i, roles, feminin: false) ?? role;
    }
    final feminin = _genre(genre, role);
    final pris = {for (final r in t.roles) r.prenom};
    final prenom = _prenom(feminin, pris, prenomsExclus, origine);
    return _avecRole(t, i, RoleTire.accorde(banque, prenom: prenom, feminin: feminin, role: role), situation);
  }

  /// Un autre rôle pour [i], que personne n'a, et qui va avec son prénom.
  /// La situation de son duo est relue.
  TirageRoles relancerRole(TirageRoles t, int i, List<String> roles, {bool situation = false}) {
    final r = t.roles[i];
    final role = _autreRole(t, i, roles, feminin: r.feminin);
    if (role == null) return t;
    return _avecRole(
        t, i, RoleTire.accorde(banque, prenom: r.prenom, feminin: r.feminin, role: role), situation);
  }

  /// Une autre relation pour le duo [k].
  TirageRoles relancerRelation(TirageRoles t, int k) {
    final n = _relation(sauf: {if (t.duos[k].relation case final r?) r.id}).copie(situation: t.duos[k].situation);
    return t.copie(duos: [...t.duos]..[k] = n);
  }

  /// Une autre situation pour le duo [k] : chaque paire de rôles n'en a
  /// qu'une, donc les rôles du duo changent avec elle (jamais ceux des
  /// autres duos). Les prénoms restent.
  TirageRoles relancerSituation(TirageRoles t, int k, List<String> roles) {
    final (x, y) = (t.roles[2 * k], t.roles[2 * k + 1]);
    final autres = {for (var i = 0; i < t.roles.length; i++) if (i ~/ 2 != k) t.roles[i].role};
    bool va(RoleTire r, String role) => r.feminin || !banque.estFeminin(role);
    final choix = [
      for (final (a, b) in pairesDe(roles))
        if (!autres.contains(a) && !autres.contains(b) && clePaire(a, b) != clePaire(x.role, y.role))
          if (banque.situation(t.lieu, a, b).isNotEmpty) ...[
            if (va(x, a) && va(y, b)) (a, b),
            if (va(x, b) && va(y, a)) (b, a),
          ],
    ];
    if (choix.isEmpty) return t;
    final (a, b) = _un(choix);
    final liste = [...t.roles]
      ..[2 * k] = RoleTire.accorde(banque, prenom: x.prenom, feminin: x.feminin, role: a)
      ..[2 * k + 1] = RoleTire.accorde(banque, prenom: y.prenom, feminin: y.feminin, role: b);
    return t.copie(
      roles: liste,
      duos: [...t.duos]..[k] = t.duos[k].copie(situation: banque.situation(t.lieu, a, b)),
    );
  }

  /// Relit (ou efface) la situation de chaque duo.
  TirageRoles avecSituations(TirageRoles t, bool situation) => t.copie(duos: [
        for (var k = 0; k < t.duos.length; k++)
          t.duos[k].copie(
              situation: situation ? banque.situation(t.lieu, t.roles[2 * k].role, t.roles[2 * k + 1].role) : ''),
      ]);

  TirageRoles _avecRole(TirageRoles t, int i, RoleTire r, bool situation) {
    final n = t.copie(roles: [...t.roles]..[i] = r);
    return r.role == t.roles[i].role ? n : avecSituations(n, situation);
  }

  String? _autreRole(TirageRoles t, int i, List<String> roles, {required bool feminin}) {
    final source = roles.isEmpty ? banque.rolesSecours : roles;
    final pris = {for (final r in t.roles) r.role};
    bool va(String r) => feminin || !banque.estFeminin(r);
    var choix = [for (final r in source) if (!pris.contains(r) && va(r)) r];
    // Plus de comédiens que de rôles : on reprend la liste.
    if (choix.isEmpty) choix = [for (final r in source) if (r != t.roles[i].role && va(r)) r];
    return choix.isEmpty ? null : _un(choix);
  }

  bool _genre(GenreDemande g, String role) => switch (g) {
        GenreDemande.feminin => true,
        GenreDemande.masculin => false,
        GenreDemande.peuImporte => banque.estFeminin(role) || _rng.nextBool(),
      };

  String _prenom(bool feminin, Set<String> pris, Set<String> exclus, OriginePrenom origine) {
    final base = banque.prenomsDe(feminin: feminin, origine: origine);
    var choix = [for (final p in base) if (!pris.contains(p) && !exclus.contains(p)) p];
    if (choix.isEmpty) choix = [for (final p in base) if (!pris.contains(p)) p];
    if (choix.isEmpty) return '';
    return _un(choix);
  }

  /// Un rôle par comédien, tous différents ; jamais un rôle au nom féminin
  /// pour un comédien réglé sur « masculin ».
  List<String> _roles(List<String> roles, List<GenreDemande> genres) {
    final source = (roles.isEmpty ? banque.rolesSecours : roles).toSet().toList();
    final libres = [...source]..shuffle(_rng);
    final sortie = List.filled(genres.length, '');
    // Les « masculin » d'abord : ils ont moins de choix.
    final ordre = [
      for (final masculin in [true, false])
        for (var i = 0; i < genres.length; i++)
          if ((genres[i] == GenreDemande.masculin) == masculin) i,
    ];
    for (final i in ordre) {
      bool va(String r) => genres[i] != GenreDemande.masculin || !banque.estFeminin(r);
      final k = libres.indexWhere(va);
      if (k >= 0) {
        sortie[i] = libres.removeAt(k);
      } else {
        final reste = [for (final r in source) if (va(r)) r];
        if (reste.isNotEmpty) sortie[i] = _un(reste);
      }
    }
    return sortie;
  }

  /// Famille ou amis, puis la relation précise ; qui tient quel côté est
  /// laissé au hasard (le caissier peut être le père de la manager). Jamais
  /// une relation de [sauf], tant qu'il en reste d'autres.
  DuoTire _relation({Set<String> sauf = const {}}) {
    final types = [for (final t in TypeRelation.values) if (banque.relationsDe(t).isNotEmpty) t];
    if (types.isEmpty) return const DuoTire();
    final type = _un(types);
    var choix = [for (final r in banque.relationsDe(type)) if (!sauf.contains(r.id)) r];
    if (choix.isEmpty) choix = banque.relationsDe(type);
    return DuoTire(type: type, relation: _un(choix), premierEstA: _rng.nextBool());
  }

  /// Une idée de relation précise pour un duo donné par le public.
  DuoTire idee(TypeRelation type, {String? sauf}) {
    var choix = [for (final r in banque.relationsDe(type)) if (r.id != sauf) r];
    if (choix.isEmpty) choix = banque.relationsDe(type);
    if (choix.isEmpty) return DuoTire(type: type);
    return DuoTire(type: type, relation: _un(choix), premierEstA: _rng.nextBool());
  }
}
