import 'package:flutter/material.dart';

import '../../application/exercices/conduite_exercice.dart';
import '../../application/exercices/musique_exercice.dart';
import '../../application/minuteur/minuteur_controller.dart';
import '../../domain/grammaire/modeles.dart';
import '../destiny/donnees.dart';
import '../minuteur/minuteur_screen.dart';
import 'reglages_compacts.dart';
import '../theme/destiny_theme.dart';

/// Le chrono d'un exercice, sur sa fiche : un seul temps, sans tours. Il
/// démarre, se met en pause, repart, se remet à zéro. Arrêté, on règle sa
/// durée. Orange dans les 30 dernières secondes, rouge dans les 10
/// dernières ; « RALENTI » quand le coach l'appelle.
class ChronoExercice extends StatelessWidget {
  const ChronoExercice({
    super.key,
    required this.minuteur,
    required this.mien,
    required this.reglage,
    required this.onReglage,
    required this.onDemarrer,
    this.conduite,
  });

  final MinuteurController minuteur;

  /// Le minuteur de l'appli compte pour cet exercice-ci.
  final bool mien;

  /// La durée choisie, tant que le chrono n'est pas lancé.
  final ReglageMinuteur reglage;
  final ValueChanged<ReglageMinuteur> onReglage;

  /// Démarrer quand le minuteur n'est pas encore à cet exercice.
  final VoidCallback onDemarrer;
  final ConduiteExercice? conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x) => t.t('minuteur.$x');
    return ListenableBuilder(
      listenable: Listenable.merge([minuteur, conduite]),
      builder: (context, _) {
        final m = minuteur;
        final lance = mien && m.phase != PhaseMinuteur.pret;
        final fini = mien && m.phase == PhaseMinuteur.fini;
        final ralenti = mien && m.actif && (conduite?.ralenti ?? false);
        final urgence = mien ? m.urgence : 0;
        final fond = ralenti
            ? kBleuRalenti
            : switch (urgence) { 2 => kRougeMinuteur, 1 => kOrangeMinuteur, _ => c.carte };
        final colore = ralenti || urgence > 0;
        final encre = colore ? Colors.white : c.texte;
        final secondes = lance ? m.reste : reglage.dureeS;
        final grand = FilledButton.styleFrom(
          minimumSize: const Size(170, 58),
          textStyle: const TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800),
        );
        final Widget principal = switch ((mien && m.actif, m.enPause)) {
          (false, _) => FilledButton.icon(
              key: const ValueKey('chrono_demarrer'),
              style: grand,
              onPressed: mien ? m.demarrer : onDemarrer,
              icon: const Icon(Icons.play_arrow_rounded, size: 30),
              label: Text(fini ? k('relancer') : k('demarrer')),
            ),
          (true, false) => FilledButton.icon(
              key: const ValueKey('chrono_pause'),
              style: grand,
              onPressed: m.mettreEnPause,
              icon: const Icon(Icons.pause_rounded, size: 30),
              label: Text(k('pause')),
            ),
          (true, true) => FilledButton.icon(
              key: const ValueKey('chrono_reprendre'),
              style: grand,
              onPressed: m.reprendre,
              icon: const Icon(Icons.play_arrow_rounded, size: 30),
              label: Text(k('reprendre')),
            ),
        };
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: BoxDecoration(
              color: fond,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colore ? fond : c.filet),
            ),
            child: Column(children: [
              SizedBox(
                height: 112,
                width: double.infinity,
                child: FittedBox(
                  child: Text(
                    ralenti ? t.t('exercices.coach.ralenti_chrono') : formatMinuteur(secondes),
                    key: const ValueKey('chrono_temps'),
                    style: TextStyle(
                      fontFamily: kPoliceTitres,
                      fontWeight: FontWeight.w900,
                      color: fini ? c.titre : encre,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              if (fini)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(k('fini'),
                      key: const ValueKey('chrono_fini'),
                      style: TextStyle(
                          fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w900, color: c.titre)),
                ),
              Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                principal,
                if (lance)
                  OutlinedButton.icon(
                    key: const ValueKey('chrono_zero'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      foregroundColor: encre,
                      side: BorderSide(color: encre.withValues(alpha: 0.5)),
                    ),
                    onPressed: m.remettreAZero,
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: Text(k('zero')),
                  ),
              ]),
            ]),
          ),
          // La durée se règle tant que le chrono n'est pas parti : 2 min,
          // 3 min, ou libre.
          if (!lance) ...[
            const SizedBox(height: 14),
            ChoixDureeExercice(
              dureeS: reglage.dureeS,
              pasS: reglage.dureeS < 60 ? 5 : 30,
              onChanged: (s) => onReglage(reglage.copie(dureeS: s)),
            ),
          ],
        ]);
      },
    );
  }
}

/// La musique de l'exercice : sans, ou celle de l'acte 1, 2, 3 ou 4 du lieu.
class ChoixMusiqueActe extends StatelessWidget {
  const ChoixMusiqueActe({super.key, required this.musique});

  final MusiqueExercice musique;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    return ListenableBuilder(
      listenable: musique,
      builder: (context, _) {
        const couleur = DestinyCouleurs.lavande;
        return LigneReglage(
          icone: Icons.music_note_rounded,
          couleur: couleur,
          nom: t.t('exercices.musique'),
          child: Wrap(spacing: 8, runSpacing: 6, children: [
            for (var a = 0; a <= 4; a++)
              PuceReglage(
                key: ValueKey('musique_acte_$a'),
                texte: a == 0 ? t.t('exercices.musique_sans_court') : '$a',
                tooltip: a == 0 ? t.t('exercices.musique_sans') : t.t('exercices.destiny.acte_n', {'n': '$a'}),
                choisi: musique.acte == a,
                couleur: couleur,
                onTap: () => musique.acte = a,
              ),
          ]),
        );
      },
    );
  }
}

/// Le chrono tourne sur la page : la pastille flottante du minuteur se
/// cache (elle revient dès qu'on quitte la page).
mixin PastilleMasquee<T extends StatefulWidget> on State<T> {
  MinuteurController get minuteurDeLaPage;

  /// Le minuteur de l'appli compte pour cette page.
  bool get chronoDeLaPage;

  bool _masquee = false;

  void _suivrePastille() {
    final m = minuteurDeLaPage;
    final masquer = chronoDeLaPage && m.actif;
    if (masquer == _masquee) return;
    _masquee = masquer;
    WidgetsBinding.instance.addPostFrameCallback((_) => m.ecranOuvert(masquer));
  }

  @override
  void initState() {
    super.initState();
    minuteurDeLaPage.addListener(_suivrePastille);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _suivrePastille();
    });
  }

  @override
  void dispose() {
    final m = minuteurDeLaPage;
    m.removeListener(_suivrePastille);
    if (_masquee) WidgetsBinding.instance.addPostFrameCallback((_) => m.ecranOuvert(false));
    super.dispose();
  }
}
