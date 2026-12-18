import 'package:flutter/material.dart';

import '../../application/notes/notes_controller.dart';
import '../../domain/notes/notes.dart';
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'notes_edition.dart';
import 'notes_screen.dart';
import 'programmer_seance.dart';

/// Ouvre l'éditeur pour une nouvelle séance du [type], au prochain jour
/// habituel libre.
Future<void> programmerNouvelle(
        BuildContext context, NotesController n, TypeNote type,
        {String? date}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ProgrammerSeanceScreen(
            notes: n,
            seance: n.agenda.nouvelle(type, n.aujourdhui, date: date),
            nouvelle: true)));

/// Ouvre une séance de l'agenda (à venir ou passée).
Future<void> ouvrirSeance(
        BuildContext context, NotesController n, ProchaineSeance s) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PageSeance(notes: n, id: s.cle)));

/// Les deux grands boutons : programmer la prochaine répétition, le prochain
/// spectacle (aux jours habituels).
class BoutonsProgrammer extends StatelessWidget {
  const BoutonsProgrammer({required this.notes, super.key});

  final NotesController notes;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    Widget bouton(TypeNote type) {
      final date = notes.agenda.prochaineDateLibre(type, notes.aujourdhui);
      final couleur = d.accent(couleurSeance(type));
      return Expanded(
        child: Material(
          color: couleurSeance(type).withValues(alpha: 0.16),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: couleur.withValues(alpha: 0.6))),
          child: InkWell(
            key: ValueKey('programmer_${type.id}'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => programmerNouvelle(context, notes, type),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(children: [
                Icon(Icons.add_circle_rounded, color: couleur, size: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(type.libelle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontFamily: kPoliceTexte,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: d.texte)),
                        Text(
                            '${nomDuJour(jourSemaine(date)).substring(0, 3)}. ${dateAbregee(date)}',
                            maxLines: 1,
                            style: TextStyle(
                                fontFamily: kPoliceTexte,
                                fontSize: 13,
                                color: couleur)),
                      ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: t.t('notes.programmer'),
      child: Row(children: [
        bouton(TypeNote.repetition),
        const SizedBox(width: 10),
        bouton(TypeNote.spectacle)
      ]),
    );
  }
}

/// L'agenda : les séances à venir (et de quoi en programmer), ou
/// l'historique (celles qui sont passées, la plus récente d'abord).
class VueAgenda extends StatefulWidget {
  const VueAgenda({required this.notes, super.key});

  final NotesController notes;

  @override
  State<VueAgenda> createState() => _VueAgendaState();
}

class _VueAgendaState extends State<VueAgenda> {
  bool _historique = false;

  NotesController get n => widget.notes;

  Future<void> _jours() async {
    final a = n.agenda;
    final choix = await showModalBottomSheet<({int repetition, int spectacle})>(
      context: context,
      showDragHandle: true,
      builder: (_) => _FeuilleJours(
          repetition: a.jourRepetition, spectacle: a.jourSpectacle),
    );
    if (choix == null || !mounted) return;
    if (choix.repetition == a.jourRepetition &&
        choix.spectacle == a.jourSpectacle) {
      return;
    }
    await enregistrerNote(
        context,
        n,
        () => n.enregistrerAgenda(
            a.avecJours(
                repetition: choix.repetition,
                spectacle: choix.spectacle,
                jour: n.aujourdhui),
            message: 'notes: jours habituels'));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    final jour = n.aujourdhui;
    final aVenir = n.agenda.aVenir(jour);
    final passees = n.agenda.passees(jour);
    final liste = _historique ? passees : aVenir;
    final lignes = <Widget>[];
    String? mois;
    for (final s in liste) {
      final m = moisEtAnnee(s.date);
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
      lignes.add(CarteSeanceAgenda(notes: n, seance: s, passee: _historique));
    }
    final a = n.agenda;
    return RefreshIndicator(
      onRefresh: n.rafraichir,
      child: ListView(
        key: const PageStorageKey('notes_agenda'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          for (final e in <Widget>[
            SegmentedButton<bool>(
              key: const ValueKey('agenda_vue'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.upcoming_rounded),
                    label: Text('${k('a_venir')} · ${aVenir.length}',
                        key: const ValueKey('agenda_a_venir'))),
                ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.history_rounded),
                    label: Text('${k('historique')} · ${passees.length}',
                        key: const ValueKey('agenda_historique'))),
              ],
              selected: {_historique},
              onSelectionChanged: (v) => setState(() => _historique = v.first),
            ),
            const SizedBox(height: 14),
            if (!_historique) BoutonsProgrammer(notes: n),
            if (liste.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(k(_historique ? 'historique_vide' : 'a_venir_vide'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: kPoliceTexte,
                        fontSize: 14.5,
                        color: d.texteSecondaire)),
              ),
            ...lignes,
            if (!_historique)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: TextButton.icon(
                  key: const ValueKey('jours_habituels'),
                  onPressed: _jours,
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(k('jours_habituels', {
                    'repetition': nomDuJour(a.jourRepetition),
                    'spectacle': nomDuJour(a.jourSpectacle),
                  })),
                ),
              ),
          ])
            Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: e)),
        ],
      ),
    );
  }
}

