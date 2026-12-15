import 'package:flutter/material.dart';

import '../../domain/exercices/exercices_destiny.dart';
import '../destiny/donnees.dart';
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
  const BoutonDe({super.key, required this.onTap, required this.tooltip, this.couleur, this.taille = kTailleBoutonBarre});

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

/// Le côté d'une icône de la barre d'un exercice (le dé, la musique, la
/// durée).
const double kTailleBoutonBarre = 44;

/// Une icône de la barre : sa couleur, et dessous sa valeur en petit. On la
/// touche pour changer (un menu s'ouvre).
class _CarreReglage extends StatelessWidget {
  const _CarreReglage({required this.icone, required this.couleur, required this.valeur, this.eteint = false});

  final IconData icone;
  final Color couleur;
  final String valeur;

  /// Rien de choisi (sans musique) : en gris.
  final bool eteint;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Container(
      width: kTailleBoutonBarre,
      height: kTailleBoutonBarre,
      decoration: BoxDecoration(
        color: eteint ? c.champ : c.teinte(couleur),
        borderRadius: BorderRadius.circular(kTailleBoutonBarre * 0.29),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icone, size: valeur.isEmpty ? 24 : 20, color: eteint ? c.texteSecondaire : c.accent(couleur)),
        if (valeur.isNotEmpty)
          Text(valeur,
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                  fontFamily: kPoliceTexte,
                  fontSize: 11,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: eteint ? c.texteSecondaire : c.texte)),
      ]),
    );
  }
}

PopupMenuItem<int> _choix(BuildContext context, String cle, int valeur, String texte, bool choisi, Color couleur) {
  final c = context.destiny;
  return PopupMenuItem<int>(
    key: ValueKey(cle),
    value: valeur,
    child: Row(children: [
      Icon(choisi ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
          size: 20, color: choisi ? c.accent(couleur) : c.texteSecondaire),
      const SizedBox(width: 12),
      Text(texte,
          style: TextStyle(
              fontFamily: kPoliceTexte,
              fontSize: 16,
              fontWeight: choisi ? FontWeight.w800 : FontWeight.w500,
              color: c.texte)),
    ]),
  );
}

/// La musique de l'exercice, en une icône : on la touche pour choisir
/// l'acte (1 à 4), ou « Sans musique » si [avecSans].
class BoutonMusiqueActe extends StatelessWidget {
  const BoutonMusiqueActe({super.key, required this.acte, required this.onChanged, this.avecSans = true, this.cle = 'musique_acte'});

  /// 0 : sans musique.
  final int acte;
  final ValueChanged<int> onChanged;
  final bool avecSans;

  /// Le début de la clé de chaque choix (« musique_acte_2 »).
  final String cle;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    const couleur = DestinyCouleurs.lavande;
    return PopupMenuButton<int>(
      tooltip: t.t('exercices.destiny.acte'),
      initialValue: acte,
      onSelected: onChanged,
      itemBuilder: (context) => [
        if (avecSans) _choix(context, '${cle}_0', 0, t.t('exercices.musique_sans'), acte == 0, couleur),
        for (var a = 1; a <= 4; a++)
          _choix(context, '${cle}_$a', a, t.t('exercices.destiny.acte_n', {'n': '$a'}), acte == a, couleur),
      ],
      child: _CarreReglage(
        icone: acte == 0 ? Icons.music_off_rounded : Icons.music_note_rounded,
        couleur: couleur,
        valeur: acte == 0 ? '' : '$acte',
        eteint: acte == 0,
      ),
    );
  }
}

/// La durée de l'exercice, en une icône : on la touche pour choisir 2 min,
/// 3 min, ou « Libre » (qui ouvre un réglage fin).
class BoutonDuree extends StatelessWidget {
  const BoutonDuree({super.key, required this.dureeS, required this.onChanged, this.avecValeur = true});

  final int dureeS;
  final ValueChanged<int> onChanged;

  /// La durée sous l'icône. Inutile sur une fiche : le grand chrono la montre.
  final bool avecValeur;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    const couleur = DestinyCouleurs.ambre;
    final hors = !kDureesProposeesS.contains(dureeS);
    final m = dureeS ~/ 60;
    final s = dureeS % 60;
    return PopupMenuButton<int>(
      tooltip: t.t('exercices.destiny.duree'),
      onSelected: (x) async {
        if (x > 0) return onChanged(x);
        final libre = await reglerDureeLibre(context, dureeS);
        if (libre != null) onChanged(libre);
      },
      itemBuilder: (context) => [
        for (final x in kDureesProposeesS)
          _choix(context, 'duree_$x', x, libelleDuree(context, x), dureeS == x, couleur),
        _choix(
          context,
          'duree_libre_bouton',
          0,
          hors
              ? '${t.t('exercices.destiny.duree_libre')} · ${libelleDuree(context, dureeS)}'
              : '${t.t('exercices.destiny.duree_libre')}…',
          hors,
          couleur,
        ),
      ],
      child: _CarreReglage(
        icone: Icons.timer_outlined,
        couleur: couleur,
        valeur: avecValeur ? '$m:${s.toString().padLeft(2, '0')}' : '',
      ),
    );
  }
}

/// « Durée libre » : plus ou moins 30 secondes (5 secondes sous la minute).
Future<int?> reglerDureeLibre(BuildContext context, int dureeS) => showDialog<int>(
      context: context,
      builder: (context) {
        var d = dureeS;
        final t = context.textes;
        final c = context.destiny;
        return StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: Text(t.t('exercices.duree_libre_titre')),
            content: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                key: const ValueKey('duree_moins'),
                tooltip: t.t('exercices.destiny.moins'),
                iconSize: 32,
                onPressed: d > 5 ? () => setState(() => d -= d > 60 ? 30 : 5) : null,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              SizedBox(
                width: 120,
                child: Text(
                  libelleDuree(context, d),
                  key: const ValueKey('duree_valeur'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w900, color: c.texte),
                ),
              ),
              IconButton(
                key: const ValueKey('duree_plus'),
                tooltip: t.t('exercices.destiny.plus'),
                iconSize: 32,
                onPressed: () => setState(() => d += d >= 60 ? 30 : 5),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.t('roles.annuler'))),
              FilledButton(
                key: const ValueKey('duree_valider'),
                onPressed: () => Navigator.of(context).pop(d),
                child: Text(t.t('roles.valider')),
              ),
            ],
          ),
        );
      },
    );
