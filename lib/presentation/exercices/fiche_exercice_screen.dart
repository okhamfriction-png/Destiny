import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/exercices/conduite_exercice.dart';
import '../../application/exercices/musique_exercice.dart';
import '../../application/minuteur/minuteur_controller.dart';
import '../../application/roles/banques_store.dart';
import '../../application/roles/roles_controller.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/repositories/catalog_store.dart';
import '../banques/banques_screen.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../minuteur/minuteur_screen.dart';
import '../roles/panneau_roles.dart';
import '../theme/destiny_theme.dart';
import 'chrono_exercice.dart';
import 'reglages_compacts.dart';
import 'conduite_vues.dart';
import 'destiny/exercices_destiny_section.dart';
import 'etapes_seance.dart';
import 'explication_exercice.dart';
import 'repertoire_exercices.dart';

/// La notion de la Bibliothèque que travaille chaque exercice de la grammaire
/// (clé d'entrée de `bibliotheque.entrees`). Un exercice absent prend la
/// notion de son thème.
const Map<String, String> kNotionsExercices = {
  'plans_de_genre': 'oeuvres',
  'a_la_maniere_de': 'oeuvres',
  'meme_scene_trois_styles': 'oeuvres',
  'doublage': 'oeuvres',
  'changement_de_genre': 'oeuvres',
  'zones_de_genre': 'oeuvres',
  'un_style_chacun': 'oeuvres',
  'trois_phrases': 'vouloir_besoin',
  'tout_va_bien': 'vouloir_besoin',
  'tout_le_monde_se_connait': 'lieux',
  'vouloir_en_deux_minutes': 'vouloir_besoin',
  'relais_a_quatre': 'lieux',
  'installer_le_lieu': 'lieux',
  'mains_occupees': 'lieux',
  'lieu_trois_niveaux': 'dangers',
  'deuxieme_lieu': 'lieux',
  'archetypes_du_desastre': 'archetypes',
  'sideration': 'archetypes',
  'echauffement_archetype': 'archetypes',
  'phrase_de_blessure': 'vouloir_besoin',
  'fige_du_besoin': 'regles',
  'appuyer_ou_ca_fait_mal': 'regles',
  'choix_seul': 'regles',
  'test_du_mobil_home': 'vouloir_besoin',
  'crow_deux_repliques': 'vouloir_besoin',
  'carte_secrete': 'vouloir_besoin',
  'monte_l_enjeu': 'vouloir_besoin',
  'bombe_a_retardement': 'dangers',
  'l_echange': 'vouloir_besoin',
  'bascule_de_statut': 'archetypes',
  'seconde_qui_atteint': 'vouloir_besoin',
  'test_a_b': 'vouloir_besoin',
  'journee_normale': 'lieux',
  'trois_crans': 'regles',
  'va_le_chercher': 'vouloir_besoin',
  'evenement_d_abord': 'dangers',
  'long_form_test': 'regles',
  'change': 'regles',
  'main_de_dieu': 'regles',
  'chapeau_a_repliques': 'regles',
  'lettre_de_reclamation': 'vouloir_besoin',
  'expert_mot_a_mot': 'archetypes',
  'fige_relais': 'regles',
  'soiree_des_manies': 'archetypes',
  'marionnettes': 'regles',
  'mot_souffle': 'regles',
  'le_retard': 'vouloir_besoin',
  'grand_recit': 'oeuvres',
  'quatre_reactions': 'archetypes',
  'niveaux_de_danger': 'dangers',
  'prise_de_conscience': 'dangers',
  'le_ralenti': 'archetypes',
  'statut_sous_la_menace': 'archetypes',
  'coup_a_la_porte': 'dangers',
  'echec_glorieux': 'regles',
  'oui_et': 'regles',
  'mais_donc': 'regles',
  'maitre_valet': 'archetypes',
  'crescendo': 'vouloir_besoin',
};

