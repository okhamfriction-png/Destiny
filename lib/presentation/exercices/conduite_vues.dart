import 'package:flutter/material.dart';

import '../../application/exercices/conduite_exercice.dart';
import '../../domain/grammaire/modeles.dart';
import '../banques/banques_screen.dart';
import '../destiny/composants.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';

/// Le prénom tiré du joueur [i], sinon « Comédien n ».
String nomJoueur(BuildContext context, ConduiteExercice c, int i) {
  final roles = c.roles?.tirage.roles ?? const [];
  final prenom = i < roles.length ? roles[i].prenom : '';
  return prenom.isEmpty ? context.textes.t('roles.joueur', {'n': '${i + 1}'}) : prenom;
}

TextStyle _petitTitre(DestinyCouleurs c) => TextStyle(
    fontFamily: kPoliceTexte, fontSize: 13, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: c.titre);

TextStyle _corps(DestinyCouleurs c, {double taille = 15.5}) =>
    TextStyle(fontFamily: kPoliceTexte, fontSize: taille, height: 1.35, color: c.texte);

/// Le cadre d'un panneau du coach : opaque, lisible sur tous les fonds du
/// minuteur.
class _Panneau extends StatelessWidget {
  const _Panneau({super.key, this.titre, required this.enfants, this.bordure});

  final String? titre;
  final List<Widget> enfants;
  final Color? bordure;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: decorCarte(c, bordure: bordure),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (titre != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(titre!.toUpperCase(), style: _petitTitre(c)),
          ),
        ...enfants,
      ]),
    );
  }
}

/// Les étapes, une par une, avec « Étape suivante ».
class PanneauEtapes extends StatelessWidget {
  const PanneauEtapes({super.key, required this.conduite});

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final x = conduite;
    final etapes = x.exercice.etapes;
    if (etapes.isEmpty) return const SizedBox.shrink();
    return _Panneau(
      titre: t.t('exercices.coach.etape_n', {'n': '${x.etape + 1}', 'total': '${etapes.length}'}),
      bordure: c.or,
      enfants: [
        Text(etapes[x.etape],
            key: const ValueKey('etape_texte'),
            style: _corps(c, taille: 18).copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Row(children: [
          IconButton(
            key: const ValueKey('etape_precedente'),
            tooltip: t.t('exercices.coach.etape_precedente'),
            onPressed: x.premiereEtape ? null : x.etapePrecedente,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('etape_suivante'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: x.derniereEtape ? null : x.etapeSuivante,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(t.t('exercices.coach.etape_suivante')),
            ),
          ),
        ]),
      ],
    );
  }
}

/// Le danger en très gros, à annoncer : son nom, et ce qui se passe quand il
/// tombe.
class DangerEnGrand extends StatelessWidget {
  const DangerEnGrand(this.danger, {super.key, this.taille = 40});

  final DangerGrammaire danger;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final phrase = danger.paliers[PalierId.enferme] ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(danger.nom,
          key: const ValueKey('danger_nom'),
          textAlign: TextAlign.center,
          style: TextStyle(
              fontFamily: kPoliceTitres, fontSize: taille, height: 1.1, fontWeight: FontWeight.w900, color: c.texte)),
      if (phrase.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(phrase, textAlign: TextAlign.center, style: _corps(c, taille: 20)),
      ],
    ]);
  }
}

/// Le danger de l'exercice : caché, puis révélé par le coach.
class PanneauDanger extends StatelessWidget {
  const PanneauDanger({super.key, required this.conduite});

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final x = conduite;
    // Le danger de B est sur sa carte secrète.
    if (!x.dangerTire || x.dangerPourB) return const SizedBox.shrink();
    String k(String cle) => t.t('exercices.coach.$cle');
    final danger = x.danger;
    return _Panneau(
      titre: k('danger'),
      bordure: danger == null ? null : kRougeDanger,
      enfants: danger == null
          ? [
              Paragraphe(k('danger_cache')),
              FilledButton.icon(
                key: const ValueKey('reveler_danger'),
                style: FilledButton.styleFrom(
                    backgroundColor: kRougeDanger, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(56)),
                onPressed: x.revelerDanger,
                icon: const Icon(Icons.warning_amber_rounded),
                label: Text(k('reveler_danger')),
              ),
            ]
          : [
              DangerEnGrand(danger),
              const SizedBox(height: 12),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 4, children: [
                TextButton.icon(
                  key: const ValueKey('cacher_danger'),
                  onPressed: x.cacherDanger,
                  icon: const Icon(Icons.visibility_off_outlined),
                  label: Text(k('cacher_danger')),
                ),
                TextButton.icon(
                  key: const ValueKey('autre_danger'),
                  onPressed: x.autreDanger,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(k('autre_danger')),
                ),
              ]),
            ],
    );
  }
}

