import 'package:flutter/material.dart';

import '../../application/exercices/exercices_perso_store.dart';
import '../../application/exercices/favoris_exercices_store.dart';
import '../../application/notes/notes_controller.dart';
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
import '../notes/favoris_seance.dart';
import 'gerer_exercices.dart';
import 'repertoire_exercices.dart';
import 'seances_screen.dart';

/// Les Exercices, en deux onglets : les favoris (ouverts d'abord) et les
/// grandes catégories (avec la recherche). Le rangement vient de
/// `exercices.json`.
class ExercicesScreen extends StatefulWidget {
  const ExercicesScreen({
    required this.audioService,
    this.bibliotheque,
    this.carnet,
    this.regieSon,
    this.musique,
    this.reglagesDestiny,
    this.notes,
    super.key,
  });

  /// Destiny Note, quand l'accès est ouvert : les favoris peuvent aller dans
  /// les exercices de la prochaine répétition.
  final NotesController? notes;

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
    ContexteExercicesDestiny.fabrique = _contexte;
    final carnet = widget.carnet;
    if (carnet != null) {
      _recevoir(carnet);
    } else {
      // Le carnet de l'appli et les exercices de la troupe ; relu quand
      // ceux-ci changent (en ligne, ou modifiés ici).
      _perso.addListener(_charger);
      _perso.charger().then((_) => _charger());
    }
  }

  final ExercicesPersoStore _perso = ExercicesPersoStore.instance;

  void _charger() {
    chargerCarnetExercices(ajouts: _perso.ajouts).then((c) {
      if (mounted) setState(() => _recevoir(c));
    });
  }

  void _recevoir(CarnetExercices carnet) {
    _carnet = carnet;
    _favoris.charger(depart: carnet.rangement.favorisDeDepart);
    _destiny = _contexte(carnet);
    ContexteExercicesDestiny.courant = _destiny;
  }

  ContexteExercicesDestiny _contexte(CarnetExercices carnet) => ContexteExercicesDestiny(
        audio: widget.audioService,
        reglages: _reglagesDestiny,
        carnet: carnet,
        regieSon: widget.regieSon,
        musique: widget.musique,
        catalogue: widget.bibliotheque?.catalogue,
      );

  @override
  void dispose() {
    _perso.removeListener(_charger);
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
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(t.t('minuteur.libre'), maxLines: 1)),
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
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(t.t('seances.bouton'), maxLines: 1)),
                  ),
                ),
                // L'accès admin : modifier les exercices de la troupe.
                if (widget.notes case final n?) ...[
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    key: const ValueKey('gerer_exercices'),
                    tooltip: t.t('exercices.perso.titre'),
                    onPressed: () => _ouvrir(GererExercicesScreen(acces: n.acces, carnet: carnet, destiny: destiny)),
                    icon: const Icon(Icons.edit_note_rounded),
                  ),
                ],
              ]),
            ),
            TabBar(
              indicatorWeight: 3,
              tabs: [
                onglet(
                    Icons.favorite_rounded,
                    favoris.isEmpty
                        ? t.t('exercices.menu.favoris')
                        : t.t('exercices.menu.favoris_n', {'n': '${favoris.length}'}),
                    key: const ValueKey('onglet_favoris')),
                onglet(Icons.grid_view_rounded, t.t('exercices.menu.categories'),
                    key: const ValueKey('onglet_categories')),
              ],
            ),
            Expanded(child: TabBarView(children: [_listeFavoris(favoris), _categories(repertoire)])),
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

  /// Les favoris, dans l'ordre qu'on leur donne : on fait glisser une carte
  /// par sa poignée (ou d'un appui long) pour la ranger ailleurs.
  Widget _listeFavoris(List<EntreeExercice> favoris) {
    final t = context.textes;
    Widget centre(Widget e) => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: e));
    return ReorderableListView.builder(
      key: const PageStorageKey('exercices_favoris'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      buildDefaultDragHandles: false,
      itemCount: favoris.length,
      onReorder: (ancien, nouveau) => _favoris.deplacer(favoris[ancien].id,
          // « nouveau » compte encore la carte qu'on déplace.
          avant: nouveau >= favoris.length ? null : favoris[nouveau].id),
      proxyDecorator: (enfant, _, __) => Material(type: MaterialType.transparency, child: enfant),
      itemBuilder: (context, i) {
        final e = favoris[i];
        return ReorderableDelayedDragStartListener(
          key: ValueKey('favori_rang_${e.id}'),
          index: i,
          child: centre(CarteExercice(
            entree: e,
            poignee: favoris.length < 2
                ? null
                : ReorderableDragStartListener(
                    index: i,
                    child: Tooltip(
                      message: t.t('exercices.menu.deplacer_favori', {'nom': e.titre}),
                      child: Padding(
                        key: ValueKey('poignee_${e.id}'),
                        padding: const EdgeInsets.fromLTRB(2, 12, 4, 12),
                        child: Icon(Icons.drag_indicator_rounded, size: 22, color: context.destiny.texteSecondaire),
                      ),
                    ),
                  ),
          )),
        );
      },
      footer: centre(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.notes case final notes? when favoris.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 12),
            child: OutlinedButton.icon(
              key: const ValueKey('favoris_vers_repetition'),
              onPressed: () => ouvrirFavorisSeance(context, notes),
              icon: const Icon(Icons.event_available_rounded),
              label: Text(t.t('exercices.menu.vers_repetition')),
            ),
          ),
        Paragraphe(
            t.t(switch (favoris.length) {
              0 => 'exercices.menu.favoris_vide',
              1 => 'exercices.menu.favoris_aide',
              _ => 'exercices.menu.favoris_aide_ordre',
            }),
            italique: true),
      ])),
    );
  }

  Widget _categories(RepertoireExercices repertoire) {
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
      ],
    ]);
  }
}
