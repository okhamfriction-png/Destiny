import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../application/exercices/exercices_perso_store.dart';
import '../../application/notes/notes_controller.dart';
import '../../domain/notes/exercices_de_seance.dart';
import '../../domain/notes/notes.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../exercices/gerer_exercices.dart';
import '../theme/destiny_theme.dart';
import 'agenda_notes.dart';
import 'favoris_seance.dart';
import 'notes_a_dire_vue.dart';
import 'notes_edition.dart';
import 'programmer_seance.dart';

/// L'icône et la couleur d'un type de note.
IconData iconeTypeNote(TypeNote t) => switch (t) {
      TypeNote.repetition => Icons.groups_rounded,
      TypeNote.spectacle => Icons.theater_comedy_rounded,
      TypeNote.seanceMarkJane => Icons.school_outlined,
      TypeNote.decision => Icons.gavel_rounded,
      TypeNote.regie => Icons.tune_rounded,
      TypeNote.troupe => Icons.diversity_3_rounded,
      TypeNote.promo => Icons.campaign_outlined,
      TypeNote.idee => Icons.lightbulb_outline_rounded,
    };

Color couleurTypeNote(TypeNote t) => switch (t) {
      TypeNote.repetition => DestinyCouleurs.turquoise,
      TypeNote.spectacle => DestinyCouleurs.ambre,
      TypeNote.seanceMarkJane => DestinyCouleurs.lavande,
      TypeNote.decision => DestinyCouleurs.corail,
      TypeNote.regie => DestinyCouleurs.cyan,
      TypeNote.troupe => DestinyCouleurs.rose,
      TypeNote.promo => DestinyCouleurs.ciel,
      TypeNote.idee => DestinyCouleurs.ambre,
    };

/// Destiny Note, en trois onglets qui tiennent sur un téléphone : la
/// prochaine séance, le fil des notes (recherche et une catégorie à la fois),
/// et les repères (règles, journal des décisions, modèles WhatsApp). Réservé à
/// Marouene : l'onglet n'existe que si l'accès administrateur est ouvert.
class NotesScreen extends StatefulWidget {
  const NotesScreen({required this.notes, super.key});

