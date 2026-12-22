import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../application/exercices/seance_exercice_destiny.dart';
import '../../../domain/troupe/annonce_destiny.dart';
import '../../destiny/donnees.dart';
import '../../destiny/rituel_destiny.dart';
import '../../minuteur/minuteur_screen.dart' show AppelsCoach;
import '../../roles/panneau_roles.dart';
import '../../theme/destiny_theme.dart';
import '../../../application/exercices/styles_scene.dart';
import '../../../domain/exercices/options_scene.dart';
import 'exercices_destiny_section.dart';
import 'options_scene_vue.dart';

/// Un exercice Destiny en cours : le grand chrono, le lieu, les boutons, et
/// pour le long form les trois DESTINY (le rituel en plein écran, qui se
/// ferme seul : aucune parole, aucun bouton).
class ExerciceDestinyScreen extends StatefulWidget {
  const ExerciceDestinyScreen({
    required this.seance,
    required this.titre,
    required this.consigne,
    this.appels = const [],
    this.aidesAppels = const [],
    this.styles,
    super.key,
  });

  /// L'option de la scène et ses styles (« À la manière de… une sitcom »).
  final StylesScene? styles;

  /// L'exercice, prêt à lancer ; l'écran le lance, puis le libère en partant.
  final SeanceExerciceDestiny seance;
  final String titre;
  final String consigne;

  /// Ce que le coach peut crier pendant la scène (« Change ! », « Switch ! »).
  final List<String> appels;
  final List<String> aidesAppels;

  @override
  State<ExerciceDestinyScreen> createState() => _ExerciceDestinyScreenState();
}

class _ExerciceDestinyScreenState extends State<ExerciceDestinyScreen> {
  SeanceExerciceDestiny get s => widget.seance;

  /// Les cartes des rôles à l'écran pendant un exercice court.
  bool get _cartes => !s.longForm && (s.lance || s.fini) && !(s.roles?.tirage.estVide ?? true);

  @override
  void initState() {
    super.initState();
    // L'écran reste allumé pendant l'exercice.
    WakelockPlus.enable().catchError((_) {});
    s.auRituel = (r) {
      if (!mounted) return;
      unawaited(lancerRituelDestiny(context, annonce: r.annonce, momentChiffre: r.momentChiffre));
    };
    s.lancer();
  }

  /// Un autre lieu, d'autres rôles, et d'autres styles.
  void _nouvelleScene() {
    s.nouveauLieu();
    if (widget.styles case final st? when st.option.avecStyle) st.toutRelancer();
  }

