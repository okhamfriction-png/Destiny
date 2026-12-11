import 'package:flutter/material.dart';

import '../../application/exercices/conduite_exercice.dart';
import '../../application/roles/roles_controller.dart';
import '../../domain/roles/roles.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../exercices/conduite_vues.dart';
import '../theme/destiny_theme.dart';

/// « Julie, manager », ou ce qu'on en sait déjà.
String nomEtRole(RoleTire r) => [r.prenom, r.roleAccorde].where((x) => x.trim().isNotEmpty).join(', ');

/// « Julie, manager, et Kevin, caissier. », le duo [k] d'un tirage.
String phraseDuo(BuildContext context, TirageRoles tirage, int k) {
  final a = nomEtRole(tirage.roles[2 * k]);
  final b = nomEtRole(tirage.roles[2 * k + 1]);
  if (a.isEmpty || b.isEmpty) return a.isEmpty ? b : a;
  return context.textes.t('roles.duo_phrase', {'a': a, 'b': b});
}

/// « Julie est la mère de Kevin. » ; quand le public n'a donné que le type :
/// « Julie et Kevin sont de la même famille. » ; vide sans relation.
String phraseRelationDuo(BuildContext context, TirageRoles tirage, int k) {
  final precise = tirage.phraseRelation(k);
  if (precise != null) return '$precise.';
  final type = tirage.duos[k].type;
  if (type == null) return '';
  String nom(RoleTire r) => r.prenom.isEmpty ? r.roleAccorde : r.prenom;
  final (a, b) = (nom(tirage.roles[2 * k]), nom(tirage.roles[2 * k + 1]));
  if (a.isEmpty || b.isEmpty) return libelleTypeRelation(context, type);
  return context.textes.t('roles.${type.name}_phrase', {'a': a, 'b': b});
}

/// Le libellé d'un type de relation.
String libelleTypeRelation(BuildContext context, TypeRelation t) => context.textes.t('roles.types.${t.name}');

/// Tout un duo, en une phrase (régie, historique).
String resumeDuo(BuildContext context, TirageRoles tirage, int k) {
  final s = tirage.duos[k].situation;
  return [
    phraseDuo(context, tirage, k),
    phraseRelationDuo(context, tirage, k),
    if (s.isNotEmpty) context.textes.t('roles.situation_phrase', {'texte': s}),
  ].where((x) => x.isNotEmpty).join(' ');
}

/// Les phrases d'un tirage, une par duo, plus le joueur seul.
List<String> resumeTirage(BuildContext context, TirageRoles tirage) => [
      for (var k = 0; k < tirage.duos.length; k++) resumeDuo(context, tirage, k),
      if (tirage.seul case final i?) nomEtRole(tirage.roles[i]),
    ].where((x) => x.trim().isNotEmpty).toList();

/// La carte d'un duo à lire à voix haute : qui, la relation, la situation.
/// [duo] null : le joueur seul.
class CarteDuoAnnonce extends StatelessWidget {
  const CarteDuoAnnonce({
    super.key,
    required this.tirage,
    this.duo,
    this.actif = false,
    this.grand = true,
    this.situationAttendue = false,
    this.conduite,
  });

  final TirageRoles tirage;
  final int? duo;

  /// Le duo qui joue, quand ils passent l'un après l'autre.
  final bool actif;

  /// En très gros (l'annonce), sinon en moyen.
  final bool grand;

  /// On joue avec une situation : sans elle, on dit de l'inventer.
  final bool situationAttendue;

