import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/exercices/seance_exercice_destiny.dart';
import '../../application/services/audio_service.dart';
import '../../application/son/regie_son.dart';
import '../../application/state/music_controller.dart';
import '../../domain/entities/exercice.dart';
import '../../domain/grammaire/modeles.dart';
import '../../infrastructure/datasources/exercices_source.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'destiny/exercices_destiny_section.dart';
import 'explication_exercice.dart';
import 'fiche_exercice_screen.dart';
import 'seances_screen.dart';
import '../minuteur/minuteur_screen.dart';

/// L'ordre des thèmes du carnet (le premier est l'onglet ouvert d'abord).
const List<String> _themesCarnet = ['Échauffement', 'Statut', 'Spontanéité', 'Écoute', 'Dialogue', 'Imagination'];

Color _couleurCarnet(String theme) => switch (theme) {
      'Échauffement' => DestinyCouleurs.corail,
      'Statut' => DestinyCouleurs.ambre,
      'Spontanéité' => DestinyCouleurs.turquoise,
      'Écoute' => DestinyCouleurs.ciel,
      'Imagination' => DestinyCouleurs.lavande,
      'Dialogue' => DestinyCouleurs.cyan,
      _ => DestinyCouleurs.rose,
    };

IconData _iconeCarnet(String theme) => switch (theme) {
      'Échauffement' => Icons.local_fire_department_outlined,
      'Statut' => Icons.swap_vert_rounded,
      'Spontanéité' => Icons.bolt_rounded,
      'Écoute' => Icons.hearing_outlined,
      'Imagination' => Icons.auto_awesome_outlined,
      'Dialogue' => Icons.forum_outlined,
      _ => Icons.record_voice_over_outlined,
    };

/// Un onglet : un thème du carnet, un thème de la grammaire, ou Solo.
sealed class _Onglet {
  const _Onglet();
}

class _OngletCarnet extends _Onglet {
  const _OngletCarnet(this.theme);
  final String theme;
}

class _OngletGrammaire extends _Onglet {
  const _OngletGrammaire(this.theme);
  final ThemeExercice theme;
}

class _OngletSolo extends _Onglet {
  const _OngletSolo();
}

/// La section Destiny, quand la grammaire n'a pas de thème « destiny ».
class _OngletDestiny extends _Onglet {
  const _OngletDestiny();
}

/// La catégorie du carnet qui forme la section Destiny (pas un onglet à part).
const String _categorieDestiny = 'Destiny';

