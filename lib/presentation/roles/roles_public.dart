import 'package:flutter/material.dart';

import '../../application/roles/roles_controller.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'cartes_duos.dart';
import 'panneau_roles.dart' show CadenasRoles;

/// Au spectacle, les rôles donnés par le public : les cartes déjà remplies,
/// et le bouton qui guide l'animateur, duo par duo.
class PanneauRolesPublic extends StatelessWidget {
  const PanneauRolesPublic({super.key, required this.controleur, required this.rolesDuLieu});

  final RolesController controleur;
  final List<String> rolesDuLieu;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    return ListenableBuilder(
      listenable: controleur,
      builder: (context, _) {
        final r = controleur;
        final rempli = r.tirage.roles.any((x) => x.prenom.isNotEmpty || x.role.isNotEmpty);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (r.verrouille) const CadenasRoles() else Paragraphe(t.t('roles.public_aide')),
          if (rempli)
            CartesDuos(tirage: r.tirage, grand: false, lieuSansSituation: r.lieuSansSituation),
          if (!r.verrouille && !r.tirage.estVide)
            FilledButton.icon(
              key: const ValueKey('roles_public_ouvrir'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => RolesPublicScreen(controleur: r, rolesDuLieu: rolesDuLieu))),
              icon: const Icon(Icons.record_voice_over_rounded),
              label: Text(t.t(rempli ? 'roles.public_modifier' : 'roles.public_demander')),
            ),
          if (rempli)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                key: const ValueKey('roles_annonce'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => AnnonceRolesScreen(controleur: r))),
                icon: const Icon(Icons.campaign_outlined),
                label: Text(t.t('roles.annonce')),
              ),
            ),
        ]);
      },
    );
  }
}

/// L'animateur guidé, un duo à la fois : les 8 rôles du lieu, les deux
/// prénoms, la question au public en gros, et les deux boutons Famille et
/// Amis. La relation précise n'est pas demandée : l'appli en souffle une, en
/// petit, et c'est le comédien qui la dit.
class RolesPublicScreen extends StatefulWidget {
  const RolesPublicScreen({super.key, required this.controleur, required this.rolesDuLieu});

  final RolesController controleur;
  final List<String> rolesDuLieu;

  @override
  State<RolesPublicScreen> createState() => _RolesPublicScreenState();
}

class _RolesPublicScreenState extends State<RolesPublicScreen> {
  RolesController get r => widget.controleur;
  late final TireurRoles _tireur = TireurRoles(r.banque);
  late final List<TextEditingController> _prenoms = [
    for (final x in r.tirage.roles) TextEditingController(text: x.prenom),
  ];

  /// Le genre choisi à la main (sinon, deviné d'après le prénom, puis le
  /// rôle).
  final Map<int, bool> _genres = {};

  /// La relation soufflée, par duo. Elle n'est pas gardée : c'est le
  /// comédien qui la choisit.
  final Map<int, DuoTire> _idees = {};
  int _etape = 0;

  /// Le comédien qui reçoit le prochain rôle touché.
  int _cible = 0;

  List<String> get _roles => widget.rolesDuLieu.isEmpty ? r.banque.rolesSecours : widget.rolesDuLieu;
  int get _nbEtapes => (r.tirage.roles.length + 1) ~/ 2;

  @override
  void dispose() {
    for (final c in _prenoms) {
      c.dispose();
    }
    super.dispose();
  }

  void _ecrire(int i, {String? prenom, String? role, bool? feminin}) {
    if (feminin != null) _genres[i] = feminin;
    final avant = r.tirage.roles[i];
    final p = prenom ?? avant.prenom;
    final ro = role ?? avant.role;
    final f = _genres[i] ?? r.banque.genreDe(p) ?? (r.banque.estFeminin(ro) || avant.feminin);
    final t = r.tirage.copie(
      roles: [...r.tirage.roles]..[i] = RoleTire.accorde(r.banque, prenom: p, feminin: f, role: ro),
    );
    r.remplacer(_tireur.avecSituations(t, r.avecSituation));
    setState(() {});
  }