  /// Les archétypes annoncés avec les rôles, s'il y en a.
  final ConduiteExercice? conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final k = duo;
    final taille = grand ? 30.0 : 21.0;
    final seul = k == null;
    final phrase = seul ? nomEtRole(tirage.roles[tirage.seul!]) : phraseDuo(context, tirage, k);
    final relation = seul ? '' : phraseRelationDuo(context, tirage, k);
    final situation = seul ? '' : tirage.duos[k].situation;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: EdgeInsets.all(grand ? 20 : 16),
      decoration: decorCarte(c, rayon: 18, bordure: actif ? c.titre : c.or, largeur: actif ? 4 : 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(
            (seul ? t.t('roles.seul') : t.t('roles.duo', {'n': '${k + 1}'})).toUpperCase(),
            style: TextStyle(
                fontFamily: kPoliceTexte,
                fontSize: grand ? 16 : 13,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
                color: c.titre),
          ),
          if (actif)
            Container(
              key: const ValueKey('duo_actif'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: c.or, borderRadius: BorderRadius.circular(99)),
              child: Text(t.t('roles.a_vous'),
                  style: TextStyle(
                      fontFamily: kPoliceTexte, fontSize: 13, fontWeight: FontWeight.w800, color: c.surOr)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(phrase.isEmpty ? '—' : phrase,
            style: TextStyle(
                fontFamily: kPoliceTitres,
                fontSize: taille,
                height: 1.25,
                fontWeight: FontWeight.w900,
                color: c.texte)),
        if (relation.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(relation,
              style: TextStyle(
                  fontFamily: kPoliceTitres,
                  fontSize: taille - 3,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: c.titre)),
        ],
        if (situation.isNotEmpty || (situationAttendue && !seul)) ...[
          const SizedBox(height: 10),
          Text(
              situation.isNotEmpty
                  ? t.t('roles.situation_phrase', {'texte': situation})
                  : t.t('roles.sans_situation_paire'),
              style: TextStyle(
                  fontFamily: kPoliceTexte,
                  fontSize: taille - 6,
                  height: 1.35,
                  fontStyle: situation.isEmpty ? FontStyle.italic : FontStyle.normal,
                  color: situation.isEmpty ? c.texteSecondaire : c.texte)),
        ],
        if (conduite case final x? when !x.secret) ...[
          const SizedBox(height: 10),
          for (final i in seul ? [tirage.seul!] : [2 * k, 2 * k + 1])
            if (x.archetypeVisible(i) case final a?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: LigneArchetype(nom: tirage.roles[i].prenom, archetype: a, taille: taille - 5),
              ),
        ],
      ]),
    );
  }
}

/// Toutes les cartes d'un tirage, une par duo, et le joueur seul.
class CartesDuos extends StatelessWidget {
  const CartesDuos({
    super.key,
    required this.tirage,
    this.duoActif,
    this.grand = true,
    this.avecSituation = false,
    this.lieuSansSituation = false,
    this.conduite,
  });

  final TirageRoles tirage;
  final int? duoActif;
  final bool grand;
  final bool avecSituation;

  /// Un lieu tapé à la main : aucune situation, à inventer.
  final bool lieuSansSituation;
  final ConduiteExercice? conduite;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (lieuSansSituation)
          Paragraphe(context.textes.t('roles.sans_situation'), key: const ValueKey('sans_situation'), italique: true),
        for (var k = 0; k < tirage.duos.length; k++)
          CarteDuoAnnonce(
            key: ValueKey('annonce_$k'),
            tirage: tirage,
            duo: k,
            actif: duoActif == k,
            grand: grand,
            situationAttendue: avecSituation && !lieuSansSituation,
            conduite: conduite,
          ),
        if (tirage.seul != null) CarteDuoAnnonce(key: const ValueKey('annonce_seul'), tirage: tirage, grand: grand, conduite: conduite),
      ]);
}

/// L'annonce des rôles : une carte par duo, en très gros, à lire à voix
/// haute. Le cadenas dit que les rôles sont figés.
class AnnonceRolesScreen extends StatelessWidget {
  const AnnonceRolesScreen({super.key, required this.controleur, this.conduite});

  final RolesController controleur;
  final ConduiteExercice? conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    return ListenableBuilder(
      listenable: Listenable.merge([controleur, conduite]),
      builder: (context, _) {
        final tirage = controleur.tirage;
        return Scaffold(
          appBar: AppBar(
            title: Text(tirage.lieu.isEmpty ? t.t('roles.titre') : tirage.lieu),
            actions: [
              if (controleur.verrouille)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(Icons.lock_rounded,
                      key: const ValueKey('annonce_cadenas'),
                      color: c.titre,
                      semanticLabel: t.t('roles.verrouilles')),
                ),
            ],
          ),
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              CartesDuos(
                tirage: tirage,
                duoActif: controleur.duoActif,
                avecSituation: controleur.avecSituation,
                lieuSansSituation: controleur.lieuSansSituation,
                conduite: conduite,
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Les cinq règles de la relation.
class ReglesRelation extends StatelessWidget {
  const ReglesRelation({super.key});

  @override
  Widget build(BuildContext context) {
    final regles = context.textes.liste('roles.regles');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < regles.length; i++) Puce(regles[i], numero: i + 1),
    ]);
  }
}

/// L'aide du générateur de rôles : les cinq règles, dans une fenêtre.
Future<void> ouvrirReglesRelation(BuildContext context) => ouvrirEnFenetre(
      context,
      Builder(
        builder: (context) => PageDestiny(
          titre: context.textes.t('roles.regles_titre'),
          enfants: const [ReglesRelation()],
        ),
      ),
    );