  final NotesController notes;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with SingleTickerProviderStateMixin {
  late final TabController _onglets = TabController(length: 4, vsync: this)..addListener(_change);
  final TextEditingController _recherche = TextEditingController();

  /// La catégorie montrée (aucune : tout).
  TypeNote? _type;
  int _onglet = 0;

  NotesController get n => widget.notes;

  @override
  void initState() {
    super.initState();
    n.ouvrir();
  }

  @override
  void dispose() {
    _onglets.dispose();
    _recherche.dispose();
    super.dispose();
  }

  void _change() {
    if (_onglets.index != _onglet) setState(() => _onglet = _onglets.index);
  }

  void _ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('notes.$x', v);
    // Quatre onglets sur un téléphone : l'icône au-dessus du mot.
    Tab onglet(IconData icone, String texte, String cle) => Tab(
          key: ValueKey('notes_onglet_$cle'),
          height: 58,
          iconMargin: const EdgeInsets.only(bottom: 3),
          icon: Icon(icone, size: 22),
          child: Text(texte, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
        );
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => Scaffold(
        floatingActionButton: _onglet != 2
            ? null
            : FloatingActionButton(
                key: const ValueKey('nouvelle_note'),
                tooltip: k('nouvelle'),
                onPressed: () => _ouvrir(EditionEntreeScreen(notes: n)),
                child: const Icon(Icons.add_rounded),
              ),
        body: Column(children: [
          if (n.chargement && n.index.isEmpty) const LinearProgressIndicator(),
          if (n.erreur != null || n.horsLigne || n.enAttente > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (n.erreur != null)
                  _Bandeau(k(n.erreur == 'acces_refuse' ? 'erreur_acces' : 'erreur_cle'), couleur: Colors.red),
                if (n.horsLigne) _Bandeau(k('hors_ligne'), couleur: d.texteSecondaire),
                if (n.enAttente > 0) _Bandeau(k('en_attente', {'n': '${n.enAttente}'}), couleur: d.titre),
              ]),
            ),
          TabBar(
            controller: _onglets,
            indicatorWeight: 3,
            tabs: [
              onglet(Icons.event_rounded, k('onglet_seance'), 'seance'),
              onglet(Icons.calendar_month_rounded, k('onglet_agenda'), 'agenda'),
              onglet(Icons.sticky_note_2_outlined, k('onglet_notes'), 'fil'),
              onglet(Icons.push_pin_outlined, k('onglet_reperes'), 'reperes'),
            ],
          ),
          Expanded(
            child: TabBarView(controller: _onglets, children: [
              _page('notes_seance', [VueSeance(notes: n)]),
              VueAgenda(notes: n),
              _fil(),
              _reperes(),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Une page d'onglet : on tire pour rafraîchir ; lisible aussi sur grand écran.
  Widget _page(String cle, List<Widget> enfants, {double bas = 32}) => RefreshIndicator(
        onRefresh: n.rafraichir,
        child: ListView(
          key: PageStorageKey(cle),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, 14, 16, bas),
          children: [
            for (final e in enfants)
              Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: e)),
          ],
        ),
      );

  /// Le fil : la recherche, une catégorie à la fois, puis les notes par mois.
  Widget _fil() {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('notes.$x', v);
    final cherche = _recherche.text;
    final trouvees = n.fil(recherche: cherche);
    final parType = <TypeNote, int>{};
    for (final r in trouvees) {
      parType[r.type] = (parType[r.type] ?? 0) + 1;
    }
    final fil = [for (final r in trouvees) if (_type == null || r.type == _type) r];
    Widget categorie(TypeNote? type, String nom, int nombre) {
      final choisie = _type == type;
      final couleur = type == null ? d.or : d.accent(couleurTypeNote(type));
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          key: ValueKey('filtre_${type?.id ?? 'tout'}'),
          showCheckmark: false,
          avatar: Icon(type == null ? Icons.apps_rounded : iconeTypeNote(type), size: 18, color: couleur),
          label: Text('$nom · $nombre'),
          selected: choisie,
          onSelected: (_) => setState(() => _type = choisie ? null : type),
        ),
      );
    }

    // Un en-tête à chaque changement de mois.
    final lignes = <Widget>[];
    String? mois;
    for (final r in fil) {
      final m = moisEtAnnee(r.date);
      if (m != mois) {
        mois = m;
        lignes.add(Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
          child: Text(m.toUpperCase(),
              style: TextStyle(
                  fontFamily: kPoliceTexte,
                  fontSize: 12.5,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: d.texteSecondaire)),
        ));
      }
      lignes.add(_LigneFil(resume: r, onTap: () => _ouvrir(EntreeScreen(notes: n, resume: r))));
    }
    return _page(
      'fil_notes',
      bas: 96,
      [
        TextField(
          key: const ValueKey('recherche_notes'),
          controller: _recherche,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: k('recherche'),
            isDense: true,
            suffixIcon: cherche.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('effacer_recherche_notes'),
                    tooltip: k('effacer'),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(_recherche.clear),
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        // Les catégories sur une seule ligne, qu'on fait défiler du doigt.
        SizedBox(
          width: double.infinity,
          child: SingleChildScrollView(
            key: const ValueKey('categories_notes'),
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              categorie(null, k('tout'), trouvees.length),
              for (final type in TypeNote.values)
                if ((parType[type] ?? 0) > 0 || _type == type) categorie(type, type.pluriel, parType[type] ?? 0),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        if (fil.isEmpty && !n.chargement)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(k('vide'), textAlign: TextAlign.center, style: TextStyle(color: d.texteSecondaire)),
          ),
        ...lignes,
      ],
    );
  }

  /// Les repères : ce qu'on relit, pas ce qu'on écrit tous les jours.
  Widget _reperes() {
    final t = context.textes;
    String k(String x, [Map<String, String> v = const {}]) => t.t('notes.$x', v);
    final journal = n.journal ?? const JournalDecisions();
    final regles = n.regles;
    return _page('notes_reperes', [
      _LigneRepere(
        cle: 'regles',
        icone: Icons.gavel_rounded,
        couleur: DestinyCouleurs.corail,
        titre: k('regles'),
        detail: regles == null || regles.misAJourLe.isEmpty ? '' : k('mis_a_jour', {'date': regles.misAJourLe}),
        onTap: () => _ouvrir(PageMarkdown(
          titre: k('regles'),
          texte: regles?.contenuMd ?? '',
          pied: regles == null ? '' : k('mis_a_jour', {'date': regles.misAJourLe}),
        )),
      ),
      _LigneRepere(
        cle: 'journal',
        icone: Icons.history_edu_rounded,
        couleur: DestinyCouleurs.lavande,
        titre: k('journal'),
        detail: switch (journal.decisions.where((x) => x.enVigueur).length) {
          0 => '',
          1 => k('journal_1'),
          final nombre => k('journal_n', {'n': '$nombre'}),
        },
        onTap: () => _ouvrir(JournalScreen(journal: journal)),
      ),
      _LigneRepere(
        cle: 'modeles',
        icone: Icons.chat_outlined,
        couleur: DestinyCouleurs.turquoise,
        titre: k('modeles'),
        detail: k('modeles_resume'),
        onTap: () => _ouvrir(ModelesScreen(notes: n)),
      ),
    ]);
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau(this.texte, {required this.couleur});

  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: couleur.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: couleur.withValues(alpha: 0.5)),
        ),
        child: Text(texte, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: context.destiny.texte)),
      );
}

