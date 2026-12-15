import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny/application/maximes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final banque = BanqueMaximes.depuisJson(jsonDecode(File('assets/data/maximes.json').readAsStringSync()));

  test('toutes les maximes de La Rochefoucauld, et les grands auteurs', () {
    // Les 528 « Réflexions morales » de l'édition de 1817.
    expect(banque.rochefoucauld, hasLength(528));
    expect(banque.rochefoucauld.map((m) => m.texte), contains("L'amour-propre est le plus grand de tous les flatteurs."));
    expect(banque.rochefoucauld.map((m) => m.texte),
        contains("Le soleil ni la mort ne se peuvent regarder fixement."));
    expect(banque.autres.length, greaterThanOrEqualTo(100));
    final auteurs = {for (final m in banque.autres) m.auteur};
    expect(
        auteurs,
        containsAll([
          'William Shakespeare', 'Molière', 'Montaigne', 'Victor Hugo', 'Honoré de Balzac', //
          'Fiodor Dostoïevski', 'Albert Camus', 'Blaise Pascal', 'Sénèque',
        ]));
  });

  test('chaque maxime : un texte, un auteur, une œuvre, sans doublon', () {
    final toutes = [...banque.autres, ...banque.rochefoucauld];
    expect({for (final m in toutes) m.texte}, hasLength(toutes.length));
    for (final m in toutes) {
      expect(m.texte, isNotEmpty);
      expect(m.auteur, isNotEmpty, reason: m.texte);
      expect(m.oeuvre, isNotEmpty, reason: m.texte);
      expect(m.texte.trim(), m.texte);
      expect(RegExp(r'[.!?…»]$').hasMatch(m.texte), isTrue, reason: m.texte);
      // L'orthographe de 1817 est modernisée (« sentimens », « long-temps »).
      expect(RegExp(r'\b\w+(mens|tans)\b|long-temps|sur-tout').hasMatch(m.texte), isFalse, reason: m.texte);
    }
    // Hors La Rochefoucauld : une phrase courte.
    for (final m in banque.autres) {
      expect(m.texte.split(' ').length, lessThanOrEqualTo(30), reason: m.texte);
    }
  });

  test('le tirage : une fois sur deux La Rochefoucauld ; « une autre » ne redonne jamais la même', () {
    expect(banque.duTirage(0), banque.autres.first);
    expect(banque.duTirage(1), banque.rochefoucauld.first);
    expect(banque.duTirage(2), banque.autres[1]);
    final hasard = Random(3);
    var m = banque.duTirage(0);
    var lr = 0;
    for (var i = 0; i < 400; i++) {
      final suivante = banque.autre(hasard, sauf: m);
      expect(suivante, isNot(m));
      if (suivante!.auteur == BanqueMaximes.kLaRochefoucauld) lr++;
      m = suivante;
    }
    expect(lr, inInclusiveRange(150, 250));
    // Une banque vide ne casse rien.
    expect(BanqueMaximes(const []).duTirage(4), isNull);
    expect(BanqueMaximes(const []).autre(hasard), isNull);
    expect(BanqueMaximes.depuisJson('pas une table').vide, isTrue);
  });
}
