import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/roles/banques_store.dart';
import '../../domain/entities/location.dart';
import '../../domain/repositories/catalog_store.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';

/// Les lieux, leurs rôles et leurs situations : un lieu dont une paire de
/// rôles n'a pas de situation est signalé.
class RolesSituationsScreen extends StatefulWidget {
  const RolesSituationsScreen({super.key, required this.catalogue, this.banques});

  final CatalogStore catalogue;
  final BanquesStore? banques;

  @override
  State<RolesSituationsScreen> createState() => _RolesSituationsScreenState();
}

class _RolesSituationsScreenState extends State<RolesSituationsScreen> {
  late final BanquesStore _store = widget.banques ?? BanquesStore.instance;
  final Random _rng = Random();
  List<Location>? _lieux;
  String? _tire;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final l = await widget.catalogue.getLocations();
    if (mounted) setState(() => _lieux = l);
  }

  Future<void> _ouvrir(Location l) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => LieuSituationsScreen(lieu: l, catalogue: widget.catalogue, banques: _store)));
    await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final lieux = _lieux;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) => PageDestiny(
        titre: t.t('banques.roles_situations'),
        enfants: [
          Paragraphe(t.t('banques.roles_situations_aide')),
          if (lieux == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            if (_tire != null)
              Text(_tire!,
                  key: const ValueKey('lieu_tire'),
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w800, color: c.texte)),
            FilledButton.tonalIcon(
              key: const ValueKey('tirer_un_lieu'),
              onPressed: lieux.isEmpty ? null : () => setState(() => _tire = lieux[_rng.nextInt(lieux.length)].name),
              icon: const Icon(Icons.casino_outlined),
              label: Text(t.t('roles.tirer_lieu')),
            ),
            const SizedBox(height: 12),
            for (final l in lieux)
              ElementListe(
                key: ValueKey('situations_${l.id}'),
                titre: l.name,
                sousTitre: t.t('banques.lieu_resume', {
                  'roles': '${l.roles.length}',
                  'situations': '${pairesDe(l.roles).length - _store.banque.pairesSansSituation(l.name, l.roles).length}',
                }),
                apres: switch (_store.banque.pairesSansSituation(l.name, l.roles).length) {
                  0 => null,
                  final n => _Manque(texte: t.t('banques.a_ecrire', {'n': '$n'})),
                },
                onTap: () => _ouvrir(l),
              ),
          ],
        ],
      ),
    );
  }
}

class _Manque extends StatelessWidget {
  const _Manque({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: c.or, width: 1.5)),
      child: Text(texte,
          style: TextStyle(fontFamily: kPoliceTexte, fontSize: 12.5, fontWeight: FontWeight.w700, color: c.texte)),
    );
  }
}

/// Un lieu : ses rôles (ajouter, renommer, retirer) et la situation de
/// chaque paire, celles qui manquent en tête.
class LieuSituationsScreen extends StatefulWidget {
  const LieuSituationsScreen({super.key, required this.lieu, required this.catalogue, this.banques});

  final Location lieu;
  final CatalogStore catalogue;
  final BanquesStore? banques;

  @override
  State<LieuSituationsScreen> createState() => _LieuSituationsScreenState();
}

class _LieuSituationsScreenState extends State<LieuSituationsScreen> {
  late final BanquesStore _store = widget.banques ?? BanquesStore.instance;
  late Location _lieu = widget.lieu;

  List<String> get _roles => _lieu.roles;

