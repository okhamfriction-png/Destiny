import 'package:flutter/material.dart';

import '../../application/exercices/seances_store.dart';
import '../../domain/exercices/rangement.dart';
import '../../domain/grammaire/modeles.dart';
import '../bibliotheque/bibliotheque_screen.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'etapes_seance.dart';
import 'explication_exercice.dart';
import 'fiche_exercice_screen.dart';

/// La page d'un exercice du menu, par identifiant (pour le Long form d'une
/// étape « au choix »).
typedef PageExercice = WidgetBuilder? Function(String id);

/// Ouvre la première fiche d'une séance (puis chaque fiche propose la
/// suivante, avec son minuteur prérempli).
void lancerSeance(BuildContext context, SeanceExercices s,
    {ContexteBibliotheque? bibliotheque, int depuis = 0, PageExercice? pageExercice}) {
  if (depuis >= s.etapes.length) return;
  final etape = EtapeEnCours(seance: s, index: depuis, pageExercice: pageExercice);
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (ctx) => pageEtape(ctx, etape, bibliotheque: bibliotheque),
  ));
}

/// Les séances : celles livrées avec l'appli et celles qu'on compose soi-même.
class SeancesScreen extends StatefulWidget {
  const SeancesScreen({
    super.key,
    this.bibliotheque,
    this.store,
    this.rangement = RangementExercices.vide,
    this.pageExercice,
  });

  final ContexteBibliotheque? bibliotheque;
  final SeancesStore? store;
  final PageExercice? pageExercice;

  /// Le rangement du menu, repris pour choisir un exercice.
  final RangementExercices rangement;

  @override
  State<SeancesScreen> createState() => _SeancesScreenState();
}

class _SeancesScreenState extends State<SeancesScreen> {
  late final SeancesStore _store = widget.store ?? SeancesStore.instance;

  @override
  void initState() {
    super.initState();
    _store.charger();
  }

  void _ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final g = context.grammaire;
    String k(String x, [Map<String, String> v = const {}]) => t.t('seances.$x', v);
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final toutes = [...g.seancesExercices, ..._store.seances];
        return PageDestiny(
          titre: k('titre'),
          enfants: [
            Paragraphe(k('aide')),
            for (final s in toutes)
              ElementListe(
                key: ValueKey('seance_${s.id}'),
                titre: s.titre,
                sousTitre: k('resume', {'n': '${s.etapes.length}', 'minutes': '${s.minutes}'}),
                devant: Icon(s.fournie ? Icons.star_rounded : Icons.playlist_play_rounded),
                onTap: () => _ouvrir(SeanceScreen(
                    seance: s,
                    bibliotheque: widget.bibliotheque,
                    store: _store,
                    rangement: widget.rangement,
                    pageExercice: widget.pageExercice)),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('seance_nouvelle'),
              onPressed: () => _ouvrir(EditeurSeanceScreen(store: _store, rangement: widget.rangement)),
              icon: const Icon(Icons.add_rounded),
              label: Text(k('nouvelle')),
            ),
          ],
        );
      },
    );
  }
}

/// Une séance : ses exercices dans l'ordre, « Commencer », et la modifier
/// (une séance livrée se copie d'abord).
class SeanceScreen extends StatelessWidget {
  const SeanceScreen({
    super.key,
    required this.seance,
    this.bibliotheque,
    required this.store,
    this.rangement = RangementExercices.vide,
    this.pageExercice,
  });

  final SeanceExercices seance;
  final ContexteBibliotheque? bibliotheque;
  final SeancesStore store;
  final RangementExercices rangement;
  final PageExercice? pageExercice;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final g = context.grammaire;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('seances.$x', v);
    void ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    final regles = g.regles(seance.regles);
    return PageDestiny(
      titre: seance.titre,
      actions: [
        // Ce qui explique la séance et ses règles : dans la bulle d'aide.
        if (seance.aide.isNotEmpty || regles != null)
          BoutonAide(
            nom: seance.titre,
            contenu: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (seance.aide.isNotEmpty) Paragraphe(seance.aide),
              if (regles != null) CarteReglesDeJeu(regles: regles, ouverte: true),
            ]),
          ),
      ],
      enfants: [
        Text(k('resume', {'n': '${seance.etapes.length}', 'minutes': '${seance.minutes}'}),
            style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, color: c.texteSecondaire)),
        FutureBuilder<String>(
          future: PrioritesSeances.lire(seance.id),
          builder: (context, p) => (p.data ?? '').isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Paragraphe(k('priorite_notee', {'texte': p.data!}), gras: true),
                ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < seance.etapes.length; i++)
          ElementListe(
            key: ValueKey('etape_$i'),
            titre: '${i + 1}. ${titreEtape(g, seance.etapes[i])}',
            sousTitre: seance.etapes[i].estChoix ? seance.etapes[i].choix.map((x) => x.titre).join(k('ou')) : null,
            apres: Text(k('minutes', {'n': '${seance.etapes[i].minutes}'}),
                style: TextStyle(
                    fontFamily: kPoliceTexte, fontSize: 13.5, fontWeight: FontWeight.w600, color: c.texteSecondaire)),
            onTap: () =>
                lancerSeance(context, seance, bibliotheque: bibliotheque, depuis: i, pageExercice: pageExercice),
          ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const ValueKey('seance_commencer'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: seance.etapes.isEmpty
              ? null
              : () => lancerSeance(context, seance, bibliotheque: bibliotheque, pageExercice: pageExercice),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(k('commencer')),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const ValueKey('seance_modifier'),
          onPressed: () => ouvrir(EditeurSeanceScreen(
            store: store,
            rangement: rangement,
            seance: seance.fournie
                ? seance.copie(
                    id: 'seance_${DateTime.now().millisecondsSinceEpoch}',
                    titre: k('copie_de', {'titre': seance.titre}),
                  )
                : seance,
          )),
          icon: Icon(seance.fournie ? Icons.copy_rounded : Icons.edit_outlined),
          label: Text(seance.fournie ? k('copier') : k('modifier')),
        ),
      ],
    );
  }
}

