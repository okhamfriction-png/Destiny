import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../application/roles/roles_controller.dart';
import '../../application/state/visual_settings.dart';
import '../../domain/entities/danger.dart';
import '../../domain/entities/location.dart';
import '../../domain/grammaire/distribution.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/roles/roles.dart';
import '../../domain/troupe/session.dart';
import '../bibliotheque/archetypes_screen.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../bibliotheque/dangers_lieux_screen.dart';
import '../destiny/bouton_entree.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../roles/panneau_roles.dart';
import '../theme/destiny_theme.dart';
import 'composants_troupe.dart';
import 'troupe_screen.dart';

/// Préparer une répétition ou un spectacle. Sans prénoms : on se les donne
/// sur le plateau. « Tirer » donne d'un seul geste le lieu, le danger et la
/// distribution des archétypes, chacun avec ses trois animaux possibles et son adversaire, et
/// un bouton pour en savoir plus à chaque niveau.
class PreparerScreen extends StatefulWidget {
  const PreparerScreen({super.key, required this.contexte, required this.session});

  final ContexteTroupe contexte;
  final SessionTroupe session;

  @override
  State<PreparerScreen> createState() => _PreparerScreenState();
}

class _PreparerScreenState extends State<PreparerScreen> {
  final Random _hasard = Random();
  late final String _mode = widget.contexte.reglages.modeDistribution;
  int _exemple = 0;
  List<Location> _lieux = const [];
  List<Danger> _dangers = const [];
  bool _catalogueCharge = false;
  RolesController? _roles;

  SessionTroupe get s => widget.session;
  bool get _rolesPublic => widget.contexte.reglages.rolesParPublic;
  Grammaire get g => context.grammaire;

  ContexteBibliotheque get _bibliotheque => ContexteBibliotheque(
        catalogue: widget.contexte.catalogue,
        visuels: widget.contexte.visuels,
        detailsLieux: widget.contexte.detailsLieux,
      );

  @override
  void initState() {
    super.initState();
    final nouvelle = s.personnages.isEmpty;
    if (nouvelle) {
      final n = widget.contexte.reglages.joueursParDefaut;
      s.personnages = [for (var i = 0; i < n; i++) PersonnageTroupe(joueur: '', archetypeId: '')];
    }
    _chargerCatalogue().then((_) {
      if (!mounted) return;
      // À l'arrivée, tout est déjà tiré : on n'a plus qu'à jouer.
      if (nouvelle && _mode != 'concerte') _distribuer();
      if (s.lieuNom.isEmpty) _tirerLieu();
      // Au début, un lieu seulement : le danger tombe au DESTINY n°1.
      if (s.destinys.isEmpty) _oublierDanger();
      _retrouverIds();
      _sauver();
      _preparerRoles();
    });
  }

  /// Les rôles des comédiens : repris de la session, sinon tirés dès que
  /// le lieu est là (sauf s'ils sont donnés par le public).
  Future<void> _preparerRoles() async {
    if (!BanquesStore.instance.charge) await BanquesStore.instance.charger();
    if (!mounted) return;
    final r = RolesController(banque: BanquesStore.instance.banque, nombre: s.personnages.length);
    if (!s.roles.estVide) r.remplacer(s.roles);
    if (s.rolesFiges) r.verrouiller();
    r.addListener(() {
      if (r.verrouille || _rolesPublic) return;
      s.roles = r.tirage;
      _sauver();
    });
    setState(() => _roles = r);
    if (s.roles.estVide && !_rolesPublic) _tirerRoles();
  }

  /// Les duos de la distribution par duels : un archétype et son adversaire.
  List<(int, int)> get _duos {
    final duos = <(int, int)>[];
    for (var i = 0; i < s.personnages.length; i++) {
      final a = s.personnages[i].archetypeId;
      final adv = g.distribution.duelDe(a)?.adversaire(a);
      if (adv == null) continue;
      final j = s.personnages.indexWhere((p) => p.archetypeId == adv);
      if (j > i) duos.add((i, j));
    }
    return duos;
  }

  /// Retire les rôles (le lieu, le nombre ou la distribution ont changé).
  void _tirerRoles() {
    final r = _roles;
    if (r == null || r.verrouille || _rolesPublic || s.lieuNom.isEmpty) return;
    r.duos = _duos;
    r.changerNombre(s.personnages.length);
    r.definirLieu(s.lieuNom, _lieu?.roles ?? const []);
  }

