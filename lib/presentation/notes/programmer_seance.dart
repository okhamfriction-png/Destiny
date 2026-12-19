import 'package:flutter/material.dart';

import '../../application/notes/notes_controller.dart';
import '../../domain/notes/exercices_de_seance.dart';
import '../../domain/notes/notes.dart';
import '../../domain/notes/notes_a_dire.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../exercices/gerer_exercices.dart';
import '../exercices/repertoire_exercices.dart';
import '../theme/destiny_theme.dart';
import 'favoris_seance.dart';
import 'notes_edition.dart';

/// L'icône et la couleur d'une séance : répétition ou spectacle.
IconData iconeSeance(TypeNote t) => t == TypeNote.spectacle
    ? Icons.theater_comedy_rounded
    : Icons.groups_rounded;
Color couleurSeance(TypeNote t) =>
    t == TypeNote.spectacle ? DestinyCouleurs.ambre : DestinyCouleurs.turquoise;

/// Programmer une séance, sur un téléphone : le type, le jour (calendrier en
/// français), l'heure et le lieu, puis l'échauffement et les exercices, qu'on
/// range du doigt. Le reste (ce qu'on travaille, le tour de cercle…) en
/// dessous.
///
/// Échauffements et exercices sont de vrais exercices du catalogue (choisis,
/// ou créés sur place avec leur règle) : pendant la répète, on les ouvre d'un
/// appui. Une séance à venir ne s'enregistre pas avec un exercice inconnu.
class ProgrammerSeanceScreen extends StatefulWidget {
  const ProgrammerSeanceScreen(
      {required this.notes,
      required this.seance,
      this.nouvelle = false,
      super.key});

  final NotesController notes;
  final ProchaineSeance seance;

  /// Une séance pas encore dans l'agenda.
  final bool nouvelle;

  @override
  State<ProgrammerSeanceScreen> createState() => _ProgrammerSeanceScreenState();
}

class _ProgrammerSeanceScreenState extends State<ProgrammerSeanceScreen> {
  late final ProchaineSeance s = widget.seance;
  late TypeNote _type =
      s.type == TypeNote.spectacle ? TypeNote.spectacle : TypeNote.repetition;
  late String _date = s.date;
  late final _heure = TextEditingController(text: s.heure);
  late final _lieu = TextEditingController(text: s.lieu);
  late List<String> _echauffements = [...s.echauffements];
  late List<String> _exercices = [...s.deroule];
  late final _objectif = TextEditingController(text: s.objectif);
  late final _ouverture = TextEditingController(text: s.ouverture);
  late final _organisation =
      TextEditingController(text: s.organisation.join('\n'));
  late final _aPreparer = TextEditingController(text: s.aPreparer.join('\n'));
  late final _aDire = TextEditingController(text: s.aDire.join('\n'));
  late final _distribution = TextEditingController(text: s.distribution);
  late final _spectacle = TextEditingController(text: s.prochainSpectacle);
  late final _devise = TextEditingController(text: s.devise);
  late final _retourTitre = TextEditingController(text: s.retourTitre);
  late final _retour = TextEditingController(text: s.retourMd);
  late final _contenu = TextEditingController(text: s.contenuMd);
  bool _change = false;
  bool _envoi = false;

  /// Le catalogue d'exercices (null le temps de le charger).
  CatalogueSeance? _catalogue;

  NotesController get n => widget.notes;

  Future<CatalogueSeance?> _charger() async {
    final c = await repertoirePourSeance(context);
    if (mounted && c != null) setState(() => _catalogue = c);
    return c;
  }

  EntreeExercice? _trouver(String ligne) =>
      _catalogue == null ? null : exerciceDeLigne(_catalogue!, ligne);

