import 'package:flutter/material.dart';

import '../../application/minuteur/minuteur_controller.dart';
import '../../application/notes/acces_admin.dart';
import '../../application/notes/notes_controller.dart';
import '../../application/son/regie_son.dart';
import '../../application/services/assistant_jeu.dart';
import '../../application/services/audio_service.dart';
import '../../application/state/ai_settings.dart';
import '../../application/state/chat_controller.dart';
import '../../application/state/location_details.dart';
import '../../application/state/music_controller.dart';
import '../../application/state/reglages_destiny.dart';
import '../../application/state/relation_cheatsheet.dart';
import '../../application/state/serie_store.dart';
import '../../application/state/spectacle_controller.dart';
import '../../application/state/troupe_store.dart';
import '../../application/state/visual_settings.dart';
import '../../domain/repositories/catalog_store.dart';
import '../accueil/decouvrir_screen.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/donnees.dart';
import '../exercices/exercices_screen.dart';
import '../jouer/jouer_screen.dart';
import '../notes/notes_screen.dart';
import '../serie/contexte_serie.dart';
import '../theme/destiny_theme.dart';
import '../troupe/troupe_screen.dart';
import 'music_screen.dart';
import 'settings_screen.dart';

/// Les trois onglets : Jouer · Troupe · Exercices. L'appli s'ouvre sur
/// Troupe. La Bibliothèque, la musique et les réglages sont de petits boutons.
class RootScreen extends StatefulWidget {
  const RootScreen({
    required this.audioService,
    required this.visualSettings,
    required this.musicController,
    required this.catalogStore,
    required this.aiSettings,
    required this.chatController,
    required this.spectacleController,
    required this.relationCheatsheet,
    required this.locationDetails,
    required this.serieStore,
    required this.troupeStore,
    required this.reglages,
    this.assistantJeu,
    this.regieSon,
    this.accesAdmin,
    this.notes,
    super.key,
  });

  /// Destiny Note : l'onglet Notes n'existe que si l'accès est ouvert.
  final AccesAdmin? accesAdmin;
  final NotesController? notes;

  final AudioService audioService;
  final VisualSettings visualSettings;
  final MusicController musicController;
  final CatalogStore catalogStore;
  final AiSettings aiSettings;
  final ChatController chatController;
  final SpectacleController spectacleController;
  final RelationCheatsheet relationCheatsheet;
  final LocationDetailsStore locationDetails;
  final SerieStore serieStore;
  final TroupeStore troupeStore;
  final ReglagesDestiny reglages;
  final AssistantJeu? assistantJeu;

  /// La régie son du spectacle (pack audio, conduite).
  final RegieSon? regieSon;

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  /// 0 Jouer · 1 Troupe · 2 Exercices · 3 Notes (si l'accès est ouvert).
  int _index = 1;

  bool get _notesVisibles => widget.accesAdmin?.actif == true && widget.notes != null;

  void _accesChange() {
    if (!mounted) return;
    setState(() {
      if (!_notesVisibles && _index > 2) _index = 1;
    });
  }

  @override
  void dispose() {
    widget.accesAdmin?.removeListener(_accesChange);
    super.dispose();
  }