/// Une grande ligne des repères : une icône, un titre, un détail.
class _LigneRepere extends StatelessWidget {
  const _LigneRepere({
    required this.cle,
    required this.icone,
    required this.couleur,
    required this.titre,
    required this.detail,
    required this.onTap,
  });

  final String cle;
  final IconData icone;
  final Color couleur;
  final String titre;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: decorCarte(d),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey(cle),
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
              child: Row(children: [
                PastilleIcone(icone, couleur: couleur, taille: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(titre,
                        style: TextStyle(
                            fontFamily: kPoliceTexte, fontSize: 16.5, fontWeight: FontWeight.w700, color: d.texte)),
                    if (detail.isNotEmpty)
                      Text(detail,
                          style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: d.texteSecondaire)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: d.texteSecondaire),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// La prochaine séance : l'en-tête (quand, où, et les deux gestes : modifier,
/// WhatsApp), puis une carte par partie, qu'on déplie d'une touche. Les
/// exercices sont toujours là, avec le bouton pour y mettre ses favoris.
class VueSeance extends StatefulWidget {
  const VueSeance({required this.notes, this.seance, this.ensuite = true, super.key});

  final NotesController notes;

  /// La séance à montrer ; sans elle, la prochaine.
  final ProchaineSeance? seance;

  /// Montrer les séances d'après.
  final bool ensuite;

  @override
  State<VueSeance> createState() => _VueSeanceState();
}

class _VueSeanceState extends State<VueSeance> {
  /// Les parties dépliées (au départ : ce qu'on travaille, l'échauffement
  /// et les exercices).
  final _ouvertes = <String>{'a_dire', 'repete', 'echauffements', 'exercices'};

  /// Le catalogue d'exercices : chaque ligne de la séance s'y ouvre.
  CatalogueSeance? _catalogue;

  /// Les exercices faits pendant la répète (sur ce téléphone), et la séance
  /// à laquelle ils se rapportent.
  Set<String> _faits = {};
  String? _faitsDe;

  @override
  void initState() {
    super.initState();
    ExercicesPersoStore.instance.addListener(_charger);
    WidgetsBinding.instance.addPostFrameCallback((_) => _charger());
  }

  @override
  void dispose() {
    ExercicesPersoStore.instance.removeListener(_charger);
    super.dispose();
  }

  Future<CatalogueSeance?> _charger() async {
    if (!mounted) return null;
    final c = await repertoirePourSeance(context);
    if (mounted && c != null) setState(() => _catalogue = c);
    return c;
  }

  static String _cleFaits(ProchaineSeance s) => 'seance_faits_${s.cle}';

  Future<void> _chargerFaits(ProchaineSeance s) async {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList(_cleFaits(s)) ?? const <String>[];
    if (mounted && _faitsDe == s.cle) setState(() => _faits = {...l});
  }

  Future<void> _marquer(ProchaineSeance s, String id, {bool? fait}) async {
    setState(() => (fait ?? !_faits.contains(id)) ? _faits.add(id) : _faits.remove(id));
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_cleFaits(s), [..._faits]);
  }

  /// Une ligne qui n'est pas dans le catalogue : on crée l'exercice, avec sa
  /// règle ; s'il change de nom, la séance suit.
  Future<void> _absent(ProchaineSeance s, String ligne, {required bool echauffement}) async {
    final t = context.textes;
    final titre = titreDeLigne(ligne);
    final creer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.t('notes.hors_catalogue_titre')),
        content: Text(t.t('notes.hors_catalogue_un', {'nom': titre})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.t('notes.annuler'))),
          FilledButton(
              key: const ValueKey('creer_depuis_seance'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(t.t('notes.creer_exercice'))),
        ],
      ),
    );
    final c = _catalogue;
    if (creer != true || c == null || !mounted) return;
    final cree = await creerExercicePourSeance(context,
        acces: widget.notes.acces, carnet: c.carnet, repertoire: c.repertoire, nom: titre, echauffement: echauffement);
    if (cree == null || !mounted) return;
    final apres = await _charger();
    if (apres == null || exerciceDeLigne(apres, ligne) != null || !mounted) return;
    final nouvelle = ligneDeroule(cree, dureeDeLigne(ligne));
    List<String> remplacer(List<String> l) => [for (final x in l) x == ligne ? nouvelle : x];
    final n = widget.notes;
    await enregistrerNote(
        context,
        n,
        () => n.enregistrerSeance(ProchaineSeance.depuisJson({
              ...s.versJson(),
              'echauffements': remplacer(s.echauffements),
              'deroule': remplacer(s.deroule),
            })));
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.notes;
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('notes.$x', v);
    final s = widget.seance ?? notes.seance;
    if (s != null && _faitsDe != s.cle) {
      _faitsDe = s.cle;
      _faits = {};
      _chargerFaits(s);
    }
    final prochaine = widget.seance == null;
    final passee = s != null && s.date.compareTo(notes.aujourdhui) < 0;
    final petit = TextStyle(fontFamily: kPoliceTexte, fontSize: 15, color: d.texte, height: 1.4);
    final etiquette = TextStyle(
        fontFamily: kPoliceTexte, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: d.titre);
    final sousEtiquette = TextStyle(
        fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: d.texteSecondaire);
    Widget puce(String texte, {String marque = '•'}) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: marque.length > 1 ? 28 : 16, child: Text(marque, style: petit.copyWith(color: d.titre))),
            Expanded(child: Text(texte, style: petit)),
          ]),
        );
    // Un exercice de la séance : un appui l'ouvre (règle, chrono) ; au retour,
    // le jour de la répète, il est coché. Le numéro se coche aussi à la main.
    Widget exercice(ProchaineSeance s, String partie, int i, String ligne) {
      final c = _catalogue;
      final e = c == null ? null : exerciceDeLigne(c, ligne);
      final absent = c != null && e == null;
      final id = '$partie:$ligne';
      final fait = _faits.contains(id);
      return InkWell(
        key: ValueKey('ouvrir_${partie}_$i'),
        borderRadius: BorderRadius.circular(10),
        onTap: e != null
            ? () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: e.page));
                if (mounted && s.date == notes.aujourdhui) _marquer(s, id, fait: true);
              }
            : absent
                ? () => _absent(s, ligne, echauffement: partie == 'echauffements')
                : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            InkResponse(
              key: ValueKey('fait_${partie}_$i'),
              radius: 18,
              onTap: () => _marquer(s, id),
              child: SizedBox(
                width: 30,
                child: fait
                    ? Icon(Icons.check_circle_rounded, size: 21, color: d.accent(DestinyCouleurs.turquoise))
                    : Text('${i + 1}.', style: petit.copyWith(color: d.titre)),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ligne, style: fait ? petit.copyWith(color: d.texteSecondaire) : petit),
                if (absent)
                  Text(k('hors_catalogue'),
                      style: petit.copyWith(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: d.accent(DestinyCouleurs.ambre))),
              ]),
            ),
            if (e != null)
              Icon(Icons.play_circle_outline_rounded, size: 24, color: d.accent(DestinyCouleurs.turquoise))
            else if (absent)
              Icon(Icons.add_circle_outline_rounded, size: 22, color: d.accent(DestinyCouleurs.ambre)),
          ]),
        ),
      );
    }

    void modifier() {
      if (s == null) return;
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => ProgrammerSeanceScreen(notes: notes, seance: s)));
    }
    // Une partie repliable : une icône, son nom, combien de lignes.
    Widget partie(String id, IconData icone, Color couleur, String titre, List<Widget> enfants, {int? nombre}) {
      final ouverte = _ouvertes.contains(id);
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DecoratedBox(
          decoration: decorCarte(d),
          child: Material(
            type: MaterialType.transparency,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InkWell(
                key: ValueKey('partie_$id'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => ouverte ? _ouvertes.remove(id) : _ouvertes.add(id)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(children: [
                    PastilleIcone(icone, couleur: couleur, taille: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(titre,
                          style: TextStyle(
                              fontFamily: kPoliceTexte, fontSize: 16, fontWeight: FontWeight.w700, color: d.texte)),
                    ),
                    if (nombre != null && nombre > 0)
                      Text('$nombre',
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: d.texteSecondaire)),
                    Icon(ouverte ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: d.texteSecondaire),
                  ]),
                ),
              ),
              if (ouverte)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: enfants),
                ),
            ]),
          ),
        ),
      );
    }

    if (s == null) {
      // Rien de prévu : la dernière séance est dans l'historique ; on
      // programme la suivante d'une touche.
      final derniere = notes.agenda.passees(notes.aujourdhui).firstOrNull;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _cadre(
          d,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k('prochaine_seance').toUpperCase(), style: etiquette),
            const SizedBox(height: 6),
            Text(k('aucune_seance'), key: const ValueKey('aucune_seance'), style: petit),
            if (derniere != null) ...[
              const SizedBox(height: 4),
              Text(k('derniere_seance', {'date': jourEtDate(derniere.date)}),
                  style: petit.copyWith(color: d.texteSecondaire, fontSize: 13.5)),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        BoutonsProgrammer(notes: notes),
      ]);
    }
    final ensuite = !widget.ensuite
        ? const <ProchaineSeance>[]
        : [for (final x in notes.agenda.aVenir(notes.aujourdhui)) if (x.cle != s.cle) x].take(4).toList();
    final quand = quandLisible(k, notes.aujourdhui, s.date);
    Widget repere(IconData icone, String texte) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icone, size: 17, color: d.texteSecondaire),
          const SizedBox(width: 5),
          Flexible(
              child: Text(texte, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, color: d.texteSecondaire))),
        ]);
    // Deux boutons côte à côte, même sur un petit téléphone : marges serrées.
    final serre = ButtonStyle(padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 12)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _cadre(
        d,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(iconeSeance(s.type), size: 18, color: d.accent(couleurSeance(s.type))),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  (prochaine ? '${k('prochaine_seance')} · ${s.type.libelle}' : s.type.libelle).toUpperCase(),
                  style: etiquette),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: couleurSeance(s.type).withValues(alpha: passee ? 0.08 : 0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(quand,
                  key: const ValueKey('quand_seance'),
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: passee ? d.texteSecondaire : d.accent(couleurSeance(s.type)))),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
            _majuscule(jourEtDate(s.date)),
            style: TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w700, color: d.texte),
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 16, runSpacing: 4, children: [
            if (s.heure.isNotEmpty) repere(Icons.schedule_rounded, s.heure),
            if (s.lieu.isNotEmpty) repere(Icons.place_outlined, s.lieu),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('modifier_seance'),
                onPressed: modifier,
                style: serre,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(k('modifier'), maxLines: 1)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('copier_seance'),
                onPressed: () => ouvrirWhatsApp(
                  context,
                  texte: s.whatsapp,
                  recreer: () => whatsappSeance(s, notes.modeles.prochaineSeance),
                  enregistrer: (texte) => notes.enregistrerSeance(ProchaineSeance.depuisJson({
                    ...s.versJson(),
                    'whatsapp': texte,
                  })),
                ),
                style: serre,
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(k('whatsapp'), maxLines: 1)),
              ),
            ),
          ]),
        ]),
      ),
      if (!s.programmee)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FilledButton.icon(
            key: const ValueKey('programmer_seance_vide'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: modifier,
            icon: const Icon(Icons.edit_calendar_rounded),
            label: Text(k('programmer_cette_seance')),
          ),
        ),
      if (s.ouverture.isNotEmpty || s.objectif.isNotEmpty || s.organisation.isNotEmpty)
        partie('repete', Icons.my_location_rounded, DestinyCouleurs.ambre,
            k(s.type == TypeNote.spectacle ? 'le_spectacle' : 'repete'), [
          if (s.ouverture.isNotEmpty) ...[
            Text(k('ouverture'), style: sousEtiquette),
            const SizedBox(height: 2),
            Text(s.ouverture, style: petit),
            const SizedBox(height: 10),
          ],
          if (s.objectif.isNotEmpty) ...[
            Text(k('ce_qu_on_travaille'), style: sousEtiquette),
            const SizedBox(height: 2),
            Text(s.objectif, style: petit),
          ],
          if (s.organisation.isNotEmpty) ...[
            if (s.objectif.isNotEmpty) const SizedBox(height: 10),
            Text(k('organisation'), style: sousEtiquette),
            const SizedBox(height: 2),
            for (final e in s.organisation) puce(e),
          ],
        ]),
      if (s.echauffements.isNotEmpty)
        partie('echauffements', Icons.local_fire_department_rounded, DestinyCouleurs.corail, k('echauffement'),
            nombre: s.echauffements.length, [
          for (final (i, e) in s.echauffements.indexed) exercice(s, 'echauffements', i, e),
        ]),
      // Les exercices : toujours là, pour y mettre ses favoris.
      if (s.programmee || s.deroule.isNotEmpty)
      partie('exercices', Icons.fitness_center_rounded, DestinyCouleurs.turquoise, k('exercices'), nombre: s.deroule.length, [
        if (s.deroule.isEmpty) Text(k('exercices_vide'), style: petit.copyWith(color: d.texteSecondaire)),
        for (final (i, e) in s.deroule.indexed) exercice(s, 'exercices', i, e),
        const SizedBox(height: 6),
        if (!passee)
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('seance_favoris'),
            onPressed: () => ouvrirFavorisSeance(context, notes, seance: s),
            icon: const Icon(Icons.favorite_rounded, size: 18),
            label: Text(k('ajouter_favoris')),
          ),
        ),
      ]),
      // Ce que j'ai à dire : une note se tape ici, d'un geste, et se met au
      // propre toute seule (une icône d'après ce qu'elle dit).
      if (!passee || s.aDire.isNotEmpty)
        partie('a_dire', Icons.campaign_rounded, DestinyCouleurs.cyan, k('a_dire'), nombre: s.aDire.length, [
          ListeADire(
            notes: notes,
            seance: s,
            ajout: !passee,
            estDit: (l) => _faits.contains('dire:$l'),
            basculer: (l) => _marquer(s, 'dire:$l'),
          ),
        ]),
      if (s.retourMd.isNotEmpty)
        partie('retour', Icons.forum_outlined, DestinyCouleurs.ciel, s.retourTitre.isEmpty ? k('retour') : s.retourTitre, [
          TexteMarkdown(s.retourMd),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const ValueKey('copier_retour'),
              onPressed: () => ouvrirWhatsApp(context, texte: whatsappRetour(s), recreer: () => whatsappRetour(s)),
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: Text(k('copier_retour')),
            ),
          ),
        ]),
      if (s.aPreparer.isNotEmpty)
        partie('preparer', Icons.backpack_outlined, DestinyCouleurs.corail, k('a_preparer'), nombre: s.aPreparer.length, [
          for (final e in s.aPreparer) puce(e),
        ]),
      if (s.prochainSpectacle.isNotEmpty || s.distribution.isNotEmpty || s.devise.isNotEmpty)
        partie('spectacle', Icons.movie_outlined, DestinyCouleurs.rose,
            k(s.type == TypeNote.spectacle ? 'distribution' : 'prochain_spectacle'), [
          if (s.prochainSpectacle.isNotEmpty) Text(s.prochainSpectacle, style: petit.copyWith(fontWeight: FontWeight.w700)),
          if (s.distribution.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(k('distribution'), style: sousEtiquette),
            const SizedBox(height: 2),
            Text(s.distribution, style: petit),
          ],
          if (s.devise.isNotEmpty) ...[const SizedBox(height: 6), TexteMarkdown(s.devise)],
        ]),
      if (s.contenuMd.isNotEmpty)
        partie('notes', Icons.notes_rounded, DestinyCouleurs.lavande, k('autres_notes'), [TexteMarkdown(s.contenuMd)]),
      if (ensuite.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text(k('ensuite').toUpperCase(), style: etiquette.copyWith(color: d.texteSecondaire)),
        const SizedBox(height: 8),
        for (final x in ensuite) CarteSeanceAgenda(notes: notes, seance: x),
      ],
    ]);
  }

  Widget _cadre(DestinyCouleurs d, Widget enfant) => Container(
        key: const ValueKey('carte_seance'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: d.carte,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: d.or, width: 1.2),
        ),
        child: enfant,
      );
}

