import 'dart:async';

import 'package:destiny/domain/troupe/annonce_destiny.dart';
import 'package:destiny/application/state/visual_settings.dart';
import 'package:destiny/domain/grammaire/modeles.dart';
import 'package:destiny/domain/grammaire/textes.dart';
import 'package:destiny/presentation/destiny/cartes.dart';
import 'package:destiny/presentation/destiny/composants.dart';
import 'package:destiny/presentation/destiny/donnees.dart';
import 'package:destiny/presentation/destiny/rituel_destiny.dart';
import 'package:destiny/presentation/theme/destiny_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils/grammaire_partagee.dart';
import 'outils/polices.dart';

late Grammaire g;
late TextesDestiny t;

Widget _scene(Widget enfant, {bool sombre = true, Size taille = const Size(380, 640)}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: themeDestiny(g, sombre: sombre),
      // Comme dans l'appli : les données sont au-dessus du Navigator.
      builder: (context, child) => DestinyDonnees(grammaire: g, textes: t, child: child!),
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            child: SizedBox(
              width: taille.width,
              child: SingleChildScrollView(
                child: Padding(padding: const EdgeInsets.all(16), child: enfant),
              ),
            ),
          ),
        ),
      ),
    );

Future<void> _photo(WidgetTester tester, Widget w, String nom,
    {bool sombre = true, Size ecran = const Size(420, 760)}) async {
  tester.view.physicalSize = ecran;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_scene(w, sombre: sombre));
  await tester.pumpAndSettle();
  await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/$nom.png'));
}

