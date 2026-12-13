import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../domain/repositories/catalog_store.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'relations_screen.dart';
import 'situations_screen.dart';

/// Le nom d'une banque (`banques.emotions` → « Émotions »).
String nomBanque(BuildContext context, String cle) {
  final t = context.textes;
  final nom = t.t('banques.noms.${cle.replaceAll('.', '_')}');
  return nom.isEmpty ? cle : nom;
}

/// Les banques : les prénoms, les relations, les rôles et les situations des
/// lieux, et tout ce que tirent les exercices. Tout se modifie ici, sans
/// toucher au code.
class BanquesScreen extends StatelessWidget {
  const BanquesScreen({super.key, this.catalogue, this.banques});

  /// Pour modifier les rôles et les situations d'un lieu.
  final CatalogStore? catalogue;
  final BanquesStore? banques;

  @override
  Widget build(BuildContext context) {
    final store = banques ?? BanquesStore.instance;
    store.charger();
    final t = context.textes;
    void ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    Widget entree(String cle, IconData icone) => ElementListe(
          key: ValueKey('banque_$cle'),
          titre: nomBanque(context, cle),
          sousTitre: t.t('banques.nombre', {'n': '${store.contenu(cle).length}'}),
          devant: Icon(icone),
          onTap: () => ouvrir(BanqueScreen(cle: cle, banques: store)),
        );
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => PageDestiny(
        titre: t.t('banques.titre'),
        enfants: [
          Paragraphe(t.t('banques.aide')),
          SectionDestiny(titre: t.t('banques.section_roles'), enfants: [
            for (final cle in ['prenoms.feminins', 'prenoms.masculins', 'prenoms.mixtes']) entree(cle, Icons.badge_outlined),
            for (final type in TypeRelation.values)
              ElementListe(
                key: ValueKey('banque_relations.${type.name}'),
                titre: t.t('banques.noms.relations_${type.name}'),
                sousTitre: t.t('banques.nombre', {'n': '${store.banque.relationsDe(type).length}'}),
                devant: const Icon(Icons.diversity_3_outlined),
                onTap: () => ouvrir(RelationsScreen(type: type, banques: store)),
              ),
            if (catalogue != null)
              ElementListe(
                key: const ValueKey('banque_roles_situations'),
                titre: t.t('banques.roles_situations'),
                sousTitre: t.t('banques.roles_situations_aide'),
                devant: const Icon(Icons.place_outlined),
                onTap: () => ouvrir(RolesSituationsScreen(catalogue: catalogue!, banques: store)),
              ),
            entree('roles_secours', Icons.work_outline_rounded),
            entree('roles_feminins', Icons.female_rounded),
          ]),
          SectionDestiny(titre: t.t('banques.section_exercices'), enfants: [
            for (final id in store.banquesExercices) entree('banques.$id', Icons.style_outlined),
          ]),
        ],
      ),
    );
  }
}

/// Une banque : un tirage, la liste, et de quoi ajouter, modifier ou retirer
/// un élément ; « Rétablir » rend la liste de l'appli.
class BanqueScreen extends StatefulWidget {
  const BanqueScreen({super.key, required this.cle, this.banques});

  final String cle;
  final BanquesStore? banques;

  @override
  State<BanqueScreen> createState() => _BanqueScreenState();
}

class _BanqueScreenState extends State<BanqueScreen> {
  late final BanquesStore _store = widget.banques ?? BanquesStore.instance;
  final _champ = TextEditingController();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _ajouter() async {
    final v = _champ.text.trim();
    if (v.isEmpty) return;
    await _store.ajouter(widget.cle, v);
    _champ.clear();
  }

