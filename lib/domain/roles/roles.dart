import 'dart:math';

/// Le genre demandé pour un comédien : un prénom féminin, masculin, ou peu
/// importe.
enum GenreDemande { feminin, masculin, peuImporte }

/// Les trois seuls types de relation. Le couple n'en est pas un : il peut
/// naître de n'importe lequel, il n'est jamais tiré.
enum TypeRelation {
  famille,
  amis,
  collegues;

  static TypeRelation? depuisTexte(String? s) {
    for (final t in values) {
      if (t.name == s) return t;
    }
    return null;
  }
}

/// Une relation précise : ce que chacun est pour l'autre, au féminin et au
/// masculin. `{autre}` est remplacé par le prénom de l'autre. Sans phrase
/// (une relation ajoutée depuis l'appli), on montre seulement [texte].
class ModeleRelation {
  const ModeleRelation({required this.texte, this.a, this.b});

  /// La relation en quelques mots (« frère et sœur »).
  final String texte;

  /// Ce qu'est le premier pour le second, `f` et `m`.
  final Map<String, String>? a;

  /// Ce qu'est le second pour le premier ; null : la même chose que [a].
  final Map<String, String>? b;

  factory ModeleRelation.depuisJson(Object? j) {
    if (j is String) return ModeleRelation(texte: j);
    final m = Map<String, dynamic>.from(j as Map);
    Map<String, String>? cote(Object? v) =>
        v is Map ? {for (final e in v.entries) '${e.key}': '${e.value}'} : null;
    return ModeleRelation(texte: '${m['texte'] ?? ''}', a: cote(m['a']), b: cote(m['b']));
  }

  /// La phrase de l'un des deux : [premier] dit s'il est le premier de la
  /// relation, [feminin] son genre, [autre] le prénom de l'autre.
  String phrase({required bool premier, required bool feminin, required String autre}) {
    final cote = premier ? a : (b ?? a);
    final modele = cote?[feminin ? 'f' : 'm'] ?? cote?['f'];
    if (modele == null || modele.isEmpty) return '$autre : $texte';
    return elider(modele.replaceAll('{autre}', autre));
  }
}

/// « de Anaïs » → « d'Anaïs ».
String elider(String s) => s.replaceAllMapped(
      RegExp(r"\bde ([AEIOUYÉÈÊÀÂÎÏÔÛaeiouyéèêàâîïôû])"),
      (m) => "d'${m[1]}",
    );

