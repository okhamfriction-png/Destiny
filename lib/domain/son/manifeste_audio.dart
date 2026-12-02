/// Le manifeste du pack audio du spectacle (`assets/data/destiny_audio.json`).
///
/// C'est la carte du pack : quelle musique pour quel lieu et quel acte, et
/// les quelques sons des rituels (rires du DESTINY n°2, survivants, cloche
/// de fin d'exercice). Il n'y a plus aucun bruitage. Les fichiers eux-mêmes
/// ne sont pas dans l'appli : ils sont importés à part (voir `PackAudio`).
/// Tous les chemins sont relatifs à la racine du pack (le dossier Spectacle
/// du NAS).
library;

import 'nfc.dart';

/// Un son des rituels : un code (« SURVIVANTS_2 ») et le début du nom de ses
/// fichiers, posés à plat à la racine du dossier des bruitages (« Survivants
/// 2 »). Tous les fichiers dont le nom commence ainsi sont ses candidats :
/// l'appli en tire un au hasard.
class SonPack {
  const SonPack({required this.code, required this.nom, required this.debut});

  final String code;
  final String nom;

  /// Le début du nom des fichiers (sans tenir compte des majuscules).
  final String debut;

  /// Vrai si le fichier [nom] (sans son dossier) est un candidat de ce son.
  bool reconnait(String nom) => nfc(nom).toLowerCase().startsWith(nfc(debut).toLowerCase());
}

/// D'où vient la musique d'un acte, selon le manifeste.
enum SourceMusique {
  /// Composée pour ce lieu.
  lieu,

  /// Celle du lieu de référence de la famille.
  famille;

  static SourceMusique depuisTexte(String? s) => s == 'lieu' ? lieu : famille;
}

/// La musique d'un acte d'un lieu, telle que le manifeste la donne.
class MusiqueActe {
  const MusiqueActe({required this.fichier, this.dureeS, required this.source});

  final String fichier;
  final double? dureeS;
  final SourceMusique source;
}

/// Un lieu du spectacle (les ids sont ceux de `locations.json`).
class LieuPack {
  const LieuPack({
    required this.id,
    required this.nom,
    required this.numero,
    required this.famille,
    required this.nomsAttendus,
    required this.musiques,
  });

  final String id;
  final String nom;
  final int numero;
  final String famille;

  /// Le nom de fichier attendu pour chaque acte (1 à 4) : une musique propre
  /// déposée plus tard sous ce nom est prise d'office.
  final Map<int, String> nomsAttendus;
  final Map<int, MusiqueActe> musiques;
}

/// Une famille de lieux et son lieu de référence.
class FamillePack {
  const FamillePack({required this.nom, required this.lieuReference, required this.lieux});

  final String nom;
  final String lieuReference;
  final List<String> lieux;
}

/// Le manifeste complet.
class ManifesteAudio {
  const ManifesteAudio({
    required this.version,
    required this.dossierMusiques,
    required this.dossierBruitages,
    required this.aIgnorer,
    required this.familles,
    required this.lieux,
    required this.sons,
  });

  final int version;
  final String dossierMusiques;
  final String dossierBruitages;
  final List<String> aIgnorer;
  final Map<String, FamillePack> familles;
  final Map<String, LieuPack> lieux;
  final Map<String, SonPack> sons;

  /// Le son dont [nom] (un fichier à la racine des bruitages) est un
  /// candidat (null : aucun, le fichier n'est pas pris).
  SonPack? sonDuFichier(String nom) {
    for (final s in sons.values) {
      if (s.reconnait(nom)) return s;
    }
    return null;
  }

  static Map<int, T> _parActe<T>(Object? j, T Function(Object?) f) => {
        for (final e in (j as Map<String, dynamic>? ?? const {}).entries)
          if (int.tryParse(e.key) != null) int.parse(e.key): f(e.value),
      };

  factory ManifesteAudio.depuisJson(Map<String, dynamic> j) {
    final dossiers = j['dossiers'] as Map<String, dynamic>? ?? const {};
    final familles = <String, FamillePack>{
      for (final e in (j['familles'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: FamillePack(
          nom: e.key,
          lieuReference: (e.value as Map)['lieu_reference'] as String,
          lieux: [for (final x in ((e.value as Map)['lieux'] as List? ?? const [])) '$x'],
        ),
    };
    final lieux = <String, LieuPack>{
      for (final e in (j['lieux'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: LieuPack(
          id: e.key,
          nom: (e.value as Map)['nom'] as String,
          numero: ((e.value as Map)['numero'] as num).toInt(),
          famille: (e.value as Map)['famille'] as String,
          nomsAttendus: _parActe((e.value as Map)['noms_attendus'], (x) => '$x'),
          musiques: _parActe((e.value as Map)['musiques'], (x) {
            final m = x as Map<String, dynamic>;
            return MusiqueActe(
              fichier: m['fichier'] as String,
              dureeS: (m['duree_s'] as num?)?.toDouble(),
              source: SourceMusique.depuisTexte(m['source'] as String?),
            );
          }),
        ),
    };
    final sons = <String, SonPack>{
      for (final e in (j['sons'] as Map<String, dynamic>? ?? const {}).entries)
        if ((e.value as Map)['debut'] case final String debut when debut.trim().isNotEmpty)
          e.key: SonPack(code: e.key, nom: (e.value as Map)['nom'] as String? ?? e.key, debut: debut),
    };
    return ManifesteAudio(
      version: (j['version'] as num?)?.toInt() ?? 1,
      dossierMusiques: dossiers['musiques'] as String? ?? 'Musiques Destiny',
      dossierBruitages: dossiers['bruitages'] as String? ?? 'Bruitages',
      aIgnorer: [for (final x in (dossiers['a_ignorer'] as List? ?? const [])) '$x'],
      familles: familles,
      lieux: lieux,
      sons: sons,
    );
  }
}