  @override
  void dispose() {
    _couperEntree();
    _roles?.dispose();
    super.dispose();
  }

  Future<void> _chargerCatalogue() async {
    final lieux = await widget.contexte.catalogue.getLocations();
    final dangers = await widget.contexte.catalogue.getDangers();
    if (!mounted) return;
    setState(() {
      _lieux = lieux;
      _dangers = dangers;
      _catalogueCharge = true;
    });
  }

  /// Un lieu ou un danger gardé par son nom seulement (une session d'avant,
  /// ou recopiée) retrouve son identifiant, donc son image.
  void _retrouverIds() {
    String norme(String x) => Grammaire.normaliser(x);
    if (s.lieuId.isEmpty && s.lieuNom.isNotEmpty) {
      for (final l in _lieux) {
        if (norme(l.name) == norme(s.lieuNom)) setState(() => s.lieuId = l.id);
      }
    }
    if (s.dangerId.isEmpty && s.dangerNom.isNotEmpty) {
      for (final d in _dangers) {
        if (norme(d.name) == norme(s.dangerNom)) setState(() => s.dangerId = d.id);
      }
    }
  }

  List<Location> get _lieuxPossibles => [
        for (final l in _lieux)
          if (l.actif && (!s.kids || l.kids)) l
      ];
  Location? get _lieu {
    for (final l in _lieux) {
      if (l.id == s.lieuId) return l;
    }
    return null;
  }

  T? _autre<T>(List<T> liste, bool Function(T) estActuel) {
    final choix = [
      for (final e in liste)
        if (!estActuel(e)) e
    ];
    final pool = choix.isEmpty ? liste : choix;
    return pool.isEmpty ? null : pool[_hasard.nextInt(pool.length)];
  }

  void _tirerLieu() {
    final l = _autre(_lieuxPossibles, (l) => l.id == s.lieuId);
    setState(() {
      s.lieuId = l?.id ?? '';
      s.lieuNom = l?.name ?? '';
    });
  }

  /// Pas de danger avant le DESTINY n°1 (une session préparée avant la 2.7.0
  /// avait déjà le sien).
  void _oublierDanger() {
    if (s.dangerNom.isEmpty && s.dangerId.isEmpty && s.paliers.isEmpty) return;
    setState(() {
      s.dangerId = '';
      s.dangerNom = '';
      s.paliers = [];
      s.survivants = '';
    });
  }

  /// On passe au choix du lieu : la musique d'entrée sort en fondu.
  void _couperEntree() {
    final c = widget.contexte.regieSon?.conduite;
    if (c != null) unawaited(c.couperEntree());
  }


  /// « Tirer » : le lieu et la distribution, d'un seul geste.
  void _toutTirer() {
    _couperEntree();
    _tirerLieu();
    if (_mode == 'exemple') _exemple++;
    if (_mode != 'concerte') _distribuer();
    _tirerRoles();
    _sauver();
  }

  void _changerNombre(int n) {
    setState(() {
      while (s.personnages.length < n) {
        s.personnages.add(PersonnageTroupe(joueur: '', archetypeId: ''));
      }
      while (s.personnages.length > n) {
        s.personnages.removeLast();
      }
    });
    if (_mode != 'concerte') _distribuer();
    _tirerRoles();
    _sauver();
  }

  void _attribuer(List<String> ids) {
    setState(() {
      for (var i = 0; i < s.personnages.length && i < ids.length; i++) {
        final p = s.personnages[i];
        if (p.archetypeId != ids[i]) {
          p.archetypeId = ids[i];
          p.animalId = '';
        }
      }
    });
    _sauver();
  }

  void _distribuer() {
    final n = s.personnages.length;
    if (_mode == 'exemple') {
      final exemples = exemplesDistribution(g, n);
      _attribuer(exemples[_exemple % exemples.length]..shuffle(_hasard));
    } else {
      _attribuer(
          tirerDistribution(g, n, hasard: _hasard));
    }
  }

  Future<void> _sauver() => widget.contexte.store.enregistrer(s);

  /// Une fiche (lieu, danger, archétype, animal), dans une fenêtre.
  void _ouvrir(Widget page) => ouvrirEnFenetre(context, page);