String _majuscule(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Une note du fil : l'icône de sa catégorie, son titre, sa date, deux lignes.
class _LigneFil extends StatelessWidget {
  const _LigneFil({required this.resume, required this.onTap});

  final ResumeNote resume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    final couleur = couleurTypeNote(resume.type);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: decorCarte(d),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('note_${resume.id}'),
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PastilleIcone(iconeTypeNote(resume.type), couleur: couleur, taille: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(resume.titre,
                        style: TextStyle(
                            fontFamily: kPoliceTexte,
                            fontSize: 16,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: d.texte)),
                    const SizedBox(height: 2),
                    Text('${_majuscule(jourEtDate(resume.date))} · ${resume.type.libelle}',
                        style: TextStyle(
                            fontFamily: kPoliceTexte,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: d.accent(couleur))),
                    if (resume.resume.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(resume.resume,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontFamily: kPoliceTexte, fontSize: 14, color: d.texteSecondaire, height: 1.35)),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Du markdown, aux couleurs de l'appli.
class TexteMarkdown extends StatelessWidget {
  const TexteMarkdown(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    final base = TextStyle(fontFamily: kPoliceTexte, fontSize: 14.5, height: 1.45, color: d.texte);
    return MarkdownBody(
      data: texte,
      selectable: true,
      styleSheet: MarkdownStyleSheet(
        p: base,
        listBullet: base,
        strong: base.copyWith(fontWeight: FontWeight.w700),
        em: base.copyWith(fontStyle: FontStyle.italic),
        h1: TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w700, color: d.titre),
        h2: TextStyle(fontFamily: kPoliceTitres, fontSize: 17, fontWeight: FontWeight.w700, color: d.titre),
        h3: TextStyle(fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w700, color: d.titre),
        code: base.copyWith(fontFamily: 'monospace', fontSize: 13, backgroundColor: d.filet),
        blockquote: base.copyWith(color: d.texteSecondaire),
        blockquoteDecoration: BoxDecoration(border: Border(left: BorderSide(color: d.or, width: 3))),
      ),
    );
  }
}

/// Un texte markdown en pleine page (les règles en vigueur).
class PageMarkdown extends StatelessWidget {
  const PageMarkdown({required this.titre, required this.texte, this.pied = '', super.key});

  final String titre;
  final String texte;
  final String pied;

  @override
  Widget build(BuildContext context) => PageDestiny(titre: titre, enfants: [
        TexteMarkdown(texte),
        if (pied.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(pied, style: Theme.of(context).textTheme.bodySmall),
          ),
      ]);
}

/// Le journal des décisions, de la plus ancienne à la plus récente ; une
/// décision remplacée reste, avec ce qui l'a remplacée.
class JournalScreen extends StatelessWidget {
  const JournalScreen({required this.journal, super.key});

  final JournalDecisions journal;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    return PageDestiny(titre: t.t('notes.journal'), enfants: [
      for (final x in journal.decisions)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.date,
                style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12, fontWeight: FontWeight.w700, color: d.titre)),
            Text(x.titre,
                style: TextStyle(
                  fontFamily: kPoliceTexte,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: x.enVigueur ? d.texte : d.texteSecondaire,
                  decoration: x.enVigueur ? null : TextDecoration.lineThrough,
                )),
            if (x.texte.isNotEmpty) TexteMarkdown(x.texte),
            if (!x.enVigueur)
              Text(t.t('notes.remplacee', {'date': x.remplaceeLe, 'par': x.remplaceePar}),
                  style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5, fontStyle: FontStyle.italic, color: d.titre)),
          ]),
        ),
    ]);
  }
}

