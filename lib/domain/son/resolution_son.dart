/// Ce que le pack contient vraiment, et la résolution d'une musique ou d'un
/// son des rituels à partir du manifeste. Tout est en Dart pur (aucun lecteur, aucun
/// disque) : l'index est une simple liste de chemins relatifs.
library;

import 'dart:math';

import 'manifeste_audio.dart';
import 'nfc.dart';

/// Extensions audio reconnues dans le pack.
const Set<String> kExtensionsAudio = {'.mp3', '.m4a', '.ogg', '.wav', '.aac', '.flac', '.opus'};

/// Vrai si [chemin] est un fichier audio (d'après son extension).
bool estAudio(String chemin) {
  final i = chemin.lastIndexOf('.');
  return i > 0 && kExtensionsAudio.contains(chemin.substring(i).toLowerCase());
}

/// Les fichiers présents dans le pack importé, chemins relatifs à sa racine
/// (séparateur « / »), tels qu'écrits sur le disque. Les comparaisons se font
/// en NFC : un nom venu de macOS (NFD) retrouve son nom attendu.
class IndexPack {
  IndexPack(Iterable<String> chemins) : chemins = List.unmodifiable(sansDoublonsMp3(chemins.where(estAudio))) {
    for (final c in this.chemins) {
      final n = nfc(c);
      _parNfc[n] = c;
      final i = n.lastIndexOf('/');
      final dossier = i < 0 ? '' : n.substring(0, i);
      final nom = n.substring(i + 1);
      (_parDossier[dossier] ??= []).add(c);
      (_parNom[nom] ??= []).add(c);
      (_parSouche[_souche(nom)] ??= []).add(c);
    }
    for (final l in _parDossier.values) {
      l.sort(_ordreCandidats);
    }
  }

  /// Un pack vide (rien d'importé).
  static final IndexPack vide = IndexPack(const []);

  final List<String> chemins;
  final Map<String, String> _parNfc = {};
  final Map<String, List<String>> _parDossier = {};
  final Map<String, List<String>> _parNom = {};
  final Map<String, List<String>> _parSouche = {};

  /// Le nom sans son extension audio (« Destiny Intro 02 - Avion en vol »).
  static String _souche(String nom) {
    final i = nom.lastIndexOf('.');
    return i > 0 && kExtensionsAudio.contains(nom.substring(i).toLowerCase()) ? nom.substring(0, i) : nom;
  }

  bool get estVide => chemins.isEmpty;

  /// Le chemin réel de [chemin] (comparé en NFC), s'il est dans le pack. À
  /// défaut, le même fichier avec une autre extension audio, dans le même
  /// dossier (une musique passée du .m4a au MP3).
  String? trouver(String chemin) {
    final n = nfc(chemin);
    final exact = _parNfc[n];
    if (exact != null) return exact;
    final i = n.lastIndexOf('/');
    final dossier = i < 0 ? '' : n.substring(0, i + 1);
    for (final c in _parSouche[_souche(n.substring(i + 1))] ?? const <String>[]) {
      if (nfc(c).startsWith(dossier) && !nfc(c).substring(dossier.length).contains('/')) return c;
    }
    return null;
  }

  /// Un fichier nommé [nom] n'importe où sous [racine] (recherche récursive).
  /// À défaut, le même nom avec une autre extension audio : un
  /// « Destiny Intro 21 - Navire de croisière.m4a » téléchargé de Suno vaut
  /// le « .mp3 » attendu.
  String? trouverNom(String nom, {required String racine}) {
    final r = '${nfc(racine)}/';
    for (final c in _parNom[nfc(nom)] ?? const <String>[]) {
      if (nfc(c).startsWith(r)) return c;
    }
    for (final c in _parSouche[_souche(nfc(nom))] ?? const <String>[]) {
      if (nfc(c).startsWith(r)) return c;
    }
    return null;
  }

  /// Les fichiers d'un dossier (directement dedans), dans l'ordre des
  /// candidats : « 1 - … », « 2 - … », puis les autres par nom.
  List<String> dossier(String dossier) => List.unmodifiable(_parDossier[nfc(dossier)] ?? const <String>[]);

  static int _numero(String chemin) {
    final nom = chemin.substring(chemin.lastIndexOf('/') + 1);
    final m = RegExp(r'^(\d+)').firstMatch(nom);
    return m == null ? 1 << 30 : int.parse(m.group(1)!);
  }

  static int _ordreCandidats(String a, String b) {
    final n = _numero(a).compareTo(_numero(b));
    return n != 0 ? n : nfc(a).compareTo(nfc(b));
  }
}

