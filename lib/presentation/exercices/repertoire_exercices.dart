import 'package:flutter/material.dart';

import '../../application/exercices/favoris_exercices_store.dart';
import '../../domain/entities/exercice.dart';
import '../../domain/exercices/exercices_destiny.dart';
import '../../domain/exercices/rangement.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/notes/notes.dart' show normaliserRecherche;
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'destiny/exercices_destiny_section.dart';
import 'diction_screen.dart';
import 'explication_exercice.dart';
import 'fiche_exercice_screen.dart';

/// L'identifiant des virelangues dans le rangement : une page à eux seuls.
const String kIdVirelangues = 'virelangues';

/// L'icône d'une grande catégorie du menu.
IconData iconeCategorie(String id) => switch (id) {
      'echauffer' => Icons.local_fire_department_outlined,
      'ensemble' => Icons.handshake_outlined,
      'personnage' => Icons.face_outlined,
      'scene' => Icons.stairs_outlined,
      'danger' => Icons.warning_amber_rounded,
      'maniere' => Icons.movie_filter_outlined,
      'formats' => Icons.theater_comedy_outlined,
      _ => Icons.more_horiz_rounded,
    };

Color couleurCategorie(String id) => switch (id) {
      'echauffer' => DestinyCouleurs.corail,
      'ensemble' => DestinyCouleurs.ciel,
      'personnage' => DestinyCouleurs.lavande,
      'scene' => DestinyCouleurs.turquoise,
      'danger' => DestinyCouleurs.ambre,
      'maniere' => DestinyCouleurs.cyan,
      _ => DestinyCouleurs.rose,
    };

/// L'icône de ce que travaille un exercice.
IconData iconeCompetence(String id) => switch (id) {
      'corps' => Icons.directions_run_rounded,
      'voix' => Icons.record_voice_over_outlined,
      'ecoute' => Icons.hearing_rounded,
      'spontaneite' => Icons.bolt_rounded,
      'imagination' => Icons.auto_awesome_outlined,
      'personnage' => Icons.face_outlined,
      'statut' => Icons.swap_vert_rounded,
      'relation' => Icons.people_alt_outlined,
      'emotion' => Icons.mood_rounded,
      'lieu' => Icons.place_outlined,
      'enjeu' => Icons.hourglass_bottom_rounded,
      'danger' => Icons.warning_amber_rounded,
      'histoire' => Icons.auto_stories_outlined,
      _ => Icons.theater_comedy_outlined,
    };

Color couleurCompetence(String id) => switch (id) {
      'corps' || 'danger' => DestinyCouleurs.corail,
      'voix' || 'emotion' => DestinyCouleurs.rose,
      'ecoute' => DestinyCouleurs.ciel,
      'spontaneite' || 'enjeu' => DestinyCouleurs.ambre,
      'imagination' || 'personnage' => DestinyCouleurs.lavande,
      'relation' || 'histoire' => DestinyCouleurs.cyan,
      _ => DestinyCouleurs.turquoise,
    };

/// Un exercice du menu, d'où qu'il vienne : le carnet, la grammaire, les
/// scènes en musique ou les virelangues.
class EntreeExercice {
  const EntreeExercice({
    required this.id,
    required this.titre,
    required this.but,
    required this.duree,
    required this.joueurs,
    required this.categorie,
    required this.sousCategorie,
    required this.travaille,
    required this.page,
    this.explication,
  });

  final String id;
  final String titre;
  final String but;
  final String duree;
  final String joueurs;
  final String categorie;
  final String sousCategorie;
  final List<CompetenceExercice> travaille;
  final ExplicationExercice? explication;
  final WidgetBuilder page;

  /// Vrai si tous les mots de [recherche] se trouvent dans l'exercice, son
  /// rangement ou ce qu'il travaille (sans accents ni majuscules).
  bool correspond(String recherche) {
    final texte = Grammaire.normaliser(
        [titre, but, categorie, sousCategorie, joueurs, for (final c in travaille) c.nom].join(' '));
    return Grammaire.normaliser(recherche).split(RegExp(r'\s+')).every(texte.contains);
  }
}

/// Tous les exercices, rangés. Un exercice oublié par le rangement n'est pas
/// perdu : il va dans « Autres ».
class RepertoireExercices {
  RepertoireExercices._(this.categories, this._entrees, [this._alias = const {}]);

