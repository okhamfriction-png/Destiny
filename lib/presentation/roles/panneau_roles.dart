import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/exercices/conduite_exercice.dart';
import '../../application/roles/banques_store.dart';
import '../../application/roles/roles_controller.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/repositories/catalog_store.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../exercices/conduite_vues.dart';
import '../exercices/reglages_compacts.dart';
import '../theme/destiny_theme.dart';
import 'cartes_duos.dart';

export 'cartes_duos.dart';

/// Un lieu pour le tirage des rôles : son nom et ses rôles.
class LieuPourRoles {
  const LieuPourRoles(this.nom, this.roles);

  final String nom;
  final List<String> roles;
}

/// Les lieux de l'appli avec leurs rôles : ceux du catalogue (modifiables
/// dans l'éditeur des lieux), sinon ceux de la grammaire.
Future<List<LieuPourRoles>> lieuxPourRoles(CatalogStore? catalogue, Grammaire g) async {
  if (catalogue != null) {
    try {
      final lieux = await catalogue.getLocations();
      final actifs = [for (final l in lieux) if (l.actif) LieuPourRoles(l.name, l.roles)];
      if (actifs.isNotEmpty) return actifs;
    } catch (_) {}
  }
  return [for (final l in g.lieux) LieuPourRoles(l.nom, l.roles)];
}

/// Les rôles tirés : le nombre de joueurs, puis une carte par duo (les deux
/// prénoms et leurs rôles, la relation, la situation), chacun avec de quoi
/// relancer un seul élément ; « Tout relancer », l'annonce et les règles.
/// Tout est figé (cadenas) une fois le jeu lancé.
class PanneauRoles extends StatelessWidget {
  const PanneauRoles({
    super.key,
    required this.controleur,
    this.reglerNombre = true,
    this.nombreMin = 1,
    this.nombreMax = 8,
    this.nomsJoueurs = const [],
    this.conduite,
    this.epure = false,
  });

  final RolesController controleur;
  final bool reglerNombre;

  /// Dans un exercice : rien que les rôles et « Tout relancer », au milieu
  /// (ni annonce en grand, ni règles de la relation).
  final bool epure;
  final int nombreMin;
  final int nombreMax;

  /// Le nom du comédien de chaque rôle (au spectacle), sinon « Comédien n ».
  final List<String> nomsJoueurs;

  /// Les archétypes annoncés avec les rôles, s'il y en a.
  final ConduiteExercice? conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('roles.$x', v);
    return ListenableBuilder(
      listenable: Listenable.merge([controleur, conduite]),
      builder: (context, _) {
        final r = controleur;
        final tirage = r.tirage;
        final fige = r.verrouille;
        String joueur(int i) =>
            i < nomsJoueurs.length && nomsJoueurs[i].trim().isNotEmpty ? nomsJoueurs[i] : k('joueur', {'n': '${i + 1}'});
        // Le nom du comédien ne s'affiche que s'il en a un vrai (au spectacle).
        String? nom(int i) => i < nomsJoueurs.length && nomsJoueurs[i].trim().isNotEmpty ? nomsJoueurs[i] : null;
        final plusieurs = tirage.duos.length + (tirage.seul == null ? 0 : 1) > 1;
        final relancer = FilledButton.tonalIcon(
          key: const ValueKey('roles_tout_relancer'),
          onPressed: r.lieu.isEmpty && tirage.estVide
              ? null
              : () {
                  r.tirer();
                  conduite?.tirerArchetypes();
                },
          icon: const Icon(Icons.shuffle_rounded),
          label: Text(k('tout_relancer')),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (fige) const CadenasRoles(),
          if (reglerNombre && !fige)
            Row(children: [
              const PastilleIcone(Icons.groups_rounded, couleur: DestinyCouleurs.rose, taille: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(k('joueurs'),
                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w700, color: c.texte)),
              ),
              IconButton(
                key: const ValueKey('roles_moins'),
                tooltip: k('moins'),
                onPressed: r.nombre > nombreMin ? () => r.changerNombre(r.nombre - 1) : null,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Text('${r.nombre}',
                  key: const ValueKey('roles_nombre'),
                  style: TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800, color: c.texte)),
              IconButton(
                key: const ValueKey('roles_plus'),
                tooltip: k('plus'),
                onPressed: r.nombre < nombreMax ? () => r.changerNombre(r.nombre + 1) : null,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ]),
          if (reglerNombre && !fige) const SizedBox(height: 8),
          if (tirage.estVide)
            Paragraphe(k('vide'), italique: true)
          else ...[
            if (r.lieuSansSituation)
              Paragraphe(k('sans_situation'), key: const ValueKey('sans_situation'), italique: true),
            for (var d = 0; d < tirage.duos.length; d++)
              _CarteDuo(
                  key: ValueKey('duo_$d'),
                  controleur: r,
                  duo: d,
                  joueur: joueur,
                  nom: nom,
                  titre: plusieurs,
                  conduite: conduite),
            if (tirage.seul != null)
              _CarteDuo(
                  key: const ValueKey('duo_seul'), controleur: r, joueur: joueur, nom: nom, titre: true, conduite: conduite),
          ],
          if (epure) ...[
            // Au milieu, et discret : « Lancer » reste le seul bouton plein.
            if (!fige)
              Center(
                child: OutlinedButton.icon(
                  key: const ValueKey('roles_tout_relancer'),
                  onPressed: relancer.onPressed,
                  icon: const Icon(Icons.shuffle_rounded),
                  label: Text(k('tout_relancer')),
                ),
              ),
          ] else ...[
            const SizedBox(height: 4),
            Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (!fige) relancer,
              if (!tirage.estVide)
                OutlinedButton.icon(
                  key: const ValueKey('roles_annonce'),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => AnnonceRolesScreen(controleur: r, conduite: conduite))),
                  icon: const Icon(Icons.campaign_outlined),
                  label: Text(k('annonce')),
                ),
              TextButton.icon(
                key: const ValueKey('roles_regles'),
                onPressed: () => ouvrirReglesRelation(context),
                icon: const Icon(Icons.help_outline_rounded),
                label: Text(k('regles_titre')),
              ),
            ]),
          ],
        ]);
      },
    );
  }
}