  Future<void> _choisirArchetype(int i) async {
    final choisi = await choisirArchetype(context);
    if (choisi != null) {
      setState(() {
        s.personnages[i].archetypeId = choisi;
        s.personnages[i].animalId = '';
      });
      _sauver();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final ids = [for (final p in s.personnages) p.archetypeId];
    final verdict = validerDistribution(g, ids);
    String p(String k, [Map<String, String> v = const {}]) => t.t('preparer.$k', v);

    return PageDestiny(
      titre: p('titre'),
      enfants: [
        FilEtapes(
          contexte: widget.contexte,
          session: s,
          courante: EtapeSession.preparation,
          peutAvancer: verdict.valide,
        ),
        const SizedBox(height: 14),
        SegmentedButton<TypeSession>(
          segments: [
            for (final ty in [TypeSession.repetition, TypeSession.spectacle])
              ButtonSegment(value: ty, label: Text(t.t('troupe.types.${ty.name}'))),
          ],
          selected: {s.type},
          onSelectionChanged: (v) {
            setState(() => s.type = v.first);
            _sauver();
          },
        ),
        // La musique d'entrée, quand la troupe entre en scène.
        const SizedBox(height: 14),
        BoutonEntree(conduite: widget.contexte.regieSon?.conduite),
        SectionDestiny(titre: p('joueurs'), espace: 14, enfants: [
          SegmentedButton<int>(
            segments: [
              for (final n in [2, 3, 4, 5, 6]) ButtonSegment(value: n, label: Text('$n'))
            ],
            selected: {s.personnages.length},
            onSelectionChanged: (v) => _changerNombre(v.first),
          ),
        ]),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _toutTirer,
            icon: const Icon(Icons.shuffle_rounded, size: 24),
            label: Text(p('tirer')),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
              textStyle: const TextStyle(fontFamily: kPoliceTexte, fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(p('tirer_aide'),
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire)),
        SectionDestiny(titre: p('tirage'), enfants: [
          if (_catalogueCharge && _lieuxPossibles.isEmpty)
            Paragraphe(p('catalogue_vide'), italique: true)
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _VignetteTirage(
                  dossier: 'locations',
                  id: s.lieuId,
                  surtitre: p('lieu'),
                  nom: s.lieuNom,
                  icone: Icons.place_rounded,
                  source: widget.contexte.visuels.source,
                  onRelancer: () {
                    _couperEntree();
                    _tirerLieu();
                    _tirerRoles();
                    _sauver();
                  },
                  relancer: p('autre_lieu'),
                  onInfo: _lieu == null ? null : () => _ouvrir(FicheLieu(lieu: _lieu!, contexte: _bibliotheque)),
                  info: p('info_de', {'nom': s.lieuNom}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _DangerAuDestiny(texte: p('danger_au_destiny'))),
            ]),
        ]),
        SectionDestiny(titre: p('roles'), enfants: [
          if (_rolesPublic)
            _RolesDuPublic(session: s, verrouille: s.rolesFiges, onChange: _sauver)
          else if (_roles == null)
            const Center(child: CircularProgressIndicator())
          else
            PanneauRoles(
              key: const ValueKey('preparer_roles'),
              controleur: _roles!,
              reglerNombre: false,
              nomsJoueurs: [for (final x in s.personnages) x.joueur],
            ),
        ]),
        SectionDestiny(titre: p('archetypes'), enfants: [
          Text(p('animaux_aide'),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, height: 1.4, color: c.texteSecondaire)),
          const SizedBox(height: 12),
          for (var i = 0; i < s.personnages.length; i++) _ligneArchetype(i),
          _Duels(ids: ids),
          _Verdict(
            ok: verdict.valide,
            texte: verdict.raison(g, t),
            correction: verdict.phraseCorrection(g, t),
            onCorriger: verdict.correction == null ? null : () => _attribuer(verdict.correction!.appliquer(ids)),
          ),
        ]),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: verdict.valide
                ? () async {
                    appliquerChrono(s, widget.contexte.reglages.chronoPourJoueurs(s.personnages.length));
                    s.etape = EtapeSession.echauffement;
                    await _sauver();
                    if (context.mounted) ouvrirEtape(context, widget.contexte, s, remplacer: true);
                  }
                : null,
            icon: const Icon(Icons.self_improvement_rounded),
            label: Text(p('vers_echauffement')),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _abandonner(context),
          child: Text(t.t('troupe.abandonner'), style: TextStyle(color: c.texteSecondaire)),
        ),
      ],
    );
  }

  /// Un archétype, en version compacte : son nom, son adversaire, ce qu'il
  /// fait, et ses trois animaux possibles, avec un bouton info à chaque
  /// niveau.
  Widget _ligneArchetype(int i) {
    final t = context.textes;
    final c = context.destiny;
    final pers = s.personnages[i];
    final arch = g.archetype(pers.archetypeId);
    final couleur = arch == null ? c.ligne : c.famille(arch.famille);
    String p(String k, [Map<String, String> v = const {}]) => t.t('preparer.$k', v);
    return CadreLisere(
      couleur: couleur,
      marge: 12,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(
              arch?.nom ?? p('choisir_archetype'),
              style: TextStyle(fontFamily: kPoliceTexte, fontWeight: FontWeight.w700, fontSize: 17, color: c.texte),
            ),
          ),
          IconButton(
            tooltip: p('changer_archetype'),
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.swap_horiz_rounded, color: c.texteSecondaire),
            onPressed: () => _choisirArchetype(i),
          ),
          if (arch != null)
            IconButton(
              tooltip: p('info_de', {'nom': arch.nom}),
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.info_outline_rounded, color: c.titre),
              onPressed: () => _ouvrir(FicheArchetype(archetypeId: arch.id, contexte: _bibliotheque)),
            ),
        ]),
        if (arch != null) ...[
          if (g.distribution.duelDe(arch.id)?.adversaire(arch.id) case final adv?)
            _Adversaire(
              key: ValueKey('adversaire_$i'),
              nom: g.archetype(adv)?.nom ?? adv,
              present: s.personnages.any((x) => x.archetypeId == adv),
              couleur: c.famille(g.archetype(adv)?.famille ?? arch.famille),
            ),
          const SizedBox(height: 4),
          Text(arch.ceQuIlFait,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, height: 1.35, color: c.texteSecondaire)),
          const SizedBox(height: 10),
          // Trois puces sur une ligne ; sur un petit téléphone, elles passent
          // en colonne (image au-dessus du nom) pour garder le nom lisible.
          LayoutBuilder(builder: (context, contraintes) {
            final compacte = (contraintes.maxWidth - 16) / 3 < 128;
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (j, a) in g.animauxDe(arch.id).indexed) ...[
                if (j > 0) const SizedBox(width: 8),
                Expanded(
                  child: _PuceAnimal(
                    animal: a,
                    choisi: pers.animalId == a.id,
                    couleur: couleur,
                    source: widget.contexte.visuels.source,
                    compacte: compacte,
                    onChoisir: () {
                      setState(() => pers.animalId = pers.animalId == a.id ? '' : a.id);
                      _sauver();
                    },
                    info: p('info_de', {'nom': a.nom}),
                    onInfo: () => _ouvrir(FicheAnimal(animalId: a.id, contexte: _bibliotheque, kids: s.kids)),
                  ),
                ),
              ],
            ]);
          }),
          // L'exemple de vouloir du vêtement choisi (en kids : celui des enfants).
          if (g.animal(pers.animalId)?.exempleVouloirPour(kids: s.kids) case final ex? when ex.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            ExempleVouloir(ex),
          ],
        ],
      ]),
    );
  }

  Future<void> _abandonner(BuildContext context) async {
    final t = context.textes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(t.t('troupe.abandonner_confirmer')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.t('troupe.non'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.t('troupe.oui'))),
        ],
      ),
    );
    if (ok == true) {
      await widget.contexte.store.supprimer(s.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

/// La vignette du lieu ou du danger tiré : son image, son nom, un bouton pour
/// en tirer un autre et un bouton pour en savoir plus.
class _VignetteTirage extends StatelessWidget {
  const _VignetteTirage({
    required this.dossier,
    required this.id,
    required this.surtitre,
    required this.nom,
    required this.icone,
    required this.source,
    required this.onRelancer,
    required this.relancer,
    required this.onInfo,
    required this.info,
  });

  final String dossier;
  final String id;
  final String surtitre;
  final String nom;
  final IconData icone;
  final VisualSource source;
  final VoidCallback onRelancer;
  final String relancer;
  final VoidCallback? onInfo;
  final String info;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    Widget repli() => Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.orFonce, c.nuit],
            ),
          ),
          child: Center(child: Icon(icone, size: 22, color: c.orClair)),
        );
    Widget bouton(IconData i, String tip, VoidCallback? onTap) => Material(
          color: Colors.black.withValues(alpha: 0.45),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: tip,
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            color: Colors.white,
            icon: Icon(i),
            onPressed: onTap,
          ),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        // Une vignette basse : le tirage se lit d'un coup d'œil, sans prendre
        // tout l'écran.
        aspectRatio: 1.9,
        child: Stack(fit: StackFit.expand, children: [
          if (id.isNotEmpty && source == VisualSource.ai)
            Image.asset('assets/images/$dossier/$id.jpg', fit: BoxFit.cover, errorBuilder: (_, __, ___) => repli())
          else
            repli(),
          // Le dégradé du bas, pour que le nom se lise sur l'image.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.35, 1],
                colors: [Colors.transparent, Color(0xF0000000)],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(surtitre.toUpperCase(),
                  style: const TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 10.5,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFF0DDB0))),
              const SizedBox(height: 2),
              Text(nom.isEmpty ? '—' : nom,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontFamily: kPoliceTexte,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      height: 1.15,
                      color: Colors.white)),
            ]),
          ),
          Positioned(top: 6, left: 6, child: bouton(Icons.shuffle_rounded, relancer, onRelancer)),
          Positioned(top: 6, right: 6, child: bouton(Icons.info_outline_rounded, info, onInfo)),
        ]),
      ),
    );
  }
}

