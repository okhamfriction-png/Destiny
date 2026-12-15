import 'package:flutter/material.dart';

import '../../domain/exercices/exercices_destiny.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';


/// « 2 min », « 1 min 30 », « 45 s ».
String libelleDuree(BuildContext context, int secondes) {
  final t = context.textes;
  final m = secondes ~/ 60;
  final s = secondes % 60;
  if (m == 0) return t.t('exercices.destiny.secondes', {'n': '$s'});
  if (s == 0) return t.t('exercices.destiny.duree_min', {'m': '$m'});
  return t.t('exercices.destiny.duree_min_s', {'m': '$m', 's': s.toString().padLeft(2, '0')});
}

/// Le dé : on le touche, il tourne sur lui-même et tire autre chose.
class BoutonDe extends StatefulWidget {
  const BoutonDe({super.key, required this.onTap, required this.tooltip, this.couleur, this.taille = 52});

  final VoidCallback? onTap;
  final String tooltip;
  final Color? couleur;
  final double taille;

  @override
  State<BoutonDe> createState() => _BoutonDeState();
}

class _BoutonDeState extends State<BoutonDe> with SingleTickerProviderStateMixin {
  late final AnimationController _tour =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late final Animation<double> _rotation =
      Tween<double>(begin: 0, end: 2).animate(CurvedAnimation(parent: _tour, curve: Curves.easeOutCubic));
  late final Animation<double> _saut = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.3).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0).chain(CurveTween(curve: Curves.bounceOut)), weight: 65),
  ]).animate(_tour);

  @override
  void dispose() {
    _tour.dispose();
    super.dispose();
  }

  void _lancer() {
    widget.onTap?.call();
    _tour.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final base = widget.couleur ?? c.or;
    final actif = widget.onTap != null;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        excludeSemantics: true,
        child: Material(
          color: actif ? c.teinte(base) : c.champ,
          borderRadius: BorderRadius.circular(widget.taille * 0.29),
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.taille * 0.29),
            onTap: actif ? _lancer : null,
            child: SizedBox(
              width: widget.taille,
              height: widget.taille,
              child: Center(
                child: ScaleTransition(
                  scale: _saut,
                  child: RotationTransition(
                    turns: _rotation,
                    child: Icon(Icons.casino_rounded,
                        size: widget.taille * 0.58, color: actif ? c.accent(base) : c.texteSecondaire),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Une ligne de réglage : une icône de couleur, puis ses choix. Pas de
/// titre : l'icône dit de quoi il s'agit (son nom se lit au survol).
class LigneReglage extends StatelessWidget {
  const LigneReglage({super.key, required this.icone, required this.couleur, required this.nom, required this.child});

  final IconData icone;
  final Color couleur;
  final String nom;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tooltip(
          message: nom,
          child: Semantics(label: nom, child: PastilleIcone(icone, couleur: couleur, taille: 40)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: child)),
      ]);
}

/// Une puce d'un réglage, à la couleur de sa ligne quand elle est choisie.
class PuceReglage extends StatelessWidget {
  const PuceReglage({
    super.key,
    required this.texte,
    required this.choisi,
    required this.couleur,
    required this.onTap,
    this.tooltip,
  });

  final String texte;
  final bool choisi;
  final Color couleur;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return ChoiceChip(
      label: Text(texte),
      tooltip: tooltip,
      selected: choisi,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      labelStyle: TextStyle(
        fontFamily: kPoliceTexte,
        fontSize: 14.5,
        fontWeight: choisi ? FontWeight.w800 : FontWeight.w600,
        color: c.texte,
      ),
      selectedColor: c.teinte(couleur),
      side: BorderSide(color: choisi ? c.accent(couleur) : c.filet, width: choisi ? 1.5 : 1),
      onSelected: onTap == null ? null : (_) => onTap!(),
    );
  }
}

/// La durée d'un exercice : 2 min, 3 min, ou « Libre » (qui ouvre un
/// réglage par pas de 30 secondes).
class ChoixDureeExercice extends StatefulWidget {
  const ChoixDureeExercice({super.key, required this.dureeS, required this.onChanged, this.pasS = 30});

  final int dureeS;
  final ValueChanged<int> onChanged;
  final int pasS;

  @override
  State<ChoixDureeExercice> createState() => _ChoixDureeExerciceState();
}

class _ChoixDureeExerciceState extends State<ChoixDureeExercice> {
  bool _libre = false;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    const couleur = DestinyCouleurs.ambre;
    final d = widget.dureeS;
    final hors = !kDureesProposeesS.contains(d);
    final ouvert = _libre;
    return LigneReglage(
      icone: Icons.timer_outlined,
      couleur: couleur,
      nom: t.t('exercices.destiny.duree'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final s in kDureesProposeesS)
            PuceReglage(
              key: ValueKey('duree_$s'),
              texte: libelleDuree(context, s),
              choisi: d == s && !ouvert,
              couleur: couleur,
              onTap: () {
                setState(() => _libre = false);
                widget.onChanged(s);
              },
            ),
          PuceReglage(
            key: const ValueKey('duree_libre_bouton'),
            texte: hors || ouvert
                ? '${t.t('exercices.destiny.duree_libre')} · ${libelleDuree(context, d)}'
                : t.t('exercices.destiny.duree_libre'),
            choisi: hors || ouvert,
            couleur: couleur,
            onTap: () => setState(() => _libre = !_libre),
          ),
        ]),
        if (ouvert)
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              key: const ValueKey('duree_moins'),
              tooltip: t.t('exercices.destiny.moins'),
              onPressed: d > widget.pasS ? () => widget.onChanged(d - widget.pasS) : null,
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
            SizedBox(
              width: 96,
              child: Text(
                libelleDuree(context, d),
                key: const ValueKey('duree_valeur'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 19, fontWeight: FontWeight.w800, color: c.texte),
              ),
            ),
            IconButton(
              key: const ValueKey('duree_plus'),
              tooltip: t.t('exercices.destiny.plus'),
              onPressed: () => widget.onChanged(d + widget.pasS),
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
          ]),
      ]),
    );
  }
}
