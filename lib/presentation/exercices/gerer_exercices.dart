import 'dart:convert';

import 'package:flutter/material.dart';

import '../../application/exercices/exercices_perso_store.dart';
import '../../application/notes/acces_admin.dart';
import '../../domain/entities/exercice.dart';
import '../../domain/exercices/exercices_perso.dart';
import '../../domain/exercices/rangement.dart';
import '../../domain/notes/depot_notes.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import '../../infrastructure/datasources/exercices_source.dart';
import 'destiny/exercices_destiny_section.dart';
import 'repertoire_exercices.dart';

/// Les exercices de la troupe (accès admin) : en ajouter, en modifier, en
/// retirer. Tout part dans `donnees/exercices.json` sur GitHub : toute la
/// troupe les a au prochain lancement, sans republier l'appli.
class GererExercicesScreen extends StatefulWidget {
  const GererExercicesScreen({
    required this.acces,
    required this.carnet,
    required this.destiny,
    this.store,
    super.key,
  });

  final AccesAdmin acces;
  final CarnetExercices carnet;
  final ContexteExercicesDestiny destiny;
  final ExercicesPersoStore? store;

  @override
  State<GererExercicesScreen> createState() => _GererExercicesScreenState();
}

class _GererExercicesScreenState extends State<GererExercicesScreen> {
  late CarnetExercices _carnet = widget.carnet;
  late final ExercicesPersoStore _store = widget.store ?? ExercicesPersoStore.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_recharger);
  }

  // Un exercice enregistré : le menu se refait aussitôt.
  void _recharger() => chargerCarnetExercices(ajouts: _store.ajouts).then((c) {
        if (mounted) setState(() => _carnet = c);
      });

  @override
  void dispose() {
    _store.removeListener(_recharger);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _VueGerer(
        acces: widget.acces,
        carnet: _carnet,
        repertoire: RepertoireExercices.construire(context, carnet: _carnet, destiny: widget.destiny),
        store: _store,
      );
}

class _VueGerer extends StatelessWidget {
  const _VueGerer({
    required this.acces,
    required this.repertoire,
    required this.carnet,
    this.store,
  });

  final AccesAdmin acces;
  final RepertoireExercices repertoire;
  final CarnetExercices carnet;
  final ExercicesPersoStore? store;

  ExercicesPersoStore get _store => store ?? ExercicesPersoStore.instance;

  /// La place d'un exercice dans le menu : « catégorie/sous-catégorie ».
  String? _placeDe(String id) {
    for (final c in repertoire.categories) {
      for (final s in c.sousCategories) {
        if (s.exercices.any((p) => p.id == id)) return '${c.id}/${s.id}';
      }
    }
    return null;
  }

  /// L'exercice tel qu'on le modifie : celui de la troupe s'il existe, sinon
  /// celui de l'appli.
  Map<String, dynamic> _depart(EntreeExercice e) {
    final duCarnet = carnet.exercices.where((x) => x.id == e.id).firstOrNull;
    final ex = e.explication;
    final minutes = minutesDuree(e.duree).first;
    return {
      'id': e.id,
      'nom': duCarnet?.nom ?? e.titre,
      'consigne': duCarnet?.consigne ?? e.but,
      'duree': duCarnet?.reglageMinuteur.dureeS ?? minutes * 60,
      'place': _placeDe(e.id),
      'travaille': [for (final c in e.travaille) c.id],
      'explication': {
        'but': ex?.but ?? e.but,
        'joueurs': ex?.joueurs ?? e.joueurs,
        'etapes': ex?.etapes ?? const <String>[],
        'astuce': ex?.astuce ?? '',
      },
    };
  }

  /// Ce que la troupe a déjà changé de cet exercice.
  Map<String, dynamic>? _perso(String id) {
    for (final x in _store.ajouts?['exercices'] as List? ?? const []) {
      if (x is Map && x['id'] == id) return Map<String, dynamic>.from(x);
    }
    return null;
  }

