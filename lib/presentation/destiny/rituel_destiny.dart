import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../application/services/audio_service.dart';
import '../../domain/troupe/annonce_destiny.dart';
import '../theme/destiny_theme.dart';
import 'donnees.dart';

/// Les réglages du rituel (section « Destiny » des réglages).
class ReglagesRituel {
  const ReglagesRituel({
    this.lumiereBleue = true,
    this.dureeFige = const Duration(seconds: 4),
    this.reduireAnimations = false,
  });

  final bool lumiereBleue;

  /// Le temps de la lumière bleue, avant l'annonce.
  final Duration dureeFige;
  final bool reduireAnimations;
}

/// Lance le rituel DESTINY en plein écran : l'éclair, la lumière bleue, puis
/// l'annonce, qui se ferme seule. Aucun bouton, aucune question, aucune
/// voix : l'acte suivant repart tout seul.
///
/// [auTonnerre] est appelé au début (le son du DESTINY). Au n°3,
/// [momentChiffre] se termine quand le fichier des survivants part : l'écran
/// passe de « Il tue » au chiffre, qui reste [kDureeAnnonce].
Future<void> lancerRituelDestiny(
  BuildContext context, {
  required AnnonceDestiny annonce,
  ReglagesRituel reglages = const ReglagesRituel(),
  VoidCallback? auTonnerre,
  Future<void>? momentChiffre,
}) {
  return Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: false,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => RituelDestiny(
      annonce: annonce,
      reglages: reglages,
      auTonnerre: auTonnerre,
      momentChiffre: momentChiffre,
    ),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

/// Les étapes du rituel.
enum EtapeRituel { tonnerre, rire, lumiere, fige, annonce }

class RituelDestiny extends StatefulWidget {
  const RituelDestiny({
    super.key,
    required this.annonce,
    this.reglages = const ReglagesRituel(),
    this.auTonnerre,
    this.momentChiffre,
  });

  final AnnonceDestiny annonce;
  final ReglagesRituel reglages;
  final VoidCallback? auTonnerre;
  final Future<void>? momentChiffre;

  @override
  State<RituelDestiny> createState() => _RituelDestinyState();
}

class _RituelDestinyState extends State<RituelDestiny> with SingleTickerProviderStateMixin {
  EtapeRituel _etape = EtapeRituel.tonnerre;
  late final AnimationController _secousse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  final List<Timer> _minuteurs = [];

  bool get _reduit => widget.reglages.reduireAnimations || MediaQuery.maybeDisableAnimationsOf(context) == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _derouler());
  }

  /// Au n°3 : le chiffre des survivants est à l'écran.
  bool _chiffre = false;

  bool get _avecChiffre => widget.annonce.survivants != null;

  void _derouler() {
    widget.auTonnerre?.call();
    if (!_reduit) _secousse.forward();
    final rapide = _reduit;
    final finFige = (rapide ? 700 : 2300) + widget.reglages.dureeFige.inMilliseconds;
    final etapes = <(Duration, EtapeRituel)>[
      (Duration(milliseconds: rapide ? 200 : 700), EtapeRituel.rire),
      (Duration(milliseconds: rapide ? 400 : 1500), EtapeRituel.lumiere),
      (Duration(milliseconds: rapide ? 700 : 2300), EtapeRituel.fige),
      (Duration(milliseconds: finFige), EtapeRituel.annonce),
    ];
    for (final (delai, etape) in etapes) {
      _minuteurs.add(Timer(delai, () {
        if (!mounted) return;
        setState(() => _etape = etape);
        if (etape == EtapeRituel.annonce) _apresAnnonce();
      }));
    }
    if (_avecChiffre) {
      // Le chiffre arrive avec le fichier des survivants (après le Storm) ;
      // au plus tard un peu après la fin du Storm, s'il ne vient jamais.
      widget.momentChiffre?.then((_) => _montrerChiffre());
      _minuteurs.add(Timer(AudioService.dureeStorm + const Duration(seconds: 1), _montrerChiffre));
    }
  }

  void _apresAnnonce() {
    // L'annonce se ferme seule : l'acte suivant est déjà parti. Au n°3, le
    // compte part du chiffre.
    if (!_avecChiffre) {
      _minuteurs.add(Timer(widget.annonce.duree, _fermer));
    } else if (_chiffre) {
      _minuteurs.add(Timer(kDureeAnnonce, _fermer));
    }
  }

  void _montrerChiffre() {
    if (!mounted || _chiffre) return;
    setState(() => _chiffre = true);
    if (_etape == EtapeRituel.annonce) _minuteurs.add(Timer(kDureeAnnonce, _fermer));
  }

  void _fermer() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final nav = Navigator.of(context);
    route.isCurrent ? nav.pop() : nav.removeRoute(route);
  }

  @override
  void dispose() {
    for (final t in _minuteurs) {
      t.cancel();
    }
    _secousse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final avance = _etape.index;
    final voile = widget.reglages.lumiereBleue && avance >= EtapeRituel.lumiere.index;
    final fige = avance >= EtapeRituel.fige.index;

    final flou = fige && !_reduit
        ? ui.ImageFilter.compose(
            outer: const ColorFilter.matrix(<double>[
              0.33, 0.59, 0.11, 0, 0, //
              0.33, 0.59, 0.11, 0, 0,
              0.33, 0.59, 0.11, 0, 0,
              0, 0, 0, 1, 0,
            ]),
            inner: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          )
        : ui.ImageFilter.blur(sigmaX: 0.01, sigmaY: 0.01);

    return AnimatedBuilder(
      animation: _secousse,
      builder: (context, child) {
        final v = _secousse.value;
        final dx = _reduit ? 0.0 : math.sin(v * math.pi * 10) * 9 * (1 - v);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Material(
        key: const ValueKey('rituel_destiny'),
        type: MaterialType.transparency,
        child: Stack(fit: StackFit.expand, children: [
          // L'écran derrière se fige (flou et désaturé).
          BackdropFilter(filter: flou, child: const SizedBox.expand()),
          // L'éclair du tonnerre.
          AnimatedOpacity(
            opacity: _etape == EtapeRituel.tonnerre && !_reduit ? 0.75 : 0,
            duration: const Duration(milliseconds: 180),
            child: const ColoredBox(color: Colors.white),
          ),
          // La lumière bleue.
          AnimatedOpacity(
            opacity: voile || _etape == EtapeRituel.annonce ? 0.62 : 0,
            duration: Duration(milliseconds: _reduit ? 150 : 700),
            child: ColoredBox(color: c.bleuDestiny),
          ),
          if (_etape == EtapeRituel.annonce) const ColoredBox(color: Color(0x88000000)),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: _reduit ? 120 : 500),
                  child: _contenu(context),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _contenu(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final style = TextStyle(
      fontFamily: kPoliceTitres,
      fontWeight: FontWeight.w900,
      color: Colors.white,
      shadows: [Shadow(color: c.bleuDestiny, blurRadius: 18)],
    );
    if (_etape != EtapeRituel.annonce) {
      return Text(t.t('rituel.titre').toUpperCase(),
          key: const ValueKey('destiny'), style: style.copyWith(fontSize: 54, letterSpacing: 8));
    }
    final a = widget.annonce;
    final chiffre = _chiffre && a.survivants != null;
    final titre = a.titre(chiffre: chiffre);
    return Column(
        key: ValueKey(chiffre ? 'annonce_chiffre' : 'annonce_destiny'), mainAxisSize: MainAxisSize.min, children: [
      if (titre.isNotEmpty)
        Text(titre.toUpperCase(),
            key: const ValueKey('annonce_titre'),
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: kPoliceTexte, letterSpacing: 3, fontSize: 15, color: c.orClair)),
      const SizedBox(height: 10),
      if (chiffre) ...[
        // Le chiffre en grand, dans la police du texte (en Cinzel, « 1 » se
        // lit « I »).
        Text('${a.survivants}',
            key: const ValueKey('annonce_survivants'),
            style: style.copyWith(fontFamily: kPoliceTexte, fontSize: 96, height: 1)),
        const SizedBox(height: 8),
      ],
      Text(
        a.phrase(t.t, chiffre: chiffre),
        key: const ValueKey('annonce_phrase'),
        textAlign: TextAlign.center,
        style: chiffre ? style.copyWith(fontFamily: kPoliceTexte, fontSize: 30) : style.copyWith(fontSize: 40),
      ),
    ]);
  }
}
