import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../application/minuteur/minuteur_controller.dart';
import '../../application/roles/banques_store.dart';
import '../../domain/grammaire/modeles.dart';
import '../../domain/repositories/catalog_store.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'fiche_exercice_screen.dart';

/// Le titre d'une étape de séance : son exercice, ou son titre à elle.
String titreEtape(Grammaire g, EtapeSeance e) =>
    e.estExercice ? g.exercice(e.exerciceId)?.titre ?? e.exerciceId : e.titre;

/// L'exercice qui porte une étape libre (« Échauffement libre », « Pause ») :
/// un titre, un minuteur, et rien d'autre.
ExerciceGrammaire exerciceDeLEtape(EtapeSeance e, String duree) => ExerciceGrammaire(
      id: 'etape_libre',
      titre: e.titre,
      source: '',
      duree: duree,
      joueurs: '',
      notion: '',
      but: '',
      consignes: const [],
      exemples: const [],
      debrief: '',
      variante: '',
      themeId: '',
      minuteur: ReglageMinuteur(dureeS: e.minutes * 60),
    );

/// La page d'une étape de séance : la fiche de son exercice, la fiche d'une
/// étape libre, ou le choix du coach.
Widget pageEtape(
  BuildContext context,
  EtapeEnCours etape, {
  ContexteBibliotheque? bibliotheque,
  CatalogStore? catalogue,
  MinuteurController? minuteur,
  BanquesStore? banques,
}) {
  final g = context.grammaire;
  final e = etape.etape;
  if (e.estChoix) {
    return ChoixEtapeScreen(
        etape: etape, bibliotheque: bibliotheque, catalogue: catalogue, minuteur: minuteur, banques: banques);
  }
  final ex = e.estExercice ? g.exercice(e.exerciceId) : null;
  return FicheExerciceScreen(
    exercice: ex ?? exerciceDeLEtape(e, context.textes.t('seances.minutes', {'n': '${e.minutes}'})),
    theme: ex == null ? null : g.themeExercice(ex.themeId),
    bibliotheque: bibliotheque,
    catalogue: catalogue,
    etape: etape,
    minuteur: minuteur,
    banques: banques,
  );
}

/// L'étape « au choix du coach » : il touche la suite qu'il veut, et la
/// séance continue avec elle.
class ChoixEtapeScreen extends StatelessWidget {
  const ChoixEtapeScreen({
    super.key,
    required this.etape,
    this.bibliotheque,
    this.catalogue,
    this.minuteur,
    this.banques,
  });

  final EtapeEnCours etape;
  final ContexteBibliotheque? bibliotheque;
  final CatalogStore? catalogue;
  final MinuteurController? minuteur;
  final BanquesStore? banques;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final e = etape.etape;
    String k(String x, [Map<String, String> v = const {}]) => t.t('seances.$x', v);
    void choisir(ChoixEtape choix) {
      final suite = etape.avecChoix(choix);
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (ctx) => pageEtape(ctx, suite,
            bibliotheque: bibliotheque, catalogue: catalogue, minuteur: minuteur, banques: banques),
      ));
    }

    return PageDestiny(
      titre: etape.seance.titre,
      enfants: [
        Text(k('etape', {'n': '${etape.index + 1}', 'total': '${etape.seance.etapes.length}'}),
            style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, fontWeight: FontWeight.w700, color: c.titre)),
        const SizedBox(height: 8),
        BandeauAffiche(titre: e.titre, sousTitre: k('minutes', {'n': '${e.minutes}'})),
        const SizedBox(height: 12),
        if (e.note.isNotEmpty) NoteCoach(e.note),
        Paragraphe(k('choix_aide')),
        for (final (i, x) in e.choix.indexed)
          ElementListe(
            key: ValueKey('choix_$i'),
            titre: x.titre,
            sousTitre: [
              if (x.resume.isNotEmpty) x.resume,
              k('minutes', {'n': '${x.etapes.fold(0, (s, y) => s + y.minutes)}'}),
            ].join(' · '),
            devant: const Icon(Icons.alt_route_rounded),
            onTap: () => choisir(x),
          ),
      ],
    );
  }
}