/// Une couleur par comédien, pour les repérer d'un coup d'œil.
const List<Color> kCouleursComediens = [
  DestinyCouleurs.rose,
  DestinyCouleurs.turquoise,
  DestinyCouleurs.ciel,
  DestinyCouleurs.ambre,
  DestinyCouleurs.lavande,
  DestinyCouleurs.corail,
  DestinyCouleurs.cyan,
  DestinyCouleurs.ia,
];

/// « Rôles verrouillés jusqu'à la fin ».
class CadenasRoles extends StatelessWidget {
  const CadenasRoles({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Container(
      key: const ValueKey('roles_cadenas'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.selection, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.lock_rounded, color: c.titre),
        const SizedBox(width: 10),
        Expanded(
          child: Text(context.textes.t('roles.verrouilles'),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texte)),
        ),
      ]),
    );
  }
}

/// La carte d'un duo (ou du joueur seul, [duo] null) : ses comédiens (une
/// pastille de couleur, le prénom en grand, le rôle), puis ce qui les lie
/// et ce qui se passe. Chaque élément se relance d'une touche ; le genre et
/// l'origine du prénom sont dans les filtres du comédien.
class _CarteDuo extends StatelessWidget {
  const _CarteDuo({
    super.key,
    required this.controleur,
    required this.joueur,
    required this.nom,
    required this.titre,
    this.duo,
    this.conduite,
  });

  final RolesController controleur;
  final int? duo;
  final String Function(int) joueur;
  final String? Function(int) nom;