/// Le rouge du danger (le même que les dernières secondes du minuteur).
const Color kRougeDanger = Color(0xFFC62828);

/// Un archétype : son nom, ce qu'il fait, et sa réaction au premier danger.
class ArchetypeEnBref extends StatelessWidget {
  const ArchetypeEnBref(this.archetype, {super.key});

  final Archetype archetype;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final a = archetype;
    final montee = a.monteeA(PalierId.enferme);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        PastilleArchetype(a.id, taille: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Text(a.nom,
              style: TextStyle(fontFamily: kPoliceTitres, fontSize: 26, fontWeight: FontWeight.w900, color: c.texte)),
        ),
      ]),
      const SizedBox(height: 6),
      Text(a.ceQuIlFait, style: _corps(c, taille: 16.5)),
      if (montee.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(context.textes.t('exercices.coach.au_premier_danger', {'texte': montee}),
            style: _corps(c).copyWith(fontWeight: FontWeight.w700)),
      ],
    ]);
  }
}

/// Les archétypes hors des cartes de rôles : en secret (on passe le
/// téléphone, chacun touche sa carte), ou annoncés quand il n'y a pas de
/// rôles.
class PanneauArchetypes extends StatelessWidget {
  const PanneauArchetypes({super.key, required this.conduite});

  final ConduiteExercice conduite;

  /// Vrai s'il y a quelque chose à montrer ici (les archétypes annoncés
  /// sont déjà sur les cartes de rôles).
  static bool utile(ConduiteExercice? c) =>
      c != null && c.joueursAvecArchetype.isNotEmpty && (c.secret || c.roles == null);

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    String k(String cle) => t.t('exercices.coach.$cle');
    if (!utile(x)) return const SizedBox.shrink();
    final b = x.exercice.archetypesPourB;
    return _Panneau(titre: k('archetypes'), enfants: [
      if (x.secret) Paragraphe(k(b ? 'archetypes_secret_b_aide' : 'archetypes_secret_aide')),
      if (x.verrouille && !b)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Icon(Icons.lock_rounded, size: 18, color: c.titre),
            const SizedBox(width: 8),
            Expanded(child: Text(k('archetypes_verrouilles'), style: _corps(c, taille: 14))),
          ]),
        ),
      if (x.roles == null && !b && !x.verrouille)
        Row(children: [
          Expanded(
              child: Text(t.t('roles.joueurs'), style: _corps(c).copyWith(fontWeight: FontWeight.w700))),
          IconButton(
            key: const ValueKey('archetypes_moins'),
            tooltip: t.t('roles.moins'),
            onPressed: x.nombre > 2 ? () => x.changerNombre(x.nombre - 1) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          Text('${x.nombre}',
              style: TextStyle(fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800, color: c.texte)),
          IconButton(
            key: const ValueKey('archetypes_plus'),
            tooltip: t.t('roles.plus'),
            onPressed: x.nombre < context.grammaire.archetypes.length ? () => x.changerNombre(x.nombre + 1) : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ]),
      for (final i in x.joueursAvecArchetype) _CarteArchetype(conduite: x, joueur: i),
      if (!x.verrouille)
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            key: const ValueKey('archetypes_relancer'),
            onPressed: x.tirerArchetypes,
            icon: const Icon(Icons.shuffle_rounded),
            label: Text(k(b ? 'relancer_archetype' : 'relancer_archetypes')),
          ),
        ),
    ]);
  }
}

class _CarteArchetype extends StatelessWidget {
  const _CarteArchetype({required this.conduite, required this.joueur});

