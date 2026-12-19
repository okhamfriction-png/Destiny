# DestinyStory — Les fonctionnalités

> Application Flutter (Android, iOS, web) pour l'**improvisation dramatique**, avec la grammaire de Destiny.
> Tout fonctionne **hors ligne**, à partir des fichiers de l'appli et d'une base locale. Seuls les modes « avec l'IA » demandent une clé d'API.
>
> Version documentée : **2.3.0** — voir le [CHANGELOG](../CHANGELOG.md).

## Aperçu

| Découvrir Destiny | Le danger et le rituel | Troupe |
|:---:|:---:|:---:|
| ![Découvrir Destiny](store_assets/screens_2_0/01_decouvrir.png) | ![Le danger et le rituel](store_assets/screens_2_0/02_danger_et_rituel.png) | ![Troupe](store_assets/screens_2_0/03_troupe.png) |
| **Exercices : Destiny** | **Bibliothèque** | |
| ![Exercices](store_assets/screens_2_0/04_exercices_destiny.png) | ![Bibliothèque](store_assets/screens_2_0/05_bibliotheque.png) | |

> *Captures de la version web 2.0.0, en thème sombre.*

---

## 1. Vue d'ensemble

**La promesse : rien n'est écrit.** Un lieu, un groupe qui se connaît, un danger absent de l'acte 1, qui monte ensuite en trois niveaux, un par DESTINY (Il enferme, Il envahit, Il tue ; porté par la régie : les musiques et les sons du DESTINY), et Destiny entre les actes. Au spectacle, **quatre comédiens et un figurant**. Chaque personnage a un **archétype** (sa conviction face au danger : acte par acte, il est **tenté de**…), un **animal** (son vêtement et son statut de départ), un **vouloir** (ici, ce soir, qui dépend de l'autre) et un **besoin**. À l'acte 4, il paie le prix : il choisit entre son vouloir et son besoin. Les cartes donnent des directions, pas des prisons.

Trois onglets en bas de l'écran :

| Onglet | Pour quoi faire |
|---|---|
| **Jouer** | Le jeu de rôle entre humains (épisode, saison, série), ou une partie avec l'IA. |
| **Troupe** | Préparer, jouer et débriefer un spectacle ou une répétition. L'appli s'ouvre ici. |
| **Exercices** | Des échauffements et des jeux de théâtre, chronométrés. |

En haut à droite : la **Bibliothèque**, la **Musique**, les **Réglages** et le **son**.

**Le design** suit la direction artistique de la grammaire : la nuit et l'or, Cinzel pour les titres, Montserrat pour le texte. Trois couleurs pour les trois familles (vert : elles tiennent le groupe ; bleu : elles interprètent le danger ; rouge : elles fissurent le groupe), le bleu Destiny pour le rituel, et le sigle jaune **KIDS** sur tout ce qui se joue avec des enfants. Thème **sombre**, **clair**, ou celui du téléphone.

---

## 2. Découvrir Destiny et les tutos

Au premier lancement (et une fois après la 2.3.0), cinq écrans simples, **sur la Troupe seulement**, tous tirés de la grammaire :
1. la promesse : quatre comédiens et un figurant, un lieu, un danger en quatre actes ;
2. Préparer : la musique d'entrée (bouton « Entrée », coupée en fondu au choix du lieu), le lieu (le danger tombe au DESTINY n°1, tiré au hasard), les archétypes attribués à l'avance, le chrono ;
3. le jeu : l'échauffement qui lance la musique de l'acte 1, les trois niveaux du danger, le rituel Destiny et la suite de la régie son ;
4. la régie : la table de régie, DESTINY, Terminer ; le danger vient de la régie ;
5. les personnages : les trois familles, le vouloir et le besoin, des directions pas des prisons.

On peut les passer, et les revoir depuis la Bibliothèque ou les Réglages. **Le jeu de rôle a son propre tuto**, à la première visite (un épisode comme un spectacle, le cœur et le cerveau, le grand méchant, le compte rendu de l'IA), que le bouton « ? » rouvre. Les exercices n'en ont pas.

---

## 3. Troupe : le spectacle

L'accueil montre la promesse et, tirée au hasard à chaque ouverture, **la maxime du jour** ou la réplique du jour (2.24.0 : la maxime est une phrase d'un grand auteur, signée avec son œuvre ; les règles d'or ne sont plus sur l'accueil, elles restent dans le livret. 2.25.0 : une flèche sur la carte **tire une autre maxime** ; on touche la maxime pour la lire en entier ; la banque `assets/data/maximes.json` porte **les 528 maximes de La Rochefoucauld** — une sur deux vient de lui — et 108 phrases d'autres grands auteurs : Shakespeare, Molière, Montaigne, Hugo, Balzac, Dostoïevski, Camus…). Dessous, **« Préparer un spectacle »**, puis trois grosses icônes sans texte (leur nom s'affiche au survol et se lit au lecteur d'écran) : **le Duo** à gauche (il s'ouvre prêt à lancer, comme depuis les favoris), **les exercices** au milieu, **l'historique des spectacles** à droite. Plus rien d'autre (2.20.0) : « Jouer une histoire » et la Bibliothèque ont leur onglet et leur bouton, le minuteur libre est dans l'onglet Exercices, les **Rôles** et les **Banques** sont dans les réglages (Les données). Puis :

1. **Préparer** : spectacle ou répétition, 2 à 6 joueurs. Un lieu seulement : le danger tombe au DESTINY n°1 (tiré au hasard), et le DESTINY n°3 annonce le nombre de survivants.
   - La distribution se fait par choix concerté, tirage ou exemple tout prêt, toujours **par duels** : huit archétypes, quatre duels qui s'opposent dans leur réflexe (Alarmiste contre Dénégateur, Leader contre Tyran, Aidant contre Paranoïaque, Protecteur contre Prophète). À 3 joueurs, un duel et un archétype seul ; à 4, deux duels ; à 5, deux duels et un seul ; à 6, trois duels. Les trois couleurs (vert, bleu, rouge) sont toujours sur scène, dès 3 joueurs : à 3 et 5, l'archétype seul complète la couleur qui manque, et à 3 le duel Alarmiste-Dénégateur, tout bleu, n'est jamais tiré. Le leader n'est pas obligatoire : les duels et les trois couleurs suffisent. L'alarmiste est facultatif au spectacle (le danger vient de la régie).
   - À côté de chaque personnage, **son adversaire** (« Contre Tyran »), et sous la liste, les duels de la distribution avec leur enjeu. Une distribution qui sort des duels est signalée, avec une phrase qui dit pourquoi et une correction en un geste (un archétype, ou tout un duel).
   - **Les rôles** : les comédiens vont **par duos** (1 et 2, 3 et 4 ; les deux d'un duel d'archétypes sont côte à côte). **En répétition**, l'appli tire tout dès que le lieu est là : un prénom et un des 8 rôles du lieu pour chacun, et une seule relation par duo, toujours un lien fort et simple (famille, amis de toujours, ou un lien de travail qui compte : le mentor, le premier chef), rien entre les duos. On relance un élément ou tout. **En spectacle**, le public donne les rôles (par défaut) : l'écran guide l'animateur duo par duo, avec les 8 rôles du lieu, les deux prénoms, la question en gros et deux gros boutons, Famille et Amis ; l'appli souffle une relation précise en petit, c'est le comédien qui la dit. Un réglage laisse l'appli les tirer aussi en spectacle. Ils s'affichent en grand sur l'écran du jeu, se verrouillent au lancement de l'acte 1 (cadenas), et la régie les montre. Avec le réglage « Situation de départ » (désactivé par défaut), chaque duo reçoit aussi la situation de ses deux rôles.
   - Chaque joueur choisit son animal parmi les trois de son archétype (sur un petit téléphone, les trois puces restent sur une ligne, l'image au-dessus du nom). Sous les trois animaux, en italique, un **exemple de vouloir** dans la manière de l'animal choisi (« Exemple de vouloir : « Je veux qu'il me rende les 300 euros qu'il me doit. » » pour le Rat) : un exemple à adapter au lieu et au partenaire, jamais une consigne. Il change avec l'animal ; en mode kids, c'est l'exemple des enfants.
2. **Le jeu** (l'écran qui porte le spectacle, sans flèche de retour) : le chrono et DESTINY, les niveaux du danger, la carte de chaque joueur, les trois questions (« Comment je me tiens ? »…), la limite (« le corps, pas l'histoire ») et un minuteur, qui lance l'histoire : la musique de l'acte 1.
3. **Avant d'entrer en scène** : les règles d'or, les trois niveaux du danger et la phrase des débriefs. Aucune critique.
4. **La régie** : la table de régie, en pop-up par-dessus le jeu (sa croix ramène au jeu, le spectacle continue). Le jeu montre aussi :
   - un gros chrono (touché, il change la durée du spectacle ; les DESTINY pas encore passés suivent au prorata) et l'acte en cours, puis trois cadres : le lieu et le danger, les niveaux du danger, les archétypes à ce niveau ;
   - le **bouton Destiny**, réservé à la régie. Il se déclenche aussi tout seul aux minutes prévues, selon le réglage ;
   - le rituel en plein écran : le son Destiny, l'éclair et la lumière bleue, sans texte ni bouton ; puis **une seule annonce**, affichée, jamais dite : au DESTINY n°1 le danger et « Il enferme » (10 s, sur le Storm), au n°2 « Il envahit » (5 s, sur le rire du DESTINY n°2, le même pour tous les types de danger), au n°3, 12 s après le début du Storm (pendant le rire), « Il tue » et le chiffre des survivants ensemble (1, 2 ou 3, toujours moins que le nombre de protagonistes), avec sa phrase, quand le fichier « Un seul survivra / Deux survivront / Trois survivront » part (5 s). L'annonce se ferme seule et l'acte suivant repart : aucune fenêtre, aucune question, aucun choix entre les actes ;
   - pour chaque joueur, ce que fait son archétype et le corps de son animal à ce niveau du danger (rien à l'acte 1, sans danger) ;
   - à l'acte 4, le dilemme du danger ;
   - la **table de régie**, en pop-up avec le chrono et DESTINY : la conduite du spectacle, la banque des émotions (des musiques) et le mixeur. Plus aucun bruitage. La **conduite son** a deux enchaînements, au choix dans la régie son :
     - **fluide** (par défaut) : un seul bouton, « Destiny ». Le son Destiny part tout de suite et la musique d'avant sort dessous en 2 s ; la musique du nouvel acte part à la fin du son Destiny (le rire va jusqu'au bout), monte, tient au maximum (jeu muet), puis redescend à son niveau de fond. Au n°3, le fichier des survivants part 12 s après le début du Storm, pendant le rire. Un repère en grand dit où l'on en est, avec le temps qui reste : « Destiny — ralenti », « Musique — jeu muet », « Fond — on parle » ;
     - **classique** : le son Destiny (au n°3, les survivants pendant son rire), la musique de l'acte, puis à sa fin l'ambiance du lieu à 15 % jusqu'au Destiny suivant. Avec le pack audio, chaque lieu a ses musiques ; sans pack, ce sont les musiques choisies dans les réglages et l'ambiance du lieu. Un seul pad s'allume : ce qui joue.
5. **Terminer**, en bas du jeu : le spectacle est rangé dans l'historique, et l'on revient à l'accueil.
6. **L'historique** des spectacles et des répétitions, chacun exportable en **PDF**.

---

## 4. Jouer entre humains : la Série

- **L'épisode** : un lieu, un groupe, un danger en trois niveaux, quatre actes. Il se suffit à lui-même. **« Faire la suite »** en fait le premier épisode d'une saison.
- **La saison** : quatre épisodes et un **méchant** qui agit dans l'ombre. Chaque danger est l'un de ses coups ; on voit d'abord ses **deux sbires** ; il n'apparaît qu'à l'épisode 4, et on le vainc par sa **faille**. Le besoin du personnage appartient à la saison : fixé à l'épisode 1, nommé à l'épisode 3, payé au final.
- **La série** enchaîne les saisons. Entre deux saisons, un personnage qui a payé son besoin peut changer d'archétype.
- **21 univers** (12 pour adultes, 10 pour enfants, Super-héros est des deux) avec leurs lores, leurs peuples, leurs lieux, leurs **figurants** (trois par lieu), leurs **dangers** (trois par univers) et leurs **méchants**.
- **Les figurants et les sbires** : deux modes distincts. Un figurant peut basculer en sbire, et c'est noté au registre.
- **Le registre** garde les figurants, les sbires, les lieux, les secrets, les promesses, les morts (adultes seulement), le traître et ce que le méchant a laissé. Au début d'un épisode, l'IA peut proposer deux ou trois éléments à ressortir. Il ne contient **jamais les prénoms des joueurs**, seulement les personnages. Il s'exporte en PDF.
- **Aussi simple que le théâtre** (depuis la 2.2.0) : Préparer, le Jeu, la Régie, la même table de régie et la même conduite son. Chaque personnage a deux pistes : le **cœur** (en forme, blessé, mort) et le **cerveau** (lucide, ébranlé, au bord de la folie, fou). Plus de traître, de pièce du destin ni de cases de blessure.
- **Le compte rendu de l'IA** à la fin de chaque épisode, depuis la transcription ou la trame de l'épisode et les notes du maître du jeu.
- **La transcription** (facultative) : la reconnaissance vocale du téléphone écrit la scène pour aider au résumé ; l'appli ne garde aucun son, et l'on voit ce qui part avant tout envoi à l'IA.

### Le mode kids

Le jeu de rôle commence par le choix du mode, **adulte** ou **enfant** : tout le reste suit (les séries, les lieux, les dangers, les méchants, les règles et l'IA). Le théâtre se joue toujours en adulte.

- Seuls les éléments marqués **KIDS** sont proposés : lieux, dangers, méchants, sbires.
- Chaque enfant choisit **un pouvoir**, gardé toute la saison. Il aide, il ne résout jamais tout seul.
- **Personne ne meurt** : à « Il tue », on renonce à quelque chose, ou on se sépare un moment.
- Le parent tient le destin : il lance le danger, fait les présages, joue les sbires et les figurants.

---

## 5. Jouer avec l'IA

Facultatif : il faut une clé d'API (Anthropic, OpenAI ou Google), à régler dans **Réglages › IA**. Les prompts sont réunis dans `lib/application/prompts/`, versionnés et testés ; chacun contient la grammaire en version courte, générée depuis le fichier.

- **L'histoire avec l'IA** : on choisit son archétype, son animal, et si on veut une blessure et un vouloir. L'IA joue les autres, avec une distribution équilibrée. Quatre chapitres, le premier sans danger, puis un niveau du danger par chapitre ; **Destiny tombe entre deux chapitres**. La **pièce du destin** tranche chaque action. Au dernier chapitre, on choisit : le vouloir ou le besoin. Le résumé suit le coach de débrief.
- **Le spectacle avec l'IA** : quatre personnages tirés en distribution équilibrée, quatre actes, Destiny avec un bouton, et un **débrief positif** : l'histoire, ton personnage, la phrase clé, ce qui a marché, une piste pour la prochaine fois. Les règles du sparring : l'IA ne coupe jamais l'acte, relève aussi les fautes d'impro avec un conseil concret, accepte les perches, ne narre pas le danger ; l'acte 1 reste léger, la sidération de l'acte 3 est un temps.
- Les univers viennent de `univers.json`. Chaque mode a sa version **enfant** : des frissons doux, jamais d'effroi.
- Modèles Claude proposés : Opus 5.5 (par défaut), Sonnet 5.5, Haiku 5.5, Fable 5.1, et les précédents.

---

## 6. Exercices

- **Le menu**, en deux onglets :
  - **Favoris**, à gauche, ouvert d'office : les exercices dont on a touché le cœur (dans la liste ou sur la fiche), gardés sur l'appareil. Au départ : Duo, Trio et Long form. **On change leur ordre** (2.26.0) en faisant glisser une carte par sa poignée, à gauche, ou d'un appui long ; l'ordre est gardé lui aussi.
  - **Catégories**, à droite : une recherche (par nom, par compétence, par nombre de joueurs, sans accents) et sept grandes catégories, dans l'ordre d'une répétition (le principe du jour a disparu en 2.19.0) :
    - **S'échauffer** : Corps et voix, Spontanéité, Diction (dont 50 virelangues, avec un tirage au hasard) ;
    - **Jouer ensemble** : Écoute (le miroir, le même mot, le chef d'orchestre secret, le dernier mot, la seconde qui atteint, compter jusqu'à vingt, zip zap boing, la balle sonore, le clap qui circule, l'histoire relais), Accepter et construire (les trois cadeaux, l'objet transformé, l'histoire à un mot, la fête « Oui, mais » puis « Oui, et », heureusement / malheureusement), Dialogue (dont « Que des questions »), **Les appels du coach** (2.20.0) : Change !, Switch ! (on échange les personnages) et Tilt ! (la routine tranquille, puis l'événement qui change ce qui lie les personnages, d'après Keith Johnstone), trois exercices à part entière ;
    - **Le personnage** : Statut, Vouloir, Blessure, besoin et choix ;
    - **Construire une scène** : Bien démarrer, Le lieu, L'enjeu, Faire avancer ;
    - **Face au danger** : Réagir, Faire monter ;
    - **À la manière de** (2.19.0) : Jouer un style (À la manière de, la même scène en trois styles, le doublage), Changer de style (changement de genre, les zones de genre, un style chacun). Chaque fiche tire un style parmi 34 (western, Molière, tragédie grecque, film d'horreur, comédie musicale…), qu'on relance d'une touche ; la banque « Styles » se modifie dans Banques ;
    - **Formats et jeux** : Scènes en musique, Histoires longues, Jeux courts.
- **Ce que chaque exercice travaille** : une ou deux icônes avec leur mot (Corps, Voix, Écoute, Spontanéité, Imagination, Personnage, Statut, Relation, Émotion, Lieu, Enjeu, Danger, Histoire). Dans une catégorie, des puces ne gardent qu'une sous-catégorie, et une ampoule donne le principe du thème. Tout le rangement est dans `assets/data/exercices.json` (`rangement`) : déplacer un exercice ne touche pas au code, et un exercice oublié va dans « Autres exercices ».
- **La fiche d'un exercice : le jeu et le chrono, point.** De haut en bas : le titre ; le lieu (tiré ou choisi) ; les comédiens, **2, 3 ou 4**, avec leurs prénoms, rôles et la relation de chaque duo, et **« Ajouter l'événement »** (la situation de la paire de rôles) quand l'exercice ne la donne pas d'office ; ce que l'exercice fait tirer (émotion, envie, info secrète, archétypes, danger, métronome…) ; **la musique**, au choix : sans, ou celle de l'acte 1, 2, 3 ou 4 du lieu, comme dans Duo ; puis **un seul chrono**, sur la fiche même : démarrer, pause, reprendre, remettre à zéro, et la durée qui se règle tant qu'il n'est pas parti. **Plus de tours** (« Tour 1 / 6 »), d'étapes une par une ni de question entre deux tours. La musique part, se met en pause et s'arrête avec le chrono ; la cloche sonne à la fin. Tant que le chrono est sur la page, la pastille flottante se cache.
- **La bulle d'aide** (le « ? » en haut de chaque fiche) réunit tout ce qui explique l'exercice : à quoi il sert, comment on le joue (consignes ou étapes), l'exemple joué, les exemples, ce qu'il ne faut pas faire, ce qui compte, la variante, les règles du jour, les questions du thème, les règles de la relation, les repères, les appels du coach, ce qu'on observe, le débrief, la note du coach en séance, le lien vers la Bibliothèque et la source.
- **Pas de doublons** (2.18.0) : sont partis « Impro filée en duo » (c'est le Duo ; ses « Change » et « Switch » sont dans son aide), « Lieu, rôles, situation » et « La scène 1 en duo » (le Duo aussi ; la séance du dimanche ouvre le Duo), « CROW en 30 secondes » et « Scène en trois répliques » (CROW en deux répliques), « Une phrase chacun » (« Oui, et ») et « Le long form du laboratoire » (le Long form).
- **Les appels du coach à l'écran** : quand un exercice en a (Change !, Switch !, Tilt !, Enjeu !…), ils se voient en grand sous le chrono, avec ce qu'ils veulent dire. Le Duo n'en a plus (2.20.0) : Change, Switch et Tilt sont des exercices à part.
- **Les 41 exercices du carnet** ont la même fiche, sans lieu ni rôles : leur titre et leur chrono ; l'explication est dans la bulle d'aide.
- **Les explications** : un « ? » à côté de chacun des 100 exercices ouvre, sans quitter la liste, à quoi il sert, comment on le joue, un exemple (souvent un petit dialogue), ce qu'il ne faut pas faire et, pour le carnet, une astuce.
- **Les 59 exercices de la grammaire**, en dix thèmes (dans les données ; le menu les range par catégorie) :
  - **Échauffement** (lâcher prise : l'échec glorieux, « Oui, et » à toute vitesse, Mais… donc). « Oui, et » et « Mais… donc » ont un **métronome visuel**, sans son, réglable de 40 à 120 battements par minute : il se règle sur la fiche et pulse sur le minuteur pendant le jeu ;
  - **CROW** (qui, avec qui, pour quoi, où), dont « CROW en deux répliques » ;
  - **Lieu** (un seul lieu, bien installé) ;
  - **Destiny** (le danger, les archétypes, le prix à payer) ;
  - **Danger** (6 exercices, le passage de l'acte 1 à l'acte 2 : les quatre réactions, les niveaux de danger, la prise de conscience, le ralenti, le statut sous la menace, le coup à la porte) ;
  - **Enjeu** (8 exercices : la carte secrète, monte l'enjeu, la bombe à retardement, l'échange, la bascule de statut, la seconde qui atteint, le test A/B, la journée normale), avec les trois questions de l'enjeu ;
  - **Scène** (trois crans, va le chercher, l'événement d'abord, le long form test, le crescendo). **Le crescendo** : 2 duos, une scène de 4 min rejouée avec les mêmes duos, lieu et rôles ; d'abord une envie, puis « Ajouter l'événement » fait apparaître la situation de la paire de rôles, puis le statut monte cran par cran ; la question à observer (« Qu'est-ce que l'événement a changé, même visuellement ? ») est dans la bulle d'aide ;
  - **Statut** (le maître et le serviteur, d'après Keith Johnstone : un lieu tiré, « Maître » et « Serviteur » désignés, et une **info secrète** pour le serviteur seul, tirée parmi 33 : un tap la montre, un autre la cache) ;
  - **Jeux** (11 jeux : Change !, la main de Dieu, le chapeau à répliques, la lettre de réclamation, l'expert mot à mot, le figé relais, la soirée des manies, les marionnettes, le mot soufflé, le retard, le grand récit) ;
  - **À la manière de** (6 exercices, d'après la catégorie des matchs d'impro et des exercices d'atelier sourcés : on reprend les codes d'un genre, on n'en fait pas la parodie).

  **Les règles du 13 décembre** (une envie, pas un problème ; on ne sort jamais du lieu ; le statut se joue, il ne se dit pas ; on coupe au moment le plus fort) sont dans la bulle d'aide des exercices des thèmes CROW, Scène et Statut, et dans celle de la séance « On joue beaucoup, on teste beaucoup ». Elles sont dans la grammaire (`regles_de_jeu`).

- **Les exercices du thème Danger**, sur leur fiche :
  - **les archétypes** (ceux de la grammaire, quels qu'ils soient), un par joueur et tous différents : **en secret** (on passe le téléphone, un tap montre, un autre cache, une seule carte ouverte à la fois) ou **annoncés** sur la carte du joueur. Ils se relancent un par un ou tous, et se verrouillent au lancement du minuteur ;
  - **le danger** est tiré parmi ceux de la grammaire et reste caché jusqu'à « Révéler le danger » ; il s'affiche alors en très gros avec sa phrase de l'acte 2. Un autre est tiré à chaque tour ;
  - **l'outil du coach**, sous le chrono : les réactions imposées (tirées toutes seules au tour 2), la barre des niveaux de 1 à 7, commune ou une par joueur, les boutons « Ralenti » (fond bleu sombre, « RALENTI » à la place du chrono, sans aucun son) et « Normal », les trois temps « Entendre — Comprendre — Décider », l'ordre des statuts à faire glisser, avant et après côte à côte ;
  - au **Coup à la porte**, l'appli propose à A une tâche et une raison ; l'archétype et le danger sont sur la carte secrète de B, et tout est retiré quand A et B s'inversent.
- **Le minuteur commun** : un seul grand minuteur, partout. Préréglages 30 s, 1, 1:30, 2, 3, 5, 10 et 20 min ; minutes et secondes réglables ; pour le minuteur libre, des tours avec une pause de 0 à 60 s entre eux (« Tour 2 / 4 ») ; démarrer, pause, reprendre, remettre à zéro, tour suivant. Les exercices, eux, ont leur chrono sur leur fiche, sans tours, avec trois durées seulement : **2 min, 3 min, ou « Libre »** (par pas de 30 s), à choisir depuis l'icône chrono de la barre de l'exercice (2.22.0). Le fond passe à l'orange dans les 30 dernières secondes et au rouge dans les 10 dernières ; la cloche sonne à la fin de chaque tour ; l'écran reste allumé. On peut quitter l'écran : une **pastille** garde le temps restant et y ramène d'une touche. Un **minuteur libre** s'ouvre depuis l'onglet Exercices. Les exercices Destiny (Duo, Trio, Long form) gardent leur propre chrono, réglé sur leurs DESTINY.
- **Les rôles, par duos** : dès que le lieu est choisi ou tiré, chaque joueur reçoit un prénom (jamais deux fois le même, ni un prénom des 3 derniers tirages de la séance) et un des **8 rôles du lieu**, tous différents. Chaque **duo** (1 et 2, 3 et 4, 5 et 6) a **une seule relation**, toujours **un lien fort et simple** (2.23.0 : la famille, une amitié de toujours, ou un lien de travail qui compte ; plus de voisins, de colocataires ni de partenaires de belote, puisqu'on est dans le même lieu et qu'on compte l'un pour l'autre), dite avec sa phrase (« Julie est la mère de Kevin. ») et accordée au prénom ; rien ne relie deux duos, et le dernier joueur d'un nombre impair est seul. Les exercices qui le demandent (CROW en deux répliques, Le long form test) affichent aussi la **situation de départ** de la paire de rôles. F, M ou peu importe pour chaque joueur, et **l'origine de son prénom**, dans **les filtres du comédien** (l'icône de réglage à côté de son prénom, colorée quand un filtre est posé) : occidental par défaut, maghrébin, africain, asiatique, ou tous mélangés ; elle tient aux tirages suivants ; un rôle au nom féminin appelle un prénom féminin, et un joueur réglé sur M reçoit un autre rôle. On relance un prénom, un rôle, une relation, une situation, ou tout, et on **annonce en grand**, une carte par duo. Dès que le minuteur démarre, les rôles sont **verrouillés** (cadenas) ; ils restent visibles depuis le bouton « Rôles » du minuteur. Quand les duos jouent l'un après l'autre, la carte de celui qui joue est mise en avant ; pendant la pause, le minuteur montre celle du duo suivant. Un lieu tapé à la main prend les rôles de secours, sans situation. **Les cinq règles de la relation** sont dans l'aide du générateur et sur les fiches avec situation. Un écran **Rôles** à part s'ouvre depuis les réglages, avec l'historique des tirages de la séance (effaçable).
- **Des écrans d'exercice épurés (2.21.0)** : l'essentiel d'abord, des icônes et des couleurs plutôt que des titres. En haut, **la barre de l'exercice** (2.22.0), la même partout : **le lieu**, puis à sa droite **le dé** (on le touche, il tourne et tire un autre lieu ; « Taper un lieu… » est le premier choix de la liste), **la musique** (une icône avec le numéro de l'acte ; on la touche pour choisir Sans musique ou l'acte 1 à 4, dans tous les exercices, Duo et Trio compris depuis la 2.23.0 ; sans musique, la note est barrée) et **la durée** (une icône chrono ; on la touche pour 2 min, 3 min ou Libre). **Tous les exercices ont cette barre**, ceux du carnet et ceux sans lieu compris : le lieu n'y est tiré d'office que si l'exercice le demande, et choisir une musique sans lieu en tire un. Puis **les rôles** : une pastille de couleur numérotée par comédien, le prénom en grand, le rôle à sa couleur, ce qui les lie (icône famille, amis ou travail) et ce qui se passe (éclair). **« Tout relancer »** est seul, au milieu ; « Annoncer en grand » et « Les règles de la relation » ne sont plus sur les écrans d'exercice (ils restent au spectacle et dans l'écran Rôles ; les règles sont dans le « ? »).
- **Les trois exercices Destiny** (Duo, Trio, Long form ; leur consigne est dans le « ? ») tirent le lieu, les prénoms, les rôles, une relation et une situation par duo dès la préparation ; F ou M se change d'une touche. Tout est verrouillé au lancement, et la carte du duo reste à l'écran pendant les exercices courts. « Nouveau lieu » retire tout et attend qu'on relance. **Les lieux tournent** : les 40 passent avant qu'un seul revienne, même d'un jour à l'autre ; les prénoms et les relations des trois derniers tirages ne reviennent pas.
- **Les banques** (écran « Banques », depuis les réglages) : 238 prénoms (chacun avec son origine ; un prénom ajouté à la main est occidental), 13 relations précises, toutes des liens forts (7 en famille : frère ou sœur, jumeaux, cousins, parent et enfant, oncle ou tante, grand-parent, parrain ou marraine ; 3 entre amis : ami d'enfance, meilleur ami, comme un frère ; 3 au travail : le mentor, le premier chef, le collègue de la première heure), les 8 rôles et les 28 situations de chaque lieu (1 120 en tout, **toutes réécrites en 2.23.0** : une seule phrase courte, qui nomme les deux rôles et les met dans le même événement, chacun à sa place dans le lieu : « Le vacancier plante sa tente sur l'emplacement réservé du gérant. » ; depuis la 2.23.1, **toujours un fait et son enjeu**, jamais une simple demande : « L'inspecteur trouve l'issue de secours condamnée, et le contremaître a la clé dans sa poche. »), 12 rôles de secours, et les banques des exercices : émotions (42, chacune avec son niveau : léger, moyen ou fort ; le bouton « Tirer » propose un filtre par niveau, réglé sur « Léger » dans les exercices de l'acte 1 : CROW, Lieu, Enjeu, Scène), infos secrètes, objets, premières répliques, répliques imposées, manies de soirée, expertises, réclamations, événements de scène, envies de l'acte 1, réactions au stress, tâches réelles, raisons personnelles. Chacune a son bouton « Tirer ». On peut **ajouter, modifier et retirer** partout, et revenir à la liste de l'appli. Un rôle ajouté à un lieu fait apparaître ses paires sans situation, à écrire ; un rôle renommé garde les siennes.
- **Les séances** : on compose une liste d'exercices avec leurs minutes ; chaque étape ouvre la fiche de l'exercice, chrono réglé sur une scène, et « Suivant » mène à l'étape d'après. L'aide de la séance et ses règles sont dans la bulle d'aide. Une séance peut aussi avoir des **étapes libres** (« Échauffement libre », « Pause », « Débrief ») avec une note pour le coach et leur minuteur, une étape **« au choix du coach »** qui se remplace par la suite choisie, et au débrief **une seule priorité pour le prochain spectacle**, gardée sur l'appareil et rappelée en haut de la séance. La note du coach d'une étape libre s'affiche sur sa page ; celle d'un exercice est dans sa bulle d'aide. Une séance toute faite de 180 min : **« On joue beaucoup, on teste beaucoup »** (échauffement libre 5 min, L'échec glorieux 5, « Oui, et » à toute vitesse 5, Mais… donc 5, Le maître et le serviteur 30, Le crescendo 50, pause 10, Le long form test 30, au choix un long form complet ou les réactions au danger en version courte 30, débrief 10). Une séance toute faite de 78 min : **« Répétition du dimanche — scènes »** (CROW en deux répliques 6 min, Duo 15, Change ! 10, Trois crans 10, Va le chercher 12, L'événement d'abord 15, Le long form test 10). Une autre de 54 min : **« Répétition — réactions au danger »** (Les quatre réactions 10 min, La prise de conscience 8, Les niveaux de danger 8, Le ralenti 8, Le statut sous la menace 10, Le coup à la porte 10). On peut les copier pour les modifier.
- Sans score.

---

## 7. La Bibliothèque

- **Découvrir Destiny** (les quatre écrans du début).
- **Le livret de règles** : le but, le matériel, les rôles (quatre comédiens, le figurant, la régie), la mise en place (ce que donne le public, la distribution par duels et les quatre duels avec leur enjeu), le déroulé (les actes, le rituel et la suite de la régie son, chaque acte reprend le précédent, planter pour payer), la fin, les variantes (Série, méchants, sbires, figurants, registre, mode kids) et les dix règles d'or. Chaque règle vient de la grammaire. La mise en place a une partie **« Trouver son vouloir »** : la formule, les trois tests, ce qui ne marche pas, pourquoi c'est important, la manière que donne le vêtement, et le tableau des 24 exemples. Une **version enfants** (le bouton en haut) donne la formule « aujourd'hui » et les exemples des enfants. **Export PDF**, dans les deux versions.
- **Les archétypes** : « des directions, pas des prisons ». Les 8 (Leader, Protecteur, Aidant ; Alarmiste, Dénégateur, Prophète ; Tyran, Paranoïaque), rangés en trois familles, avec ce qu'ils sont tentés de faire acte par acte, leurs trois animaux, leur adversaire en duel, leurs modèles dans les œuvres et leurs méchants reflets. **Cartes à imprimer en PDF**, cartes paysage de 98 × 69 mm, huit par page A4, en recto verso bord long : un recto par archétype (à gauche, sa famille, son icône, ce qu'il fait, son duel — « Leader contre Tyran : lui veut sauver le groupe, l'autre veut qu'on lui obéisse » — et sa montée acte par acte ; à droite, ses trois vêtements avec photo, port, statut, réplique et exemple de vouloir) ou par animal (24 cartes : photo, posture, réplique, exemple de vouloir, le corps acte par acte). Au verso, le dé Destiny et « Rien n'est écrit », cerclés de la couleur de la famille. L'icône de chaque archétype (le marteau de juge pour le Tyran) se retrouve sur les cartes et les puces de l'appli.
- **Les animaux** : les 24, avec leur port, leur posture, leur statut de départ, leur réplique (et sa version kids) et leur corps à chaque niveau du danger.
- **Vouloir et besoin** : les trois tests d'un bon vouloir (ici, ce soir ; il dépend de l'autre ; le danger peut l'empêcher), le piège (« un besoin n'est jamais un objet »), planter pour payer, le vouloir avoué (Succession), les six couches du personnage et la phrase clé ; et **« Trouver son vouloir »** (la formule, les trois tests, ce qui ne marche pas, pourquoi, le vêtement qui donne la manière, et un exemple par animal). La page Animaux et chaque fiche d'animal montrent aussi son exemple de vouloir.
- **Les dangers** et **les lieux**, avec leurs niveaux, leurs espaces, leurs rôles et leurs figurants. **Cartes de dangers à imprimer en PDF** (le bouton imprimer de la page Dangers) : le danger et ses trois niveaux au recto, un dos commun (le dé Destiny cerclé de rouge) pour les tirer face cachée, dans le style des cartes d'archétypes, dix cartes de 95 × 55 mm par page A4, en recto verso bord long ; tous les dangers actifs du catalogue, ou les dangers kids avec le palier 4 des enfants.
- **Les œuvres** : des séries, des pièces et des films lus avec la grammaire.
- **Les méchants** : les 24 grands méchants et ceux des 21 univers, avec leurs sbires et leurs présages.
- **Les figurants** (dont le figurant du spectacle), **le mode kids**, **les outils de jeu** (ceux de Mark Jane, puis ceux des séances de novembre : accepter les perches, planter pour payer) et **les mots de Destiny** (ce qu'on dit, et ce qu'on ne dit plus).

---

## 8. Musique et régie son

- **Les scènes en musique et le long form** (dans Formats et jeux, et dans les favoris de départ) : Duo et Trio, minutés sur la musique d'un lieu (elle tient 20 s, descend en 10 s jusqu'à 0 %, et une cloche sonne à la fin du chrono) ; et le **Long form** (2 à 8 protagonistes, 45 min) avec ses trois DESTINY à 10, 22 et 37 min, réglables et recalculés au prorata de la durée, et les mêmes rituels qu'au spectacle (aucune parole, aucun bruitage, aucun bouton). Au départ du long form, un bouton « Entrée » lance la musique d'entrée, coupée en fondu au choix du lieu. Leurs réglages (maintien, descente, fonds, durées, moments des DESTINY) s'ouvrent depuis l'écran de préparation et sont à part de ceux de la régie.
- **La Musique** : les pistes classées par catégorie (Émotions, Lieux, Ambiances, Thèmes, Univers), avec un lecteur. La catégorie **Spectacle** donne, pour chacun des 40 lieux, ses musiques des actes 1 à 4 et son ambiance ; une icône par musique (même icône, même musique : 21 musiques pour 40 lieux), et en haut, trois choix pour la fin d'une musique : **En boucle** (elle repart du début), **À la suite** (par défaut : acte 1, 2, 3, 4 du même lieu, puis le lieu suivant) ou **Une fois, puis stop**. À la suite, un bouton choisit si l'ambiance du lieu passe après l'acte 4 (« Ambiances jouées ») ou si on la saute (« Ambiances sautées », par défaut). La **roue crantée** règle la **descente automatique** : chaque musique du spectacle baisse à partir de X secondes jusqu'au silence en Y secondes (30 s et 10 s par défaut), puis, selon le choix, elle repart, la suivante part, ou tout s'arrête.
- **La régie son du spectacle** (Réglages) : l'enchaînement fluide ou classique et tous ses temps (montée pendant le Destiny, maximum après le Destiny et à l'ouverture, descente, niveau de fond par acte, sortie de la musique d'avant), la musique de chaque acte, et un banc d'essai qui rejoue l'ouverture et les trois Destiny (avec le rire d'un type de danger et des survivants au hasard). Le pack audio : les musiques par lieu et par acte, et les sons des rituels posés à plat dans « Bruitages », reconnus par leur nom (« _to_delete » ignoré, le MP3 avant le .m4a).
- **La régie son** : un mixeur accessible pendant le jeu, avec la lecture en boucle et le volume.
- **Chaque acte a sa musique**, dans les Réglages : celle de l'acte 1 part au début du chrono, puis celle de l'acte suivant 15 secondes après chaque Destiny. S'y ajoute, si on veut, une musique importée à chaque Destiny (le son Destiny est toujours le Storm). On peut importer ses propres musiques, et retirer le bouton « Son » de la régie.

---

## 9. Réglages

- **Destiny** : les chronos (durée et minute de chaque Destiny, retour aux valeurs par défaut), le déclenchement (automatique, manuel ou les deux), le rituel (lumière bleue, durée de la lumière avant l'annonce, rappels), les musiques, la distribution par défaut, les rôles en spectacle (« Rôles donnés par le public », par défaut, ou « Rôles tirés par l'appli ») et la « Situation de départ » de chaque duo (désactivée par défaut), le jeu de rôle (traître, registre, combat, pièce, évolution d'archétype), l'échauffement, les cartes.
- **IA** : le fournisseur, le modèle et la clé.
- **Le thème, tout en haut des réglages** (2.21.0) : Sombre, Clair, ou Auto (comme le téléphone), d'une touche.
- **Apparence** : le thème (sombre, clair, comme le téléphone), les visuels des cartes, la taille et l'écriture manuscrite du texte de l'histoire.
- **Données** : les lieux et les dangers (espaces, rôles, trois niveaux nommés comme dans l'appli, « Il tue » en version kids, sigle KIDS), les détails des lieux, l'antisèche des relations, les **dilemmes de l'acte 4**, et le rapport de synchronisation avec la grammaire.
- **Mode admin** : la vérification de la grammaire, la lecture des archétypes, et l'éditeur des **exemples de vouloir** (adulte et enfants, pour chaque animal ; un champ vidé reprend le texte de la grammaire).
- **Aide** : Découvrir Destiny, Me contacter, Crédits (dont les licences des polices), À propos.
- **Accès administrateur** (un petit lien tout en bas) : réservé à la mise en scène. Avec un token GitHub (fine-grained, ce seul dépôt, Contents : lecture et écriture) et le mot de passe des notes, il ouvre **Destiny Note**. Ouvert, il montre le token masqué (ses 4 derniers caractères), l'affiche en clair contre le mot de passe, et « Verrouiller Destiny Note » efface le token et la clé de l'appareil.

## 9 bis. Destiny Note (réservé à la mise en scène)

- Un quatrième onglet, **Notes**, à droite, qui n'existe que si l'accès administrateur est ouvert.
- Depuis la 2.27.0, l'écran tient en **trois onglets** faits pour le téléphone : **Séance** (la prochaine séance : l'en-tête avec « Modifier » et « WhatsApp », puis une carte par partie, repliable ; les exercices sont toujours là), **Notes** (recherche, catégories sur une ligne qu'on fait défiler, une à la fois, avec leur nombre ; les notes rangées par mois, chacune avec l'icône et la couleur de sa catégorie ; le « + » crée une note) et **Repères** (règles en vigueur, journal des décisions, modèles WhatsApp).
- **L'agenda** (2.28.0) : quatre onglets, **Séance · Agenda · Notes · Repères**. L'onglet Séance montre la prochaine séance de l'agenda (aujourd'hui compris) ; sans séance prévue, deux boutons programment la prochaine répétition et le prochain spectacle. L'Agenda sépare **À venir** et **Historique** (les séances passées, la plus récente d'abord, sans rien recopier) ; chaque carte montre la date dans la couleur du type, l'heure et la salle, le nombre d'échauffements et d'exercices et la durée totale (« À programmer » si rien n'est prévu). Une séance passée se « reprogramme » au prochain jour libre. Jours habituels : répétitions le dimanche, spectacles le vendredi, modifiables. Stockage : `notes/agenda.enc` (l'ancienne `prochaine_seance.enc` et ses séances suivantes y sont reprises).
- **Programmer une séance** (2.28.0) : type, jour (calendrier en français, les prochains jours habituels en raccourci), heure et salle reprises de la dernière séance du même type ; **échauffement** et **exercices** choisis dans l'appli (la catégorie « S'échauffer » d'abord pour l'échauffement, les favoris d'abord pour les exercices) ou écrits, rangés du doigt ; ce qu'on travaille, le tour de cercle, l'organisation, à préparer ; le reste replié sous « Plus ».
- **De vrais exercices** (2.29.0) : chaque ligne d'échauffement et d'exercice d'une séance renvoie à un exercice du catalogue (par son nom ou son id, sans accents ni majuscules ; `lib/domain/notes/exercices_de_seance.dart`). Dans l'onglet Séance, un appui ouvre la fiche ; au retour, le jour de la séance, la ligne est cochée (coches gardées sur le téléphone, le numéro se coche à la main). Une ligne absente du catalogue est signalée et se crée d'un appui (« Mes exercices », avec sa règle). Dans « Programmer », « Créer » remplace « Écrire », et une séance à venir ne s'enregistre pas avec un exercice inconnu. `destiny_notes.dart seance` refuse un exercice inconnu, `agenda` les signale, et `destiny_donnees.dart exercice` refuse d'écraser un exercice existant sans `--modifier`.
- **À dire** (2.30.0) : `ProchaineSeance.aDire` (JSON `a_dire`), ce que le meneur a à dire, une note par ligne. `lib/domain/notes/notes_a_dire.dart` les met au propre (puces retirées, une par ligne) et leur donne un genre (important « ! », question, bravo, rappel, personne « Prénom : », simple) ; `notes_a_dire_vue.dart` les montre avec leur icône, ajout rapide en bas, coche « dit » sur le téléphone, appui long pour modifier ou retirer. Champ « À dire » dans « Programmer » ; `destiny_notes.dart seance --dire`. Correctif : un exercice ouvert depuis les notes prend le vrai son (`ContexteExercicesDestiny.fabrique`, posé par l'onglet Exercices dès son ouverture) au lieu d'un contexte muet sans pack.
- **Mes favoris dans la répétition** (2.27.0) : le bouton « Mes favoris », dans les exercices de la séance, et « Mettre dans la répétition », sous les favoris de l'onglet Exercices, ouvrent la même feuille. On coche ses favoris, on enregistre : ils arrivent à la fin du déroulé avec leur durée (« Duo · 2 min ») ; décoché, un favori en sort ; les autres lignes ne bougent pas.
- En tête, **la prochaine séance** : date, heure et salle, puis des sous-parties qui se replient : 🎭 la répète (tour de cercle, ce qu'on travaille, l'organisation), 💬 le retour sur le dernier spectacle (copiable à part), 🏋️ les exercices, 🎒 à préparer, 🎬 le prochain spectacle (distribution, devise), 📝 notes, 📅 les séances suivantes. Ensuite **Règles en vigueur** et **Journal des décisions** (une décision remplacée reste, barrée, avec ce qui l'a remplacée). Puis **le fil** de toutes les notes, de la plus récente à la plus ancienne, filtré par type (Répétitions, Spectacles, Séances Mark Jane, Décisions, Régie, Troupe, Promo, Idées) et cherchable.
- Une note s'ouvre en markdown, avec ses minutages ; on la modifie ou on en crée une dans l'appli. **Copier pour WhatsApp** ouvre le texte prêt à coller (*gras*, _italique_, puces), son aperçu, « Copier » et « Recréer depuis le modèle ». Trois **modèles WhatsApp**, chacun avec son allure (🎭 annonce de répète, 📝 compte rendu de répète, 🌟 compte rendu de spectacle), se modifient dans l'appli ; une partie dont le champ est vide disparaît du texte.
- Stockage : la branche orpheline `destiny-story-data` du dépôt, dossier `notes/`, tout chiffré en AES-256-GCM (clé PBKDF2-HMAC-SHA256, 310 000 itérations, sel dans `crypto.json`), même l'index. L'appli écrit par l'API GitHub avec le `sha` ; si la note a changé ailleurs, elle montre la différence et laisse choisir. Hors ligne, un cache chiffré permet de tout lire, et les modifications partent au retour du réseau. Tirer vers le bas recharge.
- En ligne de commande : `dart run tool/destiny_notes.dart init | pull | push | agenda | seance …`, avec le mot de passe dans `DESTINY_NOTES_PASSWORD` seulement. `seance` programme ou complète une séance en une commande (voir [`DONNEES.md`](DONNEES.md)).
- **Les exercices de la troupe** (2.28.0) : `donnees/exercices.json`, en clair, sur la même branche, s'ajoute au carnet livré (ajouter, modifier un champ, déplacer, retirer). L'appli le lit au lancement (gardé sur l'appareil hors ligne). Avec l'accès admin, « Mes exercices » (icône crayon de l'onglet Exercices) l'écrit par l'API GitHub ; en ligne de commande, `dart run tool/destiny_donnees.dart liste | places | exercice … | retirer | remettre`.

---

## 10. Accessibilité

- L'appli suit la **taille de texte du téléphone** ; les écrans principaux sont testés avec des caractères 60 % plus grands, sur un téléphone de 390 px de large.
- Chaque bouton a un **nom lu par les lecteurs d'écran**.
- Les couleurs du texte ont un **contraste d'au moins 4,5** en clair comme en sombre.
- **« Réduire les animations »** calme le rituel (le réglage du téléphone est aussi suivi).
- L'écran reste allumé pendant le jeu.

---

## 11. Confidentialité et données

- **Hors ligne** par défaut. Au lancement, l'appli lit seulement la liste des exercices de la troupe sur GitHub (rien n'est envoyé). La régie, le rituel et la Série ne dépendent jamais du réseau.
- Seuls les modes IA envoient du texte, avec la clé de l'utilisateur, au fournisseur choisi (Anthropic, OpenAI ou Google). En troupe et en Série, les prénoms des comédiens ne partent pas ; le registre ne garde que des personnages. Dans l'histoire avec l'IA, seul le nom donné au héros part.
- La transcription passe par la reconnaissance vocale du système (Google ou Apple) ; l'appli ne garde aucun son, seulement le texte, sur l'appareil.
- **Rien n'est perdu à la mise à jour** : les anciennes campagnes deviennent des séries, les anciennes histoires se relisent, les lieux et dangers modifiés sont gardés, une sauvegarde illisible n'est jamais écrasée.
- **Destiny Note** : les notes de la mise en scène sont chiffrées avant de quitter l'appareil ; le token GitHub et la clé restent dans le coffre de l'appareil (Keychain, Keystore ; sur le web, le stockage du navigateur, chiffré). Le mot de passe n'est jamais gardé.
- Politique de confidentialité : [`privacy.html`](privacy.html).

---

## 12. Build et publication

- **Android** : `flutter build appbundle --release` (Google Play) ou `flutter build apk --release`.
- **Web** : `flutter build web --release --base-href /Destiny/app/`, copié dans `docs/app` (GitHub Pages).
- **CI/CD** : [`cicd_setup.md`](cicd_setup.md). **Fiche Play Store** : [`play_store_listing.md`](play_store_listing.md).