  Future<void> _editer(BuildContext context, Map<String, dynamic> exercice, {required bool nouveau}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => EditionExerciceScreen(
          perso: _perso('${exercice['id']}'),
          acces: acces,
          store: _store,
          exercice: exercice,
          nouveau: nouveau,
          rangement: carnet.rangement,
          categories: repertoire.categories,
          idsPris: {for (final e in repertoire.toutes) e.id},
          dansLAppli: !nouveau && !carnet.rangement.ajouts.contains('${exercice['id']}'),
        ),
      ));

  Future<void> _choisirExistant(BuildContext context) async {
    final e = await showModalBottomSheet<EntreeExercice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FeuilleExistant(repertoire: repertoire),
    );
    if (e != null && context.mounted) await _editer(context, _depart(e), nouveau: false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.perso.$x', v);
    return Scaffold(
      appBar: AppBar(title: Text(k('titre'))),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final ajoutes = [for (final x in _store.ajouts?['exercices'] as List? ?? const []) if (x is Map) x];
          final retires = [for (final x in _store.ajouts?['retires'] as List? ?? const []) if (x is String) x];
          final petit = TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: d.texteSecondaire);
          Widget titre(String x) => Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
                child: Text(x.toUpperCase(),
                    style: TextStyle(
                        fontFamily: kPoliceTexte,
                        fontSize: 12.5,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                        color: d.texteSecondaire)),
              );
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
            for (final e in <Widget>[
              Text(k('aide'), style: petit),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('nouvel_exercice'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => _editer(context, {'place': 'echauffer'}, nouveau: true),
                    icon: const Icon(Icons.add_rounded),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(k('nouveau'))),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('modifier_existant'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => _choisirExistant(context),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(k('modifier'))),
                  ),
                ),
              ]),
              titre(k('ajoutes', {'n': '${ajoutes.length}'})),
              if (ajoutes.isEmpty) Text(k('aucun'), style: petit),
              for (final x in ajoutes)
                _Ligne(
                  cle: 'perso_${x['id']}',
                  icone: carnet.rangement.ajouts.contains('${x['id']}') ? Icons.fiber_new_rounded : Icons.edit_note_rounded,
                  titre: repertoire.entree('${x['id']}')?.titre ?? '${x['nom'] ?? x['id']}',
                  detail: switch (repertoire.entree('${x['id']}')) {
                    final e? => [e.duree, e.sousCategorie].where((v) => v.isNotEmpty).join(' · '),
                    null => '',
                  },
                  onTap: () => _editer(
                      context,
                      switch (repertoire.entree('${x['id']}')) {
                        final e? => _depart(e),
                        null => Map<String, dynamic>.from(x),
                      },
                      nouveau: false),
                ),
              if (retires.isNotEmpty) ...[
                titre(k('retires', {'n': '${retires.length}'})),
                for (final id in retires)
                  _Ligne(
                    cle: 'retire_$id',
                    icone: Icons.visibility_off_outlined,
                    titre: repertoire.entree(id)?.titre ?? id,
                    detail: '',
                    action: TextButton(
                      key: ValueKey('remettre_$id'),
                      onPressed: () => _enregistrer(context, acces, _store, (a) => sansExercice(a, id),
                          message: 'donnees: exercice $id remis'),
                      child: Text(k('remettre')),
                    ),
                  ),
              ],
            ])
              Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: e)),
          ]);
        },
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.cle, required this.icone, required this.titre, required this.detail, this.onTap, this.action});

  final String cle;
  final IconData icone;
  final String titre;
  final String detail;
  final VoidCallback? onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: decorCarte(d),
        child: ListTile(
          key: ValueKey(cle),
          onTap: onTap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Icon(icone, color: d.titre),
          title: Text(titre,
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 15.5, fontWeight: FontWeight.w700, color: d.texte)),
          subtitle: detail.isEmpty
              ? null
              : Text(detail, style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: d.texteSecondaire)),
          trailing: action ?? (onTap == null ? null : Icon(Icons.chevron_right_rounded, color: d.texteSecondaire)),
        ),
      ),
    );
  }
}

/// Choisir l'exercice à modifier : une recherche, puis la liste.
class _FeuilleExistant extends StatefulWidget {
  const _FeuilleExistant({required this.repertoire});

  final RepertoireExercices repertoire;