  void _ouvrirExercice(EntreeExercice e) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: e.page));

  /// Créer l'exercice qui manque, avec sa règle ; rend sa ligne de séance.
  Future<String?> _creer(String nom, {required bool echauffement}) async {
    final c = _catalogue ?? await _charger();
    if (c == null || !mounted) return null;
    final cree = await creerExercicePourSeance(context,
        acces: n.acces,
        carnet: c.carnet,
        repertoire: c.repertoire,
        nom: nom,
        echauffement: echauffement);
    if (cree == null || !mounted) return null;
    final apres = await _charger();
    final e = apres == null ? null : exerciceDeLigne(apres, cree);
    return e == null ? cree : ligneDeroule(e.titre, e.duree);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _charger();
    });
    for (final c in [
      _heure, _lieu, _objectif, _ouverture, _organisation, _aPreparer, _aDire, //
      _distribution, _spectacle, _devise, _retourTitre, _retour, _contenu,
    ]) {
      c.addListener(_modifie);
    }
  }

  void _modifie() => _change = true;

  static List<String> _lignes(String texte) => [
        for (final l in texte.split('\n'))
          if (l.trim().isNotEmpty) l.trim()
      ];

  ProchaineSeance _seance() => ProchaineSeance(
        id: s.cle,
        date: _date,
        type: _type,
        heure: _heure.text.trim(),
        lieu: _lieu.text.trim(),
        echauffements: _echauffements,
        deroule: _exercices,
        objectif: _objectif.text.trim(),
        ouverture: _ouverture.text.trim(),
        organisation: _lignes(_organisation.text),
        aPreparer: _lignes(_aPreparer.text),
        aDire: lignesADire(_aDire.text),
        distribution: _distribution.text.trim(),
        prochainSpectacle: _spectacle.text.trim(),
        devise: _devise.text.trim(),
        retourTitre: _retourTitre.text.trim(),
        retourMd: _retour.text,
        contenuMd: _contenu.text,
        whatsapp: s.whatsapp,
        misAJourLe: n.aujourdhui,
      );

  Future<void> _enregistrer() async {
    if (_envoi) return;
    // Une séance à venir ne prend que de vrais exercices.
    final c = _catalogue;
    if (c != null && _date.compareTo(n.aujourdhui) >= 0) {
      final hors = [
        for (final l in [..._echauffements, ..._exercices])
          if (exerciceDeLigne(c, l) == null) titreDeLigne(l)
      ];
      if (hors.isNotEmpty) {
        final t = context.textes;
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            key: const ValueKey('hors_catalogue_dialogue'),
            title: Text(t.t('notes.hors_catalogue_titre')),
            content: Text(t.t('notes.hors_catalogue_texte',
                {'liste': hors.map((x) => '« $x »').join(', ')})),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t.t('notes.compris'))),
            ],
          ),
        );
        return;
      }
    }
    setState(() => _envoi = true);
    final ok =
        await enregistrerNote(context, n, () => n.enregistrerSeance(_seance()));
    if (!mounted) return;
    if (ok) {
      _change = false;
      Navigator.of(context).pop(true);
    } else {
      setState(() => _envoi = false);
    }
  }

  Future<void> _supprimer() async {
    final t = context.textes;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    final oui = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(k('supprimer_titre')),
        content: Text(k('supprimer_texte', {'date': jourEtDate(_date)})),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(k('annuler'))),
          FilledButton(
              key: const ValueKey('confirmer_suppression'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(k('supprimer'))),
        ],
      ),
    );
    if (oui != true || !mounted) return;
    final ok =
        await enregistrerNote(context, n, () => n.supprimerSeance(s.cle));
    if (ok && mounted) {
      _change = false;
      Navigator.of(context).pop(true);
    }
  }

  /// Le type change : une nouvelle séance prend le jour habituel de ce type.
  void _changerType(TypeNote type) {
    setState(() {
      _type = type;
      _change = true;
      if (widget.nouvelle) {
        _date = n.agenda.prochaineDateLibre(type, n.aujourdhui);
        final modele = n.agenda.nouvelle(type, n.aujourdhui, date: _date);
        if (modele.heure.isNotEmpty) _heure.text = modele.heure;
        if (modele.lieu.isNotEmpty) _lieu.text = modele.lieu;
      }
    });
  }

  Future<void> _choisirDate() async {
    final d = await choisirDate(context,
        date: _date,
        jourHabituel: n.agenda.jourDe(_type),
        aujourdhui: n.aujourdhui);
    if (d != null && d != _date) setState(() => (_date = d, _change = true));
  }

  @override
  void dispose() {
    for (final c in [
      _heure, _lieu, _objectif, _ouverture, _organisation, _aPreparer, _aDire, //
      _distribution, _spectacle, _devise, _retourTitre, _retour, _contenu,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    InputDecoration deco(String libelle, {IconData? icone, String? aide}) =>
        InputDecoration(
          labelText: libelle,
          hintText: aide,
          prefixIcon: icone == null ? null : Icon(icone, size: 20),
          alignLabelWithHint: true,
          isDense: true,
        );
    Widget texte(String cle, TextEditingController c, String libelle,
            {int lignes = 1, IconData? icone, String? aide}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            key: ValueKey(cle),
            controller: c,
            minLines: lignes,
            maxLines: lignes == 1 ? 1 : lignes + 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: deco(libelle, icone: icone, aide: aide),
          ),
        );
    final couleur = d.accent(couleurSeance(_type));
    final titre = widget.nouvelle ? k('programmer_nouvelle') : k('programmer');
    return PopScope(
      canPop: !_change,
      onPopInvokedWithResult: (sorti, _) async {
        if (sorti) return;
        final quitter = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(k('quitter_titre')),
            content: Text(k('quitter_texte')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(k('rester'))),
              TextButton(
                  key: const ValueKey('quitter_sans_enregistrer'),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(k('quitter'))),
            ],
          ),
        );
        if (quitter == true && context.mounted) {
          _change = false;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titre),
          actions: [
            if (!widget.nouvelle)
              IconButton(
                key: const ValueKey('supprimer_seance'),
                tooltip: k('supprimer'),
                onPressed: _envoi ? null : _supprimer,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton.icon(
              key: const ValueKey('enregistrer_seance'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50)),
              onPressed: _envoi ? null : _enregistrer,
              icon: const Icon(Icons.lock_rounded, size: 18),
              label: Text(k('enregistrer')),
            ),
          ),
        ),
        body: ListView(
          key: const ValueKey('programmer_seance'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            for (final e in <Widget>[
              // Répétition ou spectacle.
              SegmentedButton<TypeNote>(
                key: const ValueKey('type_seance'),
                showSelectedIcon: false,
                segments: [
                  for (final type in [TypeNote.repetition, TypeNote.spectacle])
                    ButtonSegment(
                        value: type,
                        icon: Icon(iconeSeance(type)),
                        label: Text(type.libelle)),
                ],
                selected: {_type},
                onSelectionChanged: (v) => _changerType(v.first),
              ),
              const SizedBox(height: 14),
              // Quand et où.
              _Bloc(children: [
                InkWell(
                  key: const ValueKey('choisir_date'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _choisirDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      PastilleIcone(Icons.event_rounded,
                          couleur: couleurSeance(_type), taille: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_majuscule(jourEtDate(_date)),
                                  key: const ValueKey('date_seance'),
                                  style: TextStyle(
                                      fontFamily: kPoliceTexte,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: d.texte)),
                              Text(_quand(k, n.aujourdhui, _date),
                                  style: TextStyle(
                                      fontFamily: kPoliceTexte,
                                      fontSize: 13,
                                      color: couleur)),
                            ]),
                      ),
                      Icon(Icons.edit_calendar_rounded,
                          color: d.texteSecondaire),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                texte('champ_heure', _heure, k('champ_heure'), icone: Icons.schedule_rounded, aide: '14 h – 17 h'),
                texte('champ_lieu', _lieu, k('champ_lieu'), icone: Icons.place_outlined),
              ]),
              // L'échauffement, puis les exercices.
              _Bloc(
                icone: Icons.local_fire_department_rounded,
                couleur: DestinyCouleurs.corail,
                titre: k('echauffement'),
                detail: _detail(_echauffements),
                children: [
                  ListeLignes(
                    cle: 'echauffements',
                    lignes: _echauffements,
                    vide: k('echauffement_vide'),
                    onChanged: (l) =>
                        setState(() => (_echauffements = l, _change = true)),
                    choisir: () => choisirExercices(context,
                        echauffement: true, deja: _echauffements),
                    trouver: _catalogue == null ? null : _trouver,
                    ouvrir: _ouvrirExercice,
                    creer: (nom) => _creer(nom, echauffement: true),
                  ),
                ],
              ),
              _Bloc(
                icone: Icons.fitness_center_rounded,
                couleur: DestinyCouleurs.turquoise,
                titre: k('exercices'),
                detail: _detail(_exercices),
                children: [
                  ListeLignes(
                    cle: 'exercices',
                    lignes: _exercices,
                    vide: k('exercices_vide'),
                    onChanged: (l) =>
                        setState(() => (_exercices = l, _change = true)),
                    choisir: () => choisirExercices(context,
                        echauffement: false, deja: _exercices),
                    trouver: _catalogue == null ? null : _trouver,
                    ouvrir: _ouvrirExercice,
                    creer: (nom) => _creer(nom, echauffement: false),
                  ),
                ],
              ),
              // Ce qu'on travaille.
              _Bloc(
                icone: Icons.my_location_rounded,
                couleur: DestinyCouleurs.ambre,
                titre: k('repete'),
                children: [
                  texte('champ_objectif', _objectif, k('ce_qu_on_travaille'),
                      lignes: 2),
                  texte('champ_ouverture', _ouverture, k('ouverture'),
                      lignes: 2),
                  texte('champ_organisation', _organisation, k('organisation'),
                      lignes: 2, aide: k('une_par_ligne')),
                ],
              ),
              _Bloc(
                icone: Icons.campaign_rounded,
                couleur: DestinyCouleurs.cyan,
                titre: k('a_dire'),
                children: [
                  texte('champ_a_dire', _aDire, k('a_dire'),
                      lignes: 3, aide: k('a_dire_aide')),
                ],
              ),
              _Bloc(
                icone: Icons.backpack_outlined,
                couleur: DestinyCouleurs.rose,
                titre: k('a_preparer'),
                children: [
                  texte('champ_a_preparer', _aPreparer, k('a_preparer'),
                      lignes: 2, aide: k('une_par_ligne')),
                ],
              ),
              // Le reste, replié.
              _Bloc(
                icone: Icons.more_horiz_rounded,
                couleur: DestinyCouleurs.lavande,
                titre: k('plus'),
                replie: true,
                children: [
                  if (_type == TypeNote.spectacle)
                    texte(
                        'champ_distribution', _distribution, k('distribution'),
                        lignes: 2),
                  if (_type == TypeNote.repetition) ...[
                    texte('champ_prochain_spectacle', _spectacle,
                        k('prochain_spectacle')),
                    texte(
                        'champ_distribution', _distribution, k('distribution'),
                        lignes: 2),
                  ],
                  texte('champ_devise', _devise, k('champ_devise')),
                  texte('champ_retour_titre', _retourTitre,
                      k('champ_retour_titre')),
                  texte('champ_retour', _retour, k('champ_retour'), lignes: 3),
                  texte('champ_contenu_seance', _contenu, k('autres_notes'),
                      lignes: 3),
                ],
              ),
            ])
              Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: e)),
          ],
        ),
      ),
    );
  }

  String _detail(List<String> lignes) {
    if (lignes.isEmpty) return '';
    final m = minutesDesLignes(lignes);
    return m == 0
        ? '${lignes.length}'
        : '${lignes.length} · ${dureeLisibleMinutes(m)}';
  }
}