/// L'adversaire d'un archétype : celui contre qui il joue.
class _Adversaire extends StatelessWidget {
  const _Adversaire({super.key, required this.nom, required this.present, required this.couleur});

  final String nom;
  final bool present;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(children: [
        Icon(present ? Icons.compare_arrows_rounded : Icons.person_outline_rounded,
            size: 18, color: present ? couleur : c.texteSecondaire),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            t.t(present ? 'preparer.adversaire' : 'preparer.adversaire_absent', {'nom': nom}),
            style: TextStyle(
              fontFamily: kPoliceTexte,
              fontSize: 14,
              fontWeight: present ? FontWeight.w700 : FontWeight.w500,
              fontStyle: present ? FontStyle.normal : FontStyle.italic,
              color: present ? c.texte : c.texteSecondaire,
            ),
          ),
        ),
      ]),
    );
  }
}

/// Les duels complets de la distribution, sous la liste des archétypes.
class _Duels extends StatelessWidget {
  const _Duels({required this.ids});

  final List<String> ids;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final g = context.grammaire;
    final duels = g.distribution.duelsComplets(ids);
    String nom(String id) => g.archetype(id)?.nom ?? id;
    return Padding(
      key: const ValueKey('duels_preparation'),
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.t('preparer.duels'),
            style: TextStyle(fontFamily: kPoliceTexte, fontWeight: FontWeight.w800, fontSize: 15.5, color: c.titre)),
        const SizedBox(height: 6),
        if (duels.isEmpty)
          Text(t.t('preparer.duels_aucun'),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, fontStyle: FontStyle.italic, color: c.texteSecondaire))
        else
          for (final d in duels)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                    text: t.t('bibliotheque.regles.duel', {'premier': nom(d.premier), 'second': nom(d.second)}),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: ' · ${t.t('bibliotheque.regles.duel_enjeu', {'sur': d.sur, 'enjeu': d.enjeu})}'),
                ]),
                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, height: 1.35, color: c.texte),
              ),
            ),
      ]),
    );
  }
}

