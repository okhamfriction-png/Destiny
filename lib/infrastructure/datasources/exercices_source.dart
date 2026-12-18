import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../domain/entities/exercice.dart';
import '../../domain/exercices/exercices_perso.dart';

/// Charge le carnet `assets/data/exercices.json`, avec les [ajouts] de la
/// troupe (`donnees/exercices.json`, voir [fusionnerCarnet]). Si le fichier
/// manque ou est illisible, rend un carnet vide : les exercices de la
/// grammaire restent.
Future<CarnetExercices> chargerCarnetExercices({AssetBundle? bundle, Map<String, dynamic>? ajouts}) async {
  try {
    // Lu en octets : au-delà de 50 Ko, `loadString` passe par un isolate, plus
    // lent pour si peu.
    final octets = await (bundle ?? rootBundle).load('assets/data/exercices.json');
    final base = jsonDecode(utf8.decode(Uint8List.sublistView(octets))) as Map<String, dynamic>;
    return CarnetExercices.depuisJson(fusionnerCarnet(base, ajouts));
  } catch (_) {
    return CarnetExercices.vide;
  }
}

/// Le carnet livré avec l'appli, tel quel (pour vérifier des ajouts).
Future<Map<String, dynamic>> carnetLivre({AssetBundle? bundle}) async {
  final octets = await (bundle ?? rootBundle).load('assets/data/exercices.json');
  return jsonDecode(utf8.decode(Uint8List.sublistView(octets))) as Map<String, dynamic>;
}