String _majuscule(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// « Aujourd'hui », « Demain », « Dans 9 jours », « Il y a 3 jours ».
String _quand(String Function(String, [Map<String, String>]) k,
        String aujourdhui, String date) =>
    quandLisible(k, aujourdhui, date);

String quandLisible(String Function(String, [Map<String, String>]) k,
    String aujourdhui, String date) {
  final j = joursEntre(aujourdhui, date);
  return switch (j) {
    0 => k('aujourdhui'),
    1 => k('demain'),
    -1 => k('hier'),
    > 1 => k('dans_n_jours', {'n': '$j'}),
    _ => k('il_y_a_n_jours', {'n': '${-j}'}),
  };
}

/// Une carte de l'éditeur : une icône, un titre, son contenu. Repliée, on la
/// déplie d'une touche.
class _Bloc extends StatefulWidget {
  const _Bloc(
      {this.icone,
      this.couleur,
      this.titre,
      this.detail = '',
      this.replie = false,
      required this.children});

  final IconData? icone;
  final Color? couleur;
  final String? titre;
  final String detail;
  final bool replie;
  final List<Widget> children;

  @override
  State<_Bloc> createState() => _BlocState();
}

class _BlocState extends State<_Bloc> {
  late bool _ouvert = !widget.replie;

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    final titre = widget.titre;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: decorCarte(d),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (titre != null)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: widget.replie
                    ? () => setState(() => _ouvert = !_ouvert)
                    : null,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    PastilleIcone(widget.icone ?? Icons.circle,
                        couleur: widget.couleur, taille: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(titre,
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: d.texte)),
                    ),
                    if (widget.detail.isNotEmpty)
                      Text(widget.detail,
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: d.texteSecondaire)),
                    if (widget.replie)
                      Icon(
                          _ouvert
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: d.texteSecondaire),
                  ]),
                ),
              )
            else
              const SizedBox(height: 4),
            if (_ouvert) ...widget.children,
          ]),
        ),
      ),
    );
  }
}