  @override
  State<_FeuilleExistant> createState() => _FeuilleExistantState();
}

class _FeuilleExistantState extends State<_FeuilleExistant> {
  String _recherche = '';

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    final r = widget.repertoire;
    final liste = _recherche.trim().isEmpty
        ? [
            for (final c in r.categories)
              for (final s in c.sousCategories) ...r.de(s),
          ]
        : r.chercher(_recherche);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(children: [
            TextField(
              key: const ValueKey('perso_recherche'),
              autofocus: false,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: t.t('exercices.menu.chercher'),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _recherche = v),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView(children: [
                for (final e in liste)
                  ListTile(
                    key: ValueKey('existant_${e.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.titre,
                        style: TextStyle(
                            fontFamily: kPoliceTexte, fontSize: 15, fontWeight: FontWeight.w700, color: d.texte)),
                    subtitle: Text('${e.categorie} · ${e.sousCategorie}',
                        style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5, color: d.texteSecondaire)),
                    onTap: () => Navigator.pop(context, e),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Depuis une séance : créer l'exercice qui manque au catalogue, avec sa
/// règle. Rend son nom une fois enregistré (sinon null).
Future<String?> creerExercicePourSeance(
  BuildContext context, {
  required AccesAdmin acces,
  required CarnetExercices carnet,
  required RepertoireExercices repertoire,
  String nom = '',
  bool echauffement = false,
  ExercicesPersoStore? store,
}) =>
    Navigator.of(context).push<String>(MaterialPageRoute<String>(
      builder: (_) => EditionExerciceScreen(
        acces: acces,
        store: store ?? ExercicesPersoStore.instance,
        exercice: {'nom': nom, 'place': echauffement ? 'echauffer' : 'scene'},
        nouveau: true,
        rangement: carnet.rangement,
        categories: repertoire.categories,
        idsPris: {for (final e in repertoire.toutes) e.id},
      ),
    ));

/// Enregistre un changement des exercices de la troupe, avec un message.
Future<bool> _enregistrer(
  BuildContext context,
  AccesAdmin acces,
  ExercicesPersoStore store,
  Map<String, dynamic> Function(Map<String, dynamic>? actuels) changement, {
  required String message,
}) async {
  final t = context.textes;
  final messager = ScaffoldMessenger.of(context);
  final depot = acces.depotDonnees;
  if (depot == null) return false;
  try {
    await store.modifier(depot, changement, message: message);
    messager.showSnackBar(SnackBar(content: Text(t.t('exercices.perso.enregistre'))));
    return true;
  } on AccesRefuse {
    messager.showSnackBar(SnackBar(content: Text(t.t('exercices.perso.erreur_acces'))));
  } catch (_) {
    messager.showSnackBar(SnackBar(content: Text(t.t('exercices.perso.erreur_reseau'))));
  }
  return false;
}

/// Un exercice, sur un téléphone : son nom, sa place dans le menu, sa durée,
/// la consigne et l'explication. Enregistré dans les exercices de la troupe.
class EditionExerciceScreen extends StatefulWidget {
  const EditionExerciceScreen({
    required this.acces,
    required this.store,
    required this.exercice,
    required this.rangement,
    required this.categories,
    this.perso,
    this.nouveau = false,
    this.dansLAppli = false,
    this.idsPris = const {},
    super.key,
  });

  final AccesAdmin acces;
  final ExercicesPersoStore store;
  final Map<String, dynamic> exercice;
  final RangementExercices rangement;
  final List<CategorieExercices> categories;

  /// Ce que la troupe avait déjà changé (gardé tel quel).
  final Map<String, dynamic>? perso;
  final bool nouveau;

  /// Il existe dans l'appli : on peut revenir à l'original ou le retirer.
  final bool dansLAppli;
  final Set<String> idsPris;

  @override
  State<EditionExerciceScreen> createState() => _EditionExerciceScreenState();
}

class _EditionExerciceScreenState extends State<EditionExerciceScreen> {
  late final Map<String, dynamic> x = widget.exercice;
  late final Map<String, dynamic> ex = Map<String, dynamic>.from(x['explication'] as Map? ?? const {});
  late final _nom = TextEditingController(text: '${x['nom'] ?? ''}');
  late final _minutes = TextEditingController(
      text: x['duree'] is num ? _minutesTexte((x['duree'] as num).toDouble() / 60) : '');
  late final _consigne = TextEditingController(text: '${x['consigne'] ?? ''}');
  late final _but = TextEditingController(text: '${ex['but'] ?? ''}');
  late final _joueurs = TextEditingController(text: '${ex['joueurs'] ?? ''}');
  late final _etapes =
      TextEditingController(text: [for (final e in ex['etapes'] as List? ?? const []) '$e'].join('\n'));
  late final _astuce = TextEditingController(text: '${ex['astuce'] ?? ''}');
  late String? _place = _placeValide(x['place']);
  late final Set<String> _travaille = {for (final c in x['travaille'] as List? ?? const []) '$c'};
  bool _envoi = false;

  static String _minutesTexte(double m) => m == m.roundToDouble() ? '${m.round()}' : '$m'.replaceAll('.', ',');

  String? _placeValide(Object? p) {
    final places = _places().map((e) => e.$1).toSet();
    if (p is String && places.contains(p)) return p;
    if (p is String) {
      for (final q in places) {
        if (q.startsWith('$p/')) return q;
      }
    }
    return places.isEmpty ? null : places.first;
  }

  List<(String, String)> _places() => [
        for (final c in widget.categories)
          if (c.id != 'autres')
            for (final s in c.sousCategories) ('${c.id}/${s.id}', '${c.nom} · ${s.nom}'),
      ];

  @override
  void dispose() {
    for (final c in [_nom, _minutes, _consigne, _but, _joueurs, _etapes, _astuce]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _id {
    final id = '${x['id'] ?? ''}';
    if (id.isNotEmpty) return id;
    var base = idDepuisNom(_nom.text), n = base, i = 2;
    while (widget.idsPris.contains(n)) {
      n = '${base}_${i++}';
    }
    return n;
  }

  Future<void> _sauver() async {
    final t = context.textes;
    if (_nom.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.t('exercices.perso.nom_manquant'))));
      return;
    }
    final minutes = double.tryParse(_minutes.text.trim().replaceAll(',', '.'));
    final secondes = minutes == null ? null : (minutes * 60).round();
    final ancienne = x['duree'] is num ? (x['duree'] as num).toInt() : null;
    final id = _id;
    final etapes = [for (final l in _etapes.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
    final complet = <String, dynamic>{
      'id': id,
      'nom': _nom.text.trim(),
      'consigne': _consigne.text.trim(),
      if (secondes != null) 'duree': secondes,
      // Une nouvelle durée : le chrono suit.
      if (secondes != null && secondes != ancienne) 'minuteur': {'duree_s': secondes, 'tours': 1, 'pause_s': 0},
      if (!widget.dansLAppli && (_place ?? '').startsWith('echauffer')) 'categorie': 'Échauffement',
      if (_place != null) 'place': _place,
      'travaille': [for (final c in widget.rangement.competences) if (_travaille.contains(c.id)) c.id],
      'explication': {
        'but': _but.text.trim(),
        'joueurs': _joueurs.text.trim(),
        'etapes': etapes,
        'astuce': _astuce.text.trim(),
      },
    };
    final exercice = widget.dansLAppli ? _changements(complet) : complet;
    setState(() => _envoi = true);
    final ok = await _enregistrer(context, widget.acces, widget.store, (a) => avecExercice(a, exercice),
        message: 'donnees: exercice « ${complet['nom']} »');
    if (!mounted) return;
    if (ok) {
      // Le nom enregistré : une séance qui l'a demandé l'ajoute aussitôt.
      Navigator.of(context).pop('${complet['nom']}');
    } else {
      setState(() => _envoi = false);
    }
  }

  /// Pour un exercice de l'appli : seulement ce qui change (et ce que la
  /// troupe avait déjà changé), le reste suit les mises à jour de l'appli.
  Map<String, dynamic> _changements(Map<String, dynamic> complet) {
    final perso = widget.perso ?? const <String, dynamic>{};
    bool pareil(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);
    final sortie = <String, dynamic>{'id': complet['id']};
    for (final e in complet.entries) {
      if (e.key == 'id' || e.key == 'explication') continue;
      if (perso.containsKey(e.key) || !pareil(e.value, x[e.key])) sortie[e.key] = e.value;
    }
    final avant = perso['explication'] as Map? ?? const {};
    final explication = <String, dynamic>{
      for (final e in (complet['explication'] as Map<String, dynamic>).entries)
        if (avant.containsKey(e.key) || !pareil(e.value, ex[e.key])) e.key: e.value,
    };
    if (explication.isNotEmpty) sortie['explication'] = {...avant, ...explication};
    return sortie;
  }

  Future<void> _autre(String choix) async {
    final id = '${x['id'] ?? ''}';
    if (id.isEmpty) return;
    final retirer = choix == 'retirer';
    final ok = await _enregistrer(context, widget.acces, widget.store, (a) => sansExercice(a, id, retire: retirer),
        message: retirer ? 'donnees: exercice $id retiré' : 'donnees: exercice $id comme dans l\'appli');
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.perso.$x', v);
    final modifie = (widget.store.ajouts?['exercices'] as List? ?? const []).any((e) => e is Map && e['id'] == x['id']);
    Widget champ(String cle, TextEditingController c, String libelle,
            {int lignes = 1, TextInputType? clavier, String? aide, IconData? icone}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            key: ValueKey(cle),
            controller: c,
            minLines: lignes,
            maxLines: lignes == 1 ? 1 : lignes + 8,
            keyboardType: clavier,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: libelle,
              hintText: aide,
              alignLabelWithHint: true,
              isDense: true,
              prefixIcon: icone == null ? null : Icon(icone, size: 20),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nouveau ? k('nouveau') : k('modifier_titre')),
        actions: [
          if (!widget.nouveau)
            PopupMenuButton<String>(
              key: const ValueKey('perso_menu'),
              onSelected: _autre,
              itemBuilder: (_) => [
                if (modifie)
                  PopupMenuItem(
                      value: 'original',
                      key: const ValueKey('perso_original'),
                      child: Text(widget.dansLAppli ? k('original') : k('supprimer'))),
                if (widget.dansLAppli)
                  PopupMenuItem(value: 'retirer', key: const ValueKey('perso_retirer'), child: Text(k('retirer'))),
              ],
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const ValueKey('perso_enregistrer'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: _envoi ? null : _sauver,
            icon: const Icon(Icons.cloud_upload_outlined, size: 20),
            label: Text(k('enregistrer')),
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
        for (final e in <Widget>[
          champ('perso_nom', _nom, k('nom')),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              key: const ValueKey('perso_place'),
              initialValue: _place,
              isExpanded: true,
              decoration: InputDecoration(labelText: k('place'), isDense: true),
              items: [
                for (final (id, nom) in _places())
                  DropdownMenuItem(value: id, child: Text(nom, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _place = v),
            ),
          ),
          champ('perso_minutes', _minutes, k('minutes'),
              clavier: const TextInputType.numberWithOptions(decimal: true), icone: Icons.timer_outlined),
          champ('perso_consigne', _consigne, k('consigne'), lignes: 2),
          champ('perso_but', _but, k('but'), lignes: 2),
          champ('perso_joueurs', _joueurs, k('joueurs'), aide: k('joueurs_aide')),
          champ('perso_etapes', _etapes, k('etapes'), lignes: 4, aide: k('une_par_ligne')),
          champ('perso_astuce', _astuce, k('astuce'), lignes: 2),
          Text(k('travaille'),
              style: TextStyle(fontFamily: kPoliceTexte, fontSize: 14, fontWeight: FontWeight.w700, color: d.texte)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in widget.rangement.competences)
              FilterChip(
                key: ValueKey('perso_travaille_${c.id}'),
                avatar: Icon(iconeCompetence(c.id), size: 16, color: d.accent(couleurCompetence(c.id))),
                label: Text(c.nom),
                selected: _travaille.contains(c.id),
                onSelected: (v) => setState(() => v ? _travaille.add(c.id) : _travaille.remove(c.id)),
              ),
          ]),
        ])
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: e)),
      ]),
    );
  }
}
