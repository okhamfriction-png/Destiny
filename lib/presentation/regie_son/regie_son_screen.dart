import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/son/conduite_son.dart';
import '../../application/son/regie_son.dart';
import '../../application/son/reglages_regie_son.dart';
import '../../application/state/music_controller.dart';
import '../../domain/exercices/exercices_destiny.dart' show TypeDanger;
import '../../domain/troupe/annonce_destiny.dart' show kSurvivantsMax;
import '../destiny/donnees.dart';
import '../destiny/page.dart';
import 'pack_audio_screen.dart';
import 'repere_phase.dart';

/// « Régie son du spectacle » : la conduite automatique (musique par acte,
/// son de chaque DESTINY) et un banc d'essai pour répéter la régie sans
/// chrono. Aucun bruitage.
class RegieSonScreen extends StatelessWidget {
  const RegieSonScreen({super.key, required this.regieSon, required this.musique});

  final RegieSon regieSon;
  final MusicController musique;

  ReglagesRegieSon get _r => regieSon.reglages;

  @override
  Widget build(BuildContext context) {
    final t = context.textes;
    String k(String x, [Map<String, String> v = const {}]) => t.t('regie_son.r.$x', v);
    return ListenableBuilder(
      listenable: Listenable.merge([_r, regieSon.pack]),
      builder: (context, _) {
        final v = _r.v;
        void change(void Function(ValeursRegieSon v) f) => _r.modifier(f);
        final pack = regieSon.pack;
        return PageDestiny(
          titre: k('titre'),
          enfants: [
            SectionDestiny(titre: k('pack'), espace: 0, enfants: [
              SwitchListTile(
                key: const ValueKey('pack_actif'),
                contentPadding: EdgeInsets.zero,
                title: Text(k('pack_actif')),
                subtitle: Text(k('pack_actif_aide')),
                value: v.packActif,
                onChanged: (x) => change((v) => v.packActif = x),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(pack.disponible ? Icons.library_music_rounded : Icons.library_music_outlined),
                title: Text(t.t('regie_son.pack.titre')),
                subtitle: Text(pack.disponible
                    ? t.t(pack.integre ? 'regie_son.pack.integre_n' : 'regie_son.pack.fichiers_n',
                        {'n': '${pack.index.chemins.length}'})
                    : t.t('regie_son.pack.aucun_fichier')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => PackAudioScreen(regieSon: regieSon))),
              ),
            ]),
            SectionDestiny(titre: k('enchainement'), enfants: [
              SegmentedButton<bool>(
                key: const ValueKey('enchainement'),
                segments: [
                  ButtonSegment(value: true, label: Text(k('fluide')), icon: const Icon(Icons.waves_rounded)),
                  ButtonSegment(
                      value: false, label: Text(k('classique')), icon: const Icon(Icons.linear_scale_rounded)),
                ],
                selected: {v.fluide},
                onSelectionChanged: (x) => change((v) => v.fluide = x.first),
              ),
              const SizedBox(height: 8),
              Paragraphe(k(v.fluide ? 'fluide_aide' : 'classique_aide'), italique: true),
              if (v.fluide) ...[
                SwitchListTile(
                  key: const ValueKey('musique_apres_destiny'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(k('musique_apres_destiny')),
                  subtitle: Text(k('musique_apres_destiny_aide')),
                  value: v.musiqueApresDestiny,
                  onChanged: (x) => change((v) => v.musiqueApresDestiny = x),
                ),
                _Curseur(k(v.musiqueApresDestiny ? 'montee_apres' : 'montee'), v.monteeDestiny, 3, 20, 17,
                    (x) => change((v) => v.monteeDestiny = x),
                    suffixe: 's'),
                _Curseur(k('maintien'), v.maintienDestiny, 0, 30, 30, (x) => change((v) => v.maintienDestiny = x),
                    suffixe: 's'),
                _Curseur(k('maintien_ouverture'), v.maintienOuverture, 0, 60, 60,
                    (x) => change((v) => v.maintienOuverture = x),
                    suffixe: 's'),
                _Curseur(k('descente'), v.descenteFond, 1, 10, 18, (x) => change((v) => v.descenteFond = x),
                    suffixe: 's'),
                _Curseur(k('sortie_sous_destiny'), v.sortieSousDestiny, 0.5, 5, 9,
                    (x) => change((v) => v.sortieSousDestiny = x),
                    suffixe: 's'),
              ],
            ]),
            SectionDestiny(titre: k('musique'), enfants: [
              Paragraphe(k(v.fluide ? 'musique_aide_fluide' : 'musique_aide'), italique: true),
              for (var a = 1; a <= 4; a++)
                _CarteActe(
                  acte: a,
                  titre: k('acte', {'n': '$a'}),
                  v: v,
                  k: k,
                  change: change,
                ),
              _Curseur(k('fondu_sortie'), v.fonduSortie, 0, 6, 12, (x) => change((v) => v.fonduSortie = x),
                  suffixe: 's'),
              _Bascule(k('repli_famille'), v.repliFamille, (x) => change((v) => v.repliFamille = x),
                  aide: k('repli_famille_aide')),
              if (!v.fluide) ...[
                _Bascule(k('ambiance_apres'), v.ambianceApresMusique, (x) => change((v) => v.ambianceApresMusique = x),
                    aide: k('ambiance_apres_aide')),
                if (v.ambianceApresMusique)
                  _Curseur(k('volume_ambiance'), v.volumeAmbiance, 0, 1, 20, (x) => change((v) => v.volumeAmbiance = x),
                      pourcent: true),
                _Bascule(k('boucle'), v.boucle, (x) => change((v) => v.boucle = x), aide: k('boucle_aide')),
              ],
            ]),
            if (!v.fluide)
              SectionDestiny(titre: k('son_destiny'), enfants: [
                _Curseur(
                  v.chevauchement == 0
                      ? k('attendre_fin')
                      : k('chevauchement', {'n': v.chevauchement.toStringAsFixed(1)}),
                  v.chevauchement,
                  0,
                  10,
                  20,
                  (x) => change((v) => v.chevauchement = x),
                  suffixe: 's',
                ),
              ]),
            SectionDestiny(titre: k('fin'), enfants: [
              _Bascule(k('conclusion_fin'), v.conclusionFinChrono, (x) => change((v) => v.conclusionFinChrono = x),
                  aide: k('conclusion_fin_aide')),
              _Bascule(k('coupure_fin'), v.coupureFinChrono, (x) => change((v) => v.coupureFinChrono = x),
                  aide: k('coupure_fin_aide')),
              _Curseur(k('fondu_fin'), v.fonduFin, 2, 20, 18, (x) => change((v) => v.fonduFin = x), suffixe: 's'),
            ]),
            SectionDestiny(titre: k('tester'), enfants: [
              Paragraphe(k('tester_aide'), italique: true),
              if (pack.disponible) _BancEssai(regieSon: regieSon, k: k) else Paragraphe(t.t('regie_son.banque_vide')),
            ]),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _r.remettre,
                icon: const Icon(Icons.restart_alt_rounded),
                label: Text(k('remettre')),
              ),
            ),
          ],
        );
      },
    );
  }
}

