import 'package:flutter/material.dart';

import '../../domain/entities/exercice.dart';
import '../../domain/grammaire/modeles.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../minuteur/minuteur_screen.dart';
import '../theme/destiny_theme.dart';
import 'repertoire_exercices.dart';

/// L'explication d'un exercice du carnet : la sienne, sinon sa consigne.
ExplicationExercice explicationCarnet(Exercice e) =>
    e.explication ?? ExplicationExercice(but: '', etapes: [e.consigne]);

/// L'explication d'un exercice de la grammaire, tirée de sa fiche.
ExplicationExercice explicationGrammaire(ExerciceGrammaire e) => ExplicationExercice(
      but: e.but,
      joueurs: e.joueurs,
      etapes: e.consignes,
      exemple: e.exempleJoue,
      exemples: e.exemples,
      aEviter: e.contreExemples,
      astuce: e.ceQuiCompte,
      variante: e.variante,
    );

/// Le « ? » à côté d'un exercice : l'explication s'ouvre dans une fenêtre.
class BoutonExplication extends StatelessWidget {
  const BoutonExplication({super.key, required this.nom, required this.explication});

  final String nom;
  final ExplicationExercice explication;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: context.textes.t('exercices.explication', {'nom': nom}),
        icon: Icon(Icons.help_outline_rounded, color: context.destiny.titre),
        onPressed: () => ouvrirEnFenetre(
          context,
          PageDestiny(titre: nom, enfants: [ExplicationVue(explication: explication)]),
        ),
      );
}

/// L'explication, de haut en bas : à quoi ça sert, comment on joue, un
/// exemple, ce qu'il ne faut pas faire, l'astuce.
class ExplicationVue extends StatelessWidget {
  const ExplicationVue({super.key, required this.explication});

  final ExplicationExercice explication;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = explication;
    String k(String cle) => t.t('exercices.$cle');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (x.but.isNotEmpty) SectionDestiny(titre: k('a_quoi'), espace: 22, enfants: [Paragraphe(x.but)]),
      SectionDestiny(titre: k('consignes'), enfants: [
        if (x.joueurs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Icon(Icons.groups_outlined, size: 20, color: c.titre),
              const SizedBox(width: 8),
              Expanded(
                child: Text(x.joueurs,
                    style: TextStyle(
                        fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w700, color: c.texte)),
              ),
            ]),
          ),
        for (final (i, e) in x.etapes.indexed) Puce(e, numero: i + 1),
      ]),
      if (x.exemple.isNotEmpty) SectionDestiny(titre: k('exemple_joue'), enfants: [ExempleJoue(x.exemple)]),
      if (x.exemples.isNotEmpty)
        SectionDestiny(titre: k('exemples'), enfants: [for (final e in x.exemples) Puce(e)]),
      if (x.aEviter.isNotEmpty)
        SectionDestiny(titre: k('contre_exemples'), enfants: [for (final e in x.aEviter) Puce(e)]),
      if (x.astuce.isNotEmpty)
        SectionDestiny(titre: k('astuce'), enfants: [EncartReplique(x.astuce, couleur: c.or, taille: 15)]),
      if (x.variante.isNotEmpty) SectionDestiny(titre: k('variante'), enfants: [Paragraphe(x.variante)]),
    ]);
  }
}

/// Un exemple joué, comme un bout de texte de théâtre : le nom en or, la
/// réplique, et les didascalies en italique.
class ExempleJoue extends StatelessWidget {
  const ExempleJoue(this.lignes, {super.key});

  final List<String> lignes;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final base = TextStyle(fontFamily: kPoliceTexte, fontSize: 15.5, height: 1.4, color: c.texte);
    return CadreLisere(
      couleur: c.or,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final l in lignes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: switch (l.split(' | ')) {
              [final nom, final replique] => Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$nom\u00a0: ', style: TextStyle(fontWeight: FontWeight.w800, color: c.titre)),
                    TextSpan(text: replique),
                  ]),
                  style: base,
                ),
              _ => Text(l, style: base.copyWith(fontStyle: FontStyle.italic, color: c.texteSecondaire)),
            },
          ),
      ]),
    );
  }
}

/// La fiche d'un exercice du carnet : la consigne en bref et le minuteur,
/// puis l'explication complète en dessous.
class FicheCarnetScreen extends StatelessWidget {
  const FicheCarnetScreen({super.key, required this.exercice, this.rubrique});

  final Exercice exercice;

  /// La sous-catégorie du menu d'où l'on vient (en titre).
  final String? rubrique;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final e = exercice;
    return PageDestiny(titre: rubrique ?? e.categorie, actions: [BoutonFavori(id: e.id, nom: e.nom)], enfants: [
      BandeauAffiche(titre: e.nom),
      const SizedBox(height: 12),
      Paragraphe(e.consigne, gras: true),
      const SizedBox(height: 6),
      FilledButton.icon(
        key: const ValueKey('fiche_lancer_minuteur'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
        onPressed: () => preparerMinuteur(context, e.reglageMinuteur, titre: e.nom, appels: const []),
        icon: const Icon(Icons.timer_outlined),
        label: Text('${t.t('exercices.lancer_minuteur')} · '
            '${t.t('exercices.minutes', {'n': minutesExercice(e.reglageMinuteur.dureeS)})}'),
      ),
      ExplicationVue(explication: explicationCarnet(e)),
    ]);
  }
}

/// « 3 », « 2,5 » : une durée en minutes.
String minutesExercice(int s) => s % 60 == 0 ? '${s ~/ 60}' : (s / 60).toStringAsFixed(1).replaceAll('.', ',');