/// Une liste de lignes qu'on range du doigt : la poignée à gauche, la croix
/// à droite. Dessous : « Choisir » (les exercices de l'appli) et « Écrire »
/// (une ligne libre).
///
/// Avec [creer], ce sont de vrais exercices : « Créer » remplace « Écrire »
/// (l'exercice entre au catalogue, avec sa règle), une ligne absente du
/// catalogue ([trouver]) est signalée et se crée d'un appui ; les autres
/// s'ouvrent ([ouvrir]).
class ListeLignes extends StatelessWidget {
  const ListeLignes({
    required this.cle,
    required this.lignes,
    required this.onChanged,
    required this.choisir,
    this.vide = '',
    this.trouver,
    this.creer,
    this.ouvrir,
    super.key,
  });

  final String cle;
  final List<String> lignes;
  final ValueChanged<List<String>> onChanged;
  final Future<List<String>?> Function() choisir;
  final String vide;
  final EntreeExercice? Function(String ligne)? trouver;
  final Future<String?> Function(String nom)? creer;
  final void Function(EntreeExercice e)? ouvrir;

  Future<String?> _ecrire(BuildContext context, {String texte = ''}) {
    final t = context.textes;
    final c = TextEditingController(text: texte);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            t.t(texte.isEmpty ? 'notes.ecrire_ligne' : 'notes.corriger_ligne')),
        content: TextField(
          key: ValueKey('ligne_$cle'),
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: t.t('notes.ligne_aide')),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t.t('notes.annuler'))),
          FilledButton(
              key: ValueKey('valider_ligne_$cle'),
              onPressed: () => Navigator.pop(context, c.text),
              child: Text(t.t('notes.valider'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    final t = context.textes;
    final style = TextStyle(
        fontFamily: kPoliceTexte, fontSize: 15, height: 1.3, color: d.texte);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (lignes.isEmpty && vide.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(vide,
              style: style.copyWith(color: d.texteSecondaire, fontSize: 14)),
        ),
      ReorderableListView.builder(
        key: ValueKey('liste_$cle'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: lignes.length,
        proxyDecorator: (enfant, _, __) => Material(
            color: d.carte,
            borderRadius: BorderRadius.circular(10),
            child: enfant),
        onReorder: (ancien, nouveau) {
          final l = [...lignes];
          final x = l.removeAt(ancien);
          l.insert(nouveau > ancien ? nouveau - 1 : nouveau, x);
          onChanged(l);
        },
        itemBuilder: (context, i) {
          final exercice = trouver?.call(lignes[i]);
          final absent = creer != null && trouver != null && exercice == null;
          return Padding(
          key: ValueKey('${cle}_${i}_${lignes[i]}'),
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(children: [
            ReorderableDragStartListener(
              index: i,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 6, 10),
                child: Icon(Icons.drag_indicator_rounded,
                    size: 22, color: d.texteSecondaire),
              ),
            ),
            SizedBox(
              width: 24,
              child: Text('${i + 1}.',
                  style: style.copyWith(
                      color: d.titre, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: InkWell(
                key: ValueKey('ligne_${cle}_$i'),
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  if (exercice != null && ouvrir != null) {
                    ouvrir!(exercice);
                    return;
                  }
                  if (creer != null) {
                    // Pas dans le catalogue : on le crée, avec sa règle.
                    final nouvelle = await creer!(titreDeLigne(lignes[i]));
                    if (nouvelle == null) return;
                    onChanged([...lignes]..[i] = nouvelle);
                    return;
                  }
                  if (!context.mounted) return;
                  final v = await _ecrire(context, texte: lignes[i]);
                  if (v == null) return;
                  final l = [...lignes];
                  if (v.trim().isEmpty) {
                    l.removeAt(i);
                  } else {
                    l[i] = v.trim();
                  }
                  onChanged(l);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(lignes[i], style: style),
                        if (absent)
                          Text(t.t('notes.hors_catalogue'),
                              key: ValueKey('hors_catalogue_${cle}_$i'),
                              style: style.copyWith(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: d.accent(DestinyCouleurs.ambre))),
                      ]),
                    ),
                    if (absent)
                      Icon(Icons.add_circle_outline_rounded, size: 20, color: d.accent(DestinyCouleurs.ambre))
                    else if (exercice != null && ouvrir != null)
                      Icon(Icons.chevron_right_rounded, size: 20, color: d.texteSecondaire),
                  ]),
                ),
              ),
            ),
            IconButton(
              key: ValueKey('retirer_${cle}_$i'),
              tooltip: t.t('notes.retirer'),
              visualDensity: VisualDensity.compact,
              onPressed: () => onChanged([...lignes]..removeAt(i)),
              icon:
                  Icon(Icons.close_rounded, size: 20, color: d.texteSecondaire),
            ),
          ]),
        );
        },
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              key: ValueKey('choisir_$cle'),
              onPressed: () async {
                final choisis = await choisir();
                if (choisis == null || choisis.isEmpty) return;
                onChanged([
                  ...lignes,
                  for (final c in choisis)
                    if (!lignes.contains(c)) c
                ]);
              },
              icon: const Icon(Icons.playlist_add_rounded),
              label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(t.t('notes.choisir'), maxLines: 1)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: creer != null
                ? OutlinedButton.icon(
                    key: ValueKey('creer_$cle'),
                    onPressed: () async {
                      final nouvelle = await creer!('');
                      if (nouvelle == null) return;
                      onChanged([...lignes, nouvelle]);
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(t.t('notes.creer_exercice'), maxLines: 1)),
                  )
                : OutlinedButton.icon(
                    key: ValueKey('ecrire_$cle'),
                    onPressed: () async {
                      final v = await _ecrire(context);
                      if (v == null || v.trim().isEmpty) return;
                      onChanged([...lignes, v.trim()]);
                    },
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(t.t('notes.ecrire'), maxLines: 1)),
                  ),
          ),
        ]),
      ),
    ]);
  }
}

