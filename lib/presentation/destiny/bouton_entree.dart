import 'dart:async';

import 'package:flutter/material.dart';

import '../../application/son/conduite_son.dart';
import '../theme/destiny_theme.dart';
import 'donnees.dart';

/// Le bouton « Entrée » : la musique d'entrée (« 00 - Musique Destiny »),
/// quand la troupe entre en scène, avant le choix du lieu. Un second toucher
/// la coupe en fondu ; l'écran la coupe aussi en fondu dès qu'on passe au
/// choix du lieu ([ConduiteSon.couperEntree]). Rien sans la régie son.
class BoutonEntree extends StatelessWidget {
  const BoutonEntree({required this.conduite, super.key});

  final ConduiteSon? conduite;

  @override
  Widget build(BuildContext context) {
    final c = conduite;
    if (c == null) return const SizedBox.shrink();
    final t = context.textes;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final joue = c.entreeEnCours;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton.tonalIcon(
            key: const ValueKey('bouton_entree'),
            onPressed: () async {
              if (joue) {
                unawaited(c.couperEntree());
                return;
              }
              final ok = await c.jouerEntree();
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(t.t('entree.absente'))));
              }
            },
            icon: Icon(joue ? Icons.stop_rounded : Icons.music_note_rounded),
            label: Text(joue ? t.t('entree.couper') : t.t('entree.bouton')),
          ),
          const SizedBox(height: 6),
          Text(t.t('entree.aide'),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: Theme.of(context).hintColor)),
        ]);
      },
    );
  }
}
