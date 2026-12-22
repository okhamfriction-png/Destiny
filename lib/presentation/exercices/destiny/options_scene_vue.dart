import 'package:flutter/material.dart';

import '../../../application/exercices/styles_scene.dart';
import '../../../domain/exercices/options_scene.dart';
import '../../destiny/donnees.dart';
import '../../theme/destiny_theme.dart';
import '../reglages_compacts.dart';

/// L'icône d'une option du Duo et du Trio.
IconData iconeOption(OptionScene o) => switch (o) {
      OptionScene.classique => Icons.people_alt_rounded,
      OptionScene.maniere => Icons.movie_filter_rounded,
      OptionScene.styleChacun => Icons.diversity_3_rounded,
      OptionScene.styleChange => Icons.shuffle_rounded,
      OptionScene.doublage => Icons.record_voice_over_rounded,
    };

/// Le nom d'une option (« À la manière de »).
String nomOption(BuildContext context, OptionScene o) => context.textes.t('exercices.options.${o.name}');

/// Le choix de l'option, avant de lancer : une puce par option.
class ChoixOptionScene extends StatelessWidget {
  const ChoixOptionScene({required this.styles, super.key});

  final StylesScene styles;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return ListenableBuilder(
      listenable: styles,
      // Une seule ligne : des icônes, et le nom de l'option choisie.
      builder: (context, _) => Row(children: [
        for (final o in OptionScene.values) ...[
          if (o != OptionScene.classique) const SizedBox(width: 5),
          Flexible(
            flex: styles.option == o ? 1 : 0,
            child: Tooltip(
              message: nomOption(context, o),
              child: ChoiceChip(
                key: ValueKey('option_${o.name}'),
                label: styles.option == o
                    ? Text(nomOption(context, o), overflow: TextOverflow.ellipsis)
                    : Icon(iconeOption(o), size: 20, color: c.texteSecondaire),
                labelPadding: styles.option == o ? const EdgeInsets.symmetric(horizontal: 2) : EdgeInsets.zero,
                padding: EdgeInsets.symmetric(horizontal: styles.option == o ? 8 : 5, vertical: 4),
                visualDensity: VisualDensity.compact,
                selected: styles.option == o,
                showCheckmark: false,
                selectedColor: c.or.withValues(alpha: 0.3),
                side: BorderSide(color: styles.option == o ? c.titre : c.filet),
                onSelected: (_) => styles.choisir(o),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Le ou les styles tirés : « À la manière de… une sitcom », le « ? » qui
/// donne ses codes, le dé qui en tire un autre (jamais un style déjà passé
/// avant d'avoir fait le tour). [nom] donne le prénom de chaque comédien
/// pour « Un style chacun ».
class PanneauStyles extends StatelessWidget {
  const PanneauStyles({required this.styles, this.nom, this.consigne = true, super.key});

  final StylesScene styles;
  final String? Function(int i)? nom;

  /// La consigne de l'option, sous les styles.
  final bool consigne;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.options.$x', v);
    return ListenableBuilder(
      listenable: styles,
      builder: (context, _) {
        final o = styles.option;
        if (!o.avecStyle) return const SizedBox.shrink();
        final liste = styles.styles;
        return Container(
          key: const ValueKey('panneau_styles'),
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          decoration: BoxDecoration(
            color: c.teinte(DestinyCouleurs.lavande),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (liste.isEmpty)
              Text(k('sans_style'), style: TextStyle(fontFamily: kPoliceTexte, color: c.texteSecondaire)),
            for (final (i, s) in liste.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Icon(iconeOption(o), size: 22, color: c.accent(DestinyCouleurs.lavande)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                          o == OptionScene.styleChacun && nom?.call(i) != null
                              ? k('pour', {'nom': nom!(i)!})
                              : k('a_la_maniere_de'),
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.texteSecondaire)),
                      Text(s,
                          key: ValueKey('style_$i'),
                          style: TextStyle(
                              fontFamily: kPoliceTitres, fontSize: 19, fontWeight: FontWeight.w800, color: c.texte)),
                    ]),
                  ),
                  if (CodesStyles.instance.de(s).isNotEmpty)
                    IconButton(
                      key: ValueKey('aide_style_$i'),
                      tooltip: k('codes'),
                      onPressed: () => montrerCodesStyle(context, s),
                      icon: Icon(Icons.help_outline_rounded, color: c.accent(DestinyCouleurs.lavande)),
                    ),
                  BoutonDe(
                    key: ValueKey('relancer_style_$i'),
                    tooltip: k('autre_style'),
                    couleur: DestinyCouleurs.lavande,
                    onTap: () => styles.relancer(i),
                  ),
                ]),
              ),
            if (consigne)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 8),
                child: Text(k('consigne_${o.name}'),
                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, height: 1.35, color: c.texteSecondaire)),
              ),
          ]),
        );
      },
    );
  }
}

/// Les codes d'un style : deux ou trois repères pour le jouer.
Future<void> montrerCodesStyle(BuildContext context, String style) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final c = context.destiny;
        final t = context.textes;
        final codes = CodesStyles.instance.de(style);
        final base = TextStyle(fontFamily: kPoliceTexte, fontSize: 15.5, height: 1.4, color: c.texte);
        return SafeArea(
          child: Padding(
            key: const ValueKey('codes_style'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                  t.t('exercices.options.codes_de',
                      {'style': style.isEmpty ? style : style[0].toUpperCase() + style.substring(1)}),
                  style:
                      TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800, color: c.titre)),
              const SizedBox(height: 12),
              for (final (i, x) in codes.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(color: c.teinte(DestinyCouleurs.lavande), shape: BoxShape.circle),
                      child: Text('${i + 1}',
                          style: base.copyWith(
                              fontSize: 13, fontWeight: FontWeight.w800, color: c.accent(DestinyCouleurs.lavande))),
                    ),
                    Expanded(child: Text(x, style: base)),
                  ]),
                ),
            ]),
          ),
        );
      },
    );