  Future<void> _modifier(String ancien) async {
    final t = context.textes;
    final ctrl = TextEditingController(text: ancien);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.t('banques.modifier')),
        content: TextField(
          key: const ValueKey('banque_modifier_champ'),
          controller: ctrl,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t.t('roles.annuler'))),
          FilledButton(
              key: const ValueKey('banque_modifier_valider'),
              onPressed: () => Navigator.of(ctx).pop(ctrl.text),
              child: Text(t.t('roles.valider'))),
        ],
      ),
    );
    if (v != null) await _store.modifier(widget.cle, ancien, v);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final contenu = _store.contenu(widget.cle);
        return PageDestiny(
          titre: nomBanque(context, widget.cle),
          enfants: [
            TirageBanque(cle: widget.cle, banques: _store, avecTitre: false),
            SectionDestiny(titre: t.t('banques.ajouter'), enfants: [
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('banque_champ'),
                    controller: _champ,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(hintText: t.t('banques.ajouter_aide')),
                    onSubmitted: (_) => _ajouter(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('banque_ajouter'),
                  onPressed: _ajouter,
                  child: Text(t.t('banques.ajouter_bouton')),
                ),
              ]),
            ]),
            SectionDestiny(titre: t.t('banques.contenu', {'n': '${contenu.length}'}), enfants: [
              for (final (i, x) in contenu.indexed)
                Row(children: [
                  Expanded(child: Puce(x)),
                  if (_store.banque.niveauDe(widget.cle.replaceFirst('banques.', ''), x) case final n
                      when n.isNotEmpty)
                    Text(t.t('banques.niveaux.$n'),
                        style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13, color: c.texteSecondaire)),
                  IconButton(
                    key: ValueKey('banque_modifier_$i'),
                    tooltip: t.t('banques.modifier'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.edit_outlined, size: 20, color: c.texteSecondaire),
                    onPressed: () => _modifier(x),
                  ),
                  IconButton(
                    key: ValueKey('banque_retirer_$i'),
                    tooltip: t.t('banques.retirer'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, color: c.texteSecondaire),
                    onPressed: () => _store.retirer(widget.cle, x),
                  ),
                ]),
              if (_store.modifiee(widget.cle))
                TextButton.icon(
                  key: const ValueKey('banque_retablir'),
                  onPressed: () => _store.retablir(widget.cle),
                  icon: const Icon(Icons.restore_rounded),
                  label: Text(t.t('banques.retablir')),
                ),
            ]),
          ],
        );
      },
    );
  }
}

/// Le bouton « Tirer » d'une banque, et ce qu'il a tiré (jamais deux fois
/// de suite la même chose).
class TirageBanque extends StatefulWidget {
  const TirageBanque({
    super.key,
    required this.cle,
    this.banques,
    this.avecTitre = true,
    this.hasard,
    this.niveauParDefaut = '',
  });

  final String cle;
  final BanquesStore? banques;
  final bool avecTitre;
  final Random? hasard;

  /// Pour une banque graduée (les émotions) : le niveau choisi au départ
  /// (`leger` à l'acte 1 ; vide : tous les niveaux).
  final String niveauParDefaut;

  /// Les niveaux d'une banque graduée, du plus léger au plus fort.
  static const List<String> niveaux = ['leger', 'moyen', 'fort'];

  @override
  State<TirageBanque> createState() => _TirageBanqueState();
}

class _TirageBanqueState extends State<TirageBanque> {
  late final BanquesStore _store = widget.banques ?? BanquesStore.instance;
  late final Random _rng = widget.hasard ?? Random();
  late String _niveau = widget.niveauParDefaut;
  String? _tire;

  String get _banque => widget.cle.startsWith('banques.') ? widget.cle.substring(8) : '';
  bool get _graduee => _store.banque.niveaux[_banque]?.isNotEmpty ?? false;

  /// Ce qu'on peut tirer : toute la banque, ou le niveau choisi.
  List<String> get _source {
    final l = _store.contenu(widget.cle);
    if (!_graduee || _niveau.isEmpty) return l;
    return [for (final x in l) if (_store.banque.niveauDe(_banque, x) == _niveau) x];
  }

  void _tirer() {
    final l = _source;
    if (l.isEmpty) return;
    final autres = [for (final x in l) if (x != _tire) x];
    final source = autres.isEmpty ? l : autres;
    setState(() => _tire = source[_rng.nextInt(source.length)]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: decorCarte(c, rayon: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.avecTitre)
          Text(nomBanque(context, widget.cle).toUpperCase(),
              style: TextStyle(
                  fontFamily: kPoliceTexte,
                  fontSize: 12.5,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: c.titre)),
        if (_graduee)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 8, runSpacing: 6, alignment: WrapAlignment.center, children: [
              for (final n in ['', ...TirageBanque.niveaux])
                ChoiceChip(
                  key: ValueKey('niveau_${widget.cle}_${n.isEmpty ? 'tous' : n}'),
                  label: Text(t.t('banques.niveaux.${n.isEmpty ? 'tous' : n}')),
                  selected: _niveau == n,
                  onSelected: (_) => setState(() => _niveau = n),
                ),
            ]),
          ),
        if (_tire != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_tire!,
                key: ValueKey('tire_${widget.cle}'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w800, color: c.texte)),
          ),
        const SizedBox(height: 6),
        FilledButton.tonalIcon(
          key: ValueKey('tirer_${widget.cle}'),
          onPressed: _tirer,
          icon: const Icon(Icons.shuffle_rounded),
          label: Text(t.t('banques.tirer')),
        ),
      ]),
    );
  }
}
