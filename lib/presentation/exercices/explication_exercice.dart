import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/exercices/musique_exercice.dart';

import '../../domain/entities/exercice.dart';
import '../../domain/grammaire/modeles.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../../application/minuteur/minuteur_controller.dart';
import '../minuteur/minuteur_screen.dart';
import '../roles/panneau_roles.dart';
import 'chrono_exercice.dart';
import 'destiny/exercices_destiny_section.dart';
import 'reglages_compacts.dart';
import '../theme/destiny_theme.dart';
import 'repertoire_exercices.dart';

/// L'explication d'un exercice du carnet : la sienne, sinon sa consigne.
ExplicationExercice explicationCarnet(Exercice e) =>
    e.explication ?? ExplicationExercice(but: '', etapes: [e.consigne]);

/// L'explication d'un exercice de la grammaire, tirée de sa fiche.
ExplicationExercice explicationGrammaire(ExerciceGrammaire e) => ExplicationExercice(
      but: e.but,
      joueurs: e.joueurs,
      etapes: e.consignes.isNotEmpty ? e.consignes : e.etapes,
      exemple: e.exempleJoue,
      exemples: e.exemples,
      aEviter: e.contreExemples,
      astuce: e.ceQuiCompte,
      variante: e.variante,
    );

/// Le « ? » à côté d'un exercice : l'explication s'ouvre dans une fenêtre.
class BoutonExplication extends StatelessWidget {
  const BoutonExplication({super.key, required this.nom, required this.explication});

  final String nom;
  final ExplicationExercice explication;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: context.textes.t('exercices.explication', {'nom': nom}),
        icon: Icon(Icons.help_outline_rounded, color: context.destiny.titre),
        onPressed: () => ouvrirEnFenetre(
          context,
          PageDestiny(titre: nom, enfants: [ExplicationVue(explication: explication)]),
        ),
      );
}

/// La bulle d'aide d'un exercice (le « ? » en haut de sa fiche) : tout ce
/// qui l'explique, dans une fenêtre.
class BoutonAide extends StatelessWidget {
  const BoutonAide({super.key, required this.nom, required this.contenu});

  final String nom;
  final WidgetBuilder contenu;

  @override
  Widget build(BuildContext context) => IconButton(
        key: const ValueKey('aide_exercice'),
        tooltip: context.textes.t('exercices.explication', {'nom': nom}),
        icon: Icon(Icons.help_outline_rounded, color: context.destiny.titre),
        onPressed: () => ouvrirEnFenetre(
          context,
          PageDestiny(titre: nom, enfants: [Builder(builder: contenu)]),
        ),
      );
}

/// L'explication, de haut en bas : à quoi ça sert, comment on joue, un
/// exemple, ce qu'il ne faut pas faire, l'astuce.
class ExplicationVue extends StatelessWidget {
  const ExplicationVue({super.key, required this.explication});

  final ExplicationExercice explication;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = explication;
    String k(String cle) => t.t('exercices.$cle');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (x.but.isNotEmpty) SectionDestiny(titre: k('a_quoi'), espace: 22, enfants: [Paragraphe(x.but)]),
      SectionDestiny(titre: k('consignes'), enfants: [
        if (x.joueurs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Icon(Icons.groups_outlined, size: 20, color: c.titre),
              const SizedBox(width: 8),
              Expanded(
                child: Text(x.joueurs,
                    style: TextStyle(
                        fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w700, color: c.texte)),
              ),
            ]),
          ),
        for (final (i, e) in x.etapes.indexed) Puce(e, numero: i + 1),
      ]),
      if (x.exemple.isNotEmpty) SectionDestiny(titre: k('exemple_joue'), enfants: [ExempleJoue(x.exemple)]),
      if (x.exemples.isNotEmpty)
        SectionDestiny(titre: k('exemples'), enfants: [for (final e in x.exemples) Puce(e)]),
      if (x.aEviter.isNotEmpty)
        SectionDestiny(titre: k('contre_exemples'), enfants: [for (final e in x.aEviter) Puce(e)]),
      if (x.astuce.isNotEmpty)
        SectionDestiny(titre: k('astuce'), enfants: [EncartReplique(x.astuce, couleur: c.or, taille: 15)]),
      if (x.variante.isNotEmpty) SectionDestiny(titre: k('variante'), enfants: [Paragraphe(x.variante)]),
    ]);
  }
}

/// Un exemple joué, comme un bout de texte de théâtre : le nom en or, la
/// réplique, et les didascalies en italique.
class ExempleJoue extends StatelessWidget {
  const ExempleJoue(this.lignes, {super.key});

  final List<String> lignes;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final base = TextStyle(fontFamily: kPoliceTexte, fontSize: 15.5, height: 1.4, color: c.texte);
    return CadreLisere(
      couleur: c.or,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final l in lignes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: switch (l.split(' | ')) {
              [final nom, final replique] => Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$nom\u00a0: ', style: TextStyle(fontWeight: FontWeight.w800, color: c.titre)),
                    TextSpan(text: replique),
                  ]),
                  style: base,
                ),
              _ => Text(l, style: base.copyWith(fontStyle: FontStyle.italic, color: c.texteSecondaire)),
            },
          ),
      ]),
    );
  }
}

/// La fiche d'un exercice du carnet : son titre et son chrono. Son
/// explication est dans la bulle d'aide (le « ? »).
class FicheCarnetScreen extends StatefulWidget {
  const FicheCarnetScreen({super.key, required this.exercice, this.rubrique, this.minuteur});

