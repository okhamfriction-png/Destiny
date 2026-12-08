import 'package:flutter/material.dart';

import '../../application/minuteur/minuteur_controller.dart';
import '../../domain/minuteur/reglage_minuteur.dart';
import '../theme/destiny_theme.dart';
import 'minuteur_screen.dart';

/// La pastille flottante du minuteur, partout dans l'appli tant qu'il
/// tourne (ou qu'il est en pause) : le temps restant, et un tap ramène au
/// minuteur. Cachée quand l'écran du minuteur est ouvert.
class PastilleMinuteurHote extends StatelessWidget {
  const PastilleMinuteurHote({super.key, required this.navigateur, required this.child, this.controleur});

  final GlobalKey<NavigatorState> navigateur;
  final Widget child;
  final MinuteurController? controleur;

  @override
  Widget build(BuildContext context) {
    final m = controleur ?? MinuteurController.instance;
    return Stack(children: [
      child,
      ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          if (!m.actif || m.ecransOuverts > 0) return const SizedBox.shrink();
          final c = context.destiny;
          final fond = switch (m.urgence) { 2 => kRougeMinuteur, 1 => kOrangeMinuteur, _ => c.or };
          final encre = m.urgence > 0 ? Colors.white : c.surOr;
          final bas = MediaQuery.paddingOf(context).bottom + 92;
          return Positioned(
            right: 14,
            bottom: bas,
            child: Material(
              key: const ValueKey('pastille_minuteur'),
              color: fond,
              elevation: 6,
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => navigateur.currentState
                    ?.push(MaterialPageRoute<void>(builder: (_) => MinuteurScreen(controleur: m))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(m.enPause ? Icons.pause_rounded : Icons.timer_outlined, color: encre, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      formatMinuteur(m.reste),
                      style: TextStyle(
                        fontFamily: kPoliceTitres,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: encre,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (m.reglage.tours > 1) ...[
                      const SizedBox(width: 8),
                      Text('${m.tour}/${m.reglage.tours}',
                          style: TextStyle(
                              fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: encre)),
                    ],
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    ]);
  }
}
