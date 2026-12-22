import 'package:flutter/material.dart';

import '../../application/exercices/exercices_perso_store.dart';
import '../../application/exercices/favoris_exercices_store.dart';
import '../../application/exercices/seance_exercice_destiny.dart';
import '../../application/notes/notes_controller.dart';
import '../../application/services/audio_service.dart';
import '../../domain/entities/exercice.dart';
import '../../domain/notes/exercices_de_seance.dart';
import '../../domain/notes/notes.dart';
import '../../infrastructure/datasources/exercices_source.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../exercices/destiny/exercices_destiny_section.dart';
import '../exercices/repertoire_exercices.dart';
import '../theme/destiny_theme.dart';
import 'notes_edition.dart';
import 'programmer_seance.dart';

/// Un favori à cocher pour la répétition : son titre, sa durée, son icône.
typedef FavoriSeance = ({String id, String titre, String duree, IconData icone, Color couleur});

/// Le catalogue d'exercices vu d'une séance : tous les exercices, rangés, les
/// favoris dans l'ordre qu'on leur a donné, et le carnet d'où ils viennent.
typedef CatalogueSeance = ({RepertoireExercices repertoire, List<String> favoris, CarnetExercices carnet});

/// L'exercice du catalogue que cite une ligne de séance (« Duo · 2 min »),
/// par son nom ou son id, sans tenir compte des accents ni des majuscules.
EntreeExercice? exerciceDeLigne(CatalogueSeance c, String ligne) {
  final brut = ligne.trim();
  if (c.repertoire.entree(brut) case final e?) return e;
  final titre = normaliserRecherche(titreDeLigne(brut));
  if (titre.isEmpty) return null;
  for (final e in c.repertoire.toutes) {
    if (normaliserRecherche(e.titre) == titre) return e;
  }
  // Le nom du carnet, quand l'appli en montre un autre (exercices en musique).
  for (final x in c.carnet.exercices) {
    if (normaliserRecherche(x.nom) == titre) return c.repertoire.entree(x.id);
  }
  // Un exercice fondu dans un autre (« À la manière de » → le Duo).
  return c.repertoire.repris(titreDeLigne(brut));
}

/// Tous les exercices, rangés, et les favoris dans l'ordre qu'on leur a donné.
Future<CatalogueSeance?> repertoirePourSeance(BuildContext context) async {
  var destiny = ContexteExercicesDestiny.courant;
  // Toujours relu : un exercice créé depuis la séance y est aussitôt.
  final carnet = await chargerCarnetExercices(ajouts: ExercicesPersoStore.instance.ajouts);
  final favoris = FavorisExercicesStore.instance;
  await favoris.charger(depart: carnet.rangement.favorisDeDepart);
  if (!context.mounted) return null;
  // Les notes s'ouvrent parfois avant que l'onglet Exercices ait lu son
  // carnet : le contexte prend quand même le vrai son.
  destiny ??= ContexteExercicesDestiny.fabrique?.call(carnet);
  destiny ??= ContexteExercicesDestiny(
    audio: AudioService()..setMuted(true),
    reglages: ReglagesExercicesDestinyStore()..charger(),
    carnet: carnet,
  );
  return (
    repertoire: RepertoireExercices.construire(context, carnet: carnet, destiny: destiny),
    favoris: favoris.ids,
    carnet: carnet,
  );
}

/// Un exercice tel qu'on le choisit pour une séance.
FavoriSeance versChoix(EntreeExercice e) => (
      id: e.id,
      titre: e.titre,
      duree: e.duree,
      icone: iconeCompetence(e.travaille.isEmpty ? '' : e.travaille.first.id),
      couleur: couleurCompetence(e.travaille.isEmpty ? '' : e.travaille.first.id),
    );

/// Les favoris de l'onglet Exercices, dans l'ordre qu'on leur a donné.
Future<List<FavoriSeance>> favorisPourSeance(BuildContext context) async {
  final r = await repertoirePourSeance(context);
  if (r == null) return const [];
  return [
    for (final id in r.favoris)
      if (r.repertoire.entree(id) case final e?) versChoix(e),
  ];
}

