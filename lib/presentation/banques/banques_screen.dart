import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../domain/repositories/catalog_store.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../reglages/editeur_catalogue_screen.dart';
import '../theme/destiny_theme.dart';

/// Le nom d'une banque (`banques.emotions` → « Émotions »).
String nomBanque(BuildContext context, String cle) {
  final t = context.textes;
  final nom = t.t('banques.noms.${cle.replaceAll('.', '_')}');
  return nom.isEmpty ? cle : nom;
}

/// Les banques : les prénoms, les relations, les métiers et tout ce que
/// tirent les exercices. Chacune a son bouton « Tirer », et on peut y
/// ajouter des éléments sans toucher au code.
class BanquesScreen extends StatelessWidget {
  const BanquesScreen({super.key, this.catalogue, this.banques});

  /// Pour modifier les métiers d'un lieu (l'éditeur des lieux).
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
            for (final cle in ['relations.famille', 'relations.amis', 'relations.collegues'])
              entree(cle, Icons.diversity_3_outlined),
            if (catalogue != null)
              ElementListe(
                key: const ValueKey('banque_metiers_lieux'),
                titre: t.t('banques.metiers_lieux'),
                sousTitre: t.t('banques.metiers_lieux_aide'),
                devant: const Icon(Icons.work_outline_rounded),
                onTap: () => ouvrir(EditeurCatalogueScreen(catalogue: catalogue!)),
              ),
            entree('metiers_generiques', Icons.work_outline_rounded),
          ]),
          SectionDestiny(titre: t.t('banques.section_exercices'), enfants: [
            for (final id in store.banquesExercices) entree('banques.$id', Icons.style_outlined),
          ]),
        ],
      ),
    );
  }
}

/// Une banque : un tirage, la liste, et ce qu'on y ajoute (ce qu'on a
/// ajouté peut être retiré).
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

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final contenu = _store.contenu(widget.cle);
        final ajouts = _store.ajoutsDe(widget.cle).toSet();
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
              for (final x in contenu)
                Row(children: [
                  Expanded(child: Puce(x)),
                  if (ajouts.contains(x))
                    IconButton(
                      tooltip: t.t('banques.retirer'),
                      icon: Icon(Icons.close_rounded, color: c.texteSecondaire),
                      onPressed: () => _store.retirer(widget.cle, x),
                    ),
                ]),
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
  const TirageBanque({super.key, required this.cle, this.banques, this.avecTitre = true, this.hasard});

  final String cle;
  final BanquesStore? banques;
  final bool avecTitre;
  final Random? hasard;

  @override
  State<TirageBanque> createState() => _TirageBanqueState();
}

class _TirageBanqueState extends State<TirageBanque> {
  late final BanquesStore _store = widget.banques ?? BanquesStore.instance;
  late final Random _rng = widget.hasard ?? Random();
  String? _tire;

  void _tirer() {
    final l = _store.contenu(widget.cle);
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
