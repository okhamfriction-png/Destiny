import 'package:destiny/domain/notes/notes.dart';
import 'package:destiny/domain/notes/notes_a_dire.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('les notes tapées ou collées se mettent au propre : une par ligne, sans puce', () {
    expect(lignesADire('• un\n\n  2) deux\n- [ ] trois\n* quatre\n— cinq'), ['un', 'deux', 'trois', 'quatre', 'cinq']);
    expect(lignesADire('   \n'), isEmpty);
  });

  test('chaque note prend son genre d\'après ce qu\'elle dit', () {
    expect(lireNote('- ! ne jamais lâcher son partenaire'),
        (genre: GenreNote.important, qui: '', texte: 'Ne jamais lâcher son partenaire'));
    expect(lireNote('Attention aux entrées'), (genre: GenreNote.important, qui: '', texte: 'Attention aux entrées'));
    expect(lireNote('Important : arriver tôt').qui, '');
    expect(lireNote('Gabriel : plus de voix'), (genre: GenreNote.personne, qui: 'Gabriel', texte: 'Plus de voix'));
    expect(lireNote('@Elena bravo pour samedi'), (genre: GenreNote.bravo, qui: 'Elena', texte: 'Bravo pour samedi'));
    expect(lireNote('La salle : on range à 17 h').qui, '');
    expect(lireNote('Qui vient plus tôt ?').genre, GenreNote.question);
    expect(lireNote('Merci à tous pour vendredi').genre, GenreNote.bravo);
    expect(lireNote('Penser aux places du spectacle').genre, GenreNote.rappel);
    expect(lireNote('Rappel : la tenue noire').genre, GenreNote.rappel);
    expect(lireNote('On garde dix minutes pour le débrief').genre, GenreNote.simple);
  });

  test('les notes à dire font l\'aller-retour avec l\'agenda', () {
    const s = ProchaineSeance(date: '2026-12-20', aDire: ['Bravo', 'Gabriel : plus fort']);
    expect(ProchaineSeance.depuisJson(s.versJson()).aDire, s.aDire);
    expect(const ProchaineSeance(date: '2026-12-20').versJson().containsKey('a_dire'), isFalse);
    expect(s.avecDeroule(const ['Duo · 2 min'], jour: '2026-12-19').aDire, s.aDire);
  });
}