/// Les [chemins] sans les doublons d'un MP3 : quand « X.mp3 » et « X.m4a »
/// (ou une autre extension audio) sont côte à côte dans le même dossier, seul
/// le MP3 est gardé.
List<String> sansDoublonsMp3(Iterable<String> chemins) {
  final liste = chemins.toList();
  String souche(String c) {
    final n = nfc(c);
    final i = n.lastIndexOf('.');
    return (i > n.lastIndexOf('/') ? n.substring(0, i) : n).toLowerCase();
  }

  final mp3 = {
    for (final c in liste)
      if (c.toLowerCase().endsWith('.mp3')) souche(c),
  };
  return [
    for (final c in liste)
      if (c.toLowerCase().endsWith('.mp3') || !mp3.contains(souche(c))) c,
  ];
}

/// Comment la musique d'un acte a été trouvée.
enum OrigineMusique {
  /// Le fichier qui porte le nom attendu pour ce lieu (musique propre).
  nomAttendu,

  /// Le fichier indiqué par le manifeste.
  manifeste,

  /// La musique du lieu de référence de la famille.
  famille,

  /// Rien : silence.
  aucune,
}

/// Le résultat d'une résolution de musique.
class MusiqueResolue {
  const MusiqueResolue(this.chemin, this.origine);

  static const MusiqueResolue aucune = MusiqueResolue(null, OrigineMusique.aucune);

  /// Chemin réel dans le pack (null : silence).
  final String? chemin;
  final OrigineMusique origine;

  /// Vrai si la musique est propre au lieu (pas un repli sur la famille).
  bool get propre => origine == OrigineMusique.nomAttendu;
}

/// La musique de [lieuId] pour [acte] (1 à 4), dans cet ordre : le nom
/// attendu cherché partout dans les musiques, puis le fichier du manifeste,
/// puis la musique de la famille, sinon rien. Sans [repliFamille], une
/// musique de famille n'est jamais prise.
MusiqueResolue resoudreMusique(
  ManifesteAudio m,
  IndexPack index,
  String lieuId,
  int acte, {
  bool repliFamille = true,
}) {
  final lieu = m.lieux[lieuId];
  if (lieu == null) return MusiqueResolue.aucune;
  final attendu = lieu.nomsAttendus[acte];
  if (attendu != null) {
    final c = index.trouverNom(attendu, racine: m.dossierMusiques);
    if (c != null) return MusiqueResolue(c, OrigineMusique.nomAttendu);
  }
  final duManifeste = lieu.musiques[acte];
  if (duManifeste != null && (repliFamille || duManifeste.source == SourceMusique.lieu)) {
    final c = index.trouver(duManifeste.fichier);
    if (c != null) {
      return MusiqueResolue(
          c, duManifeste.source == SourceMusique.lieu ? OrigineMusique.manifeste : OrigineMusique.famille);
    }
  }
  if (!repliFamille) return MusiqueResolue.aucune;
  final ref = m.familles[lieu.famille]?.lieuReference;
  if (ref == null || ref == lieuId) return MusiqueResolue.aucune;
  final r = resoudreMusique(m, index, ref, acte, repliFamille: false);
  return r.chemin == null ? MusiqueResolue.aucune : MusiqueResolue(r.chemin, OrigineMusique.famille);
}

/// Le groupe de musique d'un fichier du pack : le lieu de référence qui donne
/// son nom au dossier (« Musiques Destiny/Transports - Navire de croisière/… »
/// → « Navire de croisière »). Deux lieux du même groupe jouent la même
/// musique. Null pour un fichier posé à la racine.
String? groupeMusique(String chemin) {
  final parties = nfc(chemin).split('/');
  if (parties.length < 3) return null;
  final dossier = parties[parties.length - 2];
  final i = dossier.indexOf(' - ');
  return i < 0 ? dossier : dossier.substring(i + 3);
}

/// Les fichiers candidats d'un son des rituels ([code]) présents dans le
/// pack : ceux posés à la racine du dossier des bruitages dont le nom
/// commence comme le veut le manifeste (vide : aucun fichier).
List<String> candidatsSon(ManifesteAudio m, IndexPack index, String code) {
  final son = m.sons[code];
  if (son == null) return const [];
  return [
    for (final c in index.dossier(m.dossierBruitages))
      if (son.reconnait(c.substring(c.lastIndexOf('/') + 1))) c,
  ];
}

