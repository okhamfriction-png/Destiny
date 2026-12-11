import 'package:flutter/material.dart';

import '../../domain/exercices/rangement.dart';
import '../../domain/grammaire/modeles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'repertoire_exercices.dart';

/// Une grande catégorie : ses sous-catégories l'une sous l'autre, et des
/// puces en haut pour n'en garder qu'une.
class CategorieScreen extends StatefulWidget {
  const CategorieScreen({super.key, required this.categorie, required this.repertoire});

  final CategorieExercices categorie;
  final RepertoireExercices repertoire;

  @override
  State<CategorieScreen> createState() => _CategorieScreenState();
}

class _CategorieScreenState extends State<CategorieScreen> {
  String? _filtre;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final cat = widget.categorie;
    final sous = cat.sousCategories;
    Widget puce(String? id, String nom) => ChoiceChip(
          key: ValueKey('filtre_${id ?? 'tout'}'),
          label: Text(nom),
          selected: _filtre == id,
          showCheckmark: false,
          selectedColor: c.or.withValues(alpha: 0.3),
          side: BorderSide(color: _filtre == id ? c.titre : c.filet),
          onSelected: (_) => setState(() => _filtre = id),
        );
    return PageDestiny(
      titre: cat.nom,
      entete: sous.length < 2
          ? null
          : Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, runSpacing: 4, children: [
                puce(null, t.t('exercices.menu.tout')),
                for (final s in sous) puce(s.id, s.nom),
              ]),
            ),
      enfants: [
        for (final s in sous)
          if (_filtre == null || _filtre == s.id) ...[
            _EnteteSousCategorie(sous: s),
            for (final e in widget.repertoire.de(s)) CarteExercice(entree: e),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _EnteteSousCategorie extends StatelessWidget {
  const _EnteteSousCategorie({required this.sous});

  final SousCategorieExercices sous;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final id = sous.theme;
    final theme = id == null ? null : context.grammaire.themeExercice(id);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sous.nom,
                key: ValueKey('sous_${sous.id}'),
                style:
                    TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w900, color: c.titre)),
            if (sous.resume.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(sous.resume,
                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, height: 1.35, color: c.texteSecondaire)),
              ),
          ]),
        ),
        if (theme != null)
          IconButton(
            key: ValueKey('principe_${sous.id}'),
            tooltip: context.textes.t('exercices.menu.principe'),
            icon: Icon(Icons.lightbulb_outline_rounded, color: c.titre),
            onPressed: () => ouvrirEnFenetre(context, _PrincipeTheme(titre: sous.nom, theme: theme)),
          ),
      ]),
    );
  }
}

/// Le principe d'un thème de la grammaire : la phrase, son explication et ses
/// questions.
class _PrincipeTheme extends StatelessWidget {
  const _PrincipeTheme({required this.titre, required this.theme});

  final String titre;
  final ThemeExercice theme;

  @override
  Widget build(BuildContext context) => PageDestiny(titre: titre, enfants: [
        CadreLisere(
          couleur: context.destiny.or,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (theme.principe.isNotEmpty) Paragraphe(theme.principe, gras: true),
            if (theme.explication.isNotEmpty) Paragraphe(theme.explication),
            for (final q in theme.questions) Puce(q),
          ]),
        ),
      ]);
}
