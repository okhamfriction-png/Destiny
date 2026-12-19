import 'package:flutter/material.dart';

import '../../application/notes/notes_controller.dart';
import '../../domain/notes/notes.dart';
import '../../domain/notes/notes_a_dire.dart';
import '../destiny/donnees.dart';
import '../theme/destiny_theme.dart';
import 'notes_edition.dart';

/// L'icône et la couleur d'une note, d'après ce qu'elle dit.
(IconData, Color) apparenceNote(GenreNote g) => switch (g) {
      GenreNote.important => (Icons.priority_high_rounded, DestinyCouleurs.corail),
      GenreNote.question => (Icons.help_outline_rounded, DestinyCouleurs.ciel),
      GenreNote.bravo => (Icons.star_rounded, DestinyCouleurs.ambre),
      GenreNote.rappel => (Icons.event_rounded, DestinyCouleurs.lavande),
      GenreNote.personne => (Icons.person_rounded, DestinyCouleurs.rose),
      GenreNote.simple => (Icons.chat_bubble_outline_rounded, DestinyCouleurs.turquoise),
    };

/// Ce que le meneur a à dire : une note par ligne, chacune avec son icône.
/// Un appui sur l'icône la coche (c'est dit) ; un appui long la modifie ou
/// la retire ; le champ du bas en ajoute une (ou plusieurs, collées d'un coup).
class ListeADire extends StatefulWidget {
  const ListeADire({
    required this.notes,
    required this.seance,
    required this.estDit,
    required this.basculer,
    this.ajout = true,
    super.key,
  });

  final NotesController notes;
  final ProchaineSeance seance;

  /// La note a été dite (cochée sur ce téléphone).
  final bool Function(String ligne) estDit;
  final void Function(String ligne) basculer;

  /// Le champ pour en ajouter (pas sur une séance passée).
  final bool ajout;

  @override
  State<ListeADire> createState() => _ListeADireState();
}

class _ListeADireState extends State<ListeADire> {
  final _champ = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<bool> _enregistrer(List<String> lignes) async {
    final n = widget.notes;
    setState(() => _envoi = true);
    final ok = await enregistrerNote(
        context,
        n,
        () => n.enregistrerSeance(ProchaineSeance.depuisJson({
              ...widget.seance.versJson(),
              'a_dire': lignes,
              'mis_a_jour_le': n.aujourdhui,
            })));
    if (mounted) setState(() => _envoi = false);
    return ok;
  }

  Future<void> _ajouter() async {
    final nouvelles = lignesADire(_champ.text);
    if (nouvelles.isEmpty || _envoi) return;
    final avant = widget.seance.aDire;
    if (await _enregistrer([...avant, ...nouvelles.where((x) => !avant.contains(x))])) _champ.clear();
  }

  Future<void> _modifier(int i) async {
    final lignes = widget.seance.aDire;
    final r = await showDialog<String>(context: context, builder: (_) => _DialogueNote(texte: lignes[i]));
    if (r == null || !mounted) return;
    await _enregistrer([
      for (final (j, x) in lignes.indexed)
        if (j != i) x else ...lignesADire(r),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = context.destiny;
    final t = context.textes;
    final base = TextStyle(fontFamily: kPoliceTexte, fontSize: 15, color: d.texte, height: 1.4);
    final lignes = widget.seance.aDire;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, ligne) in lignes.indexed) _note(d, base, i, ligne),
      if (widget.ajout)
        Padding(
          padding: EdgeInsets.only(top: lignes.isEmpty ? 0 : 6),
          child: TextField(
            key: const ValueKey('a_dire_champ'),
            controller: _champ,
            minLines: 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _ajouter(),
            decoration: InputDecoration(
              isDense: true,
              hintText: t.t('notes.a_dire_ajouter'),
              prefixIcon: const Icon(Icons.add_comment_outlined, size: 20),
              suffixIcon: _envoi
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                  : IconButton(
                      key: const ValueKey('a_dire_envoyer'),
                      tooltip: t.t('notes.a_dire_ajouter'),
                      icon: Icon(Icons.send_rounded, color: d.accent(DestinyCouleurs.turquoise)),
                      onPressed: _ajouter,
                    ),
            ),
          ),
        ),
    ]);
  }

  Widget _note(DestinyCouleurs d, TextStyle base, int i, String ligne) {
    final n = lireNote(ligne);
    final (icone, couleur) = apparenceNote(n.genre);
    final dit = widget.estDit(ligne);
    final style = dit ? base.copyWith(color: d.texteSecondaire) : base;
    return InkWell(
      key: ValueKey('a_dire_$i'),
      borderRadius: BorderRadius.circular(10),
      onLongPress: () => _modifier(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkResponse(
            key: ValueKey('a_dire_dit_$i'),
            radius: 18,
            onTap: () => widget.basculer(ligne),
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: dit ? null : d.teinte(couleur),
                borderRadius: BorderRadius.circular(8),
              ),
              child: dit
                  ? Icon(Icons.check_circle_rounded, size: 22, color: d.accent(DestinyCouleurs.turquoise))
                  : Icon(icone, size: 17, color: d.accent(couleur)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text.rich(
                TextSpan(children: [
                  if (n.qui.isNotEmpty)
                    TextSpan(
                        text: '${n.qui} · ',
                        style: style.copyWith(fontWeight: FontWeight.w800, color: dit ? null : d.accent(couleur))),
                  TextSpan(
                      text: n.texte,
                      style: n.genre == GenreNote.important && !dit ? style.copyWith(fontWeight: FontWeight.w700) : style),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Modifier une note, ou la retirer (rend « » pour la retirer).
class _DialogueNote extends StatefulWidget {
  const _DialogueNote({required this.texte});

  final String texte;

  @override
  State<_DialogueNote> createState() => _DialogueNoteState();
}

class _DialogueNoteState extends State<_DialogueNote> {
  late final _c = TextEditingController(text: widget.texte);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    return AlertDialog(
      title: Text(t.t('notes.a_dire_modifier')),
      content: TextField(
        key: const ValueKey('a_dire_edition'),
        controller: _c,
        autofocus: true,
        minLines: 1,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(
            key: const ValueKey('a_dire_supprimer'),
            onPressed: () => Navigator.pop(context, ''),
            child: Text(t.t('notes.supprimer'), style: TextStyle(color: context.destiny.accent(DestinyCouleurs.corail)))),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.t('notes.annuler'))),
        FilledButton(
            key: const ValueKey('a_dire_valider'),
            onPressed: () => Navigator.pop(context, _c.text),
            child: Text(t.t('notes.enregistrer'))),
      ],
    );
  }
}
