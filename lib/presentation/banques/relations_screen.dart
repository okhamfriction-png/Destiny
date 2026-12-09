import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../roles/cartes_duos.dart';
import '../theme/destiny_theme.dart';

/// Les relations précises d'un type (famille ou amis) : en ajouter, en
/// modifier, en retirer. Chacune a deux côtés, au féminin et au masculin.
class RelationsScreen extends StatelessWidget {
  const RelationsScreen({super.key, required this.type, this.banques});

  final TypeRelation type;
  final BanquesStore? banques;

  Future<void> _editer(BuildContext context, BanquesStore store, [ModeleRelation? r]) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _EditeurRelation(store: store, type: type, relation: r),
      );

  @override
  Widget build(BuildContext context) {
    final store = banques ?? BanquesStore.instance;
    final t = context.textes;
    final c = context.destiny;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final liste = store.banque.relationsDe(type);
        return PageDestiny(
          titre: t.t('banques.noms.relations_${type.name}'),
          enfants: [
            Paragraphe(t.t('banques.relations_aide')),
            FilledButton.icon(
              key: const ValueKey('relation_ajouter'),
              onPressed: () => _editer(context, store),
              icon: const Icon(Icons.add_rounded),
              label: Text(t.t('banques.relation_ajouter')),
            ),
            const SizedBox(height: 12),
            for (final r in liste)
              ElementListe(
                key: ValueKey('relation_${r.id}'),
                titre: r.resume,
                sousTitre: '${r.phrase(coteA: true, feminin: true, nom: 'Julie', autre: 'Kevin')}.',
                apres: Icon(Icons.edit_outlined, size: 20, color: c.texteSecondaire),
                onTap: () => _editer(context, store, r),
              ),
            if (store.relationsModifiees)
              TextButton.icon(
                key: const ValueKey('relations_retablir'),
                onPressed: store.retablirRelations,
                icon: const Icon(Icons.restore_rounded),
                label: Text(t.t('banques.retablir')),
              ),
          ],
        );
      },
    );
  }
}

class _EditeurRelation extends StatefulWidget {
  const _EditeurRelation({required this.store, required this.type, this.relation});

  final BanquesStore store;
  final TypeRelation type;
  final ModeleRelation? relation;

  @override
  State<_EditeurRelation> createState() => _EditeurRelationState();
}

class _EditeurRelationState extends State<_EditeurRelation> {
  late final _champs = {
    for (final (cle, v) in [
      ('a_F', widget.relation?.a['F']),
      ('a_M', widget.relation?.a['M']),
      ('b_F', widget.relation?.b['F']),
      ('b_M', widget.relation?.b['M']),
    ])
      cle: TextEditingController(text: v ?? ''),
  };
  late TypeRelation _type = widget.relation?.type ?? widget.type;

  @override
  void dispose() {
    for (final c in _champs.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String cle) => _champs[cle]!.text.trim();

  /// Une case vide prend la forme d'à côté (« cousine » des deux côtés).
  ModeleRelation? _lire() {
    final aF = _v('a_F').isEmpty ? _v('a_M') : _v('a_F');
    final aM = _v('a_M').isEmpty ? _v('a_F') : _v('a_M');
    if (aF.isEmpty) return null;
    final bF = _v('b_F').isNotEmpty ? _v('b_F') : (_v('b_M').isNotEmpty ? _v('b_M') : aF);
    final bM = _v('b_M').isNotEmpty ? _v('b_M') : (_v('b_F').isNotEmpty ? _v('b_F') : aM);
    return ModeleRelation(
      id: widget.relation?.id ?? 'perso_${DateTime.now().microsecondsSinceEpoch}',
      type: _type,
      a: {'F': aF, 'M': aM},
      b: {'F': bF, 'M': bM},
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x) => t.t('banques.$x');
    Widget cote(String titre, String f, String m) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(titre, style: TextStyle(fontFamily: kPoliceTexte, fontWeight: FontWeight.w700, color: c.texte)),
            for (final (cle, libelle) in [(f, k('relation_f')), (m, k('relation_m'))])
              TextField(
                key: ValueKey('relation_$cle'),
                controller: _champs[cle],
                decoration: InputDecoration(labelText: libelle),
                onChanged: (_) => setState(() {}),
              ),
          ]),
        );
    final r = _lire();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(k(widget.relation == null ? 'relation_ajouter' : 'relation_modifier'),
              style: TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w900, color: c.titre)),
          const SizedBox(height: 10),
          SegmentedButton<TypeRelation>(
            segments: [
              for (final x in TypeRelation.values)
                ButtonSegment(value: x, label: Text(libelleTypeRelation(context, x))),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          cote(k('relation_cote_a'), 'a_F', 'a_M'),
          cote(k('relation_cote_b'), 'b_F', 'b_M'),
          if (r != null) ...[
            const SizedBox(height: 12),
            Puce('${r.phrase(coteA: true, feminin: true, nom: 'Julie', autre: 'Kevin')}.'),
            Puce('${r.phrase(coteA: false, feminin: false, nom: 'Kevin', autre: 'Julie')}.'),
          ],
          const SizedBox(height: 14),
          Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 8, children: [
            if (widget.relation != null)
              TextButton.icon(
                key: const ValueKey('relation_retirer'),
                onPressed: () {
                  widget.store.retirerRelation(widget.relation!.id);
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(k('retirer')),
              ),
            FilledButton(
              key: const ValueKey('relation_enregistrer'),
              onPressed: r == null
                  ? null
                  : () {
                      widget.store.enregistrerRelation(r);
                      Navigator.of(context).pop();
                    },
              child: Text(k('enregistrer')),
            ),
          ]),
        ]),
      ),
    );
  }
}
