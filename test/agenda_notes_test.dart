import 'package:destiny/domain/notes/notes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const jour = '2026-12-18'; // un vendredi

  AgendaNotes agenda() => const AgendaNotes()
      .avec(const ProchaineSeance(id: 'a', date: '2026-12-13', lieu: 'Vilar', heure: '14 h'))
      .avec(const ProchaineSeance(id: 'b', date: '2026-12-18', type: TypeNote.spectacle, lieu: 'Théâtre'))
      .avec(const ProchaineSeance(id: 'c', date: '2026-12-20', lieu: 'Claudel', heure: '15 h'));

  test('les séances passées forment l\'historique, la plus récente d\'abord', () {
    final a = agenda();
    expect([for (final s in a.aVenir(jour)) s.id], ['b', 'c']);
    expect([for (final s in a.passees(jour)) s.id], ['a']);
    expect(a.prochaine(jour)?.id, 'b');
    expect(a.prochaine(jour, type: TypeNote.repetition)?.id, 'c');
  });

  test('répétitions le dimanche, spectacles le vendredi : la prochaine date libre', () {
    final a = agenda();
    expect(a.prochaineDateLibre(TypeNote.repetition, jour), '2026-12-27');
    expect(a.prochaineDateLibre(TypeNote.spectacle, jour), '2026-12-25');
    final n = a.nouvelle(TypeNote.repetition, jour);
    expect((n.date, n.lieu, n.heure), ('2026-12-27', 'Claudel', '15 h'));
    final jeudi = a.avecJours(spectacle: DateTime.thursday);
    expect(jeudi.prochaineDateLibre(TypeNote.spectacle, jour), '2026-12-24');
  });

  test('remplacer, retirer, relire', () {
    var a = agenda().avec(const ProchaineSeance(
        id: 'c', date: '2026-12-21', echauffements: ['Le miroir · 5 min'], deroule: ['Duo · 2 min']));
    expect(a.seances.length, 3);
    expect(a.parId('c')?.date, '2026-12-21');
    a = a.sans('a');
    final relu = AgendaNotes.depuisJson(a.versJson());
    expect([for (final s in relu.seances) s.id], ['b', 'c']);
    expect(relu.parId('c')?.echauffements, ['Le miroir · 5 min']);
    expect(relu.parId('c')?.minutes, 7);
  });

  test('l\'ancienne prochaine séance et ses suivantes deviennent l\'agenda', () {
    final ancienne = ProchaineSeance.depuisJson({
      'date': '2026-11-22',
      'type': 'repetition',
      'objectif': 'Les lieux',
      'suivantes': [
        {'date': '2026-11-22', 'type': 'repetition'},
        {'date': '2026-11-27', 'type': 'spectacle', 'lieu': 'Théâtre'},
      ],
    });
    final a = AgendaNotes.depuisAncienne(ancienne);
    expect(a.seances.length, 2);
    expect(a.seances.first.objectif, 'Les lieux');
    expect(a.seances.first.suivantes, isEmpty);
    expect(a.passees(jour).length, 2);
  });

  test('les durées : minutes, décimales, heures', () {
    expect(minutesDesLignes(['A · 3,5 min', 'B · 2 min', 'C · 1 h 30', 'D']), 96);
    expect(dureeLisibleMinutes(75), '1 h 15');
    expect(dureeLisibleMinutes(45), '45 min');
  });

  test('WhatsApp : les échauffements passent avant les exercices', () {
    const s = ProchaineSeance(date: '2026-12-20', echauffements: ['Le miroir'], deroule: ['Duo']);
    final texte = whatsappSeance(s, modeleProchaineSeance);
    expect(texte.indexOf('Le miroir'), lessThan(texte.indexOf('Duo')));
    final sansPartie = whatsappSeance(s, '• {étape}');
    expect(sansPartie, contains('Le miroir'));
  });
}