/// Ce que le coach doit dire ou faire à cette étape.
class NoteCoach extends StatelessWidget {
  const NoteCoach(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CadreLisere(
        key: const ValueKey('note_coach'),
        couleur: c.or,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.textes.t('seances.note_coach').toUpperCase(),
              style: TextStyle(
                  fontFamily: kPoliceTexte, fontSize: 12.5, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: c.titre)),
          const SizedBox(height: 6),
          Text(texte, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 16, height: 1.35, color: c.texte)),
        ]),
      ),
    );
  }
}

/// Les règles de jeu d'une répétition : leurs titres, et le détail à
/// déplier.
class CarteReglesDeJeu extends StatefulWidget {
  const CarteReglesDeJeu({super.key, required this.regles, this.ouverte = false});

  final ReglesDeJeu regles;

  /// Le détail est déplié dès le départ.
  final bool ouverte;

  @override
  State<CarteReglesDeJeu> createState() => _CarteReglesDeJeuState();
}

class _CarteReglesDeJeuState extends State<CarteReglesDeJeu> {
  late bool _ouverte = widget.ouverte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final r = widget.regles;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: CadreLisere(
        key: ValueKey('regles_${r.id}'),
        couleur: c.or,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.gavel_rounded, size: 18, color: c.titre),
            const SizedBox(width: 8),
            Expanded(
              child: Text(r.titre.toUpperCase(),
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 12.5,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w800,
                      color: c.titre)),
            ),
          ]),
          const SizedBox(height: 8),
          for (final (i, x) in r.regles.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i + 1}. ${x.titre}',
                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 16, height: 1.3, fontWeight: FontWeight.w800, color: c.texte)),
                if (_ouverte && x.texte.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2, left: 18),
                    child: Text(x.texte,
                        style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, height: 1.35, color: c.texte)),
                  ),
              ]),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: ValueKey('regles_detail_${r.id}'),
              onPressed: () => setState(() => _ouverte = !_ouverte),
              icon: Icon(_ouverte ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(t.t(_ouverte ? 'seances.regles_masquer' : 'seances.regles_detail')),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Les priorités notées au débrief, par séance, gardées sur l'appareil.
class PrioritesSeances {
  PrioritesSeances._();

  static const String cle = 'seances_priorites_v1';

  static Future<Map<String, String>> _toutes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final brut = prefs.getString(cle);
      if (brut == null) return {};
      return {for (final e in (jsonDecode(brut) as Map).entries) '${e.key}': '${e.value}'};
    } catch (_) {
      return {};
    }
  }

  static Future<String> lire(String seanceId) async => (await _toutes())[seanceId] ?? '';

  static Future<void> ecrire(String seanceId, String texte) async {
    try {
      final l = await _toutes();
      if (texte.trim().isEmpty) {
        l.remove(seanceId);
      } else {
        l[seanceId] = texte.trim();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cle, jsonEncode(l));
    } catch (_) {}
  }
}

/// Le champ « une seule priorité pour le prochain spectacle », au débrief.
class ChampPriorite extends StatefulWidget {
  const ChampPriorite({super.key, required this.seanceId});

  final String seanceId;

  @override
  State<ChampPriorite> createState() => _ChampPrioriteState();
}

class _ChampPrioriteState extends State<ChampPriorite> {
  final TextEditingController _champ = TextEditingController();

  @override
  void initState() {
    super.initState();
    PrioritesSeances.lire(widget.seanceId).then((v) {
      if (mounted && _champ.text.isEmpty) _champ.text = v;
    });
  }

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    return TextField(
      key: const ValueKey('seance_priorite'),
      controller: _champ,
      minLines: 1,
      maxLines: 3,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: t.t('seances.priorite'), helperText: t.t('seances.priorite_aide')),
      onChanged: (v) => PrioritesSeances.ecrire(widget.seanceId, v),
    );
  }
}