/// Les Exercices : les thèmes du carnet (Échauffement, Statut, Spontanéité,
/// Écoute, Dialogue, Imagination), puis les trois thèmes de la grammaire
/// (CROW, Lieu, Destiny), puis Solo (diction). Chronométrés, sans score.
/// L'onglet Destiny passe en tête, avec les exercices Destiny en musique.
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

  /// Les réglages des exercices Destiny (tests) ; sinon lus sur l'appareil.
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
  late final ReglagesExercicesDestinyStore _reglagesDestiny =
      widget.reglagesDestiny ?? (ReglagesExercicesDestinyStore()..charger());

  @override
  void initState() {
    super.initState();
    _carnet = widget.carnet;
    if (_carnet == null) {
      chargerCarnetExercices().then((c) {
        if (mounted) setState(() => _carnet = c);
      });
    }
  }

  void _ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final carnet = _carnet;
    if (carnet == null) return const Center(child: CircularProgressIndicator());
    final g = context.grammaire;
    final t = context.textes;
    final c = context.destiny;

    final themeDestiny = g.themesExercices.where((th) => th.id == 'destiny').firstOrNull;
    final onglets = <_Onglet>[
      // Destiny en tête : les exercices en musique, puis ceux de la grammaire.
      if (themeDestiny != null) _OngletGrammaire(themeDestiny) else const _OngletDestiny(),
      for (final th in _themesCarnet)
        if (carnet.exercices.any((e) => e.categorie == th)) _OngletCarnet(th),
      for (final th in {for (final e in carnet.exercices) e.categorie}
          .where((x) => !_themesCarnet.contains(x) && x != _categorieDestiny))
        _OngletCarnet(th),
      for (final th in g.themesExercices)
        if (th.id != 'destiny') _OngletGrammaire(th),
      if (carnet.virelangues.isNotEmpty) const _OngletSolo(),
    ];

    Widget etiquette(IconData icone, Color couleur, String texte) => Tab(
          height: 50,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icone, size: 20, color: c.accent(couleur)),
            const SizedBox(width: 8),
            Text(texte),
          ]),
        );

    return DefaultTabController(
      length: onglets.length,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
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
                onPressed: () => _ouvrir(SeancesScreen(bibliotheque: widget.bibliotheque)),
                icon: const Icon(Icons.playlist_play_rounded),
                label: Text(t.t('seances.bouton')),
              ),
            ),
          ]),
        ),
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          indicatorWeight: 3,
          tabs: [
            for (final o in onglets)
              switch (o) {
                _OngletCarnet(:final theme) => etiquette(_iconeCarnet(theme), _couleurCarnet(theme), theme),
                _OngletGrammaire(:final theme) =>
                  etiquette(iconeThemeExercice(theme.id), couleurThemeExercice(context, theme.id), theme.nom),
                _OngletSolo() => etiquette(_iconeCarnet(''), _couleurCarnet(''), t.t('exercices.solo')),
                _OngletDestiny() => etiquette(Icons.bolt_rounded, c.or, _categorieDestiny),
              },
          ],
        ),
        Expanded(
          child: TabBarView(children: [
            for (final o in onglets)
              switch (o) {
                _OngletCarnet(:final theme) => _listeCarnet(carnet, theme),
                _OngletGrammaire(:final theme) => _listeGrammaire(theme),
                _OngletSolo() => _OngletDiction(virelangues: carnet.virelangues),
                _OngletDestiny() => _liste([_sectionDestiny(carnet)]),
              },
          ]),
        ),
      ]),
    );
  }

  Widget _liste(List<Widget> enfants) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          for (final e in enfants)
            Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: e)),
        ],
      );

  Widget _listeCarnet(CarnetExercices carnet, String theme) {
    final t = context.textes;
    final c = context.destiny;
    final couleur = _couleurCarnet(theme);
    return _liste([
      CadreLisere(
        couleur: c.or,
        marge: 18,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            t.t('exercices.principe_du_jour').toUpperCase(),
            style: TextStyle(
                fontFamily: kPoliceTexte,
                fontSize: 12.5,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: c.titre),
          ),
          const SizedBox(height: 6),
          Text(
            carnet.principeDuJour(DateTime.now()),
            style: TextStyle(
                fontFamily: kPoliceTexte, fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w600, color: c.texte),
          ),
        ]),
      ),
      for (final ex in carnet.exercices.where((e) => e.categorie == theme))
        ElementListe(
          titre: ex.nom,
          sousTitre: ex.consigne,
          devant: PastilleIcone(_iconeCarnet(theme), couleur: couleur),
          apres: Column(mainAxisSize: MainAxisSize.min, children: [
            BoutonExplication(key: ValueKey('aide_${ex.id}'), nom: ex.nom, explication: explicationCarnet(ex)),
            Text(t.t('exercices.minutes', {'n': minutesExercice(ex.duree)}),
                style: TextStyle(
                    fontFamily: kPoliceTexte, fontSize: 13.5, fontWeight: FontWeight.w600, color: c.texteSecondaire)),
          ]),
          onTap: () => _ouvrir(FicheCarnetScreen(exercice: ex)),
        ),
    ]);
  }

  Widget _sectionDestiny(CarnetExercices carnet) => SectionExercicesDestiny(
        key: const ValueKey('section_exercices_destiny'),
        contexte: ContexteExercicesDestiny(
          audio: widget.audioService,
          reglages: _reglagesDestiny,
          carnet: carnet,
          regieSon: widget.regieSon,
          musique: widget.musique,
          catalogue: widget.bibliotheque?.catalogue,
        ),
      );

  Widget _listeGrammaire(ThemeExercice theme) {
    final g = context.grammaire;
    final exercices = g.exercices.where((e) => e.themeId == theme.id).toList();
    return _liste([
      if (theme.id == 'destiny' && _carnet != null) ...[_sectionDestiny(_carnet!), const SizedBox(height: 16)],
      _BandeauTheme(theme: theme, nombre: exercices.length),
      for (final e in exercices)
        _CarteExercice(
          exercice: e,
          onTap: () => _ouvrir(FicheExerciceScreen(
            exercice: e,
            theme: theme,
            bibliotheque: widget.bibliotheque,
          )),
        ),
      if (exercices.isEmpty) Paragraphe(context.textes.t('exercices.vide'), italique: true),
    ]);
  }
}

/// Le bandeau d'un thème de la grammaire : son nom, son sous-titre, le
/// principe (une phrase de Mark Jane) et son explication.
class _BandeauTheme extends StatelessWidget {
  const _BandeauTheme({required this.theme, required this.nombre});