// --------------------------------------------------------------- éléments

typedef _Texte = String Function(String, [Map<String, String>]);

class _Bascule extends StatelessWidget {
  const _Bascule(this.titre, this.valeur, this.onChange, {this.aide});

  final String titre;
  final bool valeur;
  final ValueChanged<bool> onChange;
  final String? aide;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(titre),
        subtitle: aide == null ? null : Text(aide!),
        value: valeur,
        onChanged: onChange,
      );
}

class _Curseur extends StatelessWidget {
  const _Curseur(this.titre, this.valeur, this.min, this.max, this.divisions, this.onChange,
      {this.suffixe = '', this.pourcent = false});

  final String titre;
  final double valeur;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChange;
  final String suffixe;
  final bool pourcent;

  String get _texte {
    if (pourcent) return '${(valeur * 100).round()} %';
    final n = valeur == valeur.roundToDouble() ? valeur.abs().toStringAsFixed(0) : valeur.abs().toStringAsFixed(1);
    final s = valeur < 0 ? '−' : '';
    return '$s$n $suffixe';
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(titre)),
            Text(_texte, style: Theme.of(context).textTheme.labelLarge),
          ]),
          Slider(
            value: valeur.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: _texte,
            onChanged: onChange,
          ),
        ]),
      );
}

class _CarteActe extends StatelessWidget {
  const _CarteActe({required this.acte, required this.titre, required this.v, required this.k, required this.change});

  final int acte;
  final String titre;
  final ValeursRegieSon v;
  final _Texte k;
  final void Function(void Function(ValeursRegieSon v) f) change;

