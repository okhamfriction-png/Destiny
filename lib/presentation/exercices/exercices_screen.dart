import 'package:flutter/material.dart';

import '../../application/exercices/favoris_exercices_store.dart';
import '../../application/exercices/seance_exercice_destiny.dart';
import '../../application/services/audio_service.dart';
import '../../application/son/regie_son.dart';
import '../../application/state/music_controller.dart';
import '../../domain/entities/exercice.dart';
import '../../infrastructure/datasources/exercices_source.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../minuteur/minuteur_screen.dart';
import '../theme/destiny_theme.dart';
import 'categorie_screen.dart';
import 'destiny/exercices_destiny_section.dart';
import 'repertoire_exercices.dart';
import 'seances_screen.dart';

/// Les Exercices, en deux onglets : les grandes catégories (avec la
/// recherche) et les favoris. Le rangement vient de `exercices.json`.
class ExercicesScreen extends StatefulWidget {
  const ExercicesScreen({
    required this.audioService,
    this.bibliotheque,
    this.carnet,
    this.regieSon,
    this.musique,
    this.reglagesDestiny,
    super.key,
  });

  final AudioService audioService;

  /// La régie son : le pack donne la musique de chaque lieu.
  final RegieSon? regieSon;

  /// Le lecteur de la bibliothèque, coupé quand un exercice lance sa musique.
  final MusicController? musique;

  /// Les réglages des scènes en musique (tests) ; sinon lus sur l'appareil.
  final ReglagesExercicesDestinyStore? reglagesDestiny;

  /// Pour revoir la notion d'un exercice dans la Bibliothèque.
  final ContexteBibliotheque? bibliotheque;

  /// Le carnet déjà chargé (tests) ; sinon lu depuis les assets.
  final CarnetExercices? carnet;

  @override
  State<ExercicesScreen> createState() => _ExercicesScreenState();
}

class _ExercicesScreenState extends State<ExercicesScreen> {
  CarnetExercices? _carnet;
  ContexteExercicesDestiny? _destiny;
  final FavorisExercicesStore _favoris = FavorisExercicesStore.instance;
  late final ReglagesExercicesDestinyStore _reglagesDestiny =
      widget.reglagesDestiny ?? (ReglagesExercicesDestinyStore()..charger());
  final TextEditingController _recherche = TextEditingController();

  @override
  void initState() {
    super.initState();
    final carnet = widget.carnet;
    if (carnet != null) {
      _recevoir(carnet);
    } else {
      chargerCarnetExercices().then((c) {
        if (mounted) setState(() => _recevoir(c));
      });
    }
  }