  Future<String?> _demander(String titre, {String valeur = '', int lignes = 1}) {
    final t = context.textes;
    final ctrl = TextEditingController(text: valeur);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titre),
        content: TextField(
          key: const ValueKey('champ_texte'),
          controller: ctrl,
          autofocus: true,
          minLines: lignes,
          maxLines: lignes == 1 ? 1 : 6,
          textCapitalization: lignes == 1 ? TextCapitalization.none : TextCapitalization.sentences,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t.t('roles.annuler'))),
          FilledButton(
              key: const ValueKey('champ_valider'),
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: Text(t.t('roles.valider'))),
        ],
      ),
    );
  }

  Future<void> _enregistrer(List<String> roles) async {
    final l = _lieu.copyWith(roles: roles);
    await widget.catalogue.saveLocation(l);
    if (mounted) setState(() => _lieu = l);
  }

  Future<void> _ajouter() async {
    final r = await _demander(context.textes.t('banques.role_ajouter'));
    if (r == null || r.isEmpty || _roles.contains(r)) return;
    await _enregistrer([..._roles, r]);
  }

  Future<void> _renommer(String ancien) async {
    final r = await _demander(context.textes.t('banques.role_modifier'), valeur: ancien);
    if (r == null || r.isEmpty || r == ancien || _roles.contains(r)) return;
    // Les situations suivent le rôle.
    await _store.renommerRole(_lieu.name, ancien, r, _roles);
    await _enregistrer([for (final x in _roles) x == ancien ? r : x]);
  }

  Future<void> _ecrire(String a, String b) async {
    final texte = await _demander(
      context.textes.t('banques.paire', {'a': a, 'b': b}),
      valeur: _store.banque.situation(_lieu.name, a, b),
      lignes: 3,
    );
    if (texte == null) return;
    await _store.ecrireSituation(_lieu.name, a, b, texte);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('banques.$x', v);
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final manquent = _store.banque.pairesSansSituation(_lieu.name, _roles);
        final ecrites = [for (final p in pairesDe(_roles)) if (!manquent.contains(p)) p];
        Widget paire((String, String) p) {
          final s = _store.banque.situation(_lieu.name, p.$1, p.$2);
          return ElementListe(
            key: ValueKey('paire_${clePaire(p.$1, p.$2)}'),
            titre: k('paire', {'a': p.$1, 'b': p.$2}),
            sousTitre: s.isEmpty ? k('situation_a_ecrire') : s,
            apres: Icon(s.isEmpty ? Icons.add_rounded : Icons.edit_outlined, size: 20, color: c.texteSecondaire),
            onTap: () => _ecrire(p.$1, p.$2),
          );
        }

        return PageDestiny(
          titre: _lieu.name,
          enfants: [
            SectionDestiny(titre: k('roles_du_lieu', {'n': '${_roles.length}'}), espace: 4, enfants: [
              for (final (i, r) in _roles.indexed)
                Row(children: [
                  Expanded(
                    child: Text(r,
                        style: TextStyle(
                            fontFamily: kPoliceTexte, fontSize: 16, fontWeight: FontWeight.w600, color: c.texte)),
                  ),
                  IconButton(
                    key: ValueKey('role_renommer_$i'),
                    tooltip: k('role_modifier'),
                    onPressed: () => _renommer(r),
                    icon: Icon(Icons.edit_outlined, color: c.texteSecondaire),
                  ),
                  IconButton(
                    key: ValueKey('role_retirer_$i'),
                    tooltip: k('retirer'),
                    onPressed: _roles.length > 1 ? () => _enregistrer([for (final x in _roles) if (x != r) x]) : null,
                    icon: Icon(Icons.close_rounded, color: c.texteSecondaire),
                  ),
                ]),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                key: const ValueKey('role_ajouter'),
                onPressed: _ajouter,
                icon: const Icon(Icons.add_rounded),
                label: Text(k('role_ajouter')),
              ),
            ]),
            if (manquent.isNotEmpty)
              SectionDestiny(titre: k('situations_manquent', {'n': '${manquent.length}'}), enfants: [
                Paragraphe(k('situations_manquent_aide'), key: const ValueKey('situations_manquent')),
                for (final p in manquent) paire(p),
              ]),
            SectionDestiny(titre: k('situations', {'n': '${ecrites.length}'}), enfants: [
              for (final p in ecrites) paire(p),
            ]),
          ],
        );
      },
    );
  }
}