  final ConduiteExercice conduite;
  final int joueur;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    final i = joueur;
    final a = x.archetypeVisible(i);
    String k(String cle) => t.t('exercices.coach.$cle');
    final nom = nomJoueur(context, x, i);
    final danger = x.danger;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.selection,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey('secret_$i'),
          borderRadius: BorderRadius.circular(14),
          onTap: x.secret ? () => x.toucherSecret(i) : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(x.exercice.archetypesPourB ? 'B · $nom' : nom,
                      style: _corps(c, taille: 16).copyWith(fontWeight: FontWeight.w800)),
                ),
                if (!x.verrouille && a != null)
                  IconButton(
                    key: ValueKey('relancer_archetype_$i'),
                    tooltip: k('relancer_archetype'),
                    onPressed: () => x.relancerArchetype(i),
                    icon: Icon(Icons.refresh_rounded, color: c.titre),
                  ),
                if (x.secret)
                  Icon(a == null ? Icons.lock_outline_rounded : Icons.lock_open_rounded, color: c.titre),
              ]),
              const SizedBox(height: 4),
              if (a != null) ...[
                ArchetypeEnBref(a, key: ValueKey('archetype_$i')),
                if (x.dangerPourB) ...[
                  Divider(height: 24, color: c.filet),
                  if (danger == null)
                    FilledButton.icon(
                      key: const ValueKey('reveler_danger'),
                      style: FilledButton.styleFrom(
                          backgroundColor: kRougeDanger,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50)),
                      onPressed: x.revelerDanger,
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: Text(k('reveler_danger')),
                    )
                  else
                    DangerEnGrand(danger, taille: 30),
                ],
              ],
              if (x.secret)
                Padding(
                  padding: EdgeInsets.only(top: a == null ? 0 : 10),
                  child: Text(k(a == null ? 'toucher_voir' : 'toucher_cacher'),
                      style: _corps(c, taille: 14).copyWith(color: c.texteSecondaire)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Qui est A, qui est B, à ce tour.
class QuiAQuiB extends StatelessWidget {
  const QuiAQuiB({super.key, required this.conduite});

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final x = conduite;
    final noms = x.exercice.nomsAB;
    if (!x.exercice.inverseParTour && noms.length != 2) return const SizedBox.shrink();
    final a = nomJoueur(context, x, x.joueurA);
    final b = nomJoueur(context, x, x.joueurB);
    return _Panneau(enfants: [
      Text(
        noms.length == 2
            ? context.textes.t('exercices.coach.qui_a_b_noms', {'na': noms[0], 'a': a, 'nb': noms[1], 'b': b})
            : context.textes.t('exercices.coach.qui_a_b', {'a': a, 'b': b}),
        key: const ValueKey('qui_a_b'),
        textAlign: TextAlign.center,
        style: TextStyle(
            fontFamily: kPoliceTitres, fontSize: 20, fontWeight: FontWeight.w800, color: context.destiny.texte),
      ),
    ]);
  }
}

/// Les archétypes annoncés, en une ligne chacun, pour que le coach les ait
/// sous les yeux.
class RappelArchetypes extends StatelessWidget {
  const RappelArchetypes({super.key, required this.conduite});

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final x = conduite;
    if (x.secret || x.joueursAvecArchetype.isEmpty) return const SizedBox.shrink();
    return _Panneau(titre: context.textes.t('exercices.coach.archetypes'), enfants: [
      for (final i in x.joueursAvecArchetype)
        if (x.archetypeVisible(i) case final a?)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: LigneArchetype(nom: nomJoueur(context, x, i), archetype: a),
          ),
    ]);
  }
}

/// « Julie · Leader », avec la pastille de l'archétype.
class LigneArchetype extends StatelessWidget {
  const LigneArchetype({super.key, required this.nom, required this.archetype, this.taille = 16});

  final String nom;
  final Archetype archetype;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Row(children: [
      PastilleArchetype(archetype.id, taille: taille + 10),
      const SizedBox(width: 8),
      Expanded(
        child: Text.rich(
          TextSpan(children: [
            if (nom.isNotEmpty) TextSpan(text: '$nom · '),
            TextSpan(text: archetype.nom, style: TextStyle(fontWeight: FontWeight.w800, color: c.titre)),
          ]),
          style: _corps(c, taille: taille),
        ),
      ),
    ]);
  }
}