  final Exercice exercice;

  /// La sous-catégorie du menu d'où l'on vient (en titre).
  final String? rubrique;
  final MinuteurController? minuteur;

  @override
  State<FicheCarnetScreen> createState() => _FicheCarnetScreenState();
}

class _FicheCarnetScreenState extends State<FicheCarnetScreen> with PastilleMasquee {
  @override
  MinuteurController get minuteurDeLaPage => _m;
  @override
  bool get chronoDeLaPage => _mien;

  late final MinuteurController _m = widget.minuteur ?? MinuteurController.instance;
  Exercice get _e => widget.exercice;

  /// Un seul temps : la durée d'une scène.
  late ReglageMinuteur _reglage = ReglageMinuteur(dureeS: _e.reglageMinuteur.dureeS);

  bool get _mien => _m.titre == _e.nom && _m.roles == null && _m.conduite == null;

  // Le lieu et la musique, comme dans tout exercice : au choix, jamais
  // tirés d'office (le carnet n'en a pas besoin pour jouer).
  List<LieuPourRoles>? _lieux;
  LieuPourRoles? _lieuChoisi;
  MusiqueExercice? _musique;
  ContexteExercicesDestiny? get _destiny => ContexteExercicesDestiny.courant;

  @override
  void initState() {
    super.initState();
    // Revenir sur la fiche d'un exercice en cours : sa musique, sa durée.
    if (_m.actif && _mien) {
      if (_m.musique case final MusiqueExercice x) _musique = x;
      _reglage = _m.reglage;
    }
    _musique ??= _destiny?.musiqueExercice();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lieux == null) {
      lieuxPourRoles(_destiny?.catalogue, context.grammaire).then((l) {
        if (mounted) setState(() => _lieux = l);
      });
    }
  }

  @override
  void dispose() {
    // La musique reste au minuteur tant qu'il tourne.
    if (!identical(_m.musique, _musique)) _musique?.dispose();
    super.dispose();
  }

  Future<void> _choisirLieu(LieuPourRoles l) async {
    setState(() => _lieuChoisi = l);
    final x = _musique;
    final d = _destiny;
    if (x == null || d == null) return;
    final id = await d.idDuLieu(l.nom);
    if (mounted && identical(x, _musique)) x.lieuId = id;
  }

  /// Une musique choisie sans lieu : on en tire un, pour qu'elle joue.
  void _lieuPourLaMusique(int acte) {
    final lieux = _lieux;
    if (acte == 0 || _lieuChoisi != null || lieux == null || lieux.isEmpty) return;
    _choisirLieu(lieux[Random().nextInt(lieux.length)]);
  }

  Future<void> _demarrer() async {
    if (!_mien || !_m.actif) {
      final ok = await preparerMinuteur(context, _reglage, titre: _e.nom, ouvrir: false, controleur: _m);
      if (!ok) return;
      _m.preparer(_reglage, titre: _e.nom, musique: _musique);
    }
    _m.demarrer();
  }

  void _regler(ReglageMinuteur r) {
    setState(() => _reglage = r);
    if (_mien) _m.regler(r);
  }

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final lieux = _lieux;
    final musique = _musique;
    return PageDestiny(
      titre: widget.rubrique ?? e.categorie,
      actions: [
        BoutonFavori(id: e.id, nom: e.nom),
        BoutonAide(nom: e.nom, contenu: (_) => ExplicationVue(explication: explicationCarnet(e))),
      ],
      enfants: [
        BandeauAffiche(titre: e.nom),
        const SizedBox(height: 22),
        // La barre : le lieu et son dé, la musique, la durée.
        if (lieux == null)
          const SizedBox(height: kTailleBoutonBarre)
        else
          ChoixLieuRoles(
            key: const ValueKey('fiche_lieu'),
            lieux: lieux,
            lieu: _lieuChoisi?.nom ?? '',
            tirerAuDebut: false,
            onLieu: _choisirLieu,
            apres: [
              if (musique != null)
                BoutonMusiqueExercice(
                    key: const ValueKey('fiche_musique'), musique: musique, onChoisi: _lieuPourLaMusique),
              ListenableBuilder(
                listenable: _m,
                builder: (context, _) {
                  if (_mien && _m.phase != PhaseMinuteur.pret) return const SizedBox.shrink();
                  final r = _mien ? _m.reglage : _reglage;
                  return BoutonDuree(
                    key: const ValueKey('bouton_duree'),
                    dureeS: r.dureeS,
                    avecValeur: false,
                    onChanged: (s) => _regler(r.copie(dureeS: s)),
                  );
                },
              ),
            ],
          ),
        const SizedBox(height: 14),
        ListenableBuilder(
          listenable: _m,
          builder: (context, _) => ChronoExercice(
            key: const ValueKey('fiche_chrono'),
            minuteur: _m,
            mien: _mien,
            reglage: _mien ? _m.reglage : _reglage,
            onDemarrer: _demarrer,
          ),
        ),
        if (e.appelsCoach.isNotEmpty) ...[
          const SizedBox(height: 22),
          AppelsCoach(key: const ValueKey('fiche_appels'), appels: e.appelsCoach, aides: e.aideAppels),
        ],
      ],
    );
  }
}

/// « 3 », « 2,5 » : une durée en minutes.
String minutesExercice(int s) => s % 60 == 0 ? '${s ~/ 60}' : (s / 60).toStringAsFixed(1).replaceAll('.', ',');