/// Une séance dans l'agenda : la date en gros à gauche, dans la couleur du
/// type ; ce qui est prévu à droite (ou « À programmer »).
class CarteSeanceAgenda extends StatelessWidget {
  const CarteSeanceAgenda(
      {required this.notes,
      required this.seance,
      this.passee = false,
      super.key});

  final NotesController notes;
  final ProchaineSeance seance;
  final bool passee;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    final s = seance;
    final couleur = d.accent(couleurSeance(s.type));
    final fond = couleurSeance(s.type).withValues(alpha: passee ? 0.08 : 0.18);
    final petit = TextStyle(
        fontFamily: kPoliceTexte, fontSize: 13.5, color: d.texteSecondaire);
    final quand = passee ? '' : quandLisible(k, notes.aujourdhui, s.date);
    final morceaux = <Widget>[
      if (s.echauffements.isNotEmpty)
        _Compte(
            Icons.local_fire_department_rounded, '${s.echauffements.length}'),
      if (s.deroule.isNotEmpty)
        _Compte(Icons.fitness_center_rounded, '${s.deroule.length}'),
      if (s.minutes > 0)
        _Compte(Icons.timer_outlined, dureeLisibleMinutes(s.minutes)),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: passee ? 0.85 : 1,
        child: DecoratedBox(
          decoration: decorCarte(d),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('agenda_${s.cle}'),
              borderRadius: BorderRadius.circular(16),
              onTap: () => ouvrirSeance(context, notes, s),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  // La date.
                  Container(
                    width: 62,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                        color: fond, borderRadius: BorderRadius.circular(12)),
                    child: Column(children: [
                      Text(
                          nomDuJour(jourSemaine(s.date))
                              .substring(0, 3)
                              .toUpperCase(),
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 11.5,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                              color: couleur)),
                      Text(
                          s.date.length >= 10
                              ? '${int.tryParse(s.date.substring(8, 10)) ?? ''}'
                              : s.date,
                          style: TextStyle(
                              fontFamily: kPoliceTitres,
                              fontSize: 24,
                              height: 1.1,
                              fontWeight: FontWeight.w700,
                              color: d.texte)),
                      Text(moisAbrege(moisDe(s.date).mois),
                          style: TextStyle(
                              fontFamily: kPoliceTexte,
                              fontSize: 12,
                              color: d.texteSecondaire)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(iconeSeance(s.type), size: 18, color: couleur),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(s.type.libelle,
                                  style: TextStyle(
                                      fontFamily: kPoliceTexte,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: d.texte)),
                            ),
                            if (quand.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(quand,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontFamily: kPoliceTexte,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: couleur)),
                              ),
                            ],
                          ]),
                          if (s.heure.isNotEmpty || s.lieu.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                  [s.heure, s.lieu]
                                      .where((x) => x.isNotEmpty)
                                      .join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: petit),
                            ),
                          const SizedBox(height: 4),
                          if (s.programmee)
                            Wrap(
                                spacing: 12,
                                runSpacing: 2,
                                children: morceaux.isEmpty
                                    ? [Text(s.objectif, style: petit)]
                                    : morceaux)
                          else
                            Text(k(passee ? 'rien_note' : 'a_programmer'),
                                style: petit.copyWith(
                                    fontStyle: FontStyle.italic,
                                    color:
                                        passee ? d.texteSecondaire : d.titre)),
                        ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: d.texteSecondaire),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Compte extends StatelessWidget {
  const _Compte(this.icone, this.texte);

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icone, size: 16, color: d.texteSecondaire),
      const SizedBox(width: 3),
      Text(texte,
          style: TextStyle(
              fontFamily: kPoliceTexte,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: d.texte)),
    ]);
  }
}