/// Un des trois animaux possibles d'un archétype : on le touche pour le
/// choisir (facultatif), et « i » ouvre sa fiche. En [compacte], l'image
/// passe au-dessus du nom, pour que trois puces tiennent sur un téléphone.
class _PuceAnimal extends StatelessWidget {
  const _PuceAnimal({
    required this.animal,
    required this.choisi,
    required this.couleur,
    required this.source,
    required this.onChoisir,
    required this.info,
    required this.onInfo,
    this.compacte = false,
  });

  final Animal animal;
  final bool choisi;
  final Color couleur;
  final VisualSource source;
  final VoidCallback onChoisir;
  final String info;
  final VoidCallback onInfo;
  final bool compacte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    if (compacte) {
      return Material(
        color: choisi ? couleur.withValues(alpha: c.sombre ? 0.26 : 0.12) : c.champ,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: choisi ? couleur : c.ligne, width: choisi ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onChoisir,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
                const SizedBox(width: double.infinity),
                MedaillonAnimal(animal, taille: 34, source: source),
                const SizedBox(height: 4),
                Text(animal.nom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: kPoliceTexte, fontWeight: FontWeight.w700, fontSize: 13.5, color: c.texte)),
              ]),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: info,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                iconSize: 16,
                icon: Icon(Icons.info_outline_rounded, color: c.texteSecondaire),
                onPressed: onInfo,
              ),
            ),
          ]),
        ),
      );
    }
    return Material(
      color: choisi ? couleur.withValues(alpha: c.sombre ? 0.26 : 0.12) : c.champ,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: choisi ? couleur : c.ligne, width: choisi ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onChoisir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 5, 0, 5),
          child: Row(children: [
            MedaillonAnimal(animal, taille: 34, source: source),
            const SizedBox(width: 8),
            Expanded(
              child: Text(animal.nom,
                  overflow: TextOverflow.ellipsis,
                  style:
                      TextStyle(fontFamily: kPoliceTexte, fontWeight: FontWeight.w700, fontSize: 14.5, color: c.texte)),
            ),
            IconButton(
              tooltip: info,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              icon: Icon(Icons.info_outline_rounded, color: c.texteSecondaire),
              onPressed: onInfo,
            ),
          ]),
        ),
      ),
    );
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.ok, required this.texte, required this.correction, this.onCorriger});

  final bool ok;
  final String texte;
  final String correction;
  final VoidCallback? onCorriger;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final couleur = ok ? c.famille(FamilleId.tient) : c.famille(FamilleId.fissure);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: c.sombre ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: couleur.withValues(alpha: 0.8), width: 1.4),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.info_outline_rounded, color: couleur),
          const SizedBox(width: 8),
          Expanded(
              child: Text(texte,
                  style:
                      TextStyle(fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w600, color: c.texte))),
        ]),
        if (!ok && correction.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(correction, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texteSecondaire)),
          if (onCorriger != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onCorriger, child: Text(context.textes.t('preparer.appliquer'))),
            ),
        ],
      ]),
    );
  }
}

