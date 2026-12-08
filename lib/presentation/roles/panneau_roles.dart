import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../application/roles/roles_controller.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/repositories/catalog_store.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';

/// Un lieu pour le tirage des rôles : son nom et ses métiers.
class LieuPourRoles {
  const LieuPourRoles(this.nom, this.metiers);

  final String nom;
  final List<String> metiers;
}

/// Les lieux de l'appli avec leurs métiers : ceux du catalogue (modifiables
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

/// Le libellé d'un type de relation.
String libelleTypeRelation(BuildContext context, TypeRelation t) => context.textes.t('roles.types.${t.name}');

/// Les rôles tirés : le nombre de joueurs, le genre de chaque prénom, une
/// carte par comédien (prénom, métier, relations) avec de quoi relancer un
/// seul élément, puis les relations, le bouton « Tout relancer » et
/// l'annonce. Tout est figé (cadenas) une fois le jeu lancé.
class PanneauRoles extends StatelessWidget {
  const PanneauRoles({
    super.key,
    required this.controleur,
    this.reglerNombre = true,
    this.nombreMin = 1,
    this.nombreMax = 8,
    this.nomsJoueurs = const [],
  });

  final RolesController controleur;
  final bool reglerNombre;
  final int nombreMin;
  final int nombreMax;

  /// Le nom du comédien de chaque rôle (au spectacle), sinon « Joueur n ».
  final List<String> nomsJoueurs;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('roles.$x', v);
    return ListenableBuilder(
      listenable: controleur,
      builder: (context, _) {
        final r = controleur;
        final tirage = r.tirage;
        final fige = r.verrouille;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (fige)
            Container(
              key: const ValueKey('roles_cadenas'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.selection, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(Icons.lock_rounded, color: c.titre),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(k('verrouilles'),
                      style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texte)),
                ),
              ]),
            ),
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
            for (var i = 0; i < tirage.roles.length; i++)
              _CarteRole(
                key: ValueKey('role_$i'),
                controleur: r,
                index: i,
                joueur: i < nomsJoueurs.length && nomsJoueurs[i].trim().isNotEmpty
                    ? nomsJoueurs[i]
                    : k('joueur', {'n': '${i + 1}'}),
              ),
            if (tirage.liens.isNotEmpty && tirage.relationsLibres.isEmpty) ...[
              const SizedBox(height: 6),
              Text(k('relations').toUpperCase(),
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 12.5,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: c.titre)),
              const SizedBox(height: 6),
              for (var k2 = 0; k2 < tirage.liens.length; k2++) _LigneLien(controleur: r, index: k2),
            ],
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 8, children: [
            if (!fige)
              FilledButton.tonalIcon(
                key: const ValueKey('roles_tout_relancer'),
                onPressed: r.lieu.isEmpty && tirage.estVide ? null : () => r.tirer(),
                icon: const Icon(Icons.shuffle_rounded),
                label: Text(k('tout_relancer')),
              ),
            if (!tirage.estVide)
              OutlinedButton.icon(
                key: const ValueKey('roles_annonce'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => AnnonceRolesScreen(controleur: r))),
                icon: const Icon(Icons.campaign_outlined),
                label: Text(k('annonce')),
              ),
          ]),
        ]);
      },
    );
  }
}

class _CarteRole extends StatelessWidget {
  const _CarteRole({super.key, required this.controleur, required this.index, required this.joueur});

