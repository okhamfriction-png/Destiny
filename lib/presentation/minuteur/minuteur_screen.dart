import 'package:flutter/material.dart';

import '../../application/minuteur/minuteur_controller.dart';
import '../../domain/grammaire/modeles.dart';
import '../destiny/donnees.dart';
import '../exercices/conduite_vues.dart';
import '../roles/panneau_roles.dart';
import '../theme/destiny_theme.dart';

/// Les couleurs de fond des dernières secondes (lisibles de loin).
const Color kOrangeMinuteur = Color(0xFFE8710A);
const Color kRougeMinuteur = Color(0xFFC62828);

/// Le fond pendant « Ralenti ! ».
const Color kBleuRalenti = Color(0xFF0B1F3F);

/// Ouvre le minuteur de l'appli.
Future<void> ouvrirMinuteur(BuildContext context, {MinuteurController? controleur}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MinuteurScreen(controleur: controleur)));

/// Le minuteur « libre », sans exercice : celui qui tourne, sinon un
/// minuteur neuf.
Future<void> ouvrirMinuteurLibre(BuildContext context, {MinuteurController? controleur}) {
  final m = controleur ?? MinuteurController.instance;
  if (!m.actif) m.preparer(m.titre.isEmpty ? m.reglage : ReglageMinuteur.parDefaut);
  return ouvrirMinuteur(context, controleur: m);
}

/// Prépare le minuteur pour un exercice puis l'ouvre. Si un autre minuteur
/// tourne déjà, on demande d'abord.
Future<bool> preparerMinuteur(
  BuildContext context,
  ReglageMinuteur reglage, {
  String titre = '',
  List<String> appels = const [],
  MinuteurController? controleur,
  bool ouvrir = true,
}) async {
  final m = controleur ?? MinuteurController.instance;
  if (m.actif && m.titre != titre) {
    final t = context.textes;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.t('minuteur.remplacer_titre')),
        content: Text(t.t('minuteur.remplacer_texte',
            {'titre': m.titre.isEmpty ? t.t('minuteur.libre') : m.titre})),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.t('minuteur.garder'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(t.t('minuteur.remplacer'))),
        ],
      ),
    );
    if (ok != true) return false;
  }
  if (!m.actif || m.titre != titre) m.preparer(reglage, titre: titre, appels: appels);
  if (ouvrir && context.mounted) await ouvrirMinuteur(context, controleur: m);
  return true;
}

/// Le minuteur en grand, lisible du bord de la scène : le temps, le tour,
/// les appels du coach, les commandes, et le réglage tant qu'il ne tourne
/// pas. Le fond passe à l'orange dans les 30 dernières secondes, au rouge
/// dans les 10 dernières.
class MinuteurScreen extends StatefulWidget {
  const MinuteurScreen({super.key, this.controleur});

  final MinuteurController? controleur;

  @override
  State<MinuteurScreen> createState() => _MinuteurScreenState();
}

