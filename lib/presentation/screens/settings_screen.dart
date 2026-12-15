import 'package:flutter/material.dart';

import '../../application/notes/acces_admin.dart';
import '../../application/notes/notes_controller.dart';
import '../../application/son/regie_son.dart';
import '../../application/services/audio_service.dart';
import '../../application/state/ai_settings.dart';
import '../../application/state/location_details.dart';
import '../../application/state/music_controller.dart';
import '../../application/state/reglages_destiny.dart';
import '../../application/state/relation_cheatsheet.dart';
import '../../application/state/visual_settings.dart';
import '../../application/version.dart';
import '../../domain/repositories/catalog_store.dart';
import '../accueil/decouvrir_screen.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../notes/acces_admin_section.dart';
import '../theme/destiny_theme.dart';
import '../reglages/editeur_catalogue_screen.dart';
import '../roles/panneau_roles.dart' show RolesScreen;
import '../banques/banques_screen.dart' show BanquesScreen;
import '../reglages/editeur_dilemmes_screen.dart';
import '../reglages/grammaire_admin_screen.dart';
import '../reglages/reglages_destiny_screen.dart';
import '../reglages/synchro_screen.dart';
import 'about_screen.dart';
import 'ai_config_screen.dart';
import 'appearance_screen.dart';
import 'contact_screen.dart';
import 'credits_screen.dart';
import 'location_details_screen.dart';
import 'relation_cheatsheet_screen.dart';