  final List<CategorieExercices> categories;
  final Map<String, EntreeExercice> _entrees;

  /// Les exercices fondus dans un autre, par id et par titre (sans accents
  /// ni majuscules) : « À la manière de » ouvre le Duo.
  final Map<String, String> _alias;

  /// L'exercice qui a repris [idOuTitre] (un id, ou un titre d'avant).
  EntreeExercice? repris(String idOuTitre) {
    final cible = _alias[idOuTitre] ?? _alias[normaliserRecherche(idOuTitre)];
    return cible == null ? null : _entrees[cible];
  }

  Iterable<EntreeExercice> get toutes => _entrees.values;
  EntreeExercice? entree(String id) => _entrees[id];

  List<EntreeExercice> de(SousCategorieExercices s) =>
      [for (final p in s.exercices) if (_entrees[p.id] case final e?) e];

  int nombre(CategorieExercices c) => c.sousCategories.fold(0, (n, s) => n + de(s).length);

  List<EntreeExercice> chercher(String recherche) => [for (final e in toutes) if (e.correspond(recherche)) e];

  factory RepertoireExercices.construire(
    BuildContext context, {
    required CarnetExercices carnet,
    required ContexteExercicesDestiny destiny,
    ContexteBibliotheque? bibliotheque,
  }) {
    final g = context.grammaire;
    final t = context.textes;
    final r = carnet.rangement;
    final duCarnet = {for (final e in carnet.exercices) e.id: e};
    final deLaGrammaire = {for (final e in g.exercices) e.id: e};
    final enMusique = {for (final e in ExerciceDestiny.values) e.idCarnet: e};
    final competences = {for (final c in r.competences) c.id: c};

    final ranges = {
      for (final c in r.categories)
        for (final s in c.sousCategories)
          for (final p in s.exercices) p.id,
    };
    final oublies = [
      for (final id in [...duCarnet.keys, ...deLaGrammaire.keys, if (carnet.virelangues.isNotEmpty) kIdVirelangues])
        if (!ranges.contains(id) && !r.horsMenu(id)) id,
    ];
    final autres = t.t('exercices.menu.autres');
    final categories = [
      ...r.categories,
      if (oublies.isNotEmpty)
        CategorieExercices(id: 'autres', nom: autres, sousCategories: [
          SousCategorieExercices(
              id: 'autres', nom: autres, exercices: [for (final id in oublies) PlaceExercice(id: id)]),
        ]),
    ];

    EntreeExercice? creer(CategorieExercices c, SousCategorieExercices s, PlaceExercice p) {
      final travaille = [for (final x in p.travaille) if (competences[x] case final k?) k];
      EntreeExercice entree({
        required String titre,
        required String but,
        required String duree,
        required String joueurs,
        required WidgetBuilder page,
        ExplicationExercice? explication,
      }) =>
          EntreeExercice(
            id: p.id,
            titre: titre,
            but: but,
            duree: duree,
            joueurs: joueurs,
            categorie: c.nom,
            sousCategorie: s.nom,
            travaille: travaille,
            explication: explication,
            page: page,
          );
      if (p.id == kIdVirelangues) {
        if (carnet.virelangues.isEmpty) return null;
        return entree(
          titre: t.t('exercices.menu.virelangues'),
          but: t.t('exercices.diction_aide', {'n': '${carnet.virelangues.length}'}),
          duree: '',
          joueurs: t.t('exercices.solo'),
          page: (_) => DictionScreen(virelangues: carnet.virelangues),
        );
      }
      final x = duCarnet[p.id];
      if (x != null) {
        final musique = enMusique[p.id];
        return entree(
          titre: musique == null ? x.nom : nomExerciceDestiny(context, musique),
          but: x.explication?.but ?? x.consigne,
          duree: musique == null
              ? t.t('exercices.minutes', {'n': minutesExercice(x.reglageMinuteur.dureeS)})
              : dureeLisible(context, destiny.reglages.v.dureeDe(musique)),
          joueurs: x.explication?.joueurs ?? '',
          explication: explicationCarnet(x),
          page: (_) => musique == null
              ? FicheCarnetScreen(exercice: x, rubrique: s.nom)
              : PreparationExerciceDestinyScreen(contexte: destiny, exercice: musique),
        );
      }
      final e = deLaGrammaire[p.id];
      if (e == null) return null;
      return entree(
        titre: e.titre,
        but: e.but,
        // Un seul chrono : la durée d'une scène, sans tours.
        duree: t.t('exercices.minutes', {'n': minutesExercice(e.minuteur.dureeS)}),
        joueurs: e.joueurs,
        explication: explicationGrammaire(e),
        page: (_) => FicheExerciceScreen(
          exercice: e,
          theme: g.themeExercice(e.themeId),
          rubrique: s.nom,
          bibliotheque: bibliotheque,
          destiny: destiny,
        ),
      );
    }

    return RepertoireExercices._(categories, {
      for (final c in categories)
        for (final s in c.sousCategories)
          for (final p in s.exercices)
            if (creer(c, s, p) case final e?) p.id: e,
    }, {
      for (final f in r.fusionnes.entries) ...{
        f.key: f.value,
        if ((duCarnet[f.key]?.nom ?? deLaGrammaire[f.key]?.titre) case final titre?) normaliserRecherche(titre): f.value,
      },
    });
  }
}

