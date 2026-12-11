import 'dart:math';

import 'package:flutter/material.dart';

import '../destiny/donnees.dart';
import '../destiny/page.dart';
import '../theme/destiny_theme.dart';
import 'repertoire_exercices.dart';

/// Les virelangues : un tirage au hasard, et un affichage en
/// grand pour s'entraîner à voix haute.
class DictionScreen extends StatefulWidget {
  const DictionScreen({super.key, required this.virelangues});

  final List<String> virelangues;

  @override
  State<DictionScreen> createState() => _DictionScreenState();
}

class _DictionScreenState extends State<DictionScreen> {
  final Random _rng = Random();
  final ScrollController _defilement = ScrollController();
  int? _choisi;

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  void _auHasard() {
    final n = widget.virelangues.length;
    if (n == 0) return;
    var i = _rng.nextInt(n);
    if (n > 1 && i == _choisi) i = (i + 1) % n;
    setState(() => _choisi = i);
    if (_defilement.hasClients) {
      _defilement.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    final c = context.destiny;
    const couleur = DestinyCouleurs.rose;
    final total = widget.virelangues.length;
    final courant = _choisi == null ? null : widget.virelangues[_choisi!];
    String k(String x, [Map<String, String> v = const {}]) => t.t('exercices.$x', v);
    return Scaffold(
      appBar: AppBar(title: Text(k('menu.virelangues')), actions: [
        BoutonFavori(id: kIdVirelangues, nom: k('menu.virelangues')),
      ]),
      body: ListView(
      controller: _defilement,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        SectionDestiny(titre: k('diction'), espace: 0, enfants: [
          Paragraphe(k('diction_aide', {'n': '$total'})),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: couleur.withValues(alpha: c.sombre ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: couleur.withValues(alpha: 0.5)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (courant != null)
                Text(k('numero', {'n': '${_choisi! + 1}', 'total': '$total'}),
                    style: TextStyle(
                        fontFamily: kPoliceTexte,
                        fontSize: 12,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                        color: c.texteSecondaire)),
              const SizedBox(height: 8),
              Text(
                courant ?? k('diction_vide'),
                style: TextStyle(
                  fontFamily: kPoliceTexte,
                  color: courant == null ? c.texteSecondaire : c.texte,
                  fontSize: courant == null ? 15 : 22,
                  height: 1.35,
                  fontWeight: courant == null ? FontWeight.w500 : FontWeight.w800,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _auHasard,
            icon: const Icon(Icons.shuffle_rounded),
            label: Text(k('au_hasard')),
          ),
        ]),
        SectionDestiny(titre: k('tous_virelangues'), enfants: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: _choisi == i ? couleur.withValues(alpha: 0.14) : c.carte,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: () => setState(() => _choisi = i),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _choisi == i ? couleur : c.filet),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: 28,
                        child: Text('${i + 1}',
                            style: TextStyle(
                                fontFamily: kPoliceTexte, fontWeight: FontWeight.w700, color: c.texteSecondaire)),
                      ),
                      Expanded(
                        child: Text(widget.virelangues[i],
                            style: TextStyle(fontFamily: kPoliceTexte, height: 1.3, color: c.texte)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ],
      ),
    );
  }
}
