import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../../domain/entities/exercice.dart';

/// Charge le carnet `assets/data/exercices.json`. Si le fichier manque ou
/// est illisible, rend un carnet vide : les exercices de la grammaire restent.
Future<CarnetExercices> chargerCarnetExercices({AssetBundle? bundle}) async {
  try {
    // Lu en octets : au-delà de 50 Ko, `loadString` passe par un isolate, plus
    // lent pour si peu.
    final octets = await (bundle ?? rootBundle).load('assets/data/exercices.json');
    return CarnetExercices.depuisJson(jsonDecode(utf8.decode(Uint8List.sublistView(octets))) as Map<String, dynamic>);
  } catch (_) {
    return CarnetExercices.vide;
  }
}