class _MinuteurScreenState extends State<MinuteurScreen> {
  late final MinuteurController _m = widget.controleur ?? MinuteurController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _m.ecranOuvert(true));
  }

  @override
  void dispose() {
    // La pastille se remontre.
    WidgetsBinding.instance.addPostFrameCallback((_) => _m.ecranOuvert(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('minuteur.$x', v);
    return ListenableBuilder(
      listenable: Listenable.merge([_m, _m.conduite, _m.roles]),
      builder: (context, _) {
        final m = _m;
        final x = m.conduite;
        final ralenti = x?.ralenti ?? false;
        final fond = ralenti
            ? kBleuRalenti
            : switch (m.urgence) { 2 => kRougeMinuteur, 1 => kOrangeMinuteur, _ => c.fond };
        final colore = ralenti || m.urgence > 0;
        final encre = colore ? Colors.white : c.texte;
        final doux = colore ? Colors.white70 : c.texteSecondaire;
        final lieu = x == null ? '' : (m.roles?.lieu ?? x.lieu);
        final r = m.reglage;
        final etat = switch (m.phase) {
          PhaseMinuteur.pause => k('pause_entre', {'n': '${m.tour + 1}'}),
          PhaseMinuteur.fini => k('fini'),
          _ when r.tours > 1 => k('tour', {'n': '${m.tour}', 'total': '${r.tours}'}),
          _ => '',
        };
        return Scaffold(
          backgroundColor: fond,
          body: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final large = box.maxWidth > box.maxHeight;
              return Column(children: [
                Row(children: [
                  IconButton(
                    key: const ValueKey('minuteur_fermer'),
                    tooltip: k('fermer'),
                    icon: Icon(Icons.close_rounded, color: doux, size: 30),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      m.titre.isEmpty ? k('libre') : m.titre,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w900, color: encre),
                    ),
                  ),
                  const SizedBox(width: 48),
                ]),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(children: [
                      if (etat.isNotEmpty)
                        Text(etat,
                            key: const ValueKey('minuteur_etat'),
                            style: TextStyle(
                                fontFamily: kPoliceTitres,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: m.phase == PhaseMinuteur.pause ? c.bleuTexte : encre)),
                      if (lieu.isNotEmpty)
                        Text(lieu,
                            key: const ValueKey('minuteur_lieu_exercice'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontFamily: kPoliceTexte, fontSize: 17, fontWeight: FontWeight.w700, color: doux)),
                      SizedBox(
                        height: large ? box.maxHeight * 0.45 : box.maxWidth * 0.5,
                        width: double.infinity,
                        child: FittedBox(
                          child: Text(
                            ralenti ? t.t('exercices.coach.ralenti_chrono') : formatMinuteur(m.reste),
                            key: const ValueKey('minuteur_temps'),
                            style: TextStyle(
                              fontFamily: kPoliceTitres,
                              fontWeight: FontWeight.w900,
                              color: encre,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      // Au ralenti, le temps continue, en petit.
                      if (ralenti)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(formatMinuteur(m.reste),
                              key: const ValueKey('minuteur_temps_ralenti'),
                              style: TextStyle(
                                  fontFamily: kPoliceTitres, fontSize: 30, fontWeight: FontWeight.w900, color: doux)),
                        ),
                      if (m.alerte)
                        Container(
                          key: const ValueKey('minuteur_alerte'),
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          decoration: BoxDecoration(color: c.bleuDestiny, borderRadius: BorderRadius.circular(14)),
                          child: Text(k('alerte', {'temps': formatMinuteur(m.reste)}),
                              style: const TextStyle(
                                  fontFamily: kPoliceTitres,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white)),
                        ),
                      // Pendant la pause, la carte du duo qui va jouer.
                      if (x == null && m.phase == PhaseMinuteur.pause && m.roles != null && !m.roles!.tirage.estVide)
                        ListenableBuilder(
                          listenable: m.roles!,
                          builder: (context, _) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(children: [
                              if (m.roles!.tirage.lieu.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(m.roles!.tirage.lieu,
                                      key: const ValueKey('minuteur_lieu'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontFamily: kPoliceTitres,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                          color: encre)),
                                ),
                              CarteDuoAnnonce(
                                key: const ValueKey('minuteur_duo_suivant'),
                                tirage: m.roles!.tirage,
                                duo: m.roles!.tirage.duos.isEmpty ? null : m.roles!.duoActif ?? 0,
                                actif: m.roles!.duoActif != null,
                                grand: false,
                                situationAttendue: m.roles!.avecSituation,
                              ),
                            ]),
                          ),
                        ),
                      _Commandes(m: m, encre: encre),
                      if (x != null) ...[
                        const SizedBox(height: 18),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 620),
                            child: Column(children: [
                              if (OutilDuCoach.remplaceAppels(x.exercice.outil)) OutilDuCoach(conduite: x),
                              // Sous le pouce du coach pendant le jeu.
                              PanneauDanger(conduite: x),
                              if (m.phase == PhaseMinuteur.pause &&
                                  x.exercice.questionEntreTours.isNotEmpty &&
                                  m.tour >= x.exercice.questionApresTour)
                                QuestionEntreTours(texte: x.exercice.questionEntreTours),
                              // Le métronome d'abord : c'est lui qui donne le rythme.
                              PanneauMetronome(conduite: x, bat: m.phase == PhaseMinuteur.jeu && !m.enPause),
                              PanneauEtapes(conduite: x),
                              if (!OutilDuCoach.remplaceAppels(x.exercice.outil)) OutilDuCoach(conduite: x),
                              QuiAQuiB(conduite: x),
                              PanneauInfoSecrete(conduite: x),
                              PanneauTirages(conduite: x),
                              if (PanneauArchetypes.utile(x))
                                PanneauArchetypes(conduite: x)
                              else if (x.exercice.outil != OutilCoach.statut)
                                RappelArchetypes(conduite: x),
                            ]),
                          ),
                        ),
                      ],
                      if (m.appels.isNotEmpty && !(x != null && OutilDuCoach.remplaceAppels(x.exercice.outil))) ...[
                        const SizedBox(height: 18),
                        AppelsCoach(appels: m.appels, couleur: encre),
                      ],
                      if (m.phase == PhaseMinuteur.fini && m.suite != null) ...[
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          key: const ValueKey('minuteur_suivant'),
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                          onPressed: () {
                            final s = m.suite!;
                            Navigator.of(context).pop();
                            s.ouvrir();
                          },
                          icon: const Icon(Icons.skip_next_rounded),
                          label: Text(k('suivant', {'titre': m.suite!.libelle})),
                        ),
                      ],
                      if (!m.actif) ...[
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: c.carte, borderRadius: BorderRadius.circular(16)),
                          child: EditeurReglageMinuteur(reglage: r, onChanged: m.regler),
                        ),
                      ],
                    ]),
                  ),
                ),
                if (m.roles != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: OutlinedButton.icon(
                      key: const ValueKey('minuteur_roles'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          foregroundColor: encre,
                          side: BorderSide(color: doux)),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => AnnonceRolesScreen(controleur: m.roles!, conduite: x))),
                      icon: Icon(m.roles!.verrouille ? Icons.lock_rounded : Icons.badge_outlined),
                      label: Text(k('voir_roles')),
                    ),
                  ),
              ]);
            }),
          ),
        );
      },
    );
  }
}

