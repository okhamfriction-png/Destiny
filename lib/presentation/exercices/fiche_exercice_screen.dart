import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/exercices/conduite_exercice.dart';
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
import 'conduite_vues.dart';
import 'etapes_seance.dart';
import 'explication_exercice.dart';
import 'repertoire_exercices.dart';

/// La notion de la Bibliothèque que travaille chaque exercice de la grammaire
/// (clé d'entrée de `bibliotheque.entrees`). Un exercice absent prend la
/// notion de son thème.
const Map<String, String> kNotionsExercices = {
  'plans_de_genre': 'oeuvres',
  'trois_phrases': 'vouloir_besoin',
  'tout_va_bien': 'vouloir_besoin',
  'crow_30_secondes': 'vouloir_besoin',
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
  'long_form_labo': 'regles',
  'scene_1_en_duo': 'vouloir_besoin',
  'test_du_mobil_home': 'vouloir_besoin',
  'crow_deux_repliques': 'vouloir_besoin',
  'lieu_roles_situation': 'vouloir_besoin',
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

/// La fiche d'un exercice de la grammaire, de haut en bas : le titre (et
/// les questions du thème), le but, les consignes et les exemples, les
/// boutons « Tirer » des banques, le lieu et les rôles tirés, le minuteur
/// prérempli, les appels du coach en gros, le débrief. En séance,
/// l'exercice suivant.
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
  });

  final ExerciceGrammaire exercice;
  final ThemeExercice? theme;

  /// La sous-catégorie du menu d'où l'on vient (en titre) ; sinon, le thème.
  final String? rubrique;
  final ContexteBibliotheque? bibliotheque;

  /// Les lieux du catalogue (sinon ceux de la bibliothèque, puis de la
  /// grammaire).
  final CatalogStore? catalogue;

  /// En séance : l'étape, sa durée et la suivante.
  final EtapeEnCours? etape;
  final MinuteurController? minuteur;
  final BanquesStore? banques;

  @override
  State<FicheExerciceScreen> createState() => _FicheExerciceScreenState();
}

class _FicheExerciceScreenState extends State<FicheExerciceScreen> {
  late final MinuteurController _m = widget.minuteur ?? MinuteurController.instance;
  late final BanquesStore _banques = widget.banques ?? BanquesStore.instance;
  late ReglageMinuteur _reglage = widget.etape == null
      ? widget.exercice.minuteur
      : widget.exercice.minuteur.pourMinutes(widget.etape!.etape.minutes);
  List<LieuPourRoles>? _lieux;
  RolesController? _roles;

  /// Les étapes, les archétypes et le danger, partagés avec le minuteur.
  ConduiteExercice? _conduite;
  LieuPourRoles? _lieuChoisi;
  String get _lieu => _lieuChoisi?.nom ?? '';

  ExerciceGrammaire get _e => widget.exercice;
  bool get _avecLieu => _e.lieu != ModeLieu.aucun;
  bool get _avecRoles => _e.roles && _e.nbJoueurs > 0;

  /// Ce minuteur-ci (et pas celui d'un autre exercice).
  bool get _monMinuteur => _m.titre == _e.titre && identical(_m.roles, _roles) && identical(_m.conduite, _conduite);

  @override
  void initState() {
    super.initState();
    _banques.charger();
    // Revenir sur la fiche d'un exercice en cours : ses rôles.
    if (_m.actif && _m.titre == _e.titre) {
      _roles = _m.roles;
      _conduite = _m.conduite;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_avecLieu && _lieux == null) {
      lieuxPourRoles(widget.catalogue ?? widget.bibliotheque?.catalogue, context.grammaire).then((l) {
        if (mounted) setState(() => _lieux = l);
      });
    }
  }

  @override
  void dispose() {
    // Les rôles restent au minuteur tant qu'il tourne.
    if (!identical(_m.conduite, _conduite)) _conduite?.dispose();
    if (!identical(_m.roles, _roles)) _roles?.dispose();
    super.dispose();
  }

  RolesController _controleurRoles() =>
      _roles ??= RolesController(
        banque: _banques.banque,
        nombre: _e.nbJoueurs.clamp(1, RolesController.nombreMax),
        avecSituation: _e.situation,
      );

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