/// Une carte de la liste : l'icône de ce que l'exercice travaille d'abord, son
/// titre, son but, sa durée et ses joueurs ; à droite, le favori et le « ? ».
/// Dans les favoris, une poignée à gauche pour changer l'ordre.
class CarteExercice extends StatelessWidget {
  const CarteExercice({super.key, required this.entree, this.poignee});

  final EntreeExercice entree;

  /// La poignée pour ranger la carte ailleurs (dans les favoris).
  final Widget? poignee;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final e = entree;
    final principal = e.travaille.isEmpty ? '' : e.travaille.first.id;
    final meta = [e.duree, e.joueurs].where((x) => x.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: decorCarte(c),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('exercice_${e.id}'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: e.page)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(poignee == null ? 14 : 4, 12, 4, 12),
              child: Row(children: [
                if (poignee case final p?) p,
                PastilleIcone(iconeCompetence(principal), couleur: couleurCompetence(principal), taille: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.titre,
                        style: TextStyle(
                            fontFamily: kPoliceTexte,
                            fontWeight: FontWeight.w700,
                            fontSize: 16.5,
                            height: 1.25,
                            color: c.texte)),
                    if (e.but.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(e.but,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontFamily: kPoliceTexte, fontSize: 14, height: 1.35, color: c.texteSecondaire)),
                    ],
                    const SizedBox(height: 8),
                    Wrap(spacing: 12, runSpacing: 4, children: [
                      for (final x in e.travaille) EtiquetteCompetence(competence: x),
                    ]),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: c.texteSecondaire)),
                    ],
                  ]),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  BoutonFavori(id: e.id, nom: e.titre),
                  if (e.explication case final x?)
                    BoutonExplication(key: ValueKey('aide_${e.id}'), nom: e.titre, explication: x),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ce que travaille l'exercice : une icône et un mot, dans sa couleur.
class EtiquetteCompetence extends StatelessWidget {
  const EtiquetteCompetence({super.key, required this.competence});

  final CompetenceExercice competence;

  @override
  Widget build(BuildContext context) {
    final couleur = context.destiny.accent(couleurCompetence(competence.id));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(iconeCompetence(competence.id), size: 15, color: couleur),
      const SizedBox(width: 4),
      Flexible(
        child: Text(competence.nom,
            style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: couleur)),
      ),
    ]);
  }
}

/// Le cœur : met l'exercice dans les favoris, ou l'en retire.
class BoutonFavori extends StatelessWidget {
  const BoutonFavori({super.key, required this.id, required this.nom});

  final String id;
  final String nom;

  @override
  Widget build(BuildContext context) {
    final store = FavorisExercicesStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final oui = store.contient(id);
        return IconButton(
          key: ValueKey('favori_$id'),
          tooltip: context.textes.t(oui ? 'exercices.menu.retirer_favori' : 'exercices.menu.ajouter_favori', {'nom': nom}),
          isSelected: oui,
          icon: Icon(Icons.favorite_border_rounded, color: context.destiny.texteSecondaire),
          selectedIcon: Icon(Icons.favorite_rounded, color: context.destiny.accent(DestinyCouleurs.corail)),
          onPressed: () => store.basculer(id),
        );
      },
    );
  }
}
