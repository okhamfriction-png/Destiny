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
  });

  final RolesController controleur;
  final bool reglerNombre;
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
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (fige) const CadenasRoles(),
          if (reglerNombre && !fige)
            Row(children: [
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
          if (tirage.estVide)
            Paragraphe(k('vide'), italique: true)
          else ...[
            if (r.lieuSansSituation)
              Paragraphe(k('sans_situation'), key: const ValueKey('sans_situation'), italique: true),
            for (var d = 0; d < tirage.duos.length; d++)
              _CarteDuo(key: ValueKey('duo_$d'), controleur: r, duo: d, joueur: joueur, conduite: conduite),
            if (tirage.seul != null) _CarteDuo(key: const ValueKey('duo_seul'), controleur: r, joueur: joueur, conduite: conduite),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (!fige)
              FilledButton.tonalIcon(
                key: const ValueKey('roles_tout_relancer'),
                onPressed: r.lieu.isEmpty && tirage.estVide
                    ? null
                    : () {
                        r.tirer();
                        conduite?.tirerArchetypes();
                      },
                icon: const Icon(Icons.shuffle_rounded),
                label: Text(k('tout_relancer')),
              ),
            if (!tirage.estVide)
              OutlinedButton.icon(
                key: const ValueKey('roles_annonce'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => AnnonceRolesScreen(controleur: r, conduite: conduite))),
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
        ]);
      },
    );
  }
}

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

/// La carte d'un duo (ou du joueur seul, [duo] null) : ses comédiens, sa
/// relation, sa situation, chacun avec son bouton « Relancer ».
class _CarteDuo extends StatelessWidget {
  const _CarteDuo({super.key, required this.controleur, required this.joueur, this.duo, this.conduite});

  final RolesController controleur;
  final int? duo;
  final String Function(int) joueur;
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
            icon: Icon(Icons.refresh_rounded, color: c.titre),
          );
    Widget comedien(int i) {
      final role = tirage.roles[i];
      return Column(key: ValueKey('role_$i'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(joueur(i),
                style: TextStyle(
                    fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: c.texteSecondaire)),
            if (!fige)
              SegmentedButton<GenreDemande>(
                key: ValueKey('genre_$i'),
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
                  textStyle: WidgetStatePropertyAll(TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5)),
                ),
                showSelectedIcon: false,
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
            if (!fige) ChoixOriginePrenom(controleur: r, i: i),
          ],
        ),
        Row(children: [
          Expanded(
            child: Text(role.prenom,
                key: ValueKey('prenom_$i'),
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 24, fontWeight: FontWeight.w900, color: c.texte)),
          ),
          relance('relancer_prenom_$i', 'prenom', () => r.relancerPrenom(i)),
        ]),
        Row(children: [
          Expanded(
            child: Text(role.roleAccorde.isEmpty ? '—' : role.roleAccorde,
                key: ValueKey('metier_$i'),
                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 16.5, fontWeight: FontWeight.w600, color: c.texte)),
          ),
          relance('relancer_metier_$i', 'role', () => r.relancerRole(i)),
        ]),
        if (conduite case final x? when !x.secret)
          if (x.archetypeVisible(i) case final a?)
            Row(children: [
              Expanded(child: LigneArchetype(key: ValueKey('archetype_$i'), nom: '', archetype: a, taille: 16.5)),
              relance('relancer_archetype_$i', 'archetype', () => x.relancerArchetype(i)),
            ]),
      ]);
    }

    final relation = d == null ? '' : phraseRelationDuo(context, tirage, d);
    final type = d == null ? null : tirage.duos[d].type;
    final situation = d == null ? '' : tirage.duos[d].situation;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: decorCarte(c, rayon: 14, bordure: actif ? c.titre : null, largeur: actif ? 3 : 1.5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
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
        comedien(d == null ? tirage.seul! : 2 * d),
        if (d != null) ...[
          const SizedBox(height: 8),
          comedien(2 * d + 1),
          Divider(color: c.filet, endIndent: 8),
          Row(children: [
            Expanded(
              child: Text.rich(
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
            ),
            relance('relancer_lien_$d', 'relation', () => r.relancerRelation(d)),
          ]),
          if (r.avecSituation && !r.lieuSansSituation) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Text(
                  situation.isEmpty ? k('sans_situation_paire') : k('situation_phrase', {'texte': situation}),
                  key: ValueKey('situation_$d'),
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 15.5,
                      height: 1.35,
                      fontStyle: situation.isEmpty ? FontStyle.italic : FontStyle.normal,
                      color: c.texte),
                ),
              ),
              relance('relancer_situation_$d', 'situation', () => r.relancerSituation(d)),
            ]),
          ],
        ],
      ]),
    );
  }
}

/// L'origine du prénom d'un comédien (occidental par défaut) : un menu, à
/// côté de son genre ; un autre choix retire son prénom.
class ChoixOriginePrenom extends StatelessWidget {
  const ChoixOriginePrenom({super.key, required this.controleur, required this.i});

  final RolesController controleur;
  final int i;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final r = controleur;
    final actuelle = i < r.origines.length ? r.origines[i] : OriginePrenom.occidental;
    String nom(OriginePrenom o) => t.t('roles.origine.${o.name}');
    return PopupMenuButton<OriginePrenom>(
      key: ValueKey('origine_$i'),
      tooltip: t.t('roles.origine_titre'),
      initialValue: actuelle,
      onSelected: (o) => r.changerOrigine(i, o),
      itemBuilder: (_) => [
        for (final o in OriginePrenom.values)
          PopupMenuItem(key: ValueKey('origine_${i}_${o.name}'), value: o, child: Text(nom(o))),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: c.filet)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(nom(actuelle), style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5, color: c.texte)),
          Icon(Icons.arrow_drop_down_rounded, size: 20, color: c.texteSecondaire),
        ]),
      ),
    );
  }
}

/// Le choix du lieu pour les rôles : le lieu tiré ou choisi dans la liste,
/// « Tirer un lieu », ou un lieu tapé à la main (rôles de secours).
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
  });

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
      DropdownButtonFormField<String>(
        key: const ValueKey('choix_lieu'),
        initialValue: valeur,
        isExpanded: true,
        decoration: InputDecoration(labelText: t.t('roles.lieu')),
        items: [for (final n in noms) DropdownMenuItem(value: n, child: Text(n))],
        onChanged: widget.verrouille
            ? null
            : (n) {
                final l = widget.lieux.where((x) => x.nom == n).firstOrNull;
                if (l != null) widget.onLieu(l);
              },
      ),
      const SizedBox(height: 8),
      if (!widget.verrouille)
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.tonalIcon(
            key: const ValueKey('tirer_lieu'),
            onPressed: widget.lieux.isEmpty ? null : _tirer,
            icon: const Icon(Icons.casino_outlined),
            label: Text(t.t('roles.tirer_lieu')),
          ),
          if (widget.libre)
            TextButton.icon(
              key: const ValueKey('taper_lieu'),
              onPressed: _taper,
              icon: const Icon(Icons.edit_outlined),
              label: Text(t.t('roles.lieu_libre')),
            ),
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