const Map<String, String> _notionsParTheme = {
  'crow': 'vouloir_besoin',
  'lieu': 'lieux',
  'destiny': 'regles',
  'enjeu': 'vouloir_besoin',
  'scene': 'regles',
  'jeux': 'regles',
  'danger': 'archetypes',
  'echauffement': 'regles',
  'statut': 'archetypes',
  'maniere': 'oeuvres',
};

/// La clé de la Bibliothèque où revoir la notion de [e].
String notionExercice(ExerciceGrammaire e) => kNotionsExercices[e.id] ?? _notionsParTheme[e.themeId] ?? 'regles';

/// Couleur d'un thème d'exercices de la grammaire : l'or, et le bleu Destiny
/// pour le thème Destiny (tout ce qui touche au rituel).
Color couleurThemeExercice(BuildContext context, String themeId) {
  final c = context.destiny;
  return themeId == 'destiny' ? c.bleuDestiny : c.titre;
}

/// Vrai si l'exercice vient d'une séance avec Mark Jane.
bool avecMarkJane(BuildContext context, ExerciceGrammaire e) =>
    e.source.contains(context.textes.t('exercices.mark_jane'));

/// Le badge « Avec Mark Jane ».
class BadgeMarkJane extends StatelessWidget {
  const BadgeMarkJane({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.or.withValues(alpha: c.sombre ? 0.2 : 0.14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: c.or),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: 13, color: c.titre),
        const SizedBox(width: 4),
        Text(
          context.textes.t('exercices.badge_mark_jane'),
          style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5, fontWeight: FontWeight.w700, color: c.texte),
        ),
      ]),
    );
  }
}

/// Une petite étiquette « icône + texte » (durée, joueurs).
class EtiquetteExercice extends StatelessWidget {
  const EtiquetteExercice({super.key, required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icone, size: 14, color: c.texteSecondaire),
      const SizedBox(width: 4),
      Flexible(
        child: Text(texte,
            style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire)),
      ),
    ]);
  }
}

/// L'étape de séance dont fait partie une fiche : la séance, et la place de
/// l'exercice.
class EtapeEnCours {
  const EtapeEnCours({required this.seance, required this.index, this.pageExercice});

  final SeanceExercices seance;
  final int index;

  /// La page d'un exercice du menu (le Long form), pour une étape qui y
  /// renvoie.
  final WidgetBuilder? Function(String id)? pageExercice;

  EtapeSeance get etape => seance.etapes[index];
  bool get derniere => index >= seance.etapes.length - 1;

  /// L'étape d'après, dans la même séance.
  EtapeEnCours get suivante => EtapeEnCours(seance: seance, index: index + 1, pageExercice: pageExercice);

  /// Le choix du coach est fait : ses étapes prennent la place de celle-ci.
  EtapeEnCours avecChoix(ChoixEtape choix) =>
      EtapeEnCours(seance: seance.avecChoix(index, choix), index: index, pageExercice: pageExercice);
}

/// La fiche d'un exercice de la grammaire : ce qu'on joue et le chrono,
/// rien d'autre. Le lieu, les comédiens (2, 3 ou 4) avec leurs prénoms,
/// rôles, relation et événement, ce que l'exercice fait tirer, la musique
/// d'un acte si on la veut, et un seul chrono. Tout ce qui explique
/// l'exercice est dans la bulle d'aide (le « ? »).
class FicheExerciceScreen extends StatefulWidget {
  const FicheExerciceScreen({
    super.key,
    required this.exercice,
    this.theme,
    this.rubrique,
    this.bibliotheque,
    this.catalogue,
    this.etape,
    this.minuteur,
    this.banques,
    this.destiny,
  });

  final ExerciceGrammaire exercice;
  final ThemeExercice? theme;

  /// La sous-catégorie du menu d'où l'on vient (en surtitre).
  final String? rubrique;
  final ContexteBibliotheque? bibliotheque;

  /// Les lieux du catalogue (sinon ceux de la bibliothèque, puis de la
  /// grammaire).
  final CatalogStore? catalogue;

  /// En séance : l'étape, et la suivante.
  final EtapeEnCours? etape;
  final MinuteurController? minuteur;
  final BanquesStore? banques;