  void _toucherRole(String role) {
    final (a, b) = (2 * _etape, 2 * _etape + 1);
    final roles = r.tirage.roles;
    for (final i in [a, if (b < roles.length) b]) {
      // Retoucher un rôle donné le retire.
      if (roles[i].role == role) {
        _ecrire(i, role: '');
        setState(() => _cible = i);
        return;
      }
    }
    _ecrire(_cible, role: role);
    final autre = _cible == a ? b : a;
    if (autre < roles.length && r.tirage.roles[autre].role.isEmpty) setState(() => _cible = autre);
  }

  void _choisirType(TypeRelation type) {
    final k = _etape;
    _idees[k] = _tireur.idee(type);
    r.remplacer(r.tirage.copie(
      duos: [...r.tirage.duos]..[k] = DuoTire(type: type, situation: r.tirage.duos[k].situation),
    ));
    setState(() {});
  }

  void _aller(int etape) {
    FocusScope.of(context).unfocus();
    setState(() {
      _etape = etape;
      final (a, b) = (2 * etape, 2 * etape + 1);
      final roles = r.tirage.roles;
      _cible = roles[a].role.isEmpty || b >= roles.length || roles[b].role.isNotEmpty ? a : b;
    });
  }

  String _question() {
    final t = context.textes;
    final (x, y) = (r.tirage.roles[2 * _etape], r.tirage.roles[2 * _etape + 1]);
    String qui(RoleTire z) => z.prenom.isEmpty || z.role.isEmpty
        ? ''
        : t.t('roles.public_qui', {'prenom': z.prenom, 'role': z.roleAccorde});
    final debut = [qui(x), qui(y)].where((s) => s.isNotEmpty).join(', ');
    final elles = x.feminin && y.feminin;
    final fin = t.t(elles ? 'roles.public_question_f' : 'roles.public_question_m');
    return debut.isEmpty ? t.t('roles.public_question_seule') : '$debut… $fin';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) => t.t('roles.$x', v);
    return ListenableBuilder(
      listenable: r,
      builder: (context, _) {
        final tirage = r.tirage;
        final (a, b) = (2 * _etape, 2 * _etape + 1);
        final duo = b < tirage.roles.length;
        final places = [a, if (duo) b];
        final ailleurs = {
          for (var i = 0; i < tirage.roles.length; i++)
            if (!places.contains(i)) tirage.roles[i].role,
        };
        final derniere = _etape >= _nbEtapes - 1;

        Widget comedien(int i) {
          final role = tirage.roles[i];
          final cible = _cible == i;
          return Container(
            key: ValueKey('public_comedien_$i'),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
            decoration: decorCarte(c, rayon: 14, bordure: cible ? c.titre : null, largeur: cible ? 2.5 : 1.5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                key: ValueKey('public_prenom_$i'),
                controller: _prenoms[i],
                textCapitalization: TextCapitalization.words,
                style: TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w800, color: c.texte),
                decoration: InputDecoration(labelText: k('public_prenom', {'n': '${i + 1}'}), isDense: true),
                onTap: () => setState(() => _cible = i),
                onChanged: (v) => _ecrire(i, prenom: v.trim()),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  InkWell(
                    onTap: () => setState(() => _cible = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        role.role.isEmpty ? k('public_toucher_role') : role.roleAccorde,
                        key: ValueKey('public_role_$i'),
                        style: TextStyle(
                            fontFamily: kPoliceTexte,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            fontStyle: role.role.isEmpty ? FontStyle.italic : FontStyle.normal,
                            color: role.role.isEmpty ? c.texteSecondaire : c.texte),
                      ),
                    ),
                  ),
                  SegmentedButton<bool>(
                    key: ValueKey('public_genre_$i'),
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: true, label: Text(k('genre_f'))),
                      ButtonSegment(value: false, label: Text(k('genre_m'))),
                    ],
                    selected: {role.feminin},
                    onSelectionChanged: (s) => _ecrire(i, feminin: s.first),
                  ),
                ],
              ),
            ]),
          );
        }

        Widget grosBouton(TypeRelation type) {
          final choisi = duo && tirage.duos[_etape].type == type;
          return Expanded(
            child: FilledButton(
              key: ValueKey('public_${type.name}'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(76),
                backgroundColor: choisi ? c.or : c.champ,
                foregroundColor: choisi ? c.surOr : c.texte,
                side: BorderSide(color: c.or, width: 2),
                textStyle: const TextStyle(fontFamily: kPoliceTitres, fontSize: 24, fontWeight: FontWeight.w900),
              ),
              onPressed: () => _choisirType(type),
              child: FittedBox(child: Text(libelleTypeRelation(context, type))),
            ),
          );
        }

        final idee = _idees[_etape];
        final situation = duo ? tirage.duos[_etape].situation : '';
        return PageDestiny(
          titre: duo ? k('duo', {'n': '${_etape + 1}'}) : k('seul'),
          enfants: [
            SectionDestiny(titre: tirage.lieu.isEmpty ? k('public_roles') : tirage.lieu, espace: 4, enfants: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (n, role) in _roles.indexed)
                  ChoiceChip(
                    key: ValueKey('public_choix_$n'),
                    label: Text(role, style: const TextStyle(fontFamily: kPoliceTexte, fontSize: 16)),
                    selected: places.any((i) => tirage.roles[i].role == role),
                    onSelected: ailleurs.contains(role) ? null : (_) => _toucherRole(role),
                  ),
              ]),
            ]),
            const SizedBox(height: 14),
            for (final i in places) comedien(i),
            if (duo) ...[
              const SizedBox(height: 8),
              Text(_question(),
                  key: const ValueKey('public_question'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: kPoliceTitres,
                      fontSize: 25,
                      height: 1.3,
                      fontWeight: FontWeight.w900,
                      color: c.titre)),
              const SizedBox(height: 14),
              Row(children: [
                grosBouton(TypeRelation.famille),
                const SizedBox(width: 12),
                grosBouton(TypeRelation.amis),
              ]),
              if (idee?.relation != null)
                Row(children: [
                  Expanded(
                    child: Text(
                      k('public_idee', {
                        'phrase': idee!.relation!.phrase(
                          coteA: idee.premierEstA,
                          feminin: tirage.roles[a].feminin,
                          nom: _nomCourt(a),
                          autre: _nomCourt(b),
                        ),
                      }),
                      key: const ValueKey('public_idee'),
                      style: TextStyle(fontFamily: kPoliceTexte, fontSize: 13.5, color: c.texteSecondaire),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('public_autre_idee'),
                    tooltip: k('relancer_relation'),
                    onPressed: () => setState(
                        () => _idees[_etape] = _tireur.idee(idee.type!, sauf: idee.relation!.id)),
                    icon: Icon(Icons.refresh_rounded, color: c.texteSecondaire),
                  ),
                ]),
              if (situation.isNotEmpty)
                Paragraphe(k('situation_phrase', {'texte': situation}), key: const ValueKey('public_situation')),
              if (r.lieuSansSituation) Paragraphe(k('sans_situation'), italique: true),
            ],
            const SizedBox(height: 20),
            Row(children: [
              if (_etape > 0)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: OutlinedButton(
                      key: const ValueKey('public_precedent'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                      onPressed: () => _aller(_etape - 1),
                      child: Text(k('public_precedent')),
                    ),
                  ),
                ),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('public_suivant'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                  onPressed: () => derniere ? Navigator.of(context).pop() : _aller(_etape + 1),
                  child: Text(k(derniere ? 'public_fini' : 'public_suivant')),
                ),
              ),
            ]),
          ],
        );
      },
    );
  }

  String _nomCourt(int i) {
    final x = r.tirage.roles[i];
    return x.prenom.isNotEmpty ? x.prenom : context.textes.t('roles.joueur', {'n': '${i + 1}'});
  }
}
