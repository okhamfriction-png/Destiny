import 'dart:async';

import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../application/roles/roles_session.dart';
import '../../domain/entities/dilemma.dart';
import '../../domain/entities/location.dart';
import '../../domain/grammaire/distribution.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/troupe/session.dart';
import '../destiny/bouton_ia.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../roles/panneau_roles.dart';
import '../roles/roles_public.dart';
import '../theme/destiny_theme.dart';
import 'composants_troupe.dart';
import '../regie_son/table_regie.dart';
import 'regie_screen.dart';
import 'spectacle_en_cours.dart';
import 'troupe_screen.dart';

/// Le jeu (l'ancien échauffement) : l'écran qui porte le spectacle. Le fil
/// des étapes, le spectacle (chrono, DESTINY, et la régie qui s'ouvre en
/// pop-up par-dessus), le minuteur d'échauffement, le lieu et le danger, les
/// paliers du danger, chaque archétype en petit rectangle, et les Destiny
/// prévus, qu'on fait glisser sur la frise. Pas de flèche de retour : on ne
/// quitte pas le spectacle par erreur.
class EchauffementScreen extends StatefulWidget {
  const EchauffementScreen({super.key, required this.contexte, required this.session});

  final ContexteTroupe contexte;
  final SessionTroupe session;

  @override
  State<EchauffementScreen> createState() => _EchauffementScreenState();
}

class _EchauffementScreenState extends State<EchauffementScreen> {
  /// Le spectacle (le chrono, les Destiny, la conduite son) : il vit ici, la
  /// régie en pop-up ne fait que le montrer.
  late final SpectacleEnCours _sp = SpectacleEnCours.troupe(
    widget.contexte,
    widget.session,
    contexteRituel: () => mounted ? context : null,
  );
  bool _regieOuverte = false;
  List<Dilemma> _tousDilemmes = const [];
  List<Location> _lieux = const [];
  RolesSession? _roles;

  List<String> get _rolesDuLieu {
    final s = widget.session;
    for (final l in _lieux) {
      if (l.id == s.lieuId || (s.lieuId.isEmpty && l.name == s.lieuNom)) return l.roles;
    }
    return const [];
  }

  /// Les rôles, annoncés en grand avant l'acte 1, puis sous le cadenas.
  Future<void> _preparerRoles() async {
    if (!BanquesStore.instance.charge) await BanquesStore.instance.charger();
    final lieux = await widget.contexte.catalogue.getLocations();
    if (!mounted) return;
    _lieux = lieux;
    final r = RolesSession(
      session: widget.session,
      reglages: widget.contexte.reglages,
      banque: BanquesStore.instance.banque,
      rolesDuLieu: () => _rolesDuLieu,
      sauver: () => widget.contexte.store.enregistrer(widget.session),
    )..accorder();
    r.controleur.addListener(_maj);
    setState(() => _roles = r);
  }

  /// Relancer un élément (ou corriger ce qu'a donné le public), tant que
  /// l'acte 1 n'est pas lancé.
  void _changerRoles(RolesSession r) => ouvrirEnFenetre(
        context,
        Builder(
          builder: (context) => PageDestiny(titre: context.textes.t('preparer.roles'), enfants: [
            if (r.parPublic)
              PanneauRolesPublic(controleur: r.controleur, rolesDuLieu: _rolesDuLieu)
            else
              PanneauRoles(
                controleur: r.controleur,
                reglerNombre: false,
                nomsJoueurs: [for (final x in widget.session.personnages) x.joueur],
              ),
          ]),
        ),
      );

  /// Les dilemmes du danger : il peut n'être tiré qu'au DESTINY n°1.
  List<Dilemma> get _dilemmes => [
        for (final x in _tousDilemmes)
          if (x.dangerLie.isNotEmpty && x.dangerLie == widget.session.dangerId) x,
      ];