/// Un son des rituels prêt à jouer.
class SonResolu {
  const SonResolu({required this.code, required this.chemin});

  final String code;

  /// Chemin réel dans le pack.
  final String chemin;
}

/// Un fichier de [code], tiré au hasard parmi ses candidats (null : aucun).
SonResolu? resoudreCode(ManifesteAudio m, IndexPack index, String code, {Random? hasard}) {
  final candidats = candidatsSon(m, index, code);
  if (candidats.isEmpty) return null;
  final i = candidats.length == 1 ? 0 : (hasard ?? Random()).nextInt(candidats.length);
  return SonResolu(code: code, chemin: candidats[i]);
}

/// Ce que le pack importé couvre.
class BilanPack {
  const BilanPack({
    required this.fichiers,
    required this.lieuxPropres,
    required this.lieuxFamille,
    required this.lieuxSansMusique,
    required this.sons,
  });

  final int fichiers;

  /// Lieux dont les 4 actes ont leur musique propre.
  final List<String> lieuxPropres;

  /// Lieux dont au moins un acte se rabat sur la musique de la famille.
  final List<String> lieuxFamille;

  /// Lieux dont au moins un acte reste muet.
  final List<String> lieuxSansMusique;

  /// Le nombre de fichiers de chaque son des rituels (0 : il manque).
  final Map<String, int> sons;

  /// Les sons des rituels sans aucun fichier.
  List<String> get sonsManquants => [
        for (final e in sons.entries)
          if (e.value == 0) e.key,
      ];

  static BilanPack calculer(ManifesteAudio m, IndexPack index, {bool repliFamille = true}) {
    final propres = <String>[], famille = <String>[], muets = <String>[];
    for (final lieu in m.lieux.values) {
      final r = [for (var a = 1; a <= 4; a++) resoudreMusique(m, index, lieu.id, a, repliFamille: repliFamille)];
      if (r.any((x) => x.chemin == null)) {
        muets.add(lieu.id);
      } else if (r.every((x) => x.origine == OrigineMusique.nomAttendu || x.origine == OrigineMusique.manifeste)) {
        propres.add(lieu.id);
      } else {
        famille.add(lieu.id);
      }
    }
    return BilanPack(
      fichiers: index.chemins.length,
      lieuxPropres: propres,
      lieuxFamille: famille,
      lieuxSansMusique: muets,
      sons: {for (final code in m.sons.keys) code: candidatsSon(m, index, code).length},
    );
  }
}

/// Nom du manifeste quand il voyage avec le pack (dossier « Pack audio
/// DestinyStory » du NAS) : importé, il remplace celui de l'appli s'il est
/// au moins aussi récent.
const String kNomManifestePack = 'destiny_audio_manifest.json';

/// Où ranger, dans le pack, le fichier [source] d'un dossier ou d'un zip
/// importé. Les musiques gardent leur arborescence sous le dossier des
/// musiques. Les sons des rituels sont posés à plat à la racine du dossier
/// des bruitages : seuls ceux dont le nom correspond à un son du manifeste
/// sont pris (pas la copie du Storm, pas les sous-dossiers comme
/// `_to_delete`). Rend null pour tout le reste (autres dossiers, fichiers qui
/// ne sont pas de l'audio, dossiers à ignorer).
String? cheminDansPack(ManifesteAudio m, String source) {
  final parties = source.replaceAll('\\', '/').split('/').where((p) => p.isNotEmpty && p != '.').toList();
  if (parties.any((p) => p == '..' || p.startsWith('__MACOSX') || p == kDossierAEffacer)) return null;
  if (parties.isNotEmpty && parties.last.startsWith('._')) return null;
  final musiques = nfc(m.dossierMusiques), bruitages = nfc(m.dossierBruitages);
  final debut = parties.indexWhere((p) => nfc(p) == musiques || nfc(p) == bruitages);
  if (debut < 0) return null;
  final relatif = parties.sublist(debut).join('/');
  if (!estAudio(relatif)) return null;
  if (nfc(parties[debut]) == bruitages) {
    // À plat : le fichier directement dans « Bruitages », reconnu par son nom.
    if (parties.length - debut != 2 || m.sonDuFichier(parties.last) == null) return null;
  }
  final n = nfc(relatif);
  for (final ignore in m.aIgnorer) {
    final i = nfc(ignore);
    if (n == i || n.startsWith('$i/')) return null;
  }
  return relatif;
}

/// Le dossier des anciens fichiers, ignoré à l'import.
const String kDossierAEffacer = '_to_delete';