  void _ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  void initState() {
    super.initState();
    widget.accesAdmin?.addListener(_accesChange);
    // La cloche de fin d'exercice, à la fin de chaque tour du minuteur.
    MinuteurController.instance.cloche = () async {
      if (widget.audioService.muted) return;
      await widget.regieSon?.conduite.jouerCloche();
    };
    // Au premier lancement, « Découvrir Destiny ». Vu une fois, même passé.
    if (!widget.reglages.decouverteVue) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context)
            .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const DecouvrirScreen()))
            .then((_) => widget.reglages.changer(decouverteVue: true));
      });
    }
  }

  ContexteBibliotheque get _contexteBibliotheque => ContexteBibliotheque(
        catalogue: widget.catalogStore,
        visuels: widget.visualSettings,
        detailsLieux: widget.locationDetails,
        univers: widget.serieStore.catalogue,
      );

  void _ouvrirBibliotheque() => _ouvrir(BibliothequeScreen(contexte: _contexteBibliotheque));

  void _ouvrirMusique() => _ouvrir(Scaffold(
        appBar: AppBar(title: Text(context.textes.t('navigation.musique'))),
        body: MusicScreen(controller: widget.musicController, regieSon: widget.regieSon),
      ));

  void _ouvrirReglages() => _ouvrir(SettingsScreen(
        reglages: widget.reglages,
        visualSettings: widget.visualSettings,
        catalogStore: widget.catalogStore,
        aiSettings: widget.aiSettings,
        relationCheatsheet: widget.relationCheatsheet,
        locationDetails: widget.locationDetails,
        audioService: widget.audioService,
        musicController: widget.musicController,
        regieSon: widget.regieSon,
        accesAdmin: widget.accesAdmin,
        notes: widget.notes,
      ));

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final contexteTroupe = ContexteTroupe(
      store: widget.troupeStore,
      reglages: widget.reglages,
      catalogue: widget.catalogStore,
      audio: widget.audioService,
      musique: widget.musicController,
      visuels: widget.visualSettings,
      relations: widget.relationCheatsheet,
      detailsLieux: widget.locationDetails,
      ia: widget.assistantJeu,
      regieSon: widget.regieSon,
    );
    final pages = [
      JouerScreen(
        serie: ContexteSerie(
          store: widget.serieStore,
          reglages: widget.reglages,
          catalogue: widget.catalogStore,
          audio: widget.audioService,
          musique: widget.musicController,
          visuels: widget.visualSettings,
          ia: widget.assistantJeu,
          regieSon: widget.regieSon,
        ),
        chatController: widget.chatController,
        spectacleController: widget.spectacleController,
        audioService: widget.audioService,
        visualSettings: widget.visualSettings,
        musicController: widget.musicController,
      ),
      TroupeScreen(
        contexte: contexteTroupe,
        versJouer: () => setState(() => _index = 0),
        versExercices: () => setState(() => _index = 2),
        versBibliotheque: _ouvrirBibliotheque,
      ),
      ExercicesScreen(
        audioService: widget.audioService,
        bibliotheque: _contexteBibliotheque,
        regieSon: widget.regieSon,
        musique: widget.musicController,
        reglages: widget.reglages,
      ),
      if (_notesVisibles) NotesScreen(notes: widget.notes!),
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        centerTitle: false,
        titleSpacing: 20,
        title: Text(
          t.t('navigation.${['jouer', 'troupe', 'exercices', 'notes'][_index]}'),
          style: TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w900, color: c.titre),
        ),
        actions: [
          _PetitBouton(
              icon: Icons.menu_book_rounded, tooltip: t.t('navigation.bibliotheque'), onPressed: _ouvrirBibliotheque),
          _PetitBouton(
              icon: Icons.library_music_outlined, tooltip: t.t('navigation.musique'), onPressed: _ouvrirMusique),
          _PetitBouton(icon: Icons.settings_outlined, tooltip: t.t('navigation.reglages'), onPressed: _ouvrirReglages),
          _BoutonSon(audioService: widget.audioService, musicController: widget.musicController),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: IndexedStack(index: _index, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.filet))),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            NavigationDestination(
                icon: const Icon(Icons.auto_stories_outlined),
                selectedIcon: const Icon(Icons.auto_stories),
                label: t.t('navigation.jouer')),
            NavigationDestination(
                icon: const Icon(Icons.theater_comedy_outlined),
                selectedIcon: const Icon(Icons.theater_comedy),
                label: t.t('navigation.troupe')),
            NavigationDestination(
                icon: const Icon(Icons.self_improvement_outlined),
                selectedIcon: const Icon(Icons.self_improvement),
                label: t.t('navigation.exercices')),
            if (_notesVisibles)
              NavigationDestination(
                  key: const ValueKey('onglet_notes'),
                  icon: const Icon(Icons.book_outlined),
                  selectedIcon: const Icon(Icons.book),
                  label: t.t('navigation.notes')),
          ],
        ),
      ),
    );
  }
}

class _PetitBouton extends StatelessWidget {
  const _PetitBouton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      IconButton(icon: Icon(icon, size: 24), tooltip: tooltip, onPressed: onPressed);
}

/// Coupe ou remet le son (effets et musique).
class _BoutonSon extends StatefulWidget {
  const _BoutonSon({required this.audioService, required this.musicController});

  final AudioService audioService;
  final MusicController musicController;

  @override
  State<_BoutonSon> createState() => _BoutonSonState();
}

class _BoutonSonState extends State<_BoutonSon> {
  @override
  void initState() {
    super.initState();
    widget.musicController.addListener(_changement);
  }

  @override
  void dispose() {
    widget.musicController.removeListener(_changement);
    super.dispose();
  }

  void _changement() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final actif = !widget.audioService.muted || widget.musicController.playing;
    return _PetitBouton(
      icon: actif ? Icons.volume_up_rounded : Icons.volume_off_rounded,
      tooltip: context.textes.t('navigation.son'),
      onPressed: () => setState(() {
        if (actif) {
          widget.audioService.setMuted(true);
          widget.musicController.stop();
        } else {
          widget.audioService.setMuted(false);
        }
      }),
    );
  }
}
