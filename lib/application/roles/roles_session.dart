import 'package:flutter/foundation.dart';

import '../../domain/roles/roles.dart';
import '../../domain/troupe/session.dart';
import '../state/reglages_destiny.dart';
import 'roles_controller.dart';

/// Les rôles d'une session de la Troupe. En répétition, l'appli tire tout ;
/// en spectacle, le public donne les rôles duo par duo, ou l'appli les tire
/// (un réglage). Chaque changement est rangé dans la session ; tout est figé
/// dès que l'acte 1 est lancé.
class RolesSession {
  RolesSession({
    required this.session,
    required this.reglages,
    required BanqueRoles banque,
    required this.rolesDuLieu,
    required this.sauver,
  }) : controleur = RolesController(
          banque: banque,
          nombre: session.personnages.length,
          avecSituation: reglages.situationDepart,
        ) {
    if (!session.roles.estVide) controleur.remplacer(session.roles);
    controleur.reprendreLieu(session.lieuNom, rolesDuLieu());
    if (session.rolesFiges) controleur.verrouiller();
    controleur.addListener(_ranger);
  }

  final SessionTroupe session;
  final ReglagesDestiny reglages;

  /// Les rôles du lieu de la session, dans le catalogue.
  final List<String> Function() rolesDuLieu;
  final VoidCallback sauver;
  final RolesController controleur;

  /// Vrai si c'est le public qui donne les rôles.
  bool get parPublic => session.type == TypeSession.spectacle && reglages.rolesParPublic;

  void _ranger() {
    if (controleur.verrouille || identical(session.roles, controleur.tirage)) return;
    session.roles = controleur.tirage;
    sauver();
  }

  /// Remet les rôles d'accord avec la session : le lieu, le nombre de
  /// comédiens, qui les donne. Rien ne bouge s'ils le sont déjà.
  void accorder() {
    if (session.rolesFiges) {
      controleur.verrouiller();
      return;
    }
    final t = session.roles;
    final bon = !t.estVide &&
        t.lieu == session.lieuNom &&
        t.roles.length == session.personnages.length &&
        t.parPublic == parPublic &&
        (parPublic || t.duos.every((d) => d.relation != null));
    if (!bon) retirer();
  }

  /// Repart de zéro : un nouveau tirage, ou des cartes vides à remplir avec
  /// le public.
  void retirer() {
    final r = controleur;
    if (r.verrouille || session.lieuNom.isEmpty) return;
    if (parPublic) {
      final n = session.personnages.length;
      r.reprendreLieu(session.lieuNom, rolesDuLieu());
      r.remplacer(TirageRoles(
        lieu: session.lieuNom,
        roles: List.filled(n, RoleTire.aucun),
        duos: List.filled(n ~/ 2, const DuoTire()),
        parPublic: true,
      ));
    } else {
      r.reprendreLieu(session.lieuNom, rolesDuLieu());
      r.ajusterNombre(session.personnages.length);
      r.tirer();
    }
  }

  void dispose() {
    controleur.removeListener(_ranger);
    controleur.dispose();
  }
}