  /// La musique des actes (sinon celle de l'onglet Exercices ; sans elle,
  /// pas de musique).
  final ContexteExercicesDestiny? destiny;

  @override
  State<FicheExerciceScreen> createState() => _FicheExerciceScreenState();
}

class _FicheExerciceScreenState extends State<FicheExerciceScreen> with PastilleMasquee {
  @override
  MinuteurController get minuteurDeLaPage => _m;
  @override
  bool get chronoDeLaPage => _monMinuteur;

  late final MinuteurController _m = widget.minuteur ?? MinuteurController.instance;
  late final BanquesStore _banques = widget.banques ?? BanquesStore.instance;

  /// Un seul temps : la durée d'une scène de l'exercice (ou de l'étape
  /// libre de la séance).
  late ReglageMinuteur _reglage = ReglageMinuteur(
    dureeS: widget.exercice.minuteur.dureeS,
    alerteS: widget.exercice.minuteur.alerteS,
  );
  List<LieuPourRoles>? _lieux;
  RolesController? _roles;

  /// Les archétypes, le danger, l'info secrète, le métronome, l'outil du
  /// coach : partagés avec le minuteur.
  ConduiteExercice? _conduite;
  MusiqueExercice? _musique;
  LieuPourRoles? _lieuChoisi;
  String get _lieu => _lieuChoisi?.nom ?? '';

  ExerciceGrammaire get _e => widget.exercice;
  ContexteExercicesDestiny? get _destiny => widget.destiny ?? ContexteExercicesDestiny.courant;
  bool get _avecLieu => _e.lieu != ModeLieu.aucun;

  /// Une étape de séance sans exercice (« Pause », « Débrief »).
  bool get _libre => widget.etape != null && !widget.etape!.etape.estExercice;

  /// Tout exercice a sa barre : le lieu (et son dé), la musique, la durée.
  /// Le lieu n'est tiré d'office que si l'exercice le demande.
  bool get _barre => _avecLieu || !_libre;
  bool get _avecRoles => _e.roles && _e.nbJoueurs > 0;

  /// Ce minuteur-ci (et pas celui d'un autre exercice).
  bool get _monMinuteur => _m.titre == _e.titre && identical(_m.roles, _roles) && identical(_m.conduite, _conduite);