/// Ce que l'appli propose d'office (la tâche de A et sa raison), à relancer.
class PanneauTirages extends StatelessWidget {
  const PanneauTirages({super.key, required this.conduite});

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    final t = context.textes;
    final x = conduite;
    if (x.tirages.isEmpty) return const SizedBox.shrink();
    return _Panneau(titre: t.t('exercices.coach.a_la_tache'), enfants: [
      for (final e in x.tirages.entries)
        Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nomBanque(context, 'banques.${e.key}'),
                    style: _corps(c, taille: 13).copyWith(color: c.texteSecondaire)),
                Text(e.value,
                    key: ValueKey('tirage_${e.key}'),
                    style: _corps(c, taille: 18).copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          IconButton(
            key: ValueKey('relancer_tirage_${e.key}'),
            tooltip: t.t('exercices.coach.relancer_tirage'),
            onPressed: () => x.relancerTirage(e.key),
            icon: Icon(Icons.refresh_rounded, color: c.titre),
          ),
        ]),
    ]);
  }
}

/// L'outil du coach de l'exercice, sur l'écran du minuteur.
class OutilDuCoach extends StatelessWidget {
  const OutilDuCoach({super.key, required this.conduite});

  final ConduiteExercice conduite;

  /// Les outils qui remplacent le pense-bête des appels : leurs appels sont
  /// des boutons.
  static bool remplaceAppels(OutilCoach o) => o == OutilCoach.niveaux || o == OutilCoach.ralenti;

  @override
  Widget build(BuildContext context) => switch (conduite.exercice.outil) {
        OutilCoach.aucun => const SizedBox.shrink(),
        OutilCoach.reactions => _Reactions(conduite),
        OutilCoach.niveaux => _Niveaux(conduite),
        OutilCoach.troisTemps => const _TroisTemps(),
        OutilCoach.ralenti => _BoutonsRalenti(conduite),
        OutilCoach.statut => _Statuts(conduite),
      };
}

class _Reactions extends StatelessWidget {
  const _Reactions(this.conduite);

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    return _Panneau(titre: t.t('exercices.coach.reactions'), enfants: [
      for (var i = 0; i < x.reactions.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            t.t('exercices.coach.reaction_de', {'nom': nomJoueur(context, x, i), 'reaction': x.reactions[i]}),
            key: ValueKey('reaction_$i'),
            style: TextStyle(fontFamily: kPoliceTitres, fontSize: 22, fontWeight: FontWeight.w800, color: c.texte),
          ),
        ),
      FilledButton.tonalIcon(
        key: const ValueKey('reactions_tirer'),
        onPressed: x.tirerReactions,
        icon: const Icon(Icons.shuffle_rounded),
        label: Text(
            x.reactions.isEmpty ? t.t('exercices.coach.reactions_tirer') : t.t('exercices.coach.reactions_relancer')),
      ),
    ]);
  }
}

/// La grande barre de 1 à 7, commune ou une par joueur.
class _Niveaux extends StatelessWidget {
  const _Niveaux(this.conduite);

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    String k(String cle) => t.t('exercices.coach.$cle');
    return _Panneau(titre: k('niveau'), enfants: [
      if (!x.niveauxSepares)
        BarreNiveaux(key: const ValueKey('barre_commune'), niveau: x.niveau(), onNiveau: x.definirNiveau)
      else
        for (var i = 0; i < x.nombre; i++) ...[
          Text(nomJoueur(context, x, i), style: _corps(c, taille: 16).copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          BarreNiveaux(
              key: ValueKey('barre_$i'), niveau: x.niveau(i), onNiveau: (n) => x.definirNiveau(n, joueur: i)),
          const SizedBox(height: 12),
        ],
      if (x.sautTropGrand)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(k('niveau_saut'),
              key: const ValueKey('niveau_saut'), style: _corps(c).copyWith(fontWeight: FontWeight.w700)),
        ),
      const SizedBox(height: 10),
      ReperesNiveaux(x.exercice.reperes),
      SwitchListTile(
        key: const ValueKey('niveaux_separes'),
        contentPadding: EdgeInsets.zero,
        title: Text(k('niveaux_separes'), style: _corps(c)),
        value: x.niveauxSepares,
        onChanged: x.separerNiveaux,
      ),
    ]);
  }
}

/// Les repères : ce que valent 1 et 7, et les niveaux de chaque acte.
class ReperesNiveaux extends StatelessWidget {
  const ReperesNiveaux(this.reperes, {super.key});