void main() {
  setUpAll(() async {
    final c = await chargerGrammaire();
    g = c.grammaire;
    t = c.textes;
    await chargerPolices();
  });

  group('Thème', () {
    test('les couleurs viennent de la direction artistique', () {
      final c = DestinyCouleurs.depuisGrammaire(g, sombre: true);
      expect(c.nuit, const Color(0xFF100D08));
      expect(c.or, const Color(0xFFC9A35A));
      expect(c.bleuDestiny, const Color(0xFF3F74B5));
      expect(c.famille(FamilleId.tient), const Color(0xFF4E9F7A));
      expect(c.famille(FamilleId.interprete), const Color(0xFF3F74B5));
      expect(c.famille(FamilleId.fissure), const Color(0xFFB5473A));
      expect(c.statuts[Statut.haut], const Color(0xFFD6ECD9));
      expect(c.kidsFond, const Color(0xFFF2C230));
    });

    test('Cinzel pour les titres, Montserrat pour le texte', () {
      final th = themeDestiny(g, sombre: false);
      expect(th.textTheme.headlineMedium!.fontFamily, kPoliceTitres);
      expect(th.textTheme.bodyMedium!.fontFamily, kPoliceTexte);
      expect(th.extension<DestinyCouleurs>()!.sombre, isFalse);
    });
  });

  group('Cartes (rendu)', () {
    testWidgets('carte d\'archétype, sombre', (tester) async {
      await _photo(tester,
          const CarteArchetype.archetype('leader', source: VisualSource.minimal, courant: PalierId.enferme),
          'carte_archetype_leader_sombre');
    });

    testWidgets('carte d\'archétype, clair', (tester) async {
      await _photo(tester, const CarteArchetype.archetype('paranoiaque', source: VisualSource.minimal),
          'carte_archetype_paranoiaque_clair',
          sombre: false);
    });

    testWidgets('carte d\'animal', (tester) async {
      await _photo(tester, const CarteArchetype.animal('rat', source: VisualSource.minimal), 'carte_animal_rat');
    });

    testWidgets('carte kids', (tester) async {
      await _photo(tester, const CarteArchetype.kids('loup', source: VisualSource.minimal), 'carte_kids_loup',
          sombre: false);
    });

    testWidgets('dos de carte', (tester) async {
      await _photo(tester, const DosCarte(famille: FamilleId.interprete, largeur: 300, hauteur: 420),
          'dos_carte_interprete');
    });

    testWidgets('frise des paliers avec un danger', (tester) async {
      final danger = g.dangerNomme('Un incendie')!;
      await _photo(tester, FrisePaliers(textes: danger.textes, courant: PalierId.envahit), 'frise_paliers');
    });
  });

  group('Cartes (contenu)', () {
    testWidgets('la carte montre la réplique, jamais sa source', (tester) async {
      await tester.pumpWidget(_scene(const CarteArchetype.archetype('alarmiste', source: VisualSource.minimal)));
      for (final a in g.animauxDe('alarmiste')) {
        expect(find.textContaining(a.replique), findsOneWidget);
        expect(find.textContaining(a.sourceReplique), findsNothing);
      }
      expect(find.text(g.archetype('alarmiste')!.monteeA(PalierId.envahit)), findsOneWidget);
      expect(find.text(g.famille(FamilleId.interprete).nom), findsOneWidget);
    });

    testWidgets('la carte kids montre la réplique kids et le sigle', (tester) async {
      await tester.pumpWidget(_scene(const CarteArchetype.kids('vautour', source: VisualSource.minimal)));
      final vautour = g.animal('vautour')!;
      expect(find.textContaining('Mon précieux…'), findsOneWidget);
      expect(find.textContaining(vautour.replique), findsNothing);
      expect(find.byType(SigleKids), findsOneWidget);
    });

    testWidgets('la puce de famille porte la couleur de la famille', (tester) async {
      await tester.pumpWidget(_scene(const PuceFamille(FamilleId.fissure)));
      expect(find.text(g.famille(FamilleId.fissure).nom), findsOneWidget);
    });
  });

  group('Rituel Destiny', () {
    testWidgets('l\'éclair, la lumière, puis une seule annonce, sans bouton ni voix, qui se ferme seule', (tester) async {
      var tonnerre = 0;
      await tester.pumpWidget(_scene(Builder(
        builder: (context) => TextButton(
          onPressed: () => lancerRituelDestiny(
            context,
            annonce: const AnnonceDestiny(niveau: PalierId.enferme, danger: 'Une prise d\'otage'),
            auTonnerre: () => tonnerre++,
          ),
          child: const Text('Destiny !'),
        ),
      )));
      await tester.tap(find.text('Destiny !'));
      await tester.pump();
      await tester.pump();
      expect(tonnerre, 1);
      // Pendant la lumière bleue : ni question, ni texte, ni bouton.
      await tester.pump(const Duration(milliseconds: 2400));
      expect(find.text(g.rituel.premierFige), findsNothing);
      expect(find.byType(ButtonStyleButton), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 600));
      // L'annonce : le danger, et son niveau.
      expect(find.text('Une prise d\'otage'), findsOneWidget);
      expect(find.text(PalierId.enferme.nom.toUpperCase()), findsOneWidget);
      expect(find.byType(ButtonStyleButton), findsNothing);
      // Elle se ferme seule au bout de 10 s : l'acte repart.
      await tester.pump(const Duration(seconds: 9));
      expect(find.byKey(const ValueKey('annonce_destiny')), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing);
      expect(find.text('Destiny !'), findsOneWidget);
    });

    testWidgets('DESTINY n°3 : « Il tue » et le chiffre ensemble, quand le fichier des survivants part, 5 s, puis fermé',
        (tester) async {
      final chiffre = Completer<void>();
      await tester.pumpWidget(_scene(Builder(
        builder: (context) => TextButton(
          onPressed: () => lancerRituelDestiny(context,
              annonce: const AnnonceDestiny(niveau: PalierId.tue, survivants: 2),
              momentChiffre: chiffre.future,
              reglages: const ReglagesRituel(reduireAnimations: true, dureeFige: Duration(seconds: 1))),
          child: const Text('Go'),
        ),
      )));
      await tester.tap(find.text('Go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pump(const Duration(milliseconds: 200));
      // Le Storm joue : pas d'annonce avant le chiffre.
      expect(find.byKey(const ValueKey('annonce_destiny')), findsNothing);
      expect(find.byKey(const ValueKey('annonce_survivants')), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      expect(find.byKey(const ValueKey('annonce_survivants')), findsNothing);
      // Le fichier des survivants part : « Il tue », le chiffre et sa phrase.
      chiffre.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('2'), findsOneWidget);
      expect(find.text(t.t('annonce.survivants_2')), findsOneWidget);
      expect(find.text(PalierId.tue.nom.toUpperCase()), findsOneWidget);
      expect(find.byType(ButtonStyleButton), findsNothing);
      // 5 s, puis fermé.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing);
    });

    testWidgets('DESTINY n°3 sans signal du son : le chiffre arrive quand même, vers 13 s', (tester) async {
      await tester.pumpWidget(_scene(Builder(
        builder: (context) => TextButton(
          onPressed: () => lancerRituelDestiny(context,
              annonce: const AnnonceDestiny(niveau: PalierId.tue, survivants: 1),
              reglages: const ReglagesRituel(reduireAnimations: true, dureeFige: Duration(seconds: 1))),
          child: const Text('Go'),
        ),
      )));
      await tester.tap(find.text('Go'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 12));
      expect(find.text('1'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('1'), findsOneWidget);
      expect(find.text(t.t('annonce.survivants_1')), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rituel_destiny')), findsNothing);
    });
  });
}