  /// Un nouveau tour : les rôles sont retirés, et le lieu aussi si
  /// l'exercice le veut.
  void Function(int)? _nouveauTour(RolesController? roles) {
    if (roles == null || !(_e.rolesParTour || _e.lieuParTour)) return null;
    final lieux = _lieux ?? const <LieuPourRoles>[];
    final rng = Random();
    final lieuParTour = _e.lieuParTour;
    return (_) {
      final autres = [for (final l in lieux) if (l.nom != roles.lieu) l];
      if (lieuParTour && autres.isNotEmpty) {
        final l = autres[rng.nextInt(autres.length)];
        roles.definirLieu(l.nom, l.roles, force: true);
      } else {
        roles.tirer(force: true);
      }
    };
  }

  void _choisirLieu(LieuPourRoles l) {
    setState(() => _lieuChoisi = l);
    _conduite?.lieu = l.nom;
    if (_avecRoles && _banques.charge) _controleurRoles().definirLieu(l.nom, l.roles);
  }

  Future<void> _lancer() async {
    final nav = Navigator.of(context);
    final suite = _suite(nav);
    final roles = _avecRoles ? _roles : null;
    _conduite?.cacherSecrets();
    if (_m.actif && !_monMinuteur) {
      final ok = await preparerMinuteur(context, _reglage, titre: _e.titre, ouvrir: false, controleur: _m);
      if (!ok) return;
    }
    if (!_monMinuteur || !_m.actif) {
      _m.preparer(
        _reglage,
        titre: _e.titre,
        appels: _e.appelsCoach,
        roles: roles,
        conduite: _conduite,
        auNouveauTour: _nouveauTour(roles),
        duosAlternes: _e.duosAlternes,
        suite: suite,
      );
    }
    if (mounted) await ouvrirMinuteur(context, controleur: _m);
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
    final c = context.destiny;
    final e = _e;
    final couleur = couleurThemeExercice(context, e.themeId);
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.$x', v);
    void ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    final questions = widget.theme?.questions ?? context.grammaire.themeExercice(e.themeId)?.questions ?? const [];
    final etape = widget.etape;
    final banquesConduites = e.tirageAuto || e.outil == OutilCoach.reactions;
    final g = context.grammaire;
    // Une étape de séance sans exercice (« Pause », « Débrief »).
    final libre = etape != null && !etape.etape.estExercice;
    final niveauEmotions = (widget.theme ?? g.themeExercice(e.themeId))?.acte == 1 ? 'leger' : '';
    final lie = etape == null || etape.etape.exerciceLie.isEmpty ? null : etape.pageExercice?.call(etape.etape.exerciceLie);

    return ListenableBuilder(
      listenable: Listenable.merge([_m, _banques]),
      builder: (context, _) {
        if (_avecRoles && _banques.charge && _roles == null) {
          final r = _controleurRoles();
          final l = _lieuChoisi;
          if (l != null) r.definirLieu(l.nom, l.roles);
        }
        if (_e.conduit && _banques.charge && _conduite == null) {
          _conduite = _creerConduite()..lieu = _lieu;
        }
        final enCours = _monMinuteur && _m.actif;
        final conduite = _conduite;
        // Un panneau du coach, rafraîchi tout seul.
        Widget panneau(Widget Function(ConduiteExercice) f) => conduite == null
            ? const SizedBox.shrink()
            : ListenableBuilder(listenable: Listenable.merge([conduite, _roles]), builder: (_, __) => f(conduite));
        return PageDestiny(
          titre: etape?.seance.titre ?? widget.rubrique ?? widget.theme?.nom ?? e.titre,
          actions: [if (!libre) BoutonFavori(id: e.id, nom: e.titre)],
          enfants: [
            if (etape != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  t.t('seances.etape', {'n': '${etape.index + 1}', 'total': '${etape.seance.etapes.length}'}),
                  key: const ValueKey('fiche_etape'),
                  style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, fontWeight: FontWeight.w700, color: c.titre),
                ),
              ),
            BandeauAffiche(surtitre: widget.rubrique ?? widget.theme?.nom, titre: e.titre, sousTitre: e.notion),
            const SizedBox(height: 10),
            Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (e.duree.isNotEmpty) EtiquetteExercice(icone: Icons.timer_outlined, texte: e.duree),
              if (e.joueurs.isNotEmpty) EtiquetteExercice(icone: Icons.groups_outlined, texte: e.joueurs),
              if (avecMarkJane(context, e)) const BadgeMarkJane(),
            ]),
            for (final r in g.reglesDuTheme(e.themeId)) CarteReglesDeJeu(regles: r),
            if (etape != null && etape.etape.note.isNotEmpty) ...[
              const SizedBox(height: 14),
              NoteCoach(etape.etape.note),
            ],
            if (lie != null)
              OutlinedButton.icon(
                key: const ValueKey('etape_exercice_lie'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: lie)),
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(k('ouvrir_exercice_lie')),
              ),
            if (etape != null && etape.etape.priorite)
              SectionDestiny(titre: t.t('seances.priorite_titre'), enfants: [ChampPriorite(seanceId: etape.seance.id)]),
            if (questions.isNotEmpty) ...[
              const SizedBox(height: 14),
              CadreLisere(
                key: const ValueKey('fiche_questions'),
                couleur: couleur,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final q in questions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(q,
                          style: TextStyle(
                              fontFamily: kPoliceTitres, fontSize: 17, fontWeight: FontWeight.w800, color: c.texte)),
                    ),
                ]),
              ),
            ],
            if (e.but.isNotEmpty) SectionDestiny(titre: k('but'), enfants: [Paragraphe(e.but)]),
            if (e.ceQuiCompte.isNotEmpty)
              SectionDestiny(
                key: const ValueKey('fiche_ce_qui_compte'),
                titre: k('ce_qui_compte'),
                enfants: [EncartReplique(e.ceQuiCompte, couleur: couleur, taille: 16)],
              ),
            if (e.consignes.isNotEmpty || e.etapes.isNotEmpty)
            SectionDestiny(titre: k('consignes'), enfants: [
              if (e.etapes.isEmpty)
                for (var i = 0; i < e.consignes.length; i++) Puce(e.consignes[i], numero: i + 1)
              else ...[
                panneau((x) => PanneauEtapes(conduite: x)),
                Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: const ValueKey('toutes_etapes'),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: EdgeInsets.zero,
                    title: Text(k('coach.toutes_etapes', {'n': '${e.etapes.length}'}),
                        style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, color: c.texteSecondaire)),
                    children: [for (final (i, x) in e.etapes.indexed) Puce(x, numero: i + 1)],
                  ),
                ),
              ],
            ]),
            if (e.outil == OutilCoach.niveaux && e.reperes.isNotEmpty)
              SectionDestiny(titre: k('coach.niveau'), enfants: [ReperesNiveaux(e.reperes)]),
            if (e.situation)
              SectionDestiny(
                key: const ValueKey('fiche_regles'),
                titre: t.t('roles.regles_titre'),
                enfants: const [ReglesRelation()],
              ),
            if (e.exempleJoue.isNotEmpty)
              SectionDestiny(titre: k('exemple_joue'), enfants: [ExempleJoue(e.exempleJoue)]),
            if (e.exemples.isNotEmpty)
              SectionDestiny(titre: k('exemples'), enfants: [for (final x in e.exemples) Puce(x)]),
            if (e.contreExemples.isNotEmpty)
              SectionDestiny(titre: k('contre_exemples'), enfants: [for (final x in e.contreExemples) Puce(x)]),
            if (e.variante.isNotEmpty) SectionDestiny(titre: k('variante'), enfants: [Paragraphe(e.variante)]),
            // Les banques tirées d'office ou par joueur ont leur propre panneau.
            if ((e.banques.isNotEmpty && !banquesConduites) || e.cartesATirer.isNotEmpty)
              SectionDestiny(titre: k('a_tirer'), enfants: [
                if (!banquesConduites)
                  for (final b in e.banques)
                    TirageBanque(
                        key: ValueKey('fiche_banque_$b'),
                        cle: 'banques.$b',
                        banques: _banques,
                        niveauParDefaut: niveauEmotions),
                if (e.cartesATirer.isNotEmpty) TirageCartes(cartes: e.cartesATirer, couleur: couleur),
              ]),
            if (_avecLieu)
              SectionDestiny(titre: _avecRoles ? k('lieu_et_roles') : k('lieu'), enfants: [
                if (_lieux == null)
                  const Center(child: CircularProgressIndicator())
                else
                  ChoixLieuRoles(
                    key: const ValueKey('fiche_lieu'),
                    lieux: _lieux!,
                    lieu: _roles?.lieu.isNotEmpty == true ? _roles!.lieu : _lieu,
                    tirerAuDebut: e.lieu == ModeLieu.tire && (_roles?.tirage.estVide ?? true),
                    verrouille: _roles?.verrouille ?? false,
                    onLieu: _choisirLieu,
                  ),
                if (e.lieu == ModeLieu.choisi && _lieu.isEmpty && (_roles?.tirage.estVide ?? true))
                  Paragraphe(k('lieu_a_choisir'), italique: true),
                if (_avecRoles && _roles != null) ...[
                  const SizedBox(height: 12),
                  PanneauRoles(
                    controleur: _roles!,
                    conduite: conduite,
                    // A et B : toujours deux.
                    reglerNombre: !e.inverseParTour,
                    // Jamais plus de joueurs que d'archétypes.
                    nombreMax: e.archetypes == ModeArchetypes.aucun
                        ? RolesController.nombreMax
                        : min(RolesController.nombreMax, context.grammaire.archetypes.length),
                  ),
                ],
              ]),
            if (e.conduit)
              SectionDestiny(titre: k('coach.preparer'), enfants: [
                panneau((x) => QuiAQuiB(conduite: x)),
                panneau((x) => PanneauInfoSecrete(conduite: x)),
                panneau((x) => PanneauMetronome(conduite: x)),
                panneau((x) => PanneauTirages(conduite: x)),
                panneau((x) => PanneauArchetypes(conduite: x)),
                panneau((x) => PanneauDanger(conduite: x)),
              ]),
            SectionDestiny(titre: k('minuteur'), enfants: [
              if (e.conduit) Paragraphe(k('coach.outils_minuteur'), italique: true),
              if (enCours)
                Paragraphe(k('minuteur_en_cours'), gras: true)
              else
                EditeurReglageMinuteur(reglage: _reglage, onChanged: (r) => setState(() => _reglage = r)),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('fiche_lancer_minuteur'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: _lancer,
                icon: Icon(enCours ? Icons.timer_outlined : Icons.play_arrow_rounded),
                label: Text(enCours ? k('voir_minuteur') : k('lancer_minuteur')),
              ),
            ]),
            if (e.appelsCoach.isNotEmpty) ...[
              const SizedBox(height: 22),
              AppelsCoach(key: const ValueKey('fiche_appels'), appels: e.appelsCoach, aides: e.aideAppels),
            ],
            if (e.questionEntreTours.isNotEmpty)
              SectionDestiny(
                key: const ValueKey('fiche_entre_tours'),
                titre: k('entre_tours'),
                enfants: [EncartReplique(e.questionEntreTours, couleur: couleur, taille: 15.5)],
              ),
            if (e.debrief.isNotEmpty)
              SectionDestiny(titre: k('debrief'), enfants: [EncartReplique(e.debrief, couleur: couleur, taille: 14.5)]),
            if (etape != null && !etape.derniere) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                key: const ValueKey('fiche_suivant'),
                onPressed: () => _suite(Navigator.of(context))?.ouvrir(),
                icon: const Icon(Icons.skip_next_rounded),
                label: Text(t.t('seances.suivant', {'titre': titreEtape(g, etape.seance.etapes[etape.index + 1])})),
              ),
            ],
            if (widget.bibliotheque != null && !libre) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () {
                  final page = pageBibliotheque(notionExercice(e), widget.bibliotheque!);
                  if (page != null) ouvrir(page);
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
          ],
        );
      },
    );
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
