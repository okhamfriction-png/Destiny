import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

/// Une maxime d'un grand auteur : la phrase, qui l'a écrite, et où.
typedef Maxime = ({String texte, String auteur, String oeuvre});

extension SignatureMaxime on Maxime {
  /// « — Molière, La Critique de l'École des femmes ».
  String get signature => oeuvre.isEmpty ? '— $auteur' : '— $auteur, $oeuvre';
}

/// Les maximes du jour (`assets/data/maximes.json`) : toutes celles de La
/// Rochefoucauld, et une phrase de chaque grand auteur.
class BanqueMaximes {
  BanqueMaximes(List<Maxime> toutes)
      : rochefoucauld = [for (final m in toutes) if (m.auteur == kLaRochefoucauld) m],
        autres = [for (final m in toutes) if (m.auteur != kLaRochefoucauld) m];

  static const String kLaRochefoucauld = 'La Rochefoucauld';
  static const String chemin = 'assets/data/maximes.json';

  final List<Maxime> rochefoucauld;
  final List<Maxime> autres;

  int get nombre => rochefoucauld.length + autres.length;
  bool get vide => nombre == 0;

  factory BanqueMaximes.depuisJson(Object? j) => BanqueMaximes([
        if (j is Map && j['maximes'] is List)
          for (final m in j['maximes'] as List)
            if (m is Map && '${m['t'] ?? ''}'.trim().isNotEmpty)
              (texte: '${m['t']}'.trim(), auteur: '${m['a'] ?? ''}'.trim(), oeuvre: '${m['o'] ?? ''}'.trim()),
      ]);

  static BanqueMaximes? _cache;

  /// La banque de l'appli, lue une seule fois.
  static Future<BanqueMaximes> charger() async {
    final deja = _cache;
    if (deja != null) return deja;
    try {
      // Les octets, puis le texte : pas d'isolat, même pour un gros fichier.
      final octets = await rootBundle.load(chemin);
      return _cache = BanqueMaximes.depuisJson(jsonDecode(utf8.decode(octets.buffer.asUint8List())));
    } catch (_) {
      return BanqueMaximes(const []);
    }
  }

  List<Maxime> _liste(bool laRochefoucauld) {
    final l = laRochefoucauld ? rochefoucauld : autres;
    return l.isEmpty ? (laRochefoucauld ? autres : rochefoucauld) : l;
  }

  /// La maxime d'un tirage : une fois sur deux La Rochefoucauld, une fois
  /// sur deux un autre auteur (le tirage 0 donne la première des autres).
  Maxime? duTirage(int n) {
    if (vide) return null;
    final l = _liste(n.isOdd);
    return l[(n ~/ 2) % l.length];
  }

  /// Une autre maxime que [sauf], au hasard : une fois sur deux La
  /// Rochefoucauld.
  Maxime? autre(Random hasard, {Maxime? sauf}) {
    if (vide) return null;
    for (var essai = 0; essai < 20; essai++) {
      final l = _liste(hasard.nextBool());
      final m = l[hasard.nextInt(l.length)];
      if (m != sauf) return m;
    }
    return sauf;
  }
}