  void _recevoir(CarnetExercices carnet) {
    _carnet = carnet;
    _favoris.charger(depart: carnet.rangement.favorisDeDepart);
    _destiny = ContexteExercicesDestiny(
      audio: widget.audioService,
      reglages: _reglagesDestiny,
      carnet: carnet,
      regieSon: widget.regieSon,
      musique: widget.musique,
      catalogue: widget.bibliotheque?.catalogue,
    );
    ContexteExercicesDestiny.courant = _destiny;
  }

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  void _ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final carnet = _carnet;
    final destiny = _destiny;
    if (carnet == null || destiny == null) return const Center(child: CircularProgressIndicator());
    final t = context.textes;
    return ListenableBuilder(
      listenable: Listenable.merge([_favoris, _reglagesDestiny]),
      builder: (context, _) {
        final repertoire = RepertoireExercices.construire(context,
            carnet: carnet, destiny: destiny, bibliotheque: widget.bibliotheque);
        final favoris = [for (final id in _favoris.ids) if (repertoire.entree(id) case final e?) e];
        Tab onglet(IconData icone, String texte, {Key? key}) => Tab(
              key: key,
              height: 48,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icone, size: 20),
                const SizedBox(width: 8),
                Flexible(child: Text(texte, overflow: TextOverflow.ellipsis)),
              ]),
            );
        return DefaultTabController(
          length: 2,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('exercices_minuteur'),
                    onPressed: () => ouvrirMinuteurLibre(context),
                    icon: const Icon(Icons.timer_outlined),
                    label: Text(t.t('minuteur.libre')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('exercices_seances'),
                    onPressed: () =>
                        _ouvrir(SeancesScreen(
                            bibliotheque: widget.bibliotheque,
                            rangement: carnet.rangement,
                            pageExercice: (id) => repertoire.entree(id)?.page)),
                    icon: const Icon(Icons.playlist_play_rounded),
                    label: Text(t.t('seances.bouton')),
                  ),
                ),
              ]),
            ),
            TabBar(
              indicatorWeight: 3,
              tabs: [
                onglet(Icons.grid_view_rounded, t.t('exercices.menu.categories'),
                    key: const ValueKey('onglet_categories')),
                onglet(
                    Icons.favorite_rounded,
                    favoris.isEmpty
                        ? t.t('exercices.menu.favoris')
                        : t.t('exercices.menu.favoris_n', {'n': '${favoris.length}'}),
                    key: const ValueKey('onglet_favoris')),
              ],
            ),
            Expanded(child: TabBarView(children: [_categories(carnet, repertoire), _listeFavoris(favoris)])),
          ]),
        );
      },
    );
  }

  Widget _liste(String cle, List<Widget> enfants) => ListView(
        key: PageStorageKey(cle),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          for (final e in enfants)
            Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: e)),
        ],
      );

  Widget _listeFavoris(List<EntreeExercice> favoris) {
    final t = context.textes;
    return _liste('exercices_favoris', [
      for (final e in favoris) CarteExercice(entree: e),
      Paragraphe(t.t(favoris.isEmpty ? 'exercices.menu.favoris_vide' : 'exercices.menu.favoris_aide'), italique: true),
    ]);
  }

  Widget _categories(CarnetExercices carnet, RepertoireExercices repertoire) {
    final t = context.textes;
    final cherche = _recherche.text.trim();
    final trouves = cherche.isEmpty ? const <EntreeExercice>[] : repertoire.chercher(cherche);
    return _liste('exercices_categories', [
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          key: const ValueKey('exercices_recherche'),
          controller: _recherche,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: t.t('exercices.menu.chercher'),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: cherche.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('exercices_effacer'),
                    tooltip: t.t('exercices.menu.effacer'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(_recherche.clear),
                  ),
          ),
        ),
      ),
      if (cherche.isNotEmpty) ...[
        Paragraphe(switch (trouves.length) {
          0 => t.t('exercices.menu.aucun_resultat'),
          1 => t.t('exercices.menu.resultat'),
          final n => t.t('exercices.menu.resultats', {'n': '$n'}),
        }),
        for (final e in trouves) CarteExercice(entree: e),
      ] else ...[
        for (final c in repertoire.categories)
          ElementListe(
            key: ValueKey('categorie_${c.id}'),
            titre: c.nom,
            sousTitre: [for (final s in c.sousCategories) s.nom].join(' · '),
            devant: PastilleIcone(iconeCategorie(c.id), couleur: couleurCategorie(c.id)),
            apres: Text('${repertoire.nombre(c)}',
                style: TextStyle(
                    fontFamily: kPoliceTexte,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.destiny.texteSecondaire)),
            onTap: () => _ouvrir(CategorieScreen(categorie: c, repertoire: repertoire)),
          ),
        if (carnet.principes.isNotEmpty) _PrincipeDuJour(carnet.principeDuJour(DateTime.now())),
      ],
    ]);
  }
}

class _PrincipeDuJour extends StatelessWidget {
  const _PrincipeDuJour(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return CadreLisere(
      couleur: c.or,
      marge: 16,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          context.textes.t('exercices.principe_du_jour').toUpperCase(),
          style: TextStyle(
              fontFamily: kPoliceTexte, fontSize: 12.5, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: c.titre),
        ),
        const SizedBox(height: 6),
        Text(texte,
            style: TextStyle(
                fontFamily: kPoliceTexte, fontSize: 15.5, height: 1.4, fontWeight: FontWeight.w600, color: c.texte)),
      ]),
    );
  }
}