/// Composer une séance : un titre, des exercices dans l'ordre, la durée de
/// chacun.
class EditeurSeanceScreen extends StatefulWidget {
  const EditeurSeanceScreen({super.key, required this.store, this.seance, this.rangement = RangementExercices.vide});

  final SeancesStore store;
  final RangementExercices rangement;
  final SeanceExercices? seance;

  @override
  State<EditeurSeanceScreen> createState() => _EditeurSeanceScreenState();
}

class _EditeurSeanceScreenState extends State<EditeurSeanceScreen> {
  late final TextEditingController _titre = TextEditingController(text: widget.seance?.titre ?? '');
  late List<EtapeSeance> _etapes = [...?widget.seance?.etapes];
  late final String _id = widget.seance?.id ?? 'seance_${DateTime.now().millisecondsSinceEpoch}';

  @override
  void dispose() {
    _titre.dispose();
    super.dispose();
  }

  bool get _existe => widget.store.seances.any((s) => s.id == _id);

  /// Les exercices à choisir, rangés comme dans le menu (sinon par thème).
  List<(String, List<ExerciceGrammaire>)> _groupes(Grammaire g) {
    final categories = widget.rangement.categories;
    if (categories.isEmpty) {
      return [
        for (final th in g.themesExercices) (th.nom, [for (final e in g.exercices) if (e.themeId == th.id) e]),
      ];
    }
    return [
      for (final c in categories)
        for (final s in c.sousCategories)
          ('${c.nom} · ${s.nom}', [for (final p in s.exercices) if (g.exercice(p.id) case final e?) e]),
    ];
  }

  Future<void> _ajouter() async {
    final g = context.grammaire;
    final t = context.textes;
    final ex = await showModalBottomSheet<ExerciceGrammaire>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        builder: (ctx, defile) => ListView(controller: defile, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.t('seances.choisir'), style: Theme.of(ctx).textTheme.titleLarge),
          ),
          for (final (titre, exercices) in _groupes(g))
            if (exercices.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(titre, style: Theme.of(ctx).textTheme.labelLarge),
              ),
              for (final e in exercices)
                ListTile(
                  key: ValueKey('choisir_${e.id}'),
                  title: Text(e.titre),
                  subtitle: Text(e.duree),
                  onTap: () => Navigator.of(ctx).pop(e),
                ),
            ],
        ]),
      ),
    );
    if (ex == null) return;
    final minutes = (ex.minuteur.totalS / 60).ceil().clamp(1, 180);
    setState(() => _etapes = [..._etapes, EtapeSeance(exerciceId: ex.id, minutes: minutes)]);
  }

  void _changer(int i, EtapeSeance? e) {
    setState(() {
      _etapes = [..._etapes];
      if (e == null) {
        _etapes.removeAt(i);
      } else {
        _etapes[i] = e;
      }
    });
  }

  void _deplacer(int i, int delta) {
    final j = i + delta;
    if (j < 0 || j >= _etapes.length) return;
    setState(() {
      _etapes = [..._etapes];
      final x = _etapes.removeAt(i);
      _etapes.insert(j, x);
    });
  }

  Future<void> _enregistrer() async {
    final t = context.textes;
    final titre = _titre.text.trim().isEmpty ? t.t('seances.sans_titre') : _titre.text.trim();
    final s = widget.seance;
    await widget.store.enregistrer(s == null
        ? SeanceExercices(id: _id, titre: titre, etapes: _etapes)
        : s.copie(id: _id, titre: titre, etapes: _etapes));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final g = context.grammaire;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('seances.$x', v);
    return PageDestiny(
      titre: k('composer'),
      actions: [
        if (_existe)
          IconButton(
            tooltip: k('supprimer'),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              await widget.store.supprimer(_id);
              if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
            },
          ),
      ],
      enfants: [
        TextField(
          key: const ValueKey('seance_titre'),
          controller: _titre,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: k('titre_champ')),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < _etapes.length; i++)
          Container(
            key: ValueKey('editeur_etape_$i'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: decorCarte(c, rayon: 12),
            child: Row(children: [
              Expanded(
                child: Text('${i + 1}. ${titreEtape(g, _etapes[i])}',
                    style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w700, color: c.texte)),
              ),
              IconButton(
                tooltip: k('moins'),
                visualDensity: VisualDensity.compact,
                onPressed: _etapes[i].minutes > 1
                    ? () => _changer(i, _etapes[i].copie(minutes: _etapes[i].minutes - 1))
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Text(k('minutes', {'n': '${_etapes[i].minutes}'})),
              IconButton(
                tooltip: k('plus'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _changer(i, _etapes[i].copie(minutes: _etapes[i].minutes + 1)),
                icon: const Icon(Icons.add_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: k('monter'),
                onPressed: i > 0 ? () => _deplacer(i, -1) : null,
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: k('retirer'),
                onPressed: () => _changer(i, null),
                icon: const Icon(Icons.close_rounded),
              ),
            ]),
          ),
        OutlinedButton.icon(
          key: const ValueKey('seance_ajouter_exercice'),
          onPressed: _ajouter,
          icon: const Icon(Icons.add_rounded),
          label: Text(k('ajouter')),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const ValueKey('seance_enregistrer'),
          onPressed: _etapes.isEmpty ? null : _enregistrer,
          child: Text(k('enregistrer')),
        ),
      ],
    );
  }
}
