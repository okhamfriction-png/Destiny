import 'dart:convert';
import 'dart:io';

import 'package:destiny/application/roles/banques_store.dart';

import 'package:destiny/infrastructure/datasources/grammaire_source.dart';
import 'package:destiny/infrastructure/datasources/local_json_datasource.dart';

/// Lit un fichier du projet (les tests tournent à la racine du dépôt).
Future<String> lireFichier(String chemin) => File(chemin).readAsString();

/// La vraie grammaire du dépôt, lue depuis le disque.
final GrammaireSource sourceDeTest = GrammaireSource(lire: lireFichier);

Future<GrammaireChargee> chargerGrammaire() {
  chargerBanquesDeTest();
  return sourceDeTest.charger();
}

/// Les banques des rôles (`roles.json` et `roles_evenements.json`), lues depuis le disque
/// sans attendre : les écrans qui tirent des rôles les trouvent prêtes.
void chargerBanquesDeTest() {
  Map<String, dynamic> lire(String chemin) => jsonDecode(File(chemin).readAsStringSync()) as Map<String, dynamic>;
  BanquesStore.instance.chargerDepuis(lire(BanquesStore.asset), lire(BanquesStore.assetEvenements));
}

/// La source de données du catalogue, branchée sur la vraie grammaire.
LocalJsonDataSource donneesDeTest() =>
    LocalJsonDataSource(grammaire: sourceDeTest, lire: lireFichier);
