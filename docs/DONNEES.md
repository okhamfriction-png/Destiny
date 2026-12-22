# Les données de la troupe : les remplir sans republier l'appli

Deux choses se remplissent depuis Git, par Marouene ou par une conversation à qui il dit
« mets-le dans l'appli ». Rien à republier : l'appli les relit à chaque lancement.

Toujours depuis la racine du dépôt (`~/development/destiny`), avec Flutter dans le PATH :

```bash
export PATH="$HOME/development/flutter/bin:$PATH" && cd ~/development/destiny
```

> **La règle d'or : une séance ne prend que de vrais exercices.** Chaque échauffement et chaque
> exercice d'une séance doit exister dans le catalogue : pendant la répète, Marouene le touche, la
> fiche s'ouvre (règle, chrono), il la quitte et l'exercice est coché. Un exercice qui n'existe pas
> encore se **crée d'abord, avec sa règle** (partie 2), puis on l'ajoute à la séance (partie 1).
> L'outil refuse une séance avec un exercice inconnu, et refuse d'écraser un exercice qui existe déjà.

## 1. Les séances (agenda de Destiny Note) — privées, chiffrées

Fichier `notes/agenda.enc` de la branche `destiny-story-data`, chiffré avec le mot de passe de
Destiny Note. Le mot de passe est dans le trousseau du Mac : on le lit sans jamais l'afficher.

```bash
export DESTINY_NOTES_PASSWORD="$(security find-generic-password -s destiny-notes -w)"
dart run tool/destiny_notes.dart agenda
```

Programmer ou compléter une séance (une commande : elle récupère, modifie, chiffre et pousse) :

```bash
dart run tool/destiny_notes.dart seance --date 2026-12-20 \
  --heure "14 h – 17 h" --lieu "Salle Vilar" --objectif "Les relations : des liens forts" \
  --echauffement sept_huit --echauffement "La machine collective · 5 min" \
  --exercice bascule_de_statut --exercice "Les niveaux de danger · 20 min" --preparer "Une tenue noire" \
  --dire "Bravo pour vendredi" --dire "! Ne jamais lâcher son partenaire" --dire "Gabriel : plus de voix"
```

- Sans `--type`, le jour décide : le dimanche, une répétition ; le vendredi, un spectacle
  (`--type spectacle` ou `--type repetition` pour forcer).
- `--dire` : ce que Marouane a à dire à la troupe (une note par option). L'appli les met au propre :
  « ! » devant = important, « Prénom : … » = pour quelqu'un, une question finit par « ? ».
- Les échauffements, exercices, `--organisation`, `--preparer`, `--dire` **s'ajoutent** à ceux déjà prévus ;
  `--remplacer` les remplace. `--retirer` enlève la séance de l'agenda.
- Un échauffement ou un exercice se cite par son **id** (`bascule_de_statut`) ou son **nom** exact
  (accents et majuscules libres), avec ou sans durée (« La bascule de statut · 15 min ») : l'outil
  écrit le nom du catalogue, et sa durée si on n'en donne pas. L'appli additionne les durées.
- Les anciens exercices « À la manière de », Change, Switch… sont des **options du Duo** (ou du Trio) :
  dans une séance, mettre `--exercice destiny_duo` (l'option se choisit à la répète). Le long form n'existe plus.
- Exercice inconnu → l'outil s'arrête et dit lequel : le créer (partie 2), puis relancer.
- `agenda` signale (⚠) les lignes des séances à venir qui ne sont pas dans le catalogue.
- Autres champs : `--ouverture` (le tour de cercle), `--distribution`, `--devise`, `--spectacle`.
- Les séances passées vont toutes seules dans l'Historique de l'appli.

## 2. Les exercices et échauffements — publics, en clair

Fichier `donnees/exercices.json` de la branche `destiny-story-data`. Il s'ajoute aux exercices livrés
avec l'appli : un exercice ajouté apparaît dans son menu, un exercice modifié remplace celui de l'appli,
un exercice retiré disparaît. Pas de mot de passe : ces données ne sont pas secrètes.

```bash
dart run tool/destiny_donnees.dart liste     # tous les exercices : id · nom · durée, par place
dart run tool/destiny_donnees.dart places    # où ranger, et ce qu'un exercice peut travailler
```

**Toujours `liste` d'abord** : l'exercice existe peut-être déjà (créé dans l'appli ou par une autre
conversation). S'il existe, il suffit de le citer dans la séance.

Ajouter un exercice qui n'existe pas, **avec sa règle** (consigne, but, joueurs, étapes, astuce) :

```bash
dart run tool/destiny_donnees.dart exercice --nom "La statue qui parle" \
  --place echauffer/spontaneite --minutes 4 \
  --consigne "Une statue s'anime et raconte sa vie." \
  --but "Trouver un personnage en dix secondes." --joueurs "Un à la fois, devant le groupe" \
  --etape "Un joueur se fige." --etape "Au clap, il parle." \
  --astuce "Commence par le corps, la voix suit." --travaille spontaneite,personnage

dart run tool/destiny_donnees.dart exercice --id sept_huit --minutes 3 --modifier   # changer une durée
dart run tool/destiny_donnees.dart retirer oui_et                         # le cacher du menu
dart run tool/destiny_donnees.dart remettre oui_et                        # revenir à l'appli
dart run tool/destiny_donnees.dart montrer sept_huit                      # le JSON complet
```

Un exercice qui existe déjà n'est jamais écrasé par mégarde : sans `--modifier`, l'outil refuse et
renvoie vers `montrer <id>`. Avec `--modifier`, seuls les champs donnés changent.

Ou à la main : `pull`, modifier `.destiny_donnees/exercices.json`, `verifier`, puis `push -m "message"`.
Le format est décrit en tête de `lib/domain/exercices/exercices_perso.dart`.

## 3. Depuis l'appli (Marouene, accès admin)

- **Notes → Agenda** : programmer, modifier, reprogrammer une séance. Échauffements et exercices se
  choisissent dans le catalogue, ou se créent sur place (« Créer ») avec leur règle.
- **Notes → Séance**, le jour de la répète : un appui sur un exercice ouvre sa fiche ; au retour il
  est coché. Une ligne « Pas dans le catalogue » se crée d'un appui.
- **Exercices → icône crayon** (en haut à droite) : « Mes exercices » — nouvel exercice, en modifier
  un, le retirer, revenir à celui de l'appli. Enregistré sur GitHub pour toute la troupe.