  @override
  Widget build(BuildContext context) {
    final i = acte - 1;
    return CadreLisere(
      couleur: Theme.of(context).colorScheme.primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(titre, style: Theme.of(context).textTheme.titleMedium)),
          Switch(value: v.musiqueActe[i], onChanged: (x) => change((v) => v.musiqueActe[i] = x)),
        ]),
        if (v.musiqueActe[i] && v.fluide) ...[
          _Curseur(k('volume_max'), v.volumeActe[i], 0, 1, 20, (x) => change((v) => v.volumeActe[i] = x),
              pourcent: true),
          _Curseur(k('niveau_fond'), v.niveauFond[i], 0, 1, 20, (x) => change((v) => v.niveauFond[i] = x),
              pourcent: true),
        ],
        if (v.musiqueActe[i] && !v.fluide) ...[
          _Curseur(k('volume_depart'), v.volumeActe[i], 0, 1, 20, (x) => change((v) => v.volumeActe[i] = x),
              pourcent: true),
          _Curseur(k('fondu_entree'), v.fonduEntree[i], 0, 10, 20, (x) => change((v) => v.fonduEntree[i] = x),
              suffixe: 's'),
          _EditeurCourbe(acte: acte, v: v, k: k, change: change),
        ],
      ]),
    );
  }
}

/// La courbe de volume d'un acte : le volume de départ, puis des repères
/// « à tant de secondes, tant de pour cent », et 0 % à la fin du morceau.
/// Entre deux repères, le volume change tout seul, en ligne droite.
class _EditeurCourbe extends StatelessWidget {
  const _EditeurCourbe({required this.acte, required this.v, required this.k, required this.change});

  final int acte;
  final ValeursRegieSon v;
  final _Texte k;
  final void Function(void Function(ValeursRegieSon v) f) change;

  int get _i => acte - 1;

  void _ajouter() => change((v) {
        final c = v.courbes[_i];
        final dernier = c.isEmpty ? PointVolume(0, v.volumeActe[_i]) : c.last;
        c.add(PointVolume((dernier.secondes + 30).clamp(5, 600), (dernier.volume - 0.1).clamp(0.0, 1.0)));
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final points = v.courbes[_i];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 6),
      Text(k('courbe'), style: theme.textTheme.titleSmall),
      Text(k('courbe_aide'), style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      SizedBox(
        height: 70,
        child: CustomPaint(
          painter: _PeintreCourbe(
            depart: v.volumeActe[_i],
            points: [for (final p in points) (p.secondes, p.volume)],
            finAZero: v.finAZero[_i],
            couleur: theme.colorScheme.primary,
            trait: theme.dividerColor,
          ),
        ),
      ),
      for (var j = 0; j < points.length; j++)
        Container(
          key: ValueKey('repere_${acte}_$j'),
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            Expanded(
              child: Column(children: [
                _Curseur(k('repere_temps'), points[j].secondes, 5, 600, 119,
                    (x) => change((v) => v.courbes[_i][j].secondes = x.roundToDouble()),
                    suffixe: 's'),
                _Curseur(
                    k('repere_volume'), points[j].volume, 0, 1, 20, (x) => change((v) => v.courbes[_i][j].volume = x),
                    pourcent: true),
              ]),
            ),
            IconButton(
              tooltip: k('repere_retirer'),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => change((v) => v.courbes[_i].removeAt(j)),
            ),
          ]),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: ValueKey('ajouter_repere_$acte'),
          onPressed: points.length >= 8 ? null : _ajouter,
          icon: const Icon(Icons.add_rounded),
          label: Text(k('repere_ajouter')),
        ),
      ),
      _Bascule(k('fin_zero'), v.finAZero[_i], (x) => change((v) => v.finAZero[_i] = x), aide: k('fin_zero_aide')),
    ]);
  }
}

/// Le dessin de la courbe : le volume (en hauteur) au fil de la musique.
class _PeintreCourbe extends CustomPainter {
  _PeintreCourbe({
    required this.depart,
    required this.points,
    required this.finAZero,
    required this.couleur,
    required this.trait,
  });

  final double depart;
  final List<(double, double)> points;
  final bool finAZero;
  final Color couleur;
  final Color trait;

  @override
  void paint(Canvas canvas, Size size) {
    final tries = [...points]..sort((a, b) => a.$1.compareTo(b.$1));
    final dernier = tries.isEmpty ? 0.0 : tries.last.$1;
    // La fin du morceau, dessinée un peu après le dernier repère.
    final fin = max(dernier * 1.25, 60.0);
    final cles = [(0.0, depart), ...tries, if (finAZero) (fin, 0.0) else (fin, tries.isEmpty ? depart : tries.last.$2)];
    Offset pt((double, double) c) => Offset(c.$1 / fin * size.width, size.height - c.$2 * size.height);
    final fond = Paint()
      ..color = trait
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), fond);
    final chemin = Path()..moveTo(pt(cles.first).dx, pt(cles.first).dy);
    for (final c in cles.skip(1)) {
      chemin.lineTo(pt(c).dx, pt(c).dy);
    }
    final aire = Path.from(chemin)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(aire, Paint()..color = couleur.withValues(alpha: 0.15));
    canvas.drawPath(
        chemin,
        Paint()
          ..color = couleur
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke);
    for (final c in cles) {
      canvas.drawCircle(pt(c), 4, Paint()..color = couleur);
    }
  }

  @override
  bool shouldRepaint(_PeintreCourbe old) => true;
}