  final ThemeExercice theme;
  final int nombre;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final couleur = couleurThemeExercice(context, theme.id);
    return CadreLisere(
      couleur: couleur,
      marge: 18,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          PastilleIcone(iconeThemeExercice(theme.id), couleur: couleur, taille: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(theme.nom,
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 21, fontWeight: FontWeight.w900, color: c.titre)),
          ),
          Text(t.t('exercices.nombre', {'n': '$nombre'}),
              style: TextStyle(
                  fontFamily: kPoliceTexte, fontSize: 13.5, fontWeight: FontWeight.w600, color: c.texteSecondaire)),
        ]),
        if (theme.sousTitre.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Text(theme.sousTitre,
                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texteSecondaire)),
          ),
        if (theme.principe.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(theme.principe,
                style: TextStyle(
                    fontFamily: kPoliceTexte,
                    fontSize: 16,
                    height: 1.4,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    color: c.texte)),
          ),
        if (theme.explication.isNotEmpty)
          Text(theme.explication,
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15, height: 1.45, color: c.texte)),
      ]),
    );
  }
}

/// La carte d'un exercice de la grammaire dans la liste.
class _CarteExercice extends StatelessWidget {
  const _CarteExercice({required this.exercice, required this.onTap});

  final ExerciceGrammaire exercice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final e = exercice;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: decorCarte(c),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.titre,
                        style: TextStyle(
                            fontFamily: kPoliceTexte,
                            fontWeight: FontWeight.w700,
                            fontSize: 16.5,
                            height: 1.25,
                            color: c.texte)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      EtiquetteExercice(icone: Icons.timer_outlined, texte: e.duree),
                      EtiquetteExercice(icone: Icons.groups_outlined, texte: e.joueurs),
                      if (avecMarkJane(context, e)) const BadgeMarkJane(),
                    ]),
                    if (e.but.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(e.but,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontFamily: kPoliceTexte, fontSize: 14, height: 1.35, color: c.texteSecondaire)),
                    ],
                  ]),
                ),
                BoutonExplication(
                    key: ValueKey('aide_${e.id}'), nom: e.titre, explication: explicationGrammaire(e)),
                Icon(Icons.chevron_right_rounded, color: c.texteSecondaire, size: 26),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// L'onglet Solo : les virelangues, un tirage au hasard, et un affichage en
/// grand pour s'entraîner à voix haute.
class _OngletDiction extends StatefulWidget {
  const _OngletDiction({required this.virelangues});

  final List<String> virelangues;

  @override
  State<_OngletDiction> createState() => _OngletDictionState();
}

class _OngletDictionState extends State<_OngletDiction> {
  final Random _rng = Random();
  final ScrollController _defilement = ScrollController();
  int? _choisi;

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  void _auHasard() {
    final n = widget.virelangues.length;
    if (n == 0) return;
    var i = _rng.nextInt(n);
    if (n > 1 && i == _choisi) i = (i + 1) % n;
    setState(() => _choisi = i);
    if (_defilement.hasClients) {
      _defilement.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final couleur = _couleurCarnet('');
    final total = widget.virelangues.length;
    final courant = _choisi == null ? null : widget.virelangues[_choisi!];
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.$x', v);
    return ListView(
      controller: _defilement,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        SectionDestiny(titre: k('diction'), espace: 0, enfants: [
          Paragraphe(k('diction_aide', {'n': '$total'})),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: couleur.withValues(alpha: c.sombre ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: couleur.withValues(alpha: 0.5)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (courant != null)
                Text(k('numero', {'n': '${_choisi! + 1}', 'total': '$total'}),
                    style: TextStyle(
                        fontFamily: kPoliceTexte,
                        fontSize: 12,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                        color: c.texteSecondaire)),
              const SizedBox(height: 8),
              Text(
                courant ?? k('diction_vide'),
                style: TextStyle(
                  fontFamily: kPoliceTexte,
                  color: courant == null ? c.texteSecondaire : c.texte,
                  fontSize: courant == null ? 15 : 22,
                  height: 1.35,
                  fontWeight: courant == null ? FontWeight.w500 : FontWeight.w800,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _auHasard,
            icon: const Icon(Icons.shuffle_rounded),
            label: Text(k('au_hasard')),
          ),
        ]),
        SectionDestiny(titre: k('tous_virelangues'), enfants: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: _choisi == i ? couleur.withValues(alpha: 0.14) : c.carte,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: () => setState(() => _choisi = i),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _choisi == i ? couleur : c.filet),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: 28,
                        child: Text('${i + 1}',
                            style: TextStyle(
                                fontFamily: kPoliceTexte, fontWeight: FontWeight.w700, color: c.texteSecondaire)),
                      ),
                      Expanded(
                        child: Text(widget.virelangues[i],
                            style: TextStyle(fontFamily: kPoliceTexte, height: 1.3, color: c.texte)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ],
    );
  }
}
