import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/exercices/seance_exercice_destiny.dart';
import '../../application/son/regie_son.dart';
import '../../application/services/assistant_jeu.dart';
import '../../application/services/audio_service.dart';
import '../../application/state/location_details.dart';
import '../../application/state/music_controller.dart';
import '../../application/state/reglages_destiny.dart';
import '../../application/state/relation_cheatsheet.dart';
import '../../application/state/troupe_store.dart';
import '../../application/state/visual_settings.dart';
import '../../domain/exercices/exercices_destiny.dart';
import '../../domain/grammaire/chronos.dart';
import '../../domain/grammaire/textes.dart';
import '../../domain/repositories/catalog_store.dart';
import '../../domain/troupe/session.dart';
import '../../infrastructure/datasources/exercices_source.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../exercices/destiny/exercices_destiny_section.dart';
import '../theme/destiny_theme.dart';
import 'debrief_screen.dart';
import 'echauffement_screen.dart';
import 'historique_screen.dart';
import 'preparer_screen.dart';

/// Ce dont le mode Troupe a besoin de l'appli. Tout fonctionne sans réseau.
/// Le tirage de l'accueil (la maxime ou la réplique du jour), fait une
/// fois par lancement de l'appli.
final int _tirageAccueil = Random().nextInt(1 << 30);

/// Une maxime d'un grand auteur : la phrase, qui l'a écrite, et où.
typedef Maxime = ({String texte, String auteur, String oeuvre});

extension SignatureMaxime on Maxime {
  /// « — Molière, La Critique de l'École des femmes ».
  String get signature => oeuvre.isEmpty ? '— $auteur' : '— $auteur, $oeuvre';
}

/// Les maximes de l'accueil (`troupe.maximes` : « phrase|auteur|œuvre »).
List<Maxime> maximesDuJour(TextesDestiny t) => [
      for (final ligne in t.liste('troupe.maximes'))
        if (ligne.split('|') case [final texte, final auteur, ...final reste])
          (texte: texte.trim(), auteur: auteur.trim(), oeuvre: reste.isEmpty ? '' : reste.first.trim()),
    ];

class ContexteTroupe implements SourcesSon {
  const ContexteTroupe({
    required this.store,
    required this.reglages,
    required this.catalogue,
    required this.audio,
    required this.musique,
    required this.visuels,
    this.relations,
    this.detailsLieux,
    this.ia,
    this.regieSon,
  });

  final TroupeStore store;
  @override
  final ReglagesDestiny reglages;
  final CatalogStore catalogue;
  @override
  final AudioService audio;
  @override
  final MusicController musique;
  final VisualSettings visuels;
  final RelationCheatsheet? relations;
  final LocationDetailsStore? detailsLieux;

  /// L'IA au service du jeu (facultative).
  final AssistantJeu? ia;

  /// La régie son du spectacle : pack audio, réglages et conduite automatique
  /// (facultative : sans elle, la régie garde son comportement d'avant).
  @override
  final RegieSon? regieSon;
}

/// Ouvre l'écran de l'étape où en est la session.
Future<void> ouvrirEtape(BuildContext context, ContexteTroupe ctx, SessionTroupe s,
    {bool remplacer = false}) {
  // Le théâtre se joue toujours en mode adulte : le mode enfant est celui du
  // jeu de rôle. Une ancienne session marquée kids repasse en adulte.
  if (s.kids) {
    s.kids = false;
    ctx.store.enregistrer(s);
  }
  final Widget page = switch (s.etape) {
    EtapeSession.preparation => PreparerScreen(contexte: ctx, session: s),
    // Le jeu porte le spectacle ; la régie s'y ouvre en pop-up (2.2.0). Une
    // ancienne session à la mise en place reprend au jeu.
    EtapeSession.echauffement || EtapeSession.miseEnPlace || EtapeSession.regie =>
      EchauffementScreen(contexte: ctx, session: s),
    EtapeSession.debrief => DebriefScreen(contexte: ctx, session: s),
    EtapeSession.terminee => FicheSession(contexte: ctx, session: s),
  };
  final route = MaterialPageRoute<void>(builder: (_) => page);
  final nav = Navigator.of(context);
  return remplacer ? nav.pushReplacement(route) : nav.push(route);
}