  /// « Duo 1 », « Seul en scène » : inutile quand il n'y a qu'un duo.
  final bool titre;
  final ConduiteExercice? conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('roles.$x', v);
    final r = controleur;
    final tirage = r.tirage;
    final d = duo;
    final fige = r.verrouille;
    final actif = d != null && r.duoActif == d;
    Widget relance(String cle, String quoi, VoidCallback f) => fige
        ? const SizedBox(width: 8)
        : IconButton(
            key: ValueKey(cle),
            tooltip: k('relancer_$quoi'),
            visualDensity: VisualDensity.compact,
            onPressed: f,
            icon: Icon(Icons.refresh_rounded, size: 21, color: c.texteSecondaire),
          );
    Widget comedien(int i) {
      final role = tirage.roles[i];
      final couleur = kCouleursComediens[i % kCouleursComediens.length];
      final filtre = (i < r.genres.length && r.genres[i] != GenreDemande.peuImporte) ||
          (i < r.origines.length && r.origines[i] != OriginePrenom.occidental);
      return Row(key: ValueKey('role_$i'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Le profil, à gauche du prénom : femme ou homme, d'une touche (un
        // prénom de l'autre genre est tiré aussitôt). « Peu importe » et
        // l'origine restent dans les filtres.
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Tooltip(
            message: k(role.feminin ? 'genre_vers_m' : 'genre_vers_f'),
            child: InkResponse(
              key: ValueKey('profil_$i'),
              radius: 22,
              onTap: fige
                  ? null
                  : () => r.changerGenre(i, role.feminin ? GenreDemande.masculin : GenreDemande.feminin),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
                child: Icon(role.feminin ? Icons.female_rounded : Icons.male_rounded,
                    key: ValueKey('profil_${i}_${role.feminin ? 'f' : 'm'}'), size: 24, color: c.surOr),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (nom(i) case final x?)
              Text(x,
                  style: TextStyle(
                      fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: c.texteSecondaire)),
            Row(children: [
              Expanded(
                child: Text(role.prenom,
                    key: ValueKey('prenom_$i'),
                    style: TextStyle(
                        fontFamily: kPoliceTitres, fontSize: 24, height: 1.15, fontWeight: FontWeight.w900, color: c.texte)),
              ),
              if (!fige)
                IconButton(
                  key: ValueKey('filtres_$i'),
                  tooltip: k('filtres'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ouvrirFiltresPrenom(context, r, i, joueur(i)),
                  icon: Icon(Icons.tune_rounded, size: 21, color: filtre ? c.accent(couleur) : c.texteSecondaire),
                ),
              relance('relancer_prenom_$i', 'prenom', () => r.relancerPrenom(i)),
            ]),
            Row(children: [
              Expanded(
                child: Text(role.roleAccorde.isEmpty ? '—' : role.roleAccorde,
                    key: ValueKey('metier_$i'),
                    style: TextStyle(
                        fontFamily: kPoliceTexte, fontSize: 16.5, fontWeight: FontWeight.w600, color: c.accent(couleur))),
              ),
              relance('relancer_metier_$i', 'role', () => r.relancerRole(i)),
            ]),
            if (conduite case final x? when !x.secret)
              if (x.archetypeVisible(i) case final a?)
                Row(children: [
                  Expanded(child: LigneArchetype(key: ValueKey('archetype_$i'), nom: '', archetype: a, taille: 16.5)),
                  relance('relancer_archetype_$i', 'archetype', () => x.relancerArchetype(i)),
                ]),
          ]),
        ),
      ]);
    }

    final relation = d == null ? '' : phraseRelationDuo(context, tirage, d);
    final type = d == null ? null : tirage.duos[d].type;
    final situation = d == null ? '' : tirage.duos[d].situation;
    Widget ligne(IconData icone, Color couleur, Widget texte, Widget apres) =>
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 4, right: 16),
            child: Icon(icone, size: 24, color: c.accent(couleur)),
          ),
          Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: texte)),
          apres,
        ]);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: decorCarte(c, rayon: 16, bordure: actif ? c.titre : null, largeur: actif ? 3 : 1.5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (titre || actif) ...[
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (titre)
              Text((d == null ? k('seul') : k('duo', {'n': '${d + 1}'})).toUpperCase(),
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 12.5,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w800,
                      color: c.titre)),
            if (actif)
              Text(k('a_vous'),
                  key: const ValueKey('duo_actif'),
                  style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w800, color: c.titre)),
          ]),
          const SizedBox(height: 6),
        ],
        comedien(d == null ? tirage.seul! : 2 * d),
        if (d != null) ...[
          const SizedBox(height: 10),
          comedien(2 * d + 1),
          Divider(color: c.filet, endIndent: 8, height: 22),
          ligne(
            switch (type) {
              TypeRelation.famille => Icons.family_restroom_rounded,
              TypeRelation.travail => Icons.work_rounded,
              _ => Icons.handshake_rounded,
            },
            DestinyCouleurs.ambre,
            Text.rich(
              TextSpan(children: [
                if (type != null)
                  TextSpan(
                      text: '${libelleTypeRelation(context, type)} · ',
                      style: TextStyle(fontWeight: FontWeight.w800, color: c.titre)),
                TextSpan(text: relation),
              ]),
              key: ValueKey('lien_$d'),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15.5, height: 1.35, color: c.texte),
            ),
            relance('relancer_lien_$d', 'relation', () => r.relancerRelation(d)),
          ),
          if (r.avecSituation && !r.lieuSansSituation) ...[
            const SizedBox(height: 8),
            ligne(
              Icons.bolt_rounded,
              DestinyCouleurs.corail,
              Text(
                // L'éclair dit déjà « situation » : la phrase seule.
                situation.isEmpty ? k('sans_situation_paire') : situation,
                key: ValueKey('situation_$d'),
                style: TextStyle(
                    fontFamily: kPoliceTexte,
                    fontSize: 15.5,
                    height: 1.35,
                    fontStyle: situation.isEmpty ? FontStyle.italic : FontStyle.normal,
                    color: c.texte),
              ),
              relance('relancer_situation_$d', 'situation', () => r.relancerSituation(d)),
            ),
          ],
        ],
      ]),
    );
  }
}