  final List<String> reperes;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in [t.t('exercices.coach.niveau_un'), ...reperes, t.t('exercices.coach.niveau_sept')])
        Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(r, style: _corps(c))),
    ]);
  }
}

class BarreNiveaux extends StatelessWidget {
  const BarreNiveaux({super.key, required this.niveau, required this.onNiveau});

  final int? niveau;
  final ValueChanged<int> onNiveau;

  /// Du calme (bleu) à la panique (rouge).
  static Color couleur(int n) =>
      Color.lerp(const Color(0xFF2F6FB0), kRougeDanger, (n - 1) / (ConduiteExercice.niveauMax - 1))!;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Row(children: [
      for (var n = 1; n <= ConduiteExercice.niveauMax; n++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Semantics(
              button: true,
              selected: niveau == n,
              child: Material(
                color: n <= (niveau ?? 0) ? couleur(n) : c.selection,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: niveau == n ? c.texte : Colors.transparent, width: 3),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('niveau_$n'),
                  onTap: () => onNiveau(n),
                  child: SizedBox(
                    height: 72,
                    child: Center(
                      child: FittedBox(
                        child: Text('$n',
                            style: TextStyle(
                                fontFamily: kPoliceTitres,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: n <= (niveau ?? 0) ? Colors.white : c.texte)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// « Entendre — Comprendre — Décider », en gros.
class _TroisTemps extends StatelessWidget {
  const _TroisTemps();

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final temps = t.liste('exercices.coach.temps');
    final aides = t.liste('exercices.coach.temps_aides');
    return _Panneau(key: const ValueKey('trois_temps'), bordure: c.or, enfants: [
      for (final (i, x) in temps.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            FittedBox(
              child: Text(x,
                  style:
                      TextStyle(fontFamily: kPoliceTitres, fontSize: 40, fontWeight: FontWeight.w900, color: c.texte)),
            ),
            if (i < aides.length)
              Text(aides[i], textAlign: TextAlign.center, style: _corps(c).copyWith(color: c.texteSecondaire)),
          ]),
        ),
    ]);
  }
}

/// Les deux appels qui changent l'écran : « Ralenti » et « Normal ».
class _BoutonsRalenti extends StatelessWidget {
  const _BoutonsRalenti(this.conduite);

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final x = conduite;
    Widget bouton(String cle, bool ralenti) {
      final actif = x.ralenti == ralenti;
      const style = ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size.fromHeight(72)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
      );
      final texte = FittedBox(
        child: Text(t.t('exercices.coach.$cle'),
            style: const TextStyle(fontFamily: kPoliceTitres, fontSize: 26, fontWeight: FontWeight.w900)),
      );
      void appeler() => x.mettreAuRalenti(ralenti);
      return Expanded(
        child: Semantics(
          selected: actif,
          child: actif
              ? FilledButton(key: ValueKey('appel_$cle'), style: style, onPressed: appeler, child: texte)
              : OutlinedButton(key: ValueKey('appel_$cle'), style: style, onPressed: appeler, child: texte),
        ),
      );
    }

    return _Panneau(enfants: [
      Row(children: [bouton('ralenti', true), const SizedBox(width: 10), bouton('normal', false)]),
    ]);
  }
}

/// L'ordre des statuts : on fait glisser les cartes, avant puis après le
/// danger, et les deux ordres s'affichent côte à côte.
class _Statuts extends StatelessWidget {
  const _Statuts(this.conduite);

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    String k(String cle) => t.t('exercices.coach.$cle');
    final avant = x.ordreAvant;
    final apres = x.ordreApres;
    Widget colonne(String titre, List<int> ordre, {bool fleches = false}) => Expanded(
          child: Column(key: ValueKey(titre), crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titre, style: _corps(c, taille: 14).copyWith(fontWeight: FontWeight.w800, color: c.titre)),
            for (final (rang, j) in ordre.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text('${rang + 1}. ${nomJoueur(context, x, j)}', style: _corps(c, taille: 16))),
                  if (fleches && avant.indexOf(j) != rang)
                    Icon(avant.indexOf(j) > rang ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                        size: 20, color: avant.indexOf(j) > rang ? c.titre : kRougeDanger),
                ]),
              ),
          ]),
        );
    final ordre = apres ?? avant;
    return _Panneau(
      titre: apres == null ? k('statut_avant') : k('statut_apres'),
      enfants: [
        Paragraphe(apres == null ? k('statut_avant_aide') : k('statut_apres_aide')),
        Text(k('statut_haut'), style: _corps(c, taille: 13).copyWith(color: c.texteSecondaire)),
        ReorderableListView.builder(
          key: const ValueKey('statuts'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: ordre.length,
          onReorder: (de, vers) => x.deplacerStatut(de, vers > de ? vers - 1 : vers),
          itemBuilder: (context, rang) {
            final j = ordre[rang];
            final a = x.archetypeVisible(j);
            final nom = nomJoueur(context, x, j);
            return ReorderableDelayedDragStartListener(
              key: ValueKey('statut_$j'),
              index: rang,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.only(left: 12),
                decoration: BoxDecoration(color: c.selection, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(
                    child: a == null
                        ? Text(nom, style: _corps(c, taille: 16.5))
                        : LigneArchetype(nom: nom, archetype: a, taille: 16.5),
                  ),
                  ReorderableDragStartListener(
                    key: ValueKey('poignee_$j'),
                    index: rang,
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: Icon(Icons.drag_handle_rounded, color: c.titre),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
        Text(k('statut_bas'), style: _corps(c, taille: 13).copyWith(color: c.texteSecondaire)),
        const SizedBox(height: 10),
        if (apres == null)
          FilledButton.tonal(
            key: const ValueKey('statut_valider'),
            onPressed: x.validerOrdreAvant,
            child: Text(k('statut_valider'), textAlign: TextAlign.center),
          )
        else ...[
          Divider(color: c.filet),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            colonne(k('statut_avant'), avant),
            const SizedBox(width: 12),
            colonne(k('statut_apres'), apres, fleches: true),
          ]),
          TextButton(
            key: const ValueKey('statut_reprendre'),
            onPressed: x.reprendreOrdreAvant,
            child: Text(k('statut_reprendre'), textAlign: TextAlign.center),
          ),
        ],
      ],
    );
  }
}

/// Le nom de B dans l'exercice (« Serviteur »), sinon « B ».
String nomDeB(ConduiteExercice x) => x.exercice.nomsAB.length == 2 ? x.exercice.nomsAB[1] : 'B';

/// L'info secrète de B (« Le maître et le serviteur ») : lui seul touche sa
/// carte pour la lire, puis la retouche pour la cacher.
class PanneauInfoSecrete extends StatelessWidget {
  const PanneauInfoSecrete({super.key, required this.conduite});

  final ConduiteExercice conduite;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    if (!x.avecInfoSecrete) return const SizedBox.shrink();
    String k(String cle, [Map<String, String> v = const {}]) => t.t('exercices.coach.$cle', v);
    final b = x.joueurB;
    final info = x.infoVisible(b);
    final role = nomDeB(x);
    return _Panneau(titre: k('info_secrete'), enfants: [
      Paragraphe(k('info_secrete_aide', {'role': role.toLowerCase()})),
      Material(
        color: c.selection,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const ValueKey('secret_info'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => x.toucherSecret(b),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text('$role · ${nomJoueur(context, x, b)}',
                      style: _corps(c, taille: 16).copyWith(fontWeight: FontWeight.w800)),
                ),
                Icon(info == null ? Icons.lock_outline_rounded : Icons.lock_open_rounded, color: c.titre),
              ]),
              if (info != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(info,
                      key: const ValueKey('info_secrete_texte'),
                      style: TextStyle(
                          fontFamily: kPoliceTitres, fontSize: 24, height: 1.2, fontWeight: FontWeight.w800, color: c.texte)),
                ),
              Text(k(info == null ? 'toucher_voir' : 'toucher_cacher'),
                  style: _corps(c, taille: 14).copyWith(color: c.texteSecondaire)),
            ]),
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('autre_info_secrete'),
          onPressed: x.autreInfoSecrete,
          icon: const Icon(Icons.refresh_rounded),
          label: Text(k('autre_info')),
        ),
      ),
    ]);
  }
}