  @override
  void dispose() {
    s.auRituel = null;
    s.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.destiny.$x', v);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final etat = s.fini
            ? (s.longForm ? k('fini_long_form') : k('fini'))
            : s.enPause
                ? k('en_pause')
                : s.lance
                    ? k('en_cours')
                    : k('prets');
        return Scaffold(
          body: Stack(children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                      child: Text(widget.titre,
                          style: TextStyle(
                              fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w900, color: c.titre)),
                    ),
                    IconButton(
                      key: const ValueKey('fermer_exercice'),
                      tooltip: t.t('exercices.fermer'),
                      icon: Icon(Icons.close_rounded, color: c.texteSecondaire),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ]),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.place_rounded, color: c.or),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(s.nomLieu,
                                    key: const ValueKey('lieu_exercice'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontFamily: kPoliceTitres,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                        color: c.texte)),
                              ),
                            ]),
                            if (!s.longForm)
                              Text(s.acte == 0 ? t.t('exercices.musique_sans') : k('acte_n', {'n': '${s.acte}'}),
                                  style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texteSecondaire)),
                            if (widget.styles case final st? when st.option.avecStyle) ...[
                              const SizedBox(height: 12),
                              PanneauStyles(
                                styles: st,
                                consigne: st.option == OptionScene.styleChange || !s.lance,
                                nom: (i) => s.roles == null || i >= s.roles!.tirage.roles.length
                                    ? null
                                    : s.roles!.tirage.roles[i].prenom,
                              ),
                            ],
                            // Un nouveau lieu tiré : les rôles d'abord, on joue ensuite.
                            if (s.roles != null && !s.lance && !s.fini) ...[
                              const SizedBox(height: 14),
                              PanneauRoles(controleur: s.roles!, reglerNombre: false, epure: true),
                            ],
                            // Les exercices courts : qui est qui, et ce qui se passe
                            // entre eux, sous les yeux pendant qu'on joue.
                            if (_cartes) ...[
                              const SizedBox(height: 14),
                              CartesDuos(
                                tirage: s.roles!.tirage,
                                grand: false,
                                avecSituation: s.roles!.avecSituation,
                                lieuSansSituation: s.roles!.lieuSansSituation,
                              ),
                            ],
                            const SizedBox(height: 18),
                            FittedBox(
                              child: Text(
                                minutesSecondes(s.reste),
                                key: const ValueKey('chrono_exercice'),
                                style: TextStyle(
                                  fontFamily: kPoliceTitres,
                                  fontSize: 96,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                  color: s.fini ? c.titre : (s.reste <= 10 ? DestinyCouleurs.corail : c.or),
                                ),
                              ),
                            ),
                            Text(etat,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 16, color: c.texteSecondaire)),
                            if (widget.appels.isNotEmpty && s.lance && !s.fini) ...[
                              const SizedBox(height: 14),
                              AppelsCoach(
                                  key: const ValueKey('appels_exercice'),
                                  appels: widget.appels,
                                  aides: widget.aidesAppels),
                            ],
                            if (s.longForm) ...[
                              const SizedBox(height: 14),
                              if (s.danger != null)
                                Text(k('danger_du_soir', {'nom': s.danger!.name}),
                                    key: const ValueKey('danger_du_soir'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontFamily: kPoliceTexte,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: c.texte)),
                              if (s.survivants != null)
                                Text(AnnonceDestiny.phraseSurvivants(t.t, s.survivants!),
                                    key: const ValueKey('survivants_exercice'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15, color: c.titre)),
                              const SizedBox(height: 6),
                              Text(
                                s.prochainDestiny == null
                                    ? k('tous_passes')
                                    : k('prochain', {
                                        'n': '${s.destinyFaits + 1}',
                                        'temps': minutesSecondes(s.prochainDestiny!),
                                      }),
                                key: const ValueKey('prochain_destiny'),
                                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texteSecondaire),
                              ),
                            ],
                            if (s.packIncomplet)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Text(k('pack_incomplet'),
                                    key: const ValueKey('pack_incomplet'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontFamily: kPoliceTexte, fontSize: 12.5, color: c.texteSecondaire)),
                              ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (s.longForm && s.roles != null && !s.roles!.tirage.estVide && (s.lance || s.fini))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: OutlinedButton.icon(
                            key: const ValueKey('roles_exercice'),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => AnnonceRolesScreen(controleur: s.roles!))),
                            icon: const Icon(Icons.lock_rounded, size: 18),
                            label: Text(t.t('roles.titre')),
                          ),
                        ),
                      if (s.roles != null && !s.lance && !s.fini)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FilledButton.icon(
                            key: const ValueKey('lancer_acte_1'),
                            onPressed: s.lancer,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(k('lancer')),
                            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                          ),
                        ),
                      if (s.longForm && !s.fini && s.lance && s.prochainDestiny != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FilledButton.icon(
                            key: const ValueKey('destiny_maintenant'),
                            onPressed: s.enPause ? null : s.destinyMaintenant,
                            icon: const Icon(Icons.bolt_rounded),
                            label: Text(k('destiny_maintenant')),
                            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                          ),
                        ),
                      // Un exercice court s'enchaîne : un autre lieu, d'autres rôles.
                      if (s.fini && !s.longForm)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: FilledButton.icon(
                            key: const ValueKey('nouveau_lieu_exercice'),
                            onPressed: _nouvelleScene,
                            icon: const Icon(Icons.casino_outlined),
                            label: Text(k('nouveau_lieu')),
                            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                          ),
                        ),
                      if (s.fini)
                        Row(children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey('relancer_exercice'),
                              onPressed: s.relancer,
                              icon: const Icon(Icons.replay_rounded, size: 18),
                              label: Text(k('relancer')),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonal(
                              onPressed: () => Navigator.of(context).pop(),
                              child: Text(k('terminer')),
                            ),
                          ),
                        ])
                      else
                        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                          FilledButton.tonalIcon(
                            key: const ValueKey('pause_exercice'),
                            onPressed: !s.lance ? null : (s.enPause ? s.reprendre : s.pause),
                            icon: Icon(s.enPause ? Icons.play_arrow_rounded : Icons.pause_rounded),
                            label: Text(s.enPause ? k('reprendre') : k('pause')),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('relancer_exercice'),
                            onPressed: s.relancer,
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: Text(k('relancer')),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('nouveau_lieu_exercice'),
                            onPressed: _nouvelleScene,
                            icon: const Icon(Icons.casino_outlined, size: 18),
                            label: Text(k('nouveau_lieu')),
                          ),
                          OutlinedButton.icon(
                            key: const ValueKey('arreter_exercice'),
                            // On revient à la préparation ; l'exercice s'arrête en partant.
                            onPressed: () {
                              unawaited(s.arreter());
                              Navigator.of(context).pop();
                            },
                            icon: const Icon(Icons.stop_rounded, size: 18),
                            label: Text(k('arreter')),
                          ),
                        ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}