class _BancEssai extends StatefulWidget {
  const _BancEssai({required this.regieSon, required this.k});

  final RegieSon regieSon;
  final _Texte k;

  @override
  State<_BancEssai> createState() => _BancEssaiState();
}

class _BancEssaiState extends State<_BancEssai> {
  String? _lieu;
  TypeDanger _type = TypeDanger.catastrophe;
  double _parActe = 20;
  int _essai = 0;
  bool _enCours = false;

  ConduiteSon get _c => widget.regieSon.conduite;

  @override
  void dispose() {
    if (_enCours) unawaited(_c.stopTout());
    _essai++;
    super.dispose();
  }

  void _preparer(String lieu) => _c.preparer(lieuId: lieu, dangerId: '');

  /// Le DESTINY [n] du banc : au n°2, le rire du type choisi ; au n°3, un
  /// nombre de survivants au hasard (1 à 3).
  Future<void> _destiny(int n) => _c.destiny(n,
      son: n == 2 ? _c.sourceDe(_type.codeDestiny2) : null,
      survivants: n == 3 ? 1 + Random().nextInt(kSurvivantsMax) : null);

  /// Ouverture, puis DESTINY 1 à 3, avec [_parActe] secondes de musique entre
  /// chaque. « Stop » arrête tout.
  Future<void> _toutEnchainer(String lieu) async {
    final essai = ++_essai;
    setState(() => _enCours = true);
    _preparer(lieu);
    await _c.ouverture();
    for (var n = 1; n <= 3; n++) {
      await Future<void>.delayed(Duration(seconds: _parActe.round()));
      if (essai != _essai || !mounted) return;
      await _destiny(n);
    }
    if (mounted && essai == _essai) setState(() => _enCours = false);
  }

  Future<void> _stop() async {
    _essai++;
    await _c.stopTout();
    if (mounted) setState(() => _enCours = false);
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.k;
    final m = widget.regieSon.pack.manifeste!;
    final lieux = m.lieux.values.toList()..sort((a, b) => a.nom.compareTo(b.nom));
    final lieu = _lieu ?? 'eglise';
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
          initialValue: m.lieux.containsKey(lieu) ? lieu : lieux.first.id,
          isExpanded: true,
          decoration: InputDecoration(labelText: k('lieu')),
          items: [for (final l in lieux) DropdownMenuItem(value: l.id, child: Text(l.nom))],
          onChanged: (x) => setState(() => _lieu = x),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<TypeDanger>(
          initialValue: _type,
          isExpanded: true,
          decoration: InputDecoration(labelText: k('type_danger')),
          items: [for (final t in TypeDanger.values) DropdownMenuItem(value: t, child: Text(t.style))],
          onChanged: (x) => setState(() => _type = x ?? _type),
        ),
        _Curseur(k('par_acte'), _parActe, 5, 90, 17, (x) => setState(() => _parActe = x), suffixe: 's'),
        ReperePhase(conduite: _c),
        if (_c.etape != EtapeConduite.repos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${k('acte', {'n': '${_c.acte}'})} · ${context.textes.t('regie_son.etapes.${_c.etape.name}')}',
                style: Theme.of(context).textTheme.titleSmall),
          ),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            key: const ValueKey('essai_tout'),
            onPressed: _enCours ? null : () => _toutEnchainer(lieu),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(k('tout_enchainer')),
          ),
          OutlinedButton(
            onPressed: () {
              _preparer(lieu);
              _c.ouverture();
            },
            child: Text(k('ouverture')),
          ),
          for (var n = 1; n <= 3; n++)
            OutlinedButton(
              onPressed: () {
                if (_c.lieuId != lieu) _preparer(lieu);
                _destiny(n);
              },
              child: Text(k('destiny_n', {'n': '$n'})),
            ),
          FilledButton.tonalIcon(
            onPressed: _stop,
            icon: const Icon(Icons.stop_rounded),
            label: Text(k('stop')),
          ),
        ]),
      ]),
    );
  }
}