  final RolesController controleur;
  final int index;
  final String joueur;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x) => t.t('roles.$x');
    final r = controleur;
    final role = r.tirage.roles[index];
    final fige = r.verrouille;
    final relations = r.tirage.relationsDe(index);
    Widget relance(String cle, VoidCallback f) => fige
        ? const SizedBox(width: 8)
        : IconButton(
            key: ValueKey('${cle}_$index'),
            tooltip: k('relancer'),
            visualDensity: VisualDensity.compact,
            onPressed: f,
            icon: Icon(Icons.refresh_rounded, color: c.titre),
          );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: decorCarte(c, rayon: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(joueur.toUpperCase(),
                style: TextStyle(
                    fontFamily: kPoliceTexte,
                    fontSize: 11.5,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                    color: c.texteSecondaire)),
          ),
          if (!fige)
            SegmentedButton<GenreDemande>(
              key: ValueKey('genre_$index'),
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
              selected: {r.genres[index]},
              onSelectionChanged: (s) => r.changerGenre(index, s.first),
            ),
        ]),
        Row(children: [
          Expanded(
            child: Text(role.prenom,
                key: ValueKey('prenom_$index'),
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 24, fontWeight: FontWeight.w900, color: c.texte)),
          ),
          relance('relancer_prenom', () => r.relancerPrenom(index)),
        ]),
        Row(children: [
          Expanded(
            child: Text(
              role.metierAccorde.isEmpty ? '—' : role.metierAccorde,
              key: ValueKey('metier_$index'),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 16.5, fontWeight: FontWeight.w600, color: c.texte),
            ),
          ),
          if (!role.travailleIci)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(k('de_passage'),
                  style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12, color: c.texteSecondaire)),
            ),
          relance('relancer_metier', () => r.relancerMetier(index)),
        ]),
        for (final x in relations)
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 8),
            child: Text(x, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, color: c.texteSecondaire)),
          ),
      ]),
    );
  }
}

class _LigneLien extends StatelessWidget {
  const _LigneLien({required this.controleur, required this.index});

  final RolesController controleur;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final r = controleur;
    final l = r.tirage.liens[index];
    final roles = r.tirage.roles;
    if (l.a >= roles.length || l.b >= roles.length) return const SizedBox.shrink();
    final type = libelleTypeRelation(context, l.type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: '${roles[l.a].prenom} et ${roles[l.b].prenom} · ',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: l.leger ? t.t('roles.type_leger', {'type': type}) : type),
              TextSpan(text: ' — ${l.modele.texte}'),
            ]),
            key: ValueKey('lien_$index'),
            style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, color: c.texte),
          ),
        ),
        if (!r.verrouille)
          IconButton(
            key: ValueKey('relancer_lien_$index'),
            tooltip: t.t('roles.relancer'),
            visualDensity: VisualDensity.compact,
            onPressed: () => r.relancerLien(index),
            icon: Icon(Icons.refresh_rounded, color: c.titre),
          ),
      ]),
    );
  }
}

/// L'annonce des rôles : une carte par comédien, en très gros, à lire à
/// voix haute. Le cadenas dit que les rôles sont figés.
class AnnonceRolesScreen extends StatelessWidget {
  const AnnonceRolesScreen({super.key, required this.controleur});

  final RolesController controleur;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    return ListenableBuilder(
      listenable: controleur,
      builder: (context, _) {
        final tirage = controleur.tirage;
        return Scaffold(
          appBar: AppBar(
            title: Text(tirage.lieu.isEmpty ? t.t('roles.titre') : tirage.lieu),
            actions: [
              if (controleur.verrouille)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(Icons.lock_rounded, key: const ValueKey('annonce_cadenas'), color: c.titre),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (var i = 0; i < tirage.roles.length; i++)
                Container(
                  key: ValueKey('annonce_$i'),
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(20),
                  decoration: decorCarte(c, rayon: 18, bordure: c.or, largeur: 2),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tirage.roles[i].prenom,
                        style: TextStyle(
                            fontFamily: kPoliceTitres, fontSize: 44, fontWeight: FontWeight.w900, color: c.texte)),
                    Text(tirage.roles[i].metierAccorde,
                        style: TextStyle(
                            fontFamily: kPoliceTitres, fontSize: 30, fontWeight: FontWeight.w700, color: c.titre)),
                    const SizedBox(height: 6),
                    for (final x in tirage.relationsDe(i))
                      Text(x,
                          style: TextStyle(fontFamily: kPoliceTexte, fontSize: 24, height: 1.3, color: c.texte)),
                  ]),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Le choix du lieu pour les rôles : le lieu tiré ou choisi dans la liste,
/// « Tirer un lieu », ou un lieu tapé à la main (métiers de secours).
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
                  onLieu: (l) => roles.definirLieu(l.nom, l.metiers),
                ),
              ),
            ]),
            SectionDestiny(titre: t.t('roles.titre'), enfants: [PanneauRoles(controleur: roles)]),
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
                  for (var i = 0; i < e.tirage.roles.length; i++) Puce(e.tirage.annonce(i)),
                ]),
              ),
          ],
        );
      },
    );
  }
}