/// Le féminin d'un métier : d'abord les exceptions du fichier (rôle entier,
/// puis premier mot), sinon la règle habituelle sur le premier mot.
String femininMetier(String metier, {Map<String, String> mots = const {}, Map<String, String> roles = const {}}) {
  final r = roles[metier];
  if (r != null) return r;
  final i = metier.indexOf(' ');
  final mot = i < 0 ? metier : metier.substring(0, i);
  final reste = i < 0 ? '' : metier.substring(i);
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

/// Les banques : les prénoms, les relations, les métiers de secours, et ce
/// que tirent les exercices (émotions, objets…). Lues dans
/// `assets/data/roles.json`, plus ce que l'utilisateur a ajouté depuis
/// l'appli.
class BanqueRoles {
  const BanqueRoles({
    required this.prenomsFeminins,
    required this.prenomsMasculins,
    required this.prenomsMixtes,
    required this.relations,
    required this.relationsLegeres,
    required this.metiersGeneriques,
    required this.gensDePassage,
    this.femininsMots = const {},
    this.femininsRoles = const {},
    this.banques = const {},
  });

  final List<String> prenomsFeminins;
  final List<String> prenomsMasculins;
  final List<String> prenomsMixtes;
  final Map<TypeRelation, List<ModeleRelation>> relations;

  /// Les relations plus légères, entre deux duos.
  final Map<TypeRelation, List<ModeleRelation>> relationsLegeres;

  /// Les métiers d'un lieu tapé à la main.
  final List<String> metiersGeneriques;

  /// Les places de ceux qui ne travaillent pas dans le lieu (clients,
  /// visiteurs, livreurs…), telles qu'écrites dans les lieux.
  final Set<String> gensDePassage;
  final Map<String, String> femininsMots;
  final Map<String, String> femininsRoles;

  /// Les banques des exercices, par identifiant (`emotions`, `objets`…).
  final Map<String, List<String>> banques;

  static const BanqueRoles vide = BanqueRoles(
    prenomsFeminins: [],
    prenomsMasculins: [],
    prenomsMixtes: [],
    relations: {},
    relationsLegeres: {},
    metiersGeneriques: [],
    gensDePassage: {},
  );

  /// Les identifiants des banques modifiables depuis l'appli, hors banques
  /// d'exercices.
  static const List<String> clesRoles = [
    'prenoms.feminins',
    'prenoms.masculins',
    'prenoms.mixtes',
    'relations.famille',
    'relations.amis',
    'relations.collegues',
    'metiers_generiques',
  ];

  factory BanqueRoles.depuisJson(Map<String, dynamic> j, {Map<String, List<String>> ajouts = const {}}) {
    List<String> ls(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];
    List<String> avec(List<String> base, String cle) => [
          ...base,
          for (final x in ajouts[cle] ?? const <String>[])
            if (!base.contains(x)) x,
        ];
    final prenoms = Map<String, dynamic>.from(j['prenoms'] as Map? ?? const {});
    Map<TypeRelation, List<ModeleRelation>> rel(Object? v, {String? prefixe}) {
      final m = Map<String, dynamic>.from(v as Map? ?? const {});
      return {
        for (final t in TypeRelation.values)
          t: [
            for (final x in (m[t.name] as List? ?? const [])) ModeleRelation.depuisJson(x),
            if (prefixe != null)
              for (final x in ajouts['$prefixe.${t.name}'] ?? const <String>[]) ModeleRelation(texte: x),
          ],
      };
    }

    final fem = Map<String, dynamic>.from(j['feminins'] as Map? ?? const {});
    Map<String, String> ms(Object? v) => {for (final e in (v as Map? ?? const {}).entries) '${e.key}': '${e.value}'};
    final banques = Map<String, dynamic>.from(j['banques'] as Map? ?? const {});
    return BanqueRoles(
      prenomsFeminins: avec(ls(prenoms['feminins']), 'prenoms.feminins'),
      prenomsMasculins: avec(ls(prenoms['masculins']), 'prenoms.masculins'),
      prenomsMixtes: avec(ls(prenoms['mixtes']), 'prenoms.mixtes'),
      relations: rel(j['relations'], prefixe: 'relations'),
      relationsLegeres: rel(j['relations_legeres']),
      metiersGeneriques: avec(ls(j['metiers_generiques']), 'metiers_generiques'),
      gensDePassage: ls(j['gens_de_passage']).toSet(),
      femininsMots: ms(fem['mots']),
      femininsRoles: ms(fem['roles']),
      banques: {
        for (final e in banques.entries) e.key: avec(ls(e.value), 'banques.${e.key}'),
      },
    );
  }

  /// Le métier au féminin.
  String feminin(String metier) => femininMetier(metier, mots: femininsMots, roles: femininsRoles);

  /// Vrai si [metier] est la place de quelqu'un qui ne travaille pas là.
  bool dePassage(String metier) => gensDePassage.contains(metier);
}

/// Le rôle tiré pour un comédien.
class RoleTire {
  const RoleTire({
    required this.prenom,
    required this.feminin,
    required this.metier,
    this.travailleIci = true,
    this.metierAffiche = '',
  });

  final String prenom;

  /// Le genre du personnage (pour accorder le métier et les relations).
  final bool feminin;

  /// Le métier tel qu'écrit dans le lieu (au masculin).
  final String metier;

  /// Vrai si le personnage travaille dans le lieu.
  final bool travailleIci;

  /// Le métier accordé (au féminin si besoin) ; vide : [metier].
  final String metierAffiche;

  String get metierAccorde => metierAffiche.isEmpty ? metier : metierAffiche;

  Map<String, dynamic> versJson() => {
        'prenom': prenom,
        'feminin': feminin,
        'metier': metier,
        'travaille_ici': travailleIci,
        if (metierAffiche.isNotEmpty) 'metier_affiche': metierAffiche,
      };

  factory RoleTire.depuisJson(Map<String, dynamic> j) => RoleTire(
        prenom: '${j['prenom'] ?? ''}',
        feminin: j['feminin'] as bool? ?? false,
        metier: '${j['metier'] ?? ''}',
        travailleIci: j['travaille_ici'] as bool? ?? true,
        metierAffiche: '${j['metier_affiche'] ?? ''}',
      );
}

/// La relation tirée entre deux comédiens ([a] et [b] : leurs places).
class LienTire {
  const LienTire({
    required this.a,
    required this.b,
    required this.type,
    required this.modele,
    this.leger = false,
  });

  final int a;
  final int b;
  final TypeRelation type;
  final ModeleRelation modele;

  /// Une relation plus légère (entre deux duos).
  final bool leger;

  bool concerne(int i) => i == a || i == b;

  /// Ce qu'est [i] pour l'autre, avec le prénom de l'autre.
  String phrasePour(int i, List<RoleTire> roles) {
    final premier = i == a;
    final autre = roles[premier ? b : a].prenom;
    return modele.phrase(premier: premier, feminin: roles[i].feminin, autre: autre);
  }

  Map<String, dynamic> versJson() => {
        'a': a,
        'b': b,
        'type': type.name,
        'leger': leger,
        'texte': modele.texte,
        if (modele.a != null) 'pa': modele.a,
        if (modele.b != null) 'pb': modele.b,
      };

  static LienTire? depuisJson(Map<String, dynamic> j) {
    final type = TypeRelation.depuisTexte(j['type'] as String?);
    if (type == null) return null;
    return LienTire(
      a: (j['a'] as num?)?.toInt() ?? 0,
      b: (j['b'] as num?)?.toInt() ?? 1,
      type: type,
      leger: j['leger'] as bool? ?? false,
      modele: ModeleRelation.depuisJson({'texte': j['texte'], 'a': j['pa'], 'b': j['pb']}),
    );
  }
}

/// Un tirage complet : le lieu, un rôle par comédien, et les relations.
class TirageRoles {
  const TirageRoles({
    required this.lieu,
    required this.roles,
    required this.liens,
    this.relationsLibres = const [],
  });

  final String lieu;
  final List<RoleTire> roles;
  final List<LienTire> liens;

  /// Les relations tapées à la main (rôles donnés par le public), une par
  /// comédien ; vide : celles tirées.
  final List<String> relationsLibres;

  static const TirageRoles vide = TirageRoles(lieu: '', roles: [], liens: []);

  bool get estVide => roles.isEmpty;

  /// Les relations de [i], dans l'ordre des liens.
  List<String> relationsDe(int i) {
    if (i < relationsLibres.length && relationsLibres[i].trim().isNotEmpty) return [relationsLibres[i].trim()];
    return [
      for (final l in liens)
        if (l.concerne(i) && l.a < roles.length && l.b < roles.length) l.phrasePour(i, roles),
    ];
  }

  /// La carte d'annonce de [i] : « Julie — factrice — sœur de Martin,
  /// collègue de Mélanie depuis dix ans ».
  String annonce(int i) {
    final r = roles[i];
    final rel = relationsDe(i);
    return [r.prenom, if (r.metierAccorde.isNotEmpty) r.metierAccorde, if (rel.isNotEmpty) rel.join(', ')]
        .where((x) => x.isNotEmpty)
        .join(' — ');
  }

  TirageRoles copie({List<RoleTire>? roles, List<LienTire>? liens, String? lieu, List<String>? relationsLibres}) =>
      TirageRoles(
        lieu: lieu ?? this.lieu,
        roles: roles ?? this.roles,
        liens: liens ?? this.liens,
        relationsLibres: relationsLibres ?? this.relationsLibres,
      );

  Map<String, dynamic> versJson() => {
        'lieu': lieu,
        'roles': [for (final r in roles) r.versJson()],
        'liens': [for (final l in liens) l.versJson()],
        if (relationsLibres.isNotEmpty) 'relations_libres': relationsLibres,
      };

  factory TirageRoles.depuisJson(Map<String, dynamic>? j) {
    if (j == null) return vide;
    List<Map<String, dynamic>> ms(Object? v) =>
        [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    return TirageRoles(
      lieu: '${j['lieu'] ?? ''}',
      roles: [for (final r in ms(j['roles'])) RoleTire.depuisJson(r)],
      liens: [for (final l in ms(j['liens'])) LienTire.depuisJson(l)].whereType<LienTire>().toList(),
      relationsLibres: [for (final x in (j['relations_libres'] as List? ?? const [])) '$x'],
    );
  }
}

/// Qui joue avec qui : les paires « proches » (les duos) et les liens plus
/// légers entre les duos.
class StructurePaires {
  const StructurePaires({required this.proches, required this.legeres});

  final List<(int, int)> proches;
  final List<(int, int)> legeres;

  /// Pour [n] comédiens. Jusqu'à trois, tout le monde joue ensemble : une
  /// relation par paire. À partir de quatre, des duos ([duos], ou 1-2, 3-4,
  /// 5-6), puis une relation plus légère d'un duo au suivant ; un comédien
  /// seul reçoit une relation avec un membre d'un duo.
  factory StructurePaires.pour(int n, {List<(int, int)>? duos, Random? hasard}) {
    final rng = hasard ?? Random();
    if (n < 2) return const StructurePaires(proches: [], legeres: []);
    if (n <= 3) {
      return StructurePaires(proches: [
        for (var i = 0; i < n; i++)
          for (var j = i + 1; j < n; j++) (i, j),
      ], legeres: const []);
    }
    final pris = <int>{};
    final lesDuos = <(int, int)>[];
    for (final d in duos ?? const <(int, int)>[]) {
      if (d.$1 < n && d.$2 < n && d.$1 != d.$2 && !pris.contains(d.$1) && !pris.contains(d.$2)) {
        lesDuos.add(d);
        pris.addAll([d.$1, d.$2]);
      }
    }
    final restants = [for (var i = 0; i < n; i++) if (!pris.contains(i)) i];
    while (restants.length >= 2) {
      lesDuos.add((restants.removeAt(0), restants.removeAt(0)));
    }
    final legeres = <(int, int)>[];
    for (var k = 0; k + 1 < lesDuos.length; k++) {
      final x = rng.nextBool() ? lesDuos[k].$1 : lesDuos[k].$2;
      final y = rng.nextBool() ? lesDuos[k + 1].$1 : lesDuos[k + 1].$2;
      legeres.add((x, y));
    }
    final proches = [...lesDuos];
    for (final seul in restants) {
      final d = lesDuos[rng.nextInt(lesDuos.length)];
      proches.add((rng.nextBool() ? d.$1 : d.$2, seul));
    }
    return StructurePaires(proches: proches, legeres: legeres);
  }
}

/// Le tirage des rôles : prénoms sans doublon (et pas ceux des derniers
/// tirages), métiers du lieu (au moins un personnage sur deux y travaille),
/// relations de famille, d'amis ou de collègues.
class TireurRoles {
  TireurRoles(this.banque, {Random? hasard}) : _rng = hasard ?? Random();

  final BanqueRoles banque;
  final Random _rng;

  T _un<T>(List<T> l) => l[_rng.nextInt(l.length)];

  /// Un tirage complet pour [genres].length comédiens.
  TirageRoles tirer({
    required String lieu,
    required List<String> metiers,
    required List<GenreDemande> genres,
    List<(int, int)>? duos,
    Set<String> prenomsExclus = const {},
  }) {
    final n = genres.length;
    final roles = <RoleTire>[];
    final pris = <String>{};
    final lesMetiers = _metiers(metiers, n);
    for (var i = 0; i < n; i++) {
      final feminin = _genre(genres[i]);
      final prenom = _prenom(feminin, {...pris}, prenomsExclus);
      pris.add(prenom);
      roles.add(_role(prenom, feminin, lesMetiers[i]));
    }
    final paires = StructurePaires.pour(n, duos: duos, hasard: _rng);
    final liens = [
      for (final p in paires.proches) _lien(p.$1, p.$2, leger: false),
      for (final p in paires.legeres) _lien(p.$1, p.$2, leger: true),
    ].whereType<LienTire>().toList();
    return TirageRoles(lieu: lieu, roles: roles, liens: liens);
  }

  /// Un autre prénom pour [i] (même genre demandé).
  TirageRoles relancerPrenom(TirageRoles t, int i, GenreDemande genre, {Set<String> prenomsExclus = const {}}) {
    final feminin = _genre(genre);
    final autres = {for (var k = 0; k < t.roles.length; k++) if (k != i) t.roles[k].prenom};
    final prenom = _prenom(feminin, {...autres, t.roles[i].prenom}, prenomsExclus);
    final r = t.roles[i];
    final roles = [...t.roles]..[i] = _role(prenom, feminin, r.metier);
    return t.copie(roles: roles);
  }

  /// Un autre métier pour [i], en gardant au moins un personnage sur deux
  /// qui travaille dans le lieu.
  TirageRoles relancerMetier(TirageRoles t, int i, List<String> metiers) {
    final source = metiers.isEmpty ? banque.metiersGeneriques : metiers;
    final utilises = {for (final r in t.roles) r.metier};
    final travaillent = t.roles.where((r) => r.travailleIci).length;
    final minimum = (t.roles.length + 1) ~/ 2;
    final doitTravailler = t.roles[i].travailleIci && travaillent - 1 < minimum;
    var choix = [
      for (final m in source)
        if (!utilises.contains(m) && (!doitTravailler || !banque.dePassage(m))) m,
    ];
    if (choix.isEmpty) choix = [for (final m in source) if (m != t.roles[i].metier) m];
    if (choix.isEmpty) return t;
    final r = t.roles[i];
    final roles = [...t.roles]..[i] = _role(r.prenom, r.feminin, _un(choix));
    return t.copie(roles: roles);
  }

  /// Une autre relation pour le lien [k] (un autre type, ou la même).
  TirageRoles relancerLien(TirageRoles t, int k) {
    final l = t.liens[k];
    final nouveau = _lien(l.a, l.b, leger: l.leger, sauf: l.modele.texte);
    if (nouveau == null) return t;
    final liens = [...t.liens]..[k] = nouveau;
    return t.copie(liens: liens);
  }

  bool _genre(GenreDemande g) => switch (g) {
        GenreDemande.feminin => true,
        GenreDemande.masculin => false,
        GenreDemande.peuImporte => _rng.nextBool(),
      };

  String _prenom(bool feminin, Set<String> pris, Set<String> exclus) {
    final base = [...(feminin ? banque.prenomsFeminins : banque.prenomsMasculins), ...banque.prenomsMixtes];
    var choix = [for (final p in base) if (!pris.contains(p) && !exclus.contains(p)) p];
    if (choix.isEmpty) choix = [for (final p in base) if (!pris.contains(p)) p];
    if (choix.isEmpty) return '';
    return _un(choix);
  }

  RoleTire _role(String prenom, bool feminin, String metier) {
    final passage = banque.dePassage(metier);
    final accorde = feminin ? banque.feminin(metier) : metier;
    return RoleTire(
      prenom: prenom,
      feminin: feminin,
      metier: metier,
      travailleIci: !passage,
      metierAffiche: accorde == metier ? '' : accorde,
    );
  }

  /// [n] métiers différents, dont au moins la moitié (arrondie au-dessus)
  /// de gens qui travaillent dans le lieu.
  List<String> _metiers(List<String> metiers, int n) {
    final source = metiers.isEmpty ? banque.metiersGeneriques : metiers;
    final travail = [for (final m in source) if (!banque.dePassage(m)) m]..shuffle(_rng);
    final passage = [for (final m in source) if (banque.dePassage(m)) m]..shuffle(_rng);
    final minimum = (n + 1) ~/ 2;
    final choisis = <String>[...travail.take(minimum)];
    final reste = [...travail.skip(minimum), ...passage]..shuffle(_rng);
    choisis.addAll(reste.take(n - choisis.length));
    // Plus de comédiens que de métiers : on reprend la liste.
    while (choisis.length < n && source.isNotEmpty) {
      choisis.add(_un(source));
    }
    while (choisis.length < n) {
      choisis.add('');
    }
    return choisis..shuffle(_rng);
  }

  LienTire? _lien(int a, int b, {required bool leger, String? sauf}) {
    final source = leger ? banque.relationsLegeres : banque.relations;
    final types = [
      for (final t in TypeRelation.values)
        if ((source[t] ?? const []).isNotEmpty) t,
    ];
    if (types.isEmpty) return null;
    final type = _un(types);
    var modeles = [for (final m in source[type]!) if (m.texte != sauf) m];
    if (modeles.isEmpty) modeles = source[type]!;
    // Le premier de la relation est tiré au hasard (le père ou la fille).
    final inverser = _rng.nextBool();
    return LienTire(a: inverser ? b : a, b: inverser ? a : b, type: type, modele: _un(modeles), leger: leger);
  }
}
