import 'dart:async';

import 'package:flutter/foundation.dart';

import '../minuteur/minuteur_controller.dart';
import '../son/conduite_son.dart';
import '../son/lecteur_son.dart';
import '../son/pack_audio.dart';
import '../son/reglages_regie_son.dart';
import 'seance_exercice_destiny.dart';

/// La musique d'un exercice : rien, ou la musique d'un acte (1 à 4) sur le
/// lieu de l'exercice, comme dans Duo. Elle part avec le chrono, se met en
/// pause et repart avec lui, et s'arrête à la fin ou à la remise à zéro.
class MusiqueExercice extends ChangeNotifier implements MusiqueMinuteur {
  MusiqueExercice({
    required PackAudio pack,
    required ValeursRegieSon Function() valeurs,
    bool Function()? muet,
    VoidCallback? avantMusique,
    LecteurSon Function(BusSon bus)? fabrique,
    Future<void> Function(Duration)? attendre,
  })  : _valeurs = valeurs,
        _reglages = ReglagesConduiteExercice(valeurs()) {
    conduite = ConduiteSon(
      pack: pack,
      reglages: _reglages,
      muet: muet,
      avantMusique: avantMusique,
      fabrique: fabrique,
      attendre: attendre,
      // Sans pack : l'ambiance embarquée du lieu.
      choixSansPack: (_) => 'lieu',
    );
  }

  final ValeursRegieSon Function() _valeurs;
  final ReglagesConduiteExercice _reglages;
  late final ConduiteSon conduite;

  int _acte = 0;

  /// L'acte dont on joue la musique ; 0 : sans musique.
  int get acte => _acte;
  set acte(int a) {
    final n = a.clamp(0, 4);
    if (n == _acte) return;
    _acte = n;
    // Changer d'acte en jouant : on coupe, la nouvelle partira au prochain départ.
    if (_joue) arreter();
    notifyListeners();
  }

  String? _lieuId;

  /// Le lieu du pack dont on joue la musique (null : aucun lieu connu).
  String? get lieuId => _lieuId;
  set lieuId(String? id) {
    if (id == _lieuId) return;
    _lieuId = id;
    if (_joue) arreter();
    notifyListeners();
  }

  /// Il y a une musique à jouer.
  bool get active => _acte > 0 && _lieuId != null;

  bool _joue = false;

  /// La musique a été lancée (et pas encore arrêtée).
  bool get joue => _joue;

  @override
  void demarrer() {
    if (!active) return;
    _reglages.remplacer(_valeurs());
    _joue = true;
    conduite.preparer(lieuId: _lieuId!, dangerId: '', acte: 1);
    unawaited(conduite.ouverture(acte: _acte));
    notifyListeners();
  }

  @override
  void pause() {
    if (_joue) unawaited(conduite.pause());
  }

  @override
  void reprendre() {
    if (_joue) unawaited(conduite.reprendre());
  }

  @override
  void arreter() {
    if (!_joue) return;
    _joue = false;
    unawaited(conduite.stopTout());
    notifyListeners();
  }

  @override
  void dispose() {
    if (_joue) unawaited(conduite.stopTout());
    conduite.dispose();
    super.dispose();
  }
}