/// Ouvre la feuille « mes favoris dans la répétition ».
///
/// Sans [seance] : la prochaine répétition (à défaut, la prochaine séance).
Future<void> ouvrirFavorisSeance(BuildContext context, NotesController notes, {ProchaineSeance? seance}) async {
  final favoris = await favorisPourSeance(context);
  if (!context.mounted) return;
  final cible = seance ??
      notes.agenda.prochaine(notes.aujourdhui, type: TypeNote.repetition) ??
      notes.seance;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => FeuilleFavorisSeance(notes: notes, favoris: favoris, seance: cible),
  );
}

/// Les favoris, à cocher : ceux qui sont cochés sont dans les exercices de la
/// prochaine séance. On coche, on décoche, on enregistre.
class FeuilleFavorisSeance extends StatefulWidget {
  const FeuilleFavorisSeance({required this.notes, required this.favoris, this.seance, super.key});

  final NotesController notes;
  final List<FavoriSeance> favoris;

  /// La séance où vont les favoris.
  final ProchaineSeance? seance;

  @override
  State<FeuilleFavorisSeance> createState() => _FeuilleFavorisSeanceState();
}

class _FeuilleFavorisSeanceState extends State<FeuilleFavorisSeance> {
  late final ProchaineSeance? _seance = widget.seance;

  /// Ceux qui y étaient déjà à l'ouverture.
  late final Set<String> _dejaLa = {
    for (final f in widget.favoris)
      if (_seance?.deroule.any((l) => estLigneDe(l, f.titre)) ?? false) f.id,
  };
  late final Set<String> _coches = {..._dejaLa};
  bool _envoi = false;

  Future<void> _enregistrer() async {
    final s = _seance;
    if (s == null || _envoi) return;
    setState(() => _envoi = true);
    final lignes = derouleAvecExercices(
      s.deroule,
      ajoutes: [
        for (final f in widget.favoris)
          if (_coches.contains(f.id) && !_dejaLa.contains(f.id)) (titre: f.titre, duree: f.duree),
      ],
      retires: [
        for (final f in widget.favoris)
          if (_dejaLa.contains(f.id) && !_coches.contains(f.id)) f.titre,
      ],
    );
    final notes = widget.notes;
    final ok = await enregistrerNote(
        context, notes, () => notes.enregistrerSeance(s.avecDeroule(lignes, jour: notes.aujourdhui)));
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('notes.$x', v);
    final s = _seance;
    final change = _coches.length != _dejaLa.length || !_coches.containsAll(_dejaLa);
    final texte = TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, height: 1.4, color: d.texteSecondaire);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(k('favoris_titre'),
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w700, color: d.titre)),
            const SizedBox(height: 4),
            if (s == null) ...[
              Text(k('aucune_seance'), style: texte),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('favoris_creer_seance'),
                onPressed: () {
                  final notes = widget.notes;
                  final navigateur = Navigator.of(context)..pop();
                  navigateur.push(MaterialPageRoute<void>(
                      builder: (_) => ProgrammerSeanceScreen(
                          notes: notes,
                          seance: notes.agenda.nouvelle(TypeNote.repetition, notes.aujourdhui),
                          nouvelle: true)));
                },
                icon: const Icon(Icons.add_rounded),
                label: Text(k('creer_seance')),
              ),
            ] else if (widget.favoris.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(k('favoris_vide'), key: const ValueKey('favoris_seance_vide'), style: texte),
              )
            else ...[
              Text(k('favoris_aide', {'date': jourEtDate(s.date)}), style: texte),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final f in widget.favoris)
                    CheckboxListTile(
                      key: ValueKey('favori_seance_${f.id}'),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.trailing,
                      value: _coches.contains(f.id),
                      onChanged: _envoi
                          ? null
                          : (v) => setState(() => v == true ? _coches.add(f.id) : _coches.remove(f.id)),
                      secondary: PastilleIcone(f.icone, couleur: f.couleur, taille: 38),
                      title: Text(f.titre,
                          style: TextStyle(
                              fontFamily: kPoliceTexte, fontSize: 16, fontWeight: FontWeight.w700, color: d.texte)),
                      subtitle: f.duree.isEmpty
                          ? null
                          : Text(f.duree,
                              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: d.texteSecondaire)),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('favoris_seance_enregistrer'),
                onPressed: change && !_envoi ? _enregistrer : null,
                icon: const Icon(Icons.lock_rounded, size: 18),
                label: Text(k('favoris_valider')),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