/// Le métronome visuel, sans son : le tempo se règle de [ReglageMetronome.min]
/// à [ReglageMetronome.max] ; il bat quand [bat] est vrai (pendant le jeu).
class PanneauMetronome extends StatelessWidget {
  const PanneauMetronome({super.key, required this.conduite, this.bat = false});

  final ConduiteExercice conduite;
  final bool bat;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    final x = conduite;
    final r = x.exercice.metronome;
    if (r == null) return const SizedBox.shrink();
    String k(String cle, [Map<String, String> v = const {}]) => t.t('exercices.coach.$cle', v);
    const pas = 5;
    return _Panneau(key: const ValueKey('metronome'), titre: k('metronome'), enfants: [
      Row(children: [
        IconButton(
          key: const ValueKey('metronome_moins'),
          tooltip: k('metronome_moins'),
          iconSize: 32,
          onPressed: x.bpm > r.min ? () => x.changerBpm(x.bpm - pas) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
        ),
        Expanded(child: Center(child: PulsationMetronome(bpm: x.bpm, actif: bat))),
        IconButton(
          key: const ValueKey('metronome_plus'),
          tooltip: k('metronome_plus'),
          iconSize: 32,
          onPressed: x.bpm < r.max ? () => x.changerBpm(x.bpm + pas) : null,
          icon: const Icon(Icons.add_circle_outline_rounded),
        ),
      ]),
      Text(k('metronome_bpm', {'n': '${x.bpm}'}),
          key: const ValueKey('metronome_bpm'),
          textAlign: TextAlign.center,
          style: _corps(c, taille: 16).copyWith(fontWeight: FontWeight.w700)),
      Slider(
        key: const ValueKey('metronome_curseur'),
        min: r.min.toDouble(),
        max: r.max.toDouble(),
        divisions: ((r.max - r.min) ~/ pas).clamp(1, 100),
        value: x.bpm.toDouble().clamp(r.min.toDouble(), r.max.toDouble()),
        label: '${x.bpm}',
        onChanged: (v) => x.changerBpm(v.round()),
      ),
      if (!bat) Paragraphe(k('metronome_aide'), italique: true),
    ]);
  }
}