/// Le détail d'une note : le compte rendu, puis la copie WhatsApp et la
/// modification.
class EntreeScreen extends StatefulWidget {
  const EntreeScreen({required this.notes, required this.resume, super.key});

  final NotesController notes;
  final ResumeNote resume;

  @override
  State<EntreeScreen> createState() => _EntreeScreenState();
}

class _EntreeScreenState extends State<EntreeScreen> {
  late Future<EntreeNote?> _entree = widget.notes.entree(widget.resume);

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('notes.$x', v);
    return FutureBuilder<EntreeNote?>(
      future: _entree,
      builder: (context, snap) {
        final e = snap.data;
        return PageDestiny(
          titre: widget.resume.titre,
          enfants: [
            if (snap.connectionState != ConnectionState.done) const LinearProgressIndicator(),
            if (e != null) ...[
              Text('${jourEtDate(e.date)} · ${e.type.libelle}',
                  style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w700, color: d.titre)),
              if (e.personnes.isNotEmpty)
                Text(e.personnes.join(', '), style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: d.texteSecondaire)),
              const SizedBox(height: 12),
              TexteMarkdown(e.contenuMd.isEmpty ? e.resume : e.contenuMd),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 6, children: [
                FilledButton.icon(
                  key: const ValueKey('copier_entree'),
                  onPressed: () => ouvrirWhatsApp(
                    context,
                    texte: e.whatsapp,
                    recreer: () => whatsappCompteRendu(e, widget.notes.modeles.compteRenduPour(e.type), suivante: widget.notes.seance),
                    enregistrer: (texte) => widget.notes.enregistrerEntree(e.copie(whatsapp: texte, jour: widget.notes.aujourdhui)),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: Text(k('copier_whatsapp')),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('modifier_entree'),
                  onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => EditionEntreeScreen(notes: widget.notes, entree: e)));
                    if (mounted) setState(() => _entree = widget.notes.entree(widget.resume));
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(k('modifier')),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                [k('cree_le', {'date': e.creeLe}), if (e.misAJourLe != e.creeLe) k('mis_a_jour', {'date': e.misAJourLe})]
                    .join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        );
      },
    );
  }
}