/// Démarrer, pause, reprendre, tour suivant, remettre à zéro.
class _Commandes extends StatelessWidget {
  const _Commandes({required this.m, required this.encre});

  final MinuteurController m;
  final Color encre;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    String k(String x) => t.t('minuteur.$x');
    final grand = FilledButton.styleFrom(
      minimumSize: const Size(180, 64),
      textStyle: const TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w800),
    );
    final Widget principal = switch ((m.actif, m.enPause)) {
      (false, _) => FilledButton.icon(
          key: const ValueKey('minuteur_demarrer'),
          style: grand,
          onPressed: m.demarrer,
          icon: const Icon(Icons.play_arrow_rounded, size: 32),
          label: Text(m.phase == PhaseMinuteur.fini ? k('relancer') : k('demarrer')),
        ),
      (true, false) => FilledButton.icon(
          key: const ValueKey('minuteur_pause'),
          style: grand,
          onPressed: m.mettreEnPause,
          icon: const Icon(Icons.pause_rounded, size: 32),
          label: Text(k('pause')),
        ),
      (true, true) => FilledButton.icon(
          key: const ValueKey('minuteur_reprendre'),
          style: grand,
          onPressed: m.reprendre,
          icon: const Icon(Icons.play_arrow_rounded, size: 32),
          label: Text(k('reprendre')),
        ),
    };
    final secondaire = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      foregroundColor: encre,
      side: BorderSide(color: encre.withValues(alpha: 0.5)),
    );
    return Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
      principal,
      if (m.actif && m.reglage.tours > 1)
        OutlinedButton.icon(
          key: const ValueKey('minuteur_tour_suivant'),
          style: secondaire,
          onPressed: m.tourSuivant,
          icon: const Icon(Icons.skip_next_rounded),
          label: Text(k('tour_suivant')),
        ),
      if (m.actif || m.phase == PhaseMinuteur.fini)
        OutlinedButton.icon(
          key: const ValueKey('minuteur_zero'),
          style: secondaire,
          onPressed: m.remettreAZero,
          icon: const Icon(Icons.restart_alt_rounded),
          label: Text(k('zero')),
        ),
    ]);
  }
}