/// Un rond qui pulse à chaque battement, sans son.
class PulsationMetronome extends StatefulWidget {
  const PulsationMetronome({super.key, required this.bpm, required this.actif, this.taille = 96});

  final int bpm;
  final bool actif;
  final double taille;

  @override
  State<PulsationMetronome> createState() => _PulsationMetronomeState();
}

class _PulsationMetronomeState extends State<PulsationMetronome> with SingleTickerProviderStateMixin {
  late final AnimationController _battement = AnimationController(vsync: this, duration: _periode, value: 1);

  Duration get _periode => Duration(milliseconds: (60000 / widget.bpm.clamp(1, 600)).round());

  @override
  void initState() {
    super.initState();
    if (widget.actif) _battement.repeat();
  }

  @override
  void didUpdateWidget(PulsationMetronome avant) {
    super.didUpdateWidget(avant);
    if (avant.bpm != widget.bpm) _battement.duration = _periode;
    if (widget.actif && (!avant.actif || avant.bpm != widget.bpm)) {
      _battement.repeat();
    } else if (!widget.actif && avant.actif) {
      _battement
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _battement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return Semantics(
      label: context.textes.t('exercices.coach.metronome_bpm', {'n': '${widget.bpm}'}),
      child: SizedBox(
        width: widget.taille * 1.3,
        height: widget.taille * 1.3,
        child: AnimatedBuilder(
          animation: _battement,
          builder: (context, _) {
            // Un flash au début de chaque battement, qui s'éteint avant le suivant.
            final f = widget.actif ? (1 - _battement.value) * (1 - _battement.value) : 0.0;
            return Center(
              child: Container(
                key: const ValueKey('metronome_pulsation'),
                width: widget.taille * (1 + 0.28 * f),
                height: widget.taille * (1 + 0.28 * f),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.or.withValues(alpha: 0.18 + 0.82 * f),
                  border: Border.all(color: c.or, width: 3),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// La question à observer pendant la pause entre deux tours, en gros.
class QuestionEntreTours extends StatelessWidget {
  const QuestionEntreTours({super.key, required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final c = context.destiny;
    return _Panneau(
      key: const ValueKey('question_entre_tours'),
      titre: context.textes.t('exercices.coach.a_observer'),
      bordure: c.or,
      enfants: [
        Text(texte,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: kPoliceTitres, fontSize: 24, height: 1.2, fontWeight: FontWeight.w800, color: c.texte)),
      ],
    );
  }
}