  @override
  void initState() {
    super.initState();
    _banques.charger();
    // Revenir sur la fiche d'un exercice en cours : ses rôles et sa musique.
    if (_m.actif && _m.titre == _e.titre) {
      _roles = _m.roles;
      _conduite = _m.conduite;
      if (_m.musique case final MusiqueExercice x) _musique = x;
      _reglage = _m.reglage;
    }
    if (_musique == null && _barre) _musique = _destiny?.musiqueExercice();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_barre && _lieux == null) {
      lieuxPourRoles(widget.catalogue ?? widget.bibliotheque?.catalogue, context.grammaire).then((l) {
        if (mounted) setState(() => _lieux = l);
      });
    }
  }

  @override
  void dispose() {
    // Les rôles et la musique restent au minuteur tant qu'il tourne.
    if (!identical(_m.conduite, _conduite)) _conduite?.dispose();
    if (!identical(_m.roles, _roles)) _roles?.dispose();
    if (!identical(_m.musique, _musique)) _musique?.dispose();
    super.dispose();
  }

  RolesController _controleurRoles() =>
      _roles ??= RolesController(
        banque: _banques.banque,
        nombre: _e.nbJoueurs.clamp(_nombreMin, _nombreMax),
        avecSituation: _e.situation,
      );

  /// Deux, trois ou quatre comédiens (jamais plus que d'archétypes).
  int get _nombreMin => 2;
  int get _nombreMax =>
      _e.archetypes == ModeArchetypes.aucun ? 4 : min(4, context.grammaire.archetypes.length);

  ConduiteExercice _creerConduite() {
    final g = context.grammaire;
    return ConduiteExercice(
      exercice: _e,
      archetypes: g.archetypes,
      dangers: g.dangers,
      banques: {
        for (final b in [..._e.banques, if (_e.infoSecrete.isNotEmpty) _e.infoSecrete]) b: _banques.contenu('banques.$b'),
      },
      roles: _roles,
    );
  }

  void _choisirLieu(LieuPourRoles l) {
    setState(() => _lieuChoisi = l);
    _conduite?.lieu = l.nom;
    if (_avecRoles && _banques.charge) _controleurRoles().definirLieu(l.nom, l.roles);
    _musiqueSurLeLieu(l.nom);
  }

  /// Une musique choisie sans lieu : on en tire un, pour qu'elle joue.
  void _lieuPourLaMusique(int acte) {
    final lieux = _lieux;
    if (acte == 0 || _lieu.isNotEmpty || lieux == null || lieux.isEmpty) return;
    _choisirLieu(lieux[Random().nextInt(lieux.length)]);
  }

  /// La durée, dans la barre : cachée dès que le chrono est parti.
  Widget _boutonDuree() => ListenableBuilder(
        listenable: _m,
        builder: (context, _) {
          if (_monMinuteur && _m.phase != PhaseMinuteur.pret) return const SizedBox.shrink();
          final r = _monMinuteur ? _m.reglage : _reglage;
          return BoutonDuree(
            key: const ValueKey('bouton_duree'),
            dureeS: r.dureeS,
            avecValeur: false,
            onChanged: (s) => _regler(r.copie(dureeS: s)),
          );
        },
      );

  /// La musique suit le lieu tiré.
  Future<void> _musiqueSurLeLieu(String nom) async {
    final x = _musique;
    final d = _destiny;
    if (x == null || d == null) return;
    final id = await d.idDuLieu(nom);
    if (mounted && identical(x, _musique)) x.lieuId = id;
  }

  /// Le chrono part. Si un autre exercice tient le minuteur, on demande
  /// d'abord.
  Future<void> _demarrer() async {
    final nav = Navigator.of(context);
    final suite = _suite(nav);
    _conduite?.cacherSecrets();
    if (_m.actif && !_monMinuteur) {
      final ok = await preparerMinuteur(context, _reglage, titre: _e.titre, ouvrir: false, controleur: _m);
      if (!ok) return;
    }
    if (!_monMinuteur || !_m.actif) {
      _m.preparer(
        _reglage,
        titre: _e.titre,
        roles: _avecRoles ? _roles : null,
        conduite: _conduite,
        musique: _musique,
        suite: suite,
      );
    }
    _m.demarrer();
    if (mounted) setState(() {});
  }

  void _regler(ReglageMinuteur r) {
    setState(() => _reglage = r);
    if (_monMinuteur) _m.regler(r);
  }

  SuiteSeance? _suite(NavigatorState nav) {
    final etape = widget.etape;
    if (etape == null || etape.derniere) return null;
    final suivante = etape.suivante;
    return SuiteSeance(
      libelle: titreEtape(context.grammaire, suivante.etape),
      ouvrir: () => nav.pushReplacement(MaterialPageRoute<void>(
        builder: (ctx) => pageEtape(ctx, suivante,
            bibliotheque: widget.bibliotheque,
            catalogue: widget.catalogue,
            minuteur: widget.minuteur,
            banques: widget.banques),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final e = _e;
    final couleur = couleurThemeExercice(context, e.themeId);
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.$x', v);
    final etape = widget.etape;
    final banquesConduites = e.tirageAuto || e.outil == OutilCoach.reactions;
    final g = context.grammaire;
    final theme = widget.theme ?? g.themeExercice(e.themeId);
    final libre = _libre;
    final niveauEmotions = theme?.acte == 1 ? 'leger' : '';
    final lie = etape == null || etape.etape.exerciceLie.isEmpty ? null : etape.pageExercice?.call(etape.etape.exerciceLie);

    return ListenableBuilder(
      listenable: Listenable.merge([_banques]),
      builder: (context, _) {
        if (_avecRoles && _banques.charge && _roles == null) {
          final r = _controleurRoles();
          final l = _lieuChoisi;
          if (l != null) r.definirLieu(l.nom, l.roles);
        }
        if (_e.conduit && _banques.charge && _conduite == null) {
          _conduite = _creerConduite()..lieu = _lieu;
        }
        final conduite = _conduite;
        final roles = _roles;
        // Un panneau de l'exercice, rafraîchi tout seul.
        Widget panneau(Widget Function(ConduiteExercice) f) => conduite == null
            ? const SizedBox.shrink()
            : ListenableBuilder(listenable: Listenable.merge([conduite, roles, _m]), builder: (_, __) => f(conduite));
        final aTirer = <Widget>[
          if (!banquesConduites)
            for (final b in e.banques)
              TirageBanque(
                  key: ValueKey('fiche_banque_$b'), cle: 'banques.$b', banques: _banques, niveauParDefaut: niveauEmotions),
          if (e.cartesATirer.isNotEmpty) TirageCartes(cartes: e.cartesATirer, couleur: couleur),
          if (e.conduit) ...[
            panneau((x) => QuiAQuiB(conduite: x)),
            panneau((x) => PanneauInfoSecrete(conduite: x)),
            panneau((x) => PanneauMetronome(conduite: x, bat: _monMinuteur && _m.tourne)),
            panneau((x) => PanneauTirages(conduite: x)),
            panneau((x) => PanneauArchetypes(conduite: x)),
            panneau((x) => PanneauDanger(conduite: x)),
          ],
        ];
        final musique = _musique;
        return PageDestiny(
          titre: etape?.seance.titre ?? widget.rubrique ?? theme?.nom ?? e.titre,
          actions: [
            if (!libre) BoutonFavori(id: e.id, nom: e.titre),
            BoutonAide(
              nom: e.titre,
              contenu: (_) => AideExerciceGrammaire(
                exercice: e,
                theme: theme,
                note: etape?.etape.note ?? '',
                bibliotheque: libre ? null : widget.bibliotheque,
              ),
            ),
          ],
          enfants: [
            BandeauAffiche(titre: e.titre),
            // Une étape libre n'a que sa note : c'est tout ce qu'il y a à faire.
            if (etape != null && libre && etape.etape.note.isNotEmpty) ...[
              const SizedBox(height: 14),
              NoteCoach(etape.etape.note),
            ],
            if (lie != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey('etape_exercice_lie'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: lie)),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(k('ouvrir_exercice_lie')),
              ),
            ],
            // La barre : le lieu et son dé, la musique, la durée. Puis les
            // rôles. Pas de titre, les icônes disent ce que c'est.
            if (_barre)
              _Bloc(enfants: [
                if (_lieux == null)
                  const SizedBox(height: kTailleBoutonBarre)
                else
                  ChoixLieuRoles(
                    key: const ValueKey('fiche_lieu'),
                    lieux: _lieux!,
                    lieu: roles?.lieu.isNotEmpty == true ? roles!.lieu : _lieu,
                    tirerAuDebut: e.lieu == ModeLieu.tire && (roles?.tirage.estVide ?? true),
                    verrouille: roles?.verrouille ?? false,
                    onLieu: _choisirLieu,
                    apres: [
                      if (musique != null)
                        BoutonMusiqueExercice(
                            key: const ValueKey('fiche_musique'), musique: musique, onChoisi: _lieuPourLaMusique),
                      _boutonDuree(),
                    ],
                  ),
                if (e.lieu == ModeLieu.choisi && _lieu.isEmpty && (roles?.tirage.estVide ?? true))
                  Paragraphe(k('lieu_a_choisir'), italique: true),
                if (_avecRoles && roles != null) ...[
                  const SizedBox(height: 12),
                  PanneauRoles(
                    controleur: roles,
                    conduite: conduite,
                    epure: true,
                    // A et B : toujours deux.
                    reglerNombre: !e.inverseParTour,
                    nombreMin: _nombreMin,
                    nombreMax: _nombreMax,
                  ),
                  // L'événement de la paire de rôles, quand l'exercice ne le
                  // donne pas d'office.
                  if (!e.situation) BoutonEvenement(roles: roles),
                ],
              ]),
            if (aTirer.isNotEmpty) SectionDestiny(titre: k('coach.preparer'), enfants: aTirer),
            _Bloc(enfants: [
              // Une étape libre n'a pas de barre : sa durée, à droite.
              if (!_barre) ...[Align(alignment: Alignment.centerRight, child: _boutonDuree()), const SizedBox(height: 10)],
              ListenableBuilder(
                listenable: _m,
                builder: (context, _) => ChronoExercice(
                  key: const ValueKey('fiche_chrono'),
                  minuteur: _m,
                  mien: _monMinuteur,
                  reglage: _monMinuteur ? _m.reglage : _reglage,
                  onDemarrer: _demarrer,
                  conduite: conduite,
                ),
              ),
              // Ce que le coach peut crier (« Change ! »), sous le chrono.
              if (e.appelsCoach.isNotEmpty) ...[
                const SizedBox(height: 18),
                AppelsCoach(key: const ValueKey('fiche_appels'), appels: e.appelsCoach, aides: e.aideAppels),
              ],
              // L'outil du coach des exercices de danger : les niveaux, le
              // ralenti, les statuts.
              if (conduite != null && e.outil != OutilCoach.aucun) ...[
                const SizedBox(height: 14),
                panneau((x) => OutilDuCoach(conduite: x)),
              ],
            ]),
            if (etape != null && etape.etape.priorite)
              SectionDestiny(titre: t.t('seances.priorite_titre'), enfants: [ChampPriorite(seanceId: etape.seance.id)]),
            if (etape != null && !etape.derniere) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                key: const ValueKey('fiche_suivant'),
                onPressed: () => _suite(Navigator.of(context))?.ouvrir(),
                icon: const Icon(Icons.skip_next_rounded),
                label: Text(t.t('seances.suivant', {'titre': titreEtape(g, etape.seance.etapes[etape.index + 1])})),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// « Ajouter l'événement » : la situation de chaque paire de rôles, tirée
/// d'un tap (et retirée d'un autre), pour les exercices qui ne la donnent
/// pas d'office.
class BoutonEvenement extends StatelessWidget {
  const BoutonEvenement({super.key, required this.roles});

  final RolesController roles;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    return ListenableBuilder(
      listenable: roles,
      builder: (context, _) {
        if (roles.tirage.estVide) return const SizedBox.shrink();
        final avec = roles.avecSituation;
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('fiche_evenement'),
            onPressed: roles.verrouille
                ? null
                : () => avec ? roles.masquerSituations() : roles.revelerSituations(),
            icon: Icon(avec ? Icons.remove_circle_outline_rounded : Icons.bolt_rounded, size: 18),
            label: Text(t.t(avec ? 'exercices.evenement_retirer' : 'exercices.evenement_ajouter')),
          ),
        );
      },
    );
  }
}

/// Un bloc de la fiche, sans titre : il se reconnaît à ses icônes.
class _Bloc extends StatelessWidget {
  const _Bloc({required this.enfants});

  final List<Widget> enfants;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: enfants),
      );
}

/// Tout ce qui explique un exercice de la grammaire, dans la bulle d'aide :
/// à quoi il sert, comment on le joue, les exemples, ce qu'il ne faut pas
/// faire, ce qui compte, la variante, puis les règles du jour, les
/// questions du thème, les règles de la relation, les repères, les appels
/// du coach, ce qu'on observe, le débrief, la source.
class AideExerciceGrammaire extends StatelessWidget {
  const AideExerciceGrammaire({
    super.key,
    required this.exercice,
    this.theme,
    this.note = '',
    this.bibliotheque,
  });

  final ExerciceGrammaire exercice;
  final ThemeExercice? theme;

  /// La note du coach pour cette étape de séance.
  final String note;
  final ContexteBibliotheque? bibliotheque;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final e = exercice;
    final g = context.grammaire;
    final couleur = couleurThemeExercice(context, e.themeId);
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.$x', v);
    final explication = explicationGrammaire(e);
    final questions = theme?.questions ?? const <String>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note.isNotEmpty) ...[NoteCoach(note), const SizedBox(height: 8)],
      if (explication.but.isNotEmpty || explication.etapes.isNotEmpty) ExplicationVue(explication: explication),
      for (final r in g.reglesDuTheme(e.themeId)) CarteReglesDeJeu(regles: r, ouverte: true),
      if (questions.isNotEmpty)
        SectionDestiny(key: const ValueKey('aide_questions'), titre: k('questions_theme'), enfants: [
          for (final q in questions) Puce(q),
        ]),
      if (e.situation || e.roles)
        SectionDestiny(
          key: const ValueKey('aide_regles_relation'),
          titre: t.t('roles.regles_titre'),
          enfants: const [ReglesRelation()],
        ),
      if (e.outil == OutilCoach.niveaux && e.reperes.isNotEmpty)
        SectionDestiny(titre: k('coach.niveau'), enfants: [ReperesNiveaux(e.reperes)]),
      if (e.appelsCoach.isNotEmpty) ...[
        const SizedBox(height: 22),
        AppelsCoach(key: const ValueKey('aide_appels'), appels: e.appelsCoach, aides: e.aideAppels),
      ],
      if (e.questionEntreTours.isNotEmpty)
        SectionDestiny(
          key: const ValueKey('aide_a_observer'),
          titre: k('coach.a_observer'),
          enfants: [EncartReplique(e.questionEntreTours, couleur: couleur, taille: 15.5)],
        ),
      if (e.debrief.isNotEmpty)
        SectionDestiny(titre: k('debrief'), enfants: [EncartReplique(e.debrief, couleur: couleur, taille: 14.5)]),
      if (bibliotheque != null) ...[
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () {
            final page = pageBibliotheque(notionExercice(e), bibliotheque!);
            if (page != null) Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
          },
          icon: const Icon(Icons.menu_book_rounded, size: 18),
          label: Text(k('voir_bibliotheque')),
        ),
      ],
      if (e.source.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(
          k('source', {'source': e.source}),
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire),
        ),
      ],
    ]);
  }
}