  @override
  void initState() {
    super.initState();
    _sp.addListener(_maj);
    _preparerRoles();
    widget.contexte.catalogue.getDilemmas().then((d) {
      if (!mounted) return;
      setState(() => _tousDilemmes = d);
    });
    // Arrivé par « Régie » (ou une régie reprise) : elle s'ouvre d'office.
    if (widget.session.etape == EtapeSession.regie) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ouvrirRegie();
      });
    }
  }

  void _maj() {
    // L'acte 1 est lancé : les rôles passent sous le cadenas.
    if (widget.session.rolesFiges) _roles?.controleur.verrouiller();
    if (mounted) setState(() {});
  }

  /// La régie : la table de régie, directement, en pop-up par-dessus le jeu
  /// (le chrono et DESTINY en haut) ; sa croix ramène ici.
  Future<void> _ouvrirRegie() async {
    if (_regieOuverte) return;
    _regieOuverte = true;
    final s = widget.session;
    if (s.etape != EtapeSession.regie) {
      s.etape = EtapeSession.regie;
      await widget.contexte.store.enregistrer(s);
    }
    if (!mounted) return;
    await ouvrirRegieSon(context, widget.contexte, s, pilote: piloteDe(context, _sp));
    _regieOuverte = false;
    if (mounted) setState(() {});
  }

  /// « Terminer » : le spectacle s'arrête, il est rangé dans l'historique, et
  /// l'on revient à l'accueil (pas de débrief).
  Future<void> _terminer() async {
    final t = context.textes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(t.t('regie.terminer_confirmer')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.t('troupe.non'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.t('troupe.oui'))),
        ],
      ),
    );
    if (ok != true) return;
    await _sp.terminer();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Le bouton retour du téléphone : on demande avant de quitter le spectacle.
  Future<void> _quitter() async {
    final t = context.textes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(t.t('troupe.quitter_confirmer')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.t('troupe.non'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.t('troupe.oui'))),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Le minuteur d'échauffement est le chrono du spectacle : le même temps,
  /// et son bouton démarre ou met en pause le chrono (qui lance l'histoire,
  /// la musique de l'acte 1). Les deux ne peuvent pas se décaler.
  int get _reste => _sp.avecChrono ? (_sp.total - _sp.ecoule).clamp(0, 1 << 30) : _sp.ecoule;

  @override
  void dispose() {
    _sp.removeListener(_maj);
    _sp.dispose();
    _roles?.controleur.removeListener(_maj);
    _roles?.dispose();
    super.dispose();
  }

  /// Le coach d'échauffement : des idées pour les trois questions.
  Future<void> _idees(String archetypeId, String animalId) async {
    final idees = await widget.contexte.ia!
        .echauffement(archetypeId: archetypeId, animalId: animalId, kids: widget.session.kids);
    if (!mounted) return;
    final t = context.textes;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.t('ia_jeu.idees_titre'), style: Theme.of(ctx).textTheme.titleLarge, textAlign: TextAlign.center),
            for (final q in idees)
              SectionDestiny(titre: q.question, enfants: [for (final i in q.idees) Puce(i)]),
          ],
        ),
      ),
    );
  }

  /// Changer l'archétype d'un personnage à la main ; son animal repart à
  /// zéro. Si la distribution n'est plus équilibrée, on le dit, sans bloquer.
  Future<void> _changerArchetype(PersonnageTroupe p) async {
    final id = await choisirArchetype(context);
    if (id == null || id == p.archetypeId || !mounted) return;
    setState(() {
      p.archetypeId = id;
      p.animalId = '';
    });
    await widget.contexte.store.enregistrer(widget.session);
    if (!mounted) return;
    final g = context.grammaire;
    final t = context.textes;
    final verdict = validerDistribution(g, [for (final x in widget.session.personnages) x.archetypeId]);
    if (verdict.valide) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(verdict.raison(g, t)), duration: const Duration(seconds: 5)));
  }

  /// Fait glisser un Destiny sur la frise : mêmes règles qu'à la régie.
  bool _placer(int index, int minute) => _sp.placer(index, minute);

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final m = _reste ~/ 60;
    final s = _reste % 60;
    final session = widget.session;
    final page = PageDestiny(
      titre: t.t('echauffement.titre'),
      retour: false,
      enfants: [
        FilEtapes(
          contexte: widget.contexte,
          session: session,
          courante: EtapeSession.echauffement,
          onRegie: _ouvrirRegie,
        ),
        const SizedBox(height: 14),
        // Le spectacle, toujours sous la main : le chrono, DESTINY, et la régie.
        SectionDestiny(titre: t.t('echauffement.spectacle'), espace: 0, enfants: [
          BarrePilote(pilote: piloteDe(context, _sp)),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey('ouvrir_regie'),
            style: FilledButton.styleFrom(
              backgroundColor: c.or,
              foregroundColor: c.surOr,
              minimumSize: const Size(48, 54),
              textStyle: const TextStyle(fontFamily: kPoliceTexte, fontWeight: FontWeight.w800, fontSize: 16),
            ),
            onPressed: _ouvrirRegie,
            icon: const Icon(Icons.play_circle_rounded),
            label: Text(t.t('echauffement.ouvrir_regie')),
          ),
        ]),
        if (_roles case final r? when !r.controleur.tirage.estVide)
          SectionDestiny(key: const ValueKey('jeu_roles'), titre: t.t('preparer.roles'), enfants: [
            if (r.controleur.verrouille) const CadenasRoles(),
            CartesDuos(
              tirage: r.controleur.tirage,
              grand: false,
              avecSituation: r.controleur.avecSituation,
              lieuSansSituation: r.controleur.lieuSansSituation,
            ),
            Wrap(spacing: 10, runSpacing: 8, children: [
              OutlinedButton.icon(
                key: const ValueKey('roles_annonce'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => AnnonceRolesScreen(controleur: r.controleur))),
                icon: const Icon(Icons.campaign_outlined),
                label: Text(t.t('roles.annonce')),
              ),
              if (!r.controleur.verrouille)
                OutlinedButton.icon(
                  key: const ValueKey('jeu_changer_roles'),
                  onPressed: () => _changerRoles(r),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(t.t('roles.changer')),
                ),
            ]),
          ]),
        const SizedBox(height: 18),
        Paragraphe(t.t('echauffement.intro')),
        Center(
          child: Text(
            t.t('echauffement.temps').toUpperCase(),
            style: TextStyle(
              fontFamily: kPoliceTexte,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              letterSpacing: 1.4,
              color: c.texteSecondaire,
            ),
          ),
        ),
        Center(
          // Touché : une autre durée, et les Destiny suivent (avec un chrono).
          child: InkWell(
            key: const ValueKey('echauffement_duree'),
            borderRadius: BorderRadius.circular(12),
            onTap: _sp.avecChrono ? () => choisirDureeSpectacle(context, _sp) : null,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
                style: TextStyle(fontFamily: kPoliceTitres, fontWeight: FontWeight.w900, fontSize: 56, color: c.titre),
              ),
            ),
          ),
        ),
        if (_sp.avecChrono && _reste == 0) Center(child: Paragraphe(t.t('echauffement.fini'), gras: true)),
        Center(
          child: OutlinedButton.icon(
            key: const ValueKey('echauffement_basculer'),
            onPressed: _sp.basculer,
            icon: Icon(_sp.enMarche ? Icons.pause_rounded : Icons.timer_outlined),
            label: Text(_sp.enMarche
                ? t.t('echauffement.pause')
                : (_sp.demarre ? t.t('echauffement.reprendre') : t.t('echauffement.demarrer'))),
          ),
        ),
        SectionDestiny(titre: t.t('regie.scene'), enfants: [
          LieuEtDanger.troupe(contexte: widget.contexte, session: session),
        ]),
        SectionDestiny(titre: t.t('regie.paliers'), enfants: [
          FrisePaliers(textes: session.paliers, courant: _sp.palier),
        ]),
        SectionDestiny(titre: t.t('echauffement.personnages'), enfants: [
          for (final p in widget.session.personnages)
            RectangleArchetype(
              personnage: p,
              kids: session.kids,
              contexte: widget.contexte,
              reactions: true,
              onChanger: () => _changerArchetype(p),
              pied: widget.contexte.ia?.disponible == true && p.archetypeId.isNotEmpty
                  ? BoutonIA(
                      libelle: t.t('ia_jeu.idees_echauffement'),
                      disponible: widget.contexte.ia!.disponible,
                      action: () => _idees(p.archetypeId, p.animalId),
                    )
                  : null,
            ),
        ]),
        SectionDestiny(titre: t.t('echauffement.destinys'), enfants: [
          FriseDestiny(
            totalSecondes: session.dureeMinutes * 60,
            ecouleSecondes: _sp.ecoule,
            curseur: _sp.demarre,
            reperes: reperesDestiny(session),
            deplacer: _placer,
          ),
          const SizedBox(height: 6),
          Text(
            t.t('echauffement.plan', {
              'duree': '${session.dureeMinutes}',
              'liste': session.destinyMinutes.map((x) => '$x').join(' · '),
            }),
            key: const ValueKey('plan_destiny'),
            style: TextStyle(fontFamily: kPoliceTexte, fontWeight: FontWeight.w600, color: c.texte),
          ),
        ]),
        // À l'acte 4, un dilemme du danger, si ça sert l'histoire.
        if (_sp.palier == PalierId.tue && _dilemmes.isNotEmpty)
          SectionDestiny(titre: t.t('regie.dilemme'), enfants: [
            Paragraphe(t.t('regie.dilemme_aide'), italique: true),
            for (final d in _dilemmes.take(2))
              CadreLisere(
                couleur: c.or,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.nom, style: Theme.of(context).textTheme.titleMedium),
                  Paragraphe(d.situation),
                  Puce(d.choixA),
                  Puce(d.choixB),
                ]),
              ),
          ]),
        const SizedBox(height: 18),
        Center(
          child: OutlinedButton.icon(
            key: const ValueKey('terminer_spectacle'),
            onPressed: _terminer,
            icon: const Icon(Icons.flag_rounded),
            label: Text(t.t('regie.terminer')),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (aSorti, _) {
        if (!aSorti) _quitter();
      },
      child: page,
    );
  }
}