/// Les réglages : Destiny, l'IA, l'apparence, les données, l'aide. Chaque
/// écran suit le thème choisi (clair ou sombre).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.reglages,
    required this.visualSettings,
    required this.catalogStore,
    required this.aiSettings,
    required this.relationCheatsheet,
    required this.locationDetails,
    required this.audioService,
    required this.musicController,
    this.regieSon,
    this.accesAdmin,
    this.notes,
    super.key,
  });

  /// L'accès administrateur (Destiny Note), tout en bas.
  final AccesAdmin? accesAdmin;
  final NotesController? notes;

  final ReglagesDestiny reglages;

  /// La régie son du spectacle (facultative : absente dans les tests).
  final RegieSon? regieSon;
  final VisualSettings visualSettings;
  final CatalogStore catalogStore;
  final AiSettings aiSettings;
  final RelationCheatsheet relationCheatsheet;
  final LocationDetailsStore locationDetails;
  final AudioService audioService;
  final MusicController musicController;

  void _ouvrir(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    String k(String x, [Map<String, String> v = const {}]) => t.t('reglages.$x', v);
    final c = context.destiny;
    Widget entree(IconData icone, Color couleur, String titre, String aide, VoidCallback onTap) => ElementListe(
          titre: titre,
          sousTitre: aide,
          devant: PastilleIcone(icone, couleur: couleur),
          onTap: onTap,
        );

    return ListenableBuilder(
      listenable: Listenable.merge([visualSettings, aiSettings, reglages]),
      builder: (context, _) => PageDestiny(
        titre: k('titre'),
        enfants: [
          // Le thème, sous la main : sombre, clair, ou comme le téléphone.
          SegmentedButton<ThemeDestiny>(
            key: const ValueKey('choix_theme'),
            showSelectedIcon: false,
            segments: [
              for (final (th, icone) in const [
                (ThemeDestiny.sombre, Icons.dark_mode_rounded),
                (ThemeDestiny.clair, Icons.light_mode_rounded),
                (ThemeDestiny.auto, Icons.brightness_auto_rounded),
              ])
                ButtonSegment(
                  value: th,
                  icon: Icon(icone),
                  label: Text(k('themes_courts.${th.name}'), maxLines: 1, softWrap: false),
                  tooltip: k('themes.${th.name}'),
                ),
            ],
            selected: {reglages.theme},
            onSelectionChanged: (x) => reglages.changer(theme: x.first),
          ),
          const SizedBox(height: 14),
          entree(Icons.flash_on_rounded, c.bleuDestiny, k('destiny'), k('destiny_aide'), () => _ouvrir(
                context,
                ReglagesDestinyScreen(
                    reglages: reglages, audio: audioService, musique: musicController, regieSon: regieSon),
              )),
          entree(
            Icons.smart_toy_outlined,
            DestinyCouleurs.ia,
            k('ia'),
            aiSettings.configured ? '${aiSettings.provider.label} · ${aiSettings.model}' : k('ia_aide_off'),
            () => _ouvrir(context, AiConfigScreen(settings: aiSettings)),
          ),
          entree(Icons.palette_outlined, DestinyCouleurs.rose, k('apparence'), k('apparence_aide'),
              () => _ouvrir(context, AppearanceScreen(visualSettings: visualSettings, reglages: reglages))),
          SectionDestiny(titre: k('donnees'), enfants: [
            KeyedSubtree(
              key: const ValueKey('entree_roles'),
              child: entree(Icons.badge_outlined, DestinyCouleurs.rose, t.t('troupe.entrees.roles'),
                  t.t('troupe.entrees.roles_aide'), () => _ouvrir(context, RolesScreen(catalogue: catalogStore))),
            ),
            KeyedSubtree(
              key: const ValueKey('entree_banques'),
              child: entree(Icons.inventory_2_outlined, DestinyCouleurs.lavande, t.t('troupe.entrees.banques'),
                  t.t('troupe.entrees.banques_aide'), () => _ouvrir(context, BanquesScreen(catalogue: catalogStore))),
            ),
            entree(Icons.tune_rounded, DestinyCouleurs.corail, k('catalogue'), k('catalogue_aide'),
                () => _ouvrir(context, EditeurCatalogueScreen(catalogue: catalogStore))),
            entree(Icons.place_outlined, DestinyCouleurs.turquoise, k('details_lieux'), k('details_lieux_aide'),
                () => _ouvrir(context, LocationDetailsListScreen(store: locationDetails))),
            entree(Icons.diversity_3_outlined, DestinyCouleurs.ciel, k('relations'), k('relations_aide'),
                () => _ouvrir(context, RelationCheatsheetScreen(cheatsheet: relationCheatsheet))),
            entree(Icons.balance_outlined, DestinyCouleurs.ambre, k('dilemmes'), k('dilemmes_aide'),
                () => _ouvrir(context, EditeurDilemmesScreen(catalogue: catalogStore))),
            entree(Icons.sync_rounded, DestinyCouleurs.cyan, k('synchro'), k('synchro_aide'),
                () => _ouvrir(context, SynchroScreen(catalogue: catalogStore))),
          ]),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: decorCarte(c),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              secondary: PastilleIcone(Icons.admin_panel_settings_outlined, couleur: c.texteSecondaire),
              title: Text(k('admin')),
              subtitle: Text(k('admin_aide')),
              value: visualSettings.adminMode,
              onChanged: visualSettings.setAdminMode,
            ),
          ),
          const SizedBox(height: 12),
          if (visualSettings.adminMode)
            entree(Icons.data_object_rounded, c.texteSecondaire, k('grammaire'), k('grammaire_aide'),
                () => _ouvrir(
                    context,
                    GrammaireAdminScreen(
                      reglages: reglages,
                      contexteBibliotheque: ContexteBibliotheque(
                          catalogue: catalogStore, visuels: visualSettings, detailsLieux: locationDetails),
                    ))),
          SectionDestiny(titre: k('aide'), enfants: [
            entree(Icons.explore_outlined, c.or, k('decouvrir'), k('decouvrir_aide'),
                () => _ouvrir(context, const DecouvrirScreen())),
            entree(Icons.alternate_email, c.or, k('contact'), k('contact_aide'),
                () => _ouvrir(context, const ContactScreen())),
            entree(Icons.favorite_border, c.or, k('credits'), k('credits_aide'),
                () => _ouvrir(context, const CreditsScreen())),
            entree(Icons.info_outline, c.or, k('a_propos'), k('a_propos_aide'),
                () => _ouvrir(context, const AboutScreen())),
          ]),
          const SizedBox(height: 8),
          Center(child: Text(k('version', {'version': kVersionAppli}), style: Theme.of(context).textTheme.bodySmall)),
          if (accesAdmin != null) AccesAdminSection(acces: accesAdmin!, notes: notes),
        ],
      ),
    );
  }
}