/// Les filtres du prénom d'un comédien : F, M ou peu importe, et l'origine
/// (occidental par défaut). Un autre choix retire son prénom tout de suite.
Future<void> ouvrirFiltresPrenom(BuildContext context, RolesController r, int i, String titre) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListenableBuilder(
        listenable: r,
        builder: (context, _) {
          final t = context.textes;
          final c = context.destiny;
          String k(String x) => t.t('roles.$x');
          if (i >= r.tirage.roles.length || i >= r.genres.length) return const SizedBox.shrink();
          final couleur = kCouleursComediens[i % kCouleursComediens.length];
          final origine = i < r.origines.length ? r.origines[i] : OriginePrenom.occidental;
          Widget surtitre(String x) => Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 8),
                child: Text(x.toUpperCase(),
                    style: TextStyle(
                        fontFamily: kPoliceTexte,
                        fontSize: 12.5,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800,
                        color: c.texteSecondaire)),
              );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(titre,
                    style: TextStyle(
                        fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: c.texteSecondaire)),
                Text(r.tirage.roles[i].prenom,
                    key: ValueKey('filtres_prenom_$i'),
                    style: TextStyle(
                        fontFamily: kPoliceTitres, fontSize: 26, fontWeight: FontWeight.w900, color: c.accent(couleur))),
                surtitre(k('genre_titre')),
                SegmentedButton<GenreDemande>(
                  key: ValueKey('genre_$i'),
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
                    textStyle: WidgetStatePropertyAll(
                        TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, fontWeight: FontWeight.w700)),
                  ),
                  segments: [
                    for (final (g, cle) in const [
                      (GenreDemande.feminin, 'genre_f'),
                      (GenreDemande.masculin, 'genre_m'),
                      (GenreDemande.peuImporte, 'genre_x'),
                    ])
                      ButtonSegment(value: g, label: Text(k(cle), maxLines: 1, softWrap: false)),
                  ],
                  selected: {r.genres[i]},
                  onSelectionChanged: (s) => r.changerGenre(i, s.first),
                ),
                surtitre(k('origine_titre')),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final o in OriginePrenom.values)
                    ChoiceChip(
                      key: ValueKey('origine_${i}_${o.name}'),
                      label: Text(t.t('roles.origine.${o.name}')),
                      selected: origine == o,
                      showCheckmark: false,
                      selectedColor: c.teinte(couleur),
                      side: BorderSide(color: origine == o ? c.accent(couleur) : c.filet),
                      onSelected: (_) => r.changerOrigine(i, o),
                    ),
                ]),
              ]),
            ),
          );
        },
      ),
    );

/// Le champ du lieu dans la barre d'un exercice : serré, pour laisser la
/// place au nom.
InputDecoration decorChampLieu() =>
    const InputDecoration(isDense: true, contentPadding: EdgeInsets.fromLTRB(12, 10, 4, 10));

/// Le nom du lieu choisi, dans son champ : sur deux lignes s'il est long
/// (« Restaurant gastronomique »).
class NomLieuChoisi extends StatelessWidget {
  const NomLieuChoisi(this.nom, {super.key});

  final String nom;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Text(nom,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: nom.length > 14 ? const TextStyle(fontSize: 13.5, height: 1.1) : null),
      );
}

/// Le choix du lieu pour les rôles : le lieu choisi dans la liste, et à sa
/// droite un lieu tapé à la main (rôles de secours) et le dé, qui en tire
/// un autre.
class ChoixLieuRoles extends StatefulWidget {
  const ChoixLieuRoles({
    super.key,
    required this.lieux,
    required this.lieu,
    required this.onLieu,
    this.tirerAuDebut = true,
    this.libre = true,
    this.verrouille = false,
    this.hasard,
    this.apres = const [],
  });