/// Le chrono du spectacle : sa durée et ses trois Destiny.
void appliquerChrono(SessionTroupe s, ChronoSpectacle chrono) {
  s
    ..dureeMinutes = chrono.dureeMinutes
    ..destinyMinutes = [...chrono.destinyMinutes];
}

/// Tire le groupe s'il n'est pas encore choisi, comme le lieu et le danger :
/// on peut le changer, mais rien ne bloque.
void tirerGroupeSiVide(SessionTroupe s, TextesDestiny t, {Random? hasard}) {
  if (s.groupe.trim().isNotEmpty) return;
  final groupes = t.liste('mise_en_place.groupes');
  if (groupes.isEmpty) return;
  s.groupe = groupes[(hasard ?? Random()).nextInt(groupes.length)];
}

/// Va directement à une étape du spectacle (le fil des étapes), la régie
/// comprise. Ce qui n'a pas encore été fait est rempli d'office : le chrono
/// des réglages en quittant la préparation.
Future<void> allerAEtape(BuildContext context, ContexteTroupe ctx, SessionTroupe s, EtapeSession etape) async {
  if (etape == s.etape) return;
  if (s.etape == EtapeSession.preparation) appliquerChrono(s, ctx.reglages.chronoPourJoueurs(s.personnages.length));
  s.etape = etape;
  await ctx.store.enregistrer(s);
  if (context.mounted) ouvrirEtape(context, ctx, s, remplacer: true);
}

/// L'onglet Troupe : l'accueil, la règle ou la réplique du jour, et le
/// spectacle en cours.
class TroupeScreen extends StatelessWidget {
  const TroupeScreen({
    super.key,
    required this.contexte,
    required this.versExercices,
    this.tirage,
  });

  final ContexteTroupe contexte;
  final VoidCallback versExercices;

  /// Le tirage de l'accueil (pair : la maxime ; impair : la réplique).
  /// Au hasard à chaque ouverture de l'appli s'il n'est pas donné.
  final int? tirage;