/// Le tirage des cartes d'un exercice : une carte au hasard, jamais deux fois
/// la même de suite, et la liste complète repliée.
class TirageCartes extends StatefulWidget {
  const TirageCartes({super.key, required this.cartes, required this.couleur, this.hasard});

  final List<String> cartes;
  final Color couleur;
  final Random? hasard;

  @override
  State<TirageCartes> createState() => _TirageCartesState();
}

class _TirageCartesState extends State<TirageCartes> {
  late final Random _rng = widget.hasard ?? Random();
  int? _courante;

  void _tirer() {
    final n = widget.cartes.length;
    if (n == 0) return;
    var i = _rng.nextInt(n);
    if (n > 1 && i == _courante) i = (i + 1 + _rng.nextInt(n - 1)) % n;
    setState(() => _courante = i);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final carte = _courante == null ? null : widget.cartes[_courante!];
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.$x', v);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Paragraphe(k('cartes_aide')),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Container(
          key: ValueKey(_courante),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: widget.couleur.withValues(alpha: c.sombre ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: widget.couleur.withValues(alpha: 0.6)),
          ),
          child: Text(
            carte ?? k('cartes_vide'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: carte == null ? kPoliceTexte : kPoliceTitres,
              fontSize: carte == null ? 14 : 20,
              height: 1.3,
              fontWeight: carte == null ? FontWeight.w400 : FontWeight.w700,
              color: carte == null ? c.texteSecondaire : c.texte,
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: _tirer,
        icon: const Icon(Icons.shuffle_rounded),
        label: Text(k('tirer')),
      ),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: Text(k('toutes_cartes', {'n': '${widget.cartes.length}'}),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire)),
          children: [
            for (var i = 0; i < widget.cartes.length; i++)
              InkWell(
                onTap: () => setState(() => _courante = i),
                child: Puce(widget.cartes[i]),
              ),
          ],
        ),
      ),
    ]);
  }
}