  /// Les icônes à droite du dé (la musique, la durée) : la barre d'un
  /// exercice. Avec elles, pas de pastille devant le lieu.
  final List<Widget> apres;

  final List<LieuPourRoles> lieux;
  final String lieu;
  final ValueChanged<LieuPourRoles> onLieu;

  /// Tire un lieu à l'ouverture s'il n'y en a pas.
  final bool tirerAuDebut;

  /// On peut taper un lieu à la main.
  final bool libre;
  final bool verrouille;
  final Random? hasard;

  @override
  State<ChoixLieuRoles> createState() => _ChoixLieuRolesState();
}

class _ChoixLieuRolesState extends State<ChoixLieuRoles> {
  late final Random _rng = widget.hasard ?? Random();

  @override
  void initState() {
    super.initState();
    if (widget.tirerAuDebut && widget.lieu.isEmpty && widget.lieux.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tirer();
      });
    }
  }

  void _tirer() {
    final autres = [for (final l in widget.lieux) if (l.nom != widget.lieu) l];
    final source = autres.isEmpty ? widget.lieux : autres;
    if (source.isEmpty) return;
    widget.onLieu(source[_rng.nextInt(source.length)]);
  }

  /// « Taper un lieu… », en tête de la liste.
  static const _libre = '\u0000libre';
  int _rev = 0;

  Future<void> _taper() async {
    final t = context.textes;
    final ctrl = TextEditingController();
    final nom = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.t('roles.lieu_libre')),
        content: TextField(
          key: const ValueKey('champ_lieu_libre'),
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: t.t('roles.lieu_libre_aide')),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t.t('roles.annuler'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: Text(t.t('roles.valider'))),
        ],
      ),
    );
    ctrl.dispose();
    if (nom == null || nom.trim().isEmpty) return;
    final connu = widget.lieux.where((l) => l.nom.toLowerCase() == nom.trim().toLowerCase()).firstOrNull;
    widget.onLieu(connu ?? LieuPourRoles(nom.trim(), const []));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final noms = [for (final l in widget.lieux) l.nom];
    final valeur = noms.contains(widget.lieu) ? widget.lieu : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.lieu.isNotEmpty && valeur == null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(widget.lieu,
              style: TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800, color: c.texte)),
        ),
      Row(children: [
        if (widget.apres.isEmpty) ...[
          Tooltip(
            message: t.t('roles.lieu'),
            child: const PastilleIcone(Icons.place_rounded, couleur: DestinyCouleurs.turquoise, taille: 44),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: KeyedSubtree(
            // La liste suit le lieu tiré.
            key: ValueKey('liste_lieu_${valeur}_$_rev'),
            child: DropdownButtonFormField<String>(
              key: const ValueKey('choix_lieu'),
              initialValue: valeur,
              isExpanded: true,
              hint: Text(t.t('roles.lieu')),
              decoration: decorChampLieu(),
              style: TextStyle(fontFamily: kPoliceTitres, fontSize: 17, fontWeight: FontWeight.w800, color: c.texte),
              // Dans le champ : le nom seul ; dans la liste : « Taper un
              // lieu… » d'abord, puis les lieux.
              selectedItemBuilder: (_) => [
                if (widget.libre) const SizedBox.shrink(),
                for (final n in noms) NomLieuChoisi(n),
              ],
              items: [
                if (widget.libre)
                  DropdownMenuItem(
                    key: const ValueKey('taper_lieu'),
                    value: _libre,
                    child: Row(children: [
                      Icon(Icons.edit_outlined, size: 20, color: c.texteSecondaire),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(t.t('roles.lieu_libre'),
                            style: TextStyle(
                                fontFamily: kPoliceTexte,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: c.texteSecondaire)),
                      ),
                    ]),
                  ),
                for (final n in noms) DropdownMenuItem(value: n, child: Text(n)),
              ],
              onChanged: widget.verrouille
                  ? null
                  : (n) {
                      if (n == _libre) {
                        // Le champ revient au lieu en cours.
                        setState(() => _rev++);
                        _taper();
                        return;
                      }
                      final l = widget.lieux.where((x) => x.nom == n).firstOrNull;
                      if (l != null) widget.onLieu(l);
                    },
            ),
          ),
        ),
        if (!widget.verrouille) ...[
          const SizedBox(width: 6),
          BoutonDe(
            key: const ValueKey('tirer_lieu'),
            tooltip: t.t('roles.tirer_lieu'),
            couleur: DestinyCouleurs.turquoise,
            onTap: widget.lieux.isEmpty ? null : _tirer,
          ),
        ],
        for (final x in widget.apres) ...[const SizedBox(width: 6), x],
      ]),
    ]);
  }
}