  @override
  Widget build(BuildContext context) {
    final g = context.grammaire;
    final t = context.textes;
    final c = context.destiny;
    // Tirées au hasard à chaque ouverture de l'appli (et pas à chaque
    // reconstruction de l'écran) : une autre réplique à chaque chargement.
    final jour = tirage ?? _tirageAccueil;
    final maximes = maximesDuJour(t);
    final maxime = maximes.isEmpty ? null : maximes[(jour ~/ 2) % maximes.length];
    final animal = g.animaux[(jour ~/ 2) % g.animaux.length];
    final couleurAnimal = c.famille(g.archetype(animal.archetypeId)!.famille);

    return ListenableBuilder(
      listenable: contexte.store,
      builder: (context, _) {
        final enCours = contexte.store.enCours;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  BandeauAffiche(titre: g.nom.toUpperCase(), surtitre: t.t('troupe.titre'), sousTitre: g.promesse),
                  const SizedBox(height: 14),
                  // La maxime ou la réplique du jour, au hasard.
                  if (jour.isEven && maxime != null)
                    // Une phrase d'un grand auteur, dans l'esprit de l'impro.
                    CadreLisere(
                      key: const ValueKey('maxime_du_jour'),
                      couleur: c.or,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _Surtitre(t.t('troupe.maxime_du_jour')),
                        const SizedBox(height: 8),
                        Text('« ${maxime.texte} »',
                            key: const ValueKey('maxime_texte'),
                            style: TextStyle(
                                fontFamily: kPoliceTexte,
                                fontWeight: FontWeight.w700,
                                fontStyle: FontStyle.italic,
                                fontSize: 17,
                                height: 1.35,
                                color: c.titre)),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(maxime.signature,
                              key: const ValueKey('maxime_auteur'),
                              textAlign: TextAlign.right,
                              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire)),
                        ),
                      ]),
                    )
                  else
                    CadreLisere(
                      couleur: couleurAnimal,
                      child: Row(children: [
                        MedaillonAnimal(animal, taille: 56, source: contexte.visuels.source),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _Surtitre(t.t('troupe.replique_du_jour')),
                            const SizedBox(height: 8),
                            EncartReplique(animal.replique, couleur: couleurAnimal),
                          ]),
                        ),
                      ]),
                    ),
                  const SizedBox(height: 20),
                  if (enCours != null) ...[
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow_rounded),
                      onPressed: () => ouvrirEtape(context, contexte, enCours),
                      // La partie en cours, quelle que soit l'étape : spectacle ou répétition.
                      label: Text(t.t('troupe.reprendre_type.${enCours.type.name}')),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add_rounded),
                      onPressed: () => _nouveau(context),
                      label: Text(t.t('troupe.preparer')),
                    ),
                  ] else
                    FilledButton.icon(
                      icon: const Icon(Icons.theater_comedy_outlined),
                      onPressed: () => _nouveau(context),
                      label: Text(t.t('troupe.preparer')),
                    ),
                  const SizedBox(height: 16),
                  // Trois grosses icônes, sans texte : le Duo, les exercices,
                  // l'historique des spectacles.
                  Row(children: [
                    _Tuile(
                      key: const ValueKey('accueil_duo'),
                      icone: Icons.people_alt_rounded,
                      couleur: DestinyCouleurs.rose,
                      libelle: t.t('exercices.destiny.duo'),
                      onTap: () => _ouvrirDuo(context),
                    ),
                    const SizedBox(width: 12),
                    _Tuile(
                      key: const ValueKey('accueil_exercices'),
                      icone: Icons.self_improvement_rounded,
                      couleur: DestinyCouleurs.turquoise,
                      libelle: t.t('troupe.entrees.exercice'),
                      onTap: versExercices,
                    ),
                    const SizedBox(width: 12),
                    _Tuile(
                      key: const ValueKey('accueil_historique'),
                      icone: Icons.history_rounded,
                      couleur: DestinyCouleurs.ciel,
                      libelle: t.t('troupe.entrees.historique'),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => HistoriqueScreen(contexte: contexte))),
                    ),
                  ]),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Le Duo, comme depuis les favoris : réglé pour lancer tout de suite.
  Future<void> _ouvrirDuo(BuildContext context) async {
    final ctx = ContexteExercicesDestiny.courant ??
        ContexteExercicesDestiny(
          audio: contexte.audio,
          reglages: ReglagesExercicesDestinyStore()..charger(),
          carnet: await chargerCarnetExercices(),
          regieSon: contexte.regieSon,
          musique: contexte.musique,
          catalogue: contexte.catalogue,
        );
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PreparationExerciceDestinyScreen(contexte: ctx, exercice: ExerciceDestiny.duo)));
  }

  Future<void> _nouveau(BuildContext context) async {
    final s = await contexte.store.nouvelle();
    if (context.mounted) await ouvrirEtape(context, contexte, s);
  }
}

/// Une grosse icône de l'accueil, sans texte (son nom est lu par le lecteur
/// d'écran et s'affiche au survol).
class _Tuile extends StatelessWidget {
  const _Tuile({super.key, required this.icone, required this.couleur, required this.libelle, required this.onTap});

  final IconData icone;
  final Color couleur;
  final String libelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Expanded(
      child: Tooltip(
        message: libelle,
        child: Semantics(
          button: true,
          label: libelle,
          excludeSemantics: true,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Ink(
                height: 96,
                decoration: decorCarte(c),
                child: Center(child: Icon(icone, size: 48, color: couleur)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le surtitre d'un encart (« La règle du jour », « La réplique du jour »).
class _Surtitre extends StatelessWidget {
  const _Surtitre(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) => Text(
        texte.toUpperCase(),
        style: TextStyle(
          fontFamily: kPoliceTexte,
          fontSize: 12.5,
          letterSpacing: 1.1,
          fontWeight: FontWeight.w700,
          color: context.destiny.texteSecondaire,
        ),
      );
}
