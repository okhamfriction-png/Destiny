# Les données de la troupe : les remplir sans republier l'appli

Deux choses se remplissent depuis Git, par Marouene ou par une conversation à qui il dit
« mets-le dans l'appli ». Rien à republier : l'appli les relit à chaque lancement.

Toujours depuis la racine du dépôt (`~/development/destiny`), avec Flutter dans le PATH :

```bash
export PATH="$HOME/development/flutter/bin:$PATH" && cd ~/development/destiny
```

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
  --echauffement "Le miroir · 5 min" --echauffement "Zip zap boing · 5 min" \
  --exercice "Duo · 2 min" --exercice "Trio · 8 min" --preparer "Une tenue noire"
```

- Sans `--type`, le jour décide : le dimanche, une répétition ; le vendredi, un spectacle
  (`--type spectacle` ou `--type repetition` pour forcer).
- Les échauffements, exercices, `--organisation`, `--preparer` **s'ajoutent** à ceux déjà prévus ;
  `--remplacer` les remplace. `--retirer` enlève la séance de l'agenda.
- Une ligne d'exercice s'écrit « Nom · durée » (« Duo · 2 min ») : l'appli additionne les durées.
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

Ajouter (ou modifier : même nom ou `--id`) — seuls les champs donnés changent :

```bash
dart run tool/destiny_donnees.dart exercice --nom "La statue qui parle" \
  --place echauffer/spontaneite --minutes 4 \
  --consigne "Une statue s'anime et raconte sa vie." \
  --but "Trouver un personnage en dix secondes." --joueurs "Un à la fois, devant le groupe" \
  --etape "Un joueur se fige." --etape "Au clap, il parle." \
  --astuce "Commence par le corps, la voix suit." --travaille spontaneite,personnage

dart run tool/destiny_donnees.dart exercice --id sept_huit --minutes 3   # changer une durée
dart run tool/destiny_donnees.dart retirer oui_et                         # le cacher du menu
dart run tool/destiny_donnees.dart remettre oui_et                        # revenir à l'appli
dart run tool/destiny_donnees.dart montrer sept_huit                      # le JSON complet
```

Ou à la main : `pull`, modifier `.destiny_donnees/exercices.json`, `verifier`, puis `push -m "message"`.
Le format est décrit en tête de `lib/domain/exercices/exercices_perso.dart`.

## 3. Depuis l'appli (Marouene, accès admin)

- **Notes → Agenda** : programmer, modifier, reprogrammer une séance.
- **Exercices → icône crayon** (en haut à droite) : « Mes exercices » — nouvel exercice, en modifier
  un, le retirer, revenir à celui de l'appli. Enregistré sur GitHub pour toute la troupe.