/// Choisir des exercices de l'appli : les favoris d'abord, puis les
/// catégories (pour l'échauffement, « S'échauffer » ouverte), ou une
/// recherche. Rend les lignes à ajouter (« Duo · 2 min »).
Future<List<String>?> choisirExercices(BuildContext context,
    {required bool echauffement, List<String> deja = const []}) async {
  final r = await repertoirePourSeance(context);
  if (r == null || !context.mounted) return null;
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => FeuilleChoixExercices(
        repertoire: r.repertoire,
        favoris: r.favoris,
        echauffement: echauffement,
        deja: deja),
  );
}

class FeuilleChoixExercices extends StatefulWidget {
  const FeuilleChoixExercices({
    required this.repertoire,
    required this.favoris,
    required this.echauffement,
    this.deja = const [],
    super.key,
  });

  final RepertoireExercices repertoire;
  final List<String> favoris;
  final bool echauffement;
  final List<String> deja;

  @override
  State<FeuilleChoixExercices> createState() => _FeuilleChoixExercicesState();
}

class _FeuilleChoixExercicesState extends State<FeuilleChoixExercices> {
  final _recherche = TextEditingController();

  /// Les lignes cochées, dans l'ordre où on les coche.
  final List<String> _coches = [];

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    final rep = widget.repertoire;
    final cherche = _recherche.text.trim();
    Widget ligne(EntreeExercice e) {
      final c = versChoix(e);
      final texte = ligneDeroule(c.titre, c.duree);
      final dejaLa = widget.deja.any((l) => estLigneDe(l, c.titre));
      return CheckboxListTile(
        key: ValueKey('choix_${e.id}'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.trailing,
        value: dejaLa || _coches.contains(texte),
        onChanged: dejaLa
            ? null
            : (v) => setState(
                () => v == true ? _coches.add(texte) : _coches.remove(texte)),
        secondary: PastilleIcone(c.icone, couleur: c.couleur, taille: 34),
        title: Text(c.titre,
            style: TextStyle(
                fontFamily: kPoliceTexte,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: d.texte)),
        subtitle: Text(dejaLa ? k('deja_dans_la_seance') : c.duree,
            style: TextStyle(
                fontFamily: kPoliceTexte,
                fontSize: 12.5,
                color: d.texteSecondaire)),
      );
    }

    Widget titre(String x) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 2),
          child: Text(x.toUpperCase(),
              style: TextStyle(
                  fontFamily: kPoliceTexte,
                  fontSize: 12,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: d.texteSecondaire)),
        );

    final favoris = [
      for (final id in widget.favoris)
        if (rep.entree(id) case final e?) e
    ];
    // Pour l'échauffement, sa catégorie d'abord.
    final categories = [...rep.categories]..sort((a, b) => widget.echauffement
        ? (a.id == 'echauffer' ? -1 : (b.id == 'echauffer' ? 1 : 0))
        : 0);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
                widget.echauffement
                    ? k('choisir_echauffement')
                    : k('choisir_exercices'),
                style: TextStyle(
                    fontFamily: kPoliceTitres,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: d.titre)),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('choix_recherche'),
              controller: _recherche,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: t.t('exercices.menu.chercher'),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            Expanded(
              child: ListView(children: [
                if (cherche.isNotEmpty) ...[
                  for (final e in rep.chercher(cherche)) ligne(e),
                ] else ...[
                  // Pour l'échauffement, sa catégorie passe avant les favoris.
                  if (favoris.isNotEmpty && !widget.echauffement) ...[
                    titre(k('mes_favoris')),
                    for (final e in favoris) ligne(e)
                  ],
                  for (final c in categories)
                    if (rep.nombre(c) > 0)
                      ExpansionTile(
                        key: ValueKey('choix_categorie_${c.id}'),
                        tilePadding: EdgeInsets.zero,
                        initiallyExpanded:
                            widget.echauffement && c.id == 'echauffer',
                        leading: Icon(iconeCategorie(c.id),
                            color: d.accent(couleurCategorie(c.id))),
                        title: Text('${c.nom} · ${rep.nombre(c)}',
                            style: TextStyle(
                                fontFamily: kPoliceTexte,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: d.texte)),
                        children: [
                          for (final s in c.sousCategories)
                            for (final e in rep.de(s)) ligne(e),
                        ],
                      ),
                  if (favoris.isNotEmpty && widget.echauffement) ...[
                    titre(k('mes_favoris')),
                    for (final e in favoris) ligne(e)
                  ],
                ],
              ]),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const ValueKey('choix_valider'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
              onPressed: _coches.isEmpty
                  ? null
                  : () => Navigator.pop(context, _coches),
              icon: const Icon(Icons.add_rounded),
              label: Text(_coches.isEmpty
                  ? k('choisir_aucun')
                  : k('ajouter_n', {'n': '${_coches.length}'})),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Choisir un jour, en français : d'abord les prochains jours habituels (le
/// dimanche pour les répétitions…), puis le mois entier.
Future<String?> choisirDate(BuildContext context,
        {required String date,
        required int jourHabituel,
        required String aujourdhui}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FeuilleDate(
          date: date, jourHabituel: jourHabituel, aujourdhui: aujourdhui),
    );

class FeuilleDate extends StatefulWidget {
  const FeuilleDate(
      {required this.date,
      required this.jourHabituel,
      required this.aujourdhui,
      super.key});

  final String date;
  final int jourHabituel;
  final String aujourdhui;

  @override
  State<FeuilleDate> createState() => _FeuilleDateState();
}

class _FeuilleDateState extends State<FeuilleDate> {
  late var _mois = moisDe(widget.date);

  void _decaler(int n) => setState(() {
        final m = _mois.mois - 1 + n;
        _mois =
            (annee: _mois.annee + (m < 0 ? -1 : m ~/ 12), mois: (m % 12) + 1);
      });

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    // Les quatre prochains jours habituels.
    final proches = <String>[];
    var x = widget.aujourdhui;
    for (var i = 0; i < 60 && proches.length < 4; i++) {
      if (jourSemaine(x) == widget.jourHabituel) proches.add(x);
      x = decalerJour(x, 1);
    }
    final premier = isoDe(_mois.annee, _mois.mois, 1);
    final decalage = jourSemaine(premier) - 1;
    final nbJours = joursEntre(premier, isoDe(_mois.annee, _mois.mois + 1, 1));
    const initiales = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    Widget jour(int n) {
      final iso = isoDe(_mois.annee, _mois.mois, n);
      final choisi = iso == widget.date;
      final habituel = jourSemaine(iso) == widget.jourHabituel;
      final aujourdhui = iso == widget.aujourdhui;
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: choisi
              ? d.or
              : (habituel ? d.or.withValues(alpha: 0.14) : Colors.transparent),
          shape: CircleBorder(
              side: aujourdhui && !choisi
                  ? BorderSide(color: d.or)
                  : BorderSide.none),
          child: InkWell(
            key: ValueKey('jour_$iso'),
            customBorder: const CircleBorder(),
            onTap: () => Navigator.pop(context, iso),
            child: Center(
              child: Text('$n',
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 15,
                      fontWeight: habituel || choisi
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: choisi ? Colors.black : d.texte)),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in proches)
                  ActionChip(
                    key: ValueKey('proche_$p'),
                    avatar: const Icon(Icons.event_rounded, size: 18),
                    label: Text(
                        '${nomDuJour(jourSemaine(p)).substring(0, 3)}. ${dateAbregee(p)}'),
                    onPressed: () => Navigator.pop(context, p),
                  ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                IconButton(
                    tooltip: t.t('notes.mois_precedent'),
                    onPressed: () => _decaler(-1),
                    icon: const Icon(Icons.chevron_left_rounded)),
                Expanded(
                  child: Text('${nomDuMois(_mois.mois)} ${_mois.annee}',
                      key: const ValueKey('mois_affiche'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: kPoliceTexte,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: d.texte)),
                ),
                IconButton(
                    key: const ValueKey('mois_suivant'),
                    tooltip: t.t('notes.mois_suivant'),
                    onPressed: () => _decaler(1),
                    icon: const Icon(Icons.chevron_right_rounded)),
              ]),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.15,
                children: [
                  for (final (i, l) in initiales.indexed)
                    Center(
                      child: Text(l,
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: i + 1 == widget.jourHabituel
                                  ? d.titre
                                  : d.texteSecondaire)),
                    ),
                  for (var i = 0; i < decalage; i++) const SizedBox.shrink(),
                  for (var n = 1; n <= nbJours; n++) jour(n),
                ],
              ),
            ]),
      ),
    );
  }
}