/// « Rôles » depuis l'accueil, pour une impro libre : un lieu (choisi ou
/// tiré), le nombre de joueurs, les rôles.
class RolesScreen extends StatefulWidget {
  const RolesScreen({super.key, this.catalogue, this.banques});

  final CatalogStore? catalogue;
  final BanquesStore? banques;

  @override
  State<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends State<RolesScreen> {
  late final BanquesStore _banques = widget.banques ?? BanquesStore.instance;
  RolesController? _roles;
  List<LieuPourRoles>? _lieux;

  @override
  void initState() {
    super.initState();
    _banques.charger();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lieux == null) {
      final g = context.grammaire;
      lieuxPourRoles(widget.catalogue, g).then((l) {
        if (mounted) setState(() => _lieux = l);
      });
    }
  }

  @override
  void dispose() {
    _roles?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    return ListenableBuilder(
      listenable: _banques,
      builder: (context, _) {
        final lieux = _lieux;
        if (!_banques.charge || lieux == null) {
          return PageDestiny(titre: t.t('roles.titre'), enfants: const [Center(child: CircularProgressIndicator())]);
        }
        final roles = _roles ??= RolesController(banque: _banques.banque, nombre: 2);
        return PageDestiny(
          titre: t.t('roles.titre'),
          actions: [
            IconButton(
              key: const ValueKey('roles_historique'),
              tooltip: t.t('roles.historique'),
              icon: const Icon(Icons.history_rounded),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const HistoriqueRolesScreen())),
            ),
          ],
          enfants: [
            Paragraphe(t.t('roles.aide')),
            SectionDestiny(titre: t.t('roles.lieu'), enfants: [
              ListenableBuilder(
                listenable: roles,
                builder: (context, _) => ChoixLieuRoles(
                  lieux: lieux,
                  lieu: roles.lieu,
                  verrouille: roles.verrouille,
                  onLieu: (l) => roles.definirLieu(l.nom, l.roles),
                ),
              ),
            ]),
            SectionDestiny(titre: t.t('roles.titre'), enfants: [PanneauRoles(controleur: roles)]),
            SectionDestiny(titre: t.t('roles.regles_titre'), enfants: const [ReglesRelation()]),
          ],
        );
      },
    );
  }
}

/// L'historique des tirages de la séance : consultable et effaçable.
class HistoriqueRolesScreen extends StatelessWidget {
  const HistoriqueRolesScreen({super.key, this.historique});

  final HistoriqueRoles? historique;

  @override
  Widget build(BuildContext context) {
    final h = historique ?? HistoriqueRoles.instance;
    final t = context.textes;
    final c = context.destiny;
    return ListenableBuilder(
      listenable: h,
      builder: (context, _) {
        final entrees = h.entrees;
        return PageDestiny(
          titre: t.t('roles.historique'),
          actions: [
            if (entrees.isNotEmpty)
              IconButton(
                key: const ValueKey('historique_effacer'),
                tooltip: t.t('roles.effacer'),
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(t.t('roles.effacer_titre')),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.t('roles.annuler'))),
                        FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true), child: Text(t.t('roles.effacer'))),
                      ],
                    ),
                  );
                  if (ok == true) h.effacer();
                },
              ),
          ],
          enfants: [
            if (entrees.isEmpty) Paragraphe(t.t('roles.historique_vide'), italique: true),
            for (final e in entrees)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: decorCarte(c, rayon: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    '${e.date.hour.toString().padLeft(2, '0')}:${e.date.minute.toString().padLeft(2, '0')}'
                    '${e.tirage.lieu.isEmpty ? '' : ' · ${e.tirage.lieu}'}',
                    style: TextStyle(
                        fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: c.texteSecondaire),
                  ),
                  const SizedBox(height: 4),
                  for (final x in resumeTirage(context, e.tirage)) Puce(x),
                ]),
              ),
          ],
        );
      },
    );
  }
}