/// À la place du danger : il tombe au DESTINY n°1.
class _DangerAuDestiny extends StatelessWidget {
  const _DangerAuDestiny({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return AspectRatio(
      aspectRatio: 1.9,
      child: Container(
        key: const ValueKey('danger_au_destiny'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.or.withValues(alpha: 0.5), width: 1.2),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.bolt_outlined, size: 22, color: c.or),
          const SizedBox(height: 4),
          Flexible(
            child: Text(texte,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5, height: 1.25, color: c.texteSecondaire)),
          ),
        ]),
      ),
    );
  }
}

/// Les rôles donnés par le public : on tape, pour chaque comédien, le
/// prénom, le métier et la relation.
class _RolesDuPublic extends StatefulWidget {
  const _RolesDuPublic({required this.session, required this.verrouille, required this.onChange});

  final SessionTroupe session;
  final bool verrouille;
  final VoidCallback onChange;

  @override
  State<_RolesDuPublic> createState() => _RolesDuPublicState();
}

class _RolesDuPublicState extends State<_RolesDuPublic> {
  SessionTroupe get s => widget.session;

  String _val(int i, String champ) {
    final t = s.roles;
    if (champ == 'relation') return i < t.relationsLibres.length ? t.relationsLibres[i] : '';
    if (i >= t.roles.length) return '';
    return champ == 'prenom' ? t.roles[i].prenom : t.roles[i].metier;
  }

  void _changer(int i, String champ, String v) {
    final n = s.personnages.length;
    final t = s.roles;
    final roles = [
      for (var k = 0; k < n; k++)
        k < t.roles.length ? t.roles[k] : const RoleTire(prenom: '', feminin: false, metier: ''),
    ];
    final relations = [for (var k = 0; k < n; k++) k < t.relationsLibres.length ? t.relationsLibres[k] : ''];
    final r = roles[i];
    if (champ == 'prenom') roles[i] = RoleTire(prenom: v, feminin: r.feminin, metier: r.metier);
    if (champ == 'metier') roles[i] = RoleTire(prenom: r.prenom, feminin: r.feminin, metier: v);
    if (champ == 'relation') relations[i] = v;
    s.roles = TirageRoles(lieu: s.lieuNom, roles: roles, liens: const [], relationsLibres: relations);
    widget.onChange();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('roles.$x', v);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Paragraphe(k('public_aide'), italique: true),
      for (var i = 0; i < s.personnages.length; i++)
        Container(
          key: ValueKey('role_public_$i'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: decorCarte(c, rayon: 14),
          child: Column(children: [
            for (final champ in ['prenom', 'metier', 'relation'])
              TextFormField(
                key: ValueKey('role_public_${i}_$champ'),
                initialValue: _val(i, champ),
                enabled: !widget.verrouille,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: k('public_$champ', {'n': '${i + 1}'}),
                  isDense: true,
                ),
                onChanged: (v) => _changer(i, champ, v.trim()),
              ),
          ]),
        ),
    ]);
  }
}