/// Les appels du coach, en gros, comme pense-bête.
class AppelsCoach extends StatelessWidget {
  const AppelsCoach({super.key, required this.appels, this.aides = const [], this.couleur});

  final List<String> appels;

  /// Ce que veut dire chaque appel, en petit, dans le même ordre.
  final List<String> aides;
  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final encre = couleur ?? c.texte;
    return Column(children: [
      Text(t.t('minuteur.appels').toUpperCase(),
          style: TextStyle(
              fontFamily: kPoliceTexte,
              fontSize: 12.5,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: encre.withValues(alpha: 0.75))),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
        for (final (i, a) in appels.indexed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.or, width: 2),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(a,
                  style: TextStyle(fontFamily: kPoliceTitres, fontSize: 30, fontWeight: FontWeight.w900, color: encre)),
              if (i < aides.length)
                Text(aides[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: encre.withValues(alpha: 0.8))),
            ]),
          ),
      ]),
    ]);
  }
}

/// Le réglage du minuteur : les préréglages, les minutes et les secondes,
/// le nombre de tours, la pause entre deux tours.
class EditeurReglageMinuteur extends StatelessWidget {
  const EditeurReglageMinuteur({super.key, required this.reglage, required this.onChanged});

  final ReglageMinuteur reglage;
  final ValueChanged<ReglageMinuteur> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('minuteur.$x', v);
    final r = reglage;
    final min = r.dureeS ~/ 60;
    final sec = r.dureeS % 60;
    Widget ligne(String titre, String valeur, VoidCallback? moins, VoidCallback? plus, String cle) => Row(children: [
          Expanded(
            child: Text(titre, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15, color: c.texte)),
          ),
          IconButton(
            key: ValueKey('${cle}_moins'),
            tooltip: k('moins'),
            onPressed: moins,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 64,
            child: Text(valeur,
                key: ValueKey('${cle}_valeur'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800, color: c.texte)),
          ),
          IconButton(
            key: ValueKey('${cle}_plus'),
            tooltip: k('plus'),
            onPressed: plus,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in ReglageMinuteur.prereglages)
          ChoiceChip(
            key: ValueKey('prereglage_$p'),
            label: Text(p < 60 || p % 60 != 0 ? k('secondes', {'n': '$p'}) : k('minutes', {'n': '${p ~/ 60}'})),
            selected: r.dureeS == p,
            onSelected: (_) => onChanged(r.copie(dureeS: p)),
          ),
      ]),
      const SizedBox(height: 8),
      ligne(k('reglage_minutes'), '$min', min > 0 ? () => onChanged(r.copie(dureeS: r.dureeS - 60)) : null,
          () => onChanged(r.copie(dureeS: r.dureeS + 60)), 'reglage_min'),
      ligne(k('reglage_secondes'), sec.toString().padLeft(2, '0'),
          r.dureeS > 5 ? () => onChanged(r.copie(dureeS: r.dureeS - 5)) : null,
          () => onChanged(r.copie(dureeS: r.dureeS + 5)), 'reglage_sec'),
      ligne(k('reglage_tours'), '${r.tours}', r.tours > 1 ? () => onChanged(r.copie(tours: r.tours - 1)) : null,
          r.tours < ReglageMinuteur.toursMax ? () => onChanged(r.copie(tours: r.tours + 1)) : null, 'reglage_tours'),
      if (r.tours > 1)
        ligne(k('reglage_pause'), k('secondes', {'n': '${r.pauseS}'}),
            r.pauseS > 0 ? () => onChanged(r.copie(pauseS: r.pauseS - 5)) : null,
            r.pauseS < ReglageMinuteur.pauseMax ? () => onChanged(r.copie(pauseS: r.pauseS + 5)) : null,
            'reglage_pause'),
      const SizedBox(height: 4),
      Text(
        k('resume', {'total': formatMinuteur(r.totalS)}),
        textAlign: TextAlign.center,
        style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire),
      ),
    ]);
  }
}