/// Une séance en pleine page : la même vue que la prochaine séance. Passée,
/// on peut la reprogrammer (le même programme, au prochain jour habituel).
class PageSeance extends StatelessWidget {
  const PageSeance({required this.notes, required this.id, super.key});

  final NotesController notes;
  final String id;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    return ListenableBuilder(
      listenable: notes,
      builder: (context, _) {
        final s = notes.agenda.parId(id);
        final passee = s != null && s.date.compareTo(notes.aujourdhui) < 0;
        return Scaffold(
          appBar: AppBar(
              title: Text(s == null
                  ? k('seance')
                  : '${s.type.libelle} · ${dateAbregee(s.date)}')),
          body: s == null
              ? Center(child: Text(k('seance_retiree')))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                VueSeance(
                                    notes: notes, seance: s, ensuite: false),
                                if (passee) ...[
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    key: const ValueKey('reprogrammer'),
                                    style: FilledButton.styleFrom(
                                        minimumSize: const Size.fromHeight(48)),
                                    onPressed: () {
                                      final nouvelle = notes.agenda
                                          .nouvelle(s.type, notes.aujourdhui);
                                      final copie = ProchaineSeance.depuisJson({
                                        ...s.versJson(),
                                        'id': nouvelle.id,
                                        'date': nouvelle.date,
                                        'whatsapp': '',
                                        'retour_titre': '',
                                        'retour_md': '',
                                      });
                                      Navigator.of(context).pushReplacement(
                                          MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  ProgrammerSeanceScreen(
                                                      notes: notes,
                                                      seance: copie,
                                                      nouvelle: true)));
                                    },
                                    icon: const Icon(Icons.replay_rounded),
                                    label: Text(k('reprogrammer')),
                                  ),
                                ],
                              ]),
                        ),
                      ),
                    ]),
        );
      },
    );
  }
}

/// Les jours habituels : un jour pour les répétitions, un pour les spectacles.
class _FeuilleJours extends StatefulWidget {
  const _FeuilleJours({required this.repetition, required this.spectacle});

  final int repetition;
  final int spectacle;

  @override
  State<_FeuilleJours> createState() => _FeuilleJoursState();
}

class _FeuilleJoursState extends State<_FeuilleJours> {
  late int _repetition = widget.repetition;
  late int _spectacle = widget.spectacle;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final d = context.destiny;
    String k(String x, [Map<String, String> v = const {}]) =>
        t.t('notes.$x', v);
    Widget ligne(TypeNote type, int valeur, ValueChanged<int> choisir) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(iconeSeance(type),
                  color: d.accent(couleurSeance(type)), size: 20),
              const SizedBox(width: 8),
              Text(type.pluriel,
                  style: TextStyle(
                      fontFamily: kPoliceTexte,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: d.texte)),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var j = 1; j <= 7; j++)
                ChoiceChip(
                  key: ValueKey('jour_${type.id}_$j'),
                  showCheckmark: false,
                  label: Text(nomDuJour(j).substring(0, 3)),
                  selected: valeur == j,
                  onSelected: (_) => setState(() => choisir(j)),
                ),
            ]),
            const SizedBox(height: 14),
          ],
        );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(k('jours_titre'),
                  style: TextStyle(
                      fontFamily: kPoliceTitres,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: d.titre)),
              const SizedBox(height: 12),
              ligne(TypeNote.repetition, _repetition, (j) => _repetition = j),
              ligne(TypeNote.spectacle, _spectacle, (j) => _spectacle = j),
              FilledButton(
                key: const ValueKey('jours_valider'),
                onPressed: () => Navigator.pop(
                    context, (repetition: _repetition, spectacle: _spectacle)),
                child: Text(k('valider')),
              ),
            ]),
      ),
    );
  }
}
