# ADR-0017 (2026-12-06) — Aventuriers simulés : horloge, navigation, comportement et affichage

- **Statut :** Proposé le 2026-12-06
- **Décidé le :** 2026-12-06
- **Spec liée :** [Les aventuriers](../specs/aventuriers/README.md)

## Contexte

Le palier « Aventuriers » fait vivre une poignée de joueurs simulés (8 par défaut, 12 au plus) sur la carte. Ils ont chacun une personnalité, se connectent à leurs heures, contournent le décor, passent derrière lui, parlent, pensent, se lient, partent et reviennent. Tout est sauvegardé avec le monde, et le joueur lit tout dans une fiche, un journal et un registre.

Ce qui existe déjà :
- le monde ([ADR-0003](2026-12-03-0003-carte-libre-par-blocs.md)) : 16 × 16 blocs de 1 024 unités, sans grille, dont seuls les blocs débloqués sont praticables. L'ADR-0003 prévoit une structure de navigation **cachée** calculée à partir des données ;
- le décor ([ADR-0015](2026-12-05-0015-decor-objets-par-calque.md)) : des éléments par calque, rangés par rangée de blocs dans des `MultiMesh`, triés par `y` du pied ;
- les personnages ([ADR-0016](2026-12-05-0016-personnages-assembles-de-pieces.md)) : `CharacterView`, un `MultiMesh` de corps reconstruit en entier à chaque changement (environ 4 µs par instance, une dizaine d'instances par individu) et dessiné au-dessus de tout le décor.

Au brainstorming, l'approche retenue est la suivante : **tous les aventuriers en ligne sont vraiment simulés**, leurs décisions sont prises environ une fois par minute de jeu et étalées sur les images, et seul le déplacement est calculé à chaque image.

## Décision

### 1. Données et logique

- **Données, dans le monde** (`src/core/sim/`, sans affichage) :
  - `SimState`, porté par `WorldData.sim` :
    - l'horloge ;
    - les réglages ;
    - le point d'arrivée ;
    - `opened`, qui dit si le serveur a ouvert ;
    - le compteur des changements du monde ;
    - le compteur d'ids ;
    - l'état du tirage aléatoire ;
    - la liste des `Adventurer` ;
  - `Adventurer` : identité, personnalité, habitudes, état, journal et relations ;
  - `JournalEntry` et `Relation`.
- **Logique** : `Simulation` lit et modifie un `SimState`. Elle est **possédée par `WorldSession`** et recréée à chaque nouveau monde.
  - Un seul point d'entrée par image : `step(real_delta)`.
  - Elle n'utilise ni nœud ni `TIME` : tout est testable en headless, en avançant l'horloge à la main.
- **Déterminisme :**
  - les traits d'un aventurier sont tirés par FNV-1a (`RaceRoller.fnv1a`) de `"<graine>|<trait>"` ;
  - les décisions passent par un `RandomNumberGenerator` dont l'état est sauvegardé.

  Un monde rechargé reprend donc la même suite de tirages.
- **Contenu défini par données** ([ADR-0005](2026-12-03-0005-contenu-defini-par-donnees.md)) :
  - `data/adventurer_names.json` : les noms par race d'exemple (`humains`, `orcs`, `elfes`, `lapinins`) et la liste `commune` ;
  - `data/phrases.json` : les phrases, par sujet et par caractère, avec des repères `{decor}`, `{lieu}` et `{nom}` ;
  - `data/decor_types.json` gagne deux champs :
    - `pied` : le rayon d'obstacle, en unités à la taille 1. `0` veut dire qu'on traverse l'élément ;
    - `pluriel` : le nom au pluriel, en minuscules, pour les phrases (« chênes »).
  - Les réglages fins du comportement (seuils, gains d'humeur, probabilités) sont des constantes de `SimTuning`.

### 2. L'horloge

- `GameClock.minutes` est un flottant : le temps de jeu en minutes depuis le Jour 1 à 00:00.
- **1 seconde réelle = 1 minute de jeu.**
- Un nouveau serveur ouvre à `1 080` (Jour 1, 18:00).
- En pause, `step` n'avance rien.

### 3. Navigation

- **`NavGrid`** enveloppe un `AStarGrid2D` :
  - une case fait **16 unités** ;
  - la région couvre le rectangle des blocs débloqués. Elle est recréée au déblocage d'un bloc, ce qui est rare ;
  - le mode diagonal est `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES` et l'heuristique est octile.
- **Une case est pleine** dans deux cas :
  - elle est dans un bloc verrouillé ;
  - son centre est à moins de `pied × taille + AGENT_RADIUS` du pied d'un élément de décor, avec `AGENT_RADIUS = 5`.

  On compte **le décor de tous les calques, cachés compris** : cacher un calque est un confort d'édition, pas un changement du monde.
- **Mise à jour :**
  - `WorldData.layer_decor_changed` recalcule les cases autour de l'élément ;
  - un index `id → cercle occupé` permet de libérer l'ancien cercle quand l'élément bouge ou disparaît ;
  - `layers_changed` reconstruit la grille. C'est le cas d'une fusion ou d'une annulation de pile.

  Chaque mise à jour incrémente `NavGrid.revision`.
- **Chemin :**
  - `find_path(from, to)` rend une liste de points ;
  - le chemin brut de l'A* est **tiré au cordeau** : on garde un point seulement si la ligne droite jusqu'au suivant traverse une case pleine. Le test se fait sur toutes les cases que le segment touche ;
  - la cible est d'abord ramenée sur la case libre la plus proche, en cherchant en spirale sur au plus 12 cases.
- **Monde qui change :**
  - quand `revision` change, chaque aventurier en marche vérifie le reste de son chemin et le recalcule s'il traverse une case pleine ;
  - un aventurier dont le pied tombe dans une case pleine est **poussé** au centre de la case libre la plus proche.
- **Pas d'évitement** entre aventuriers.

### 4. Comportement

- **Réflexion :** chaque aventurier en ligne a un `next_think` en minutes de jeu.
  - `step` fait réfléchir ceux dont l'heure est passée, **au plus 4 par image**. Les autres attendent l'image suivante. C'est l'étalement prévu.
  - Entre deux réflexions, seul le déplacement avance : `WALK_SPEED = 36` unités par seconde réelle, `RUN_SPEED = 72`, le long du chemin.
- **Journée** : un tirage par aventurier et par jour, par FNV de `"<graine>|jour|<n>"`. Il dit s'il joue ce jour-là (selon sa fréquence), son heure de connexion (son heure habituelle ± 30 min) et sa durée (son habitude × 0,8 à 1,2).
  - Le soir de l'ouverture, chacun se connecte entre 18:00 et 21:00.
- **Activités** : `EXPLORE`, `SOCIAL`, `SEEK` (métiers, combat ou quêtes), `TALK` (en conversation), `IDLE` (une courte pause).
  - Le poids d'une envie est `penchant / (1 + 0,5 × échecs récents)`.
  - Exploration × 0,2 quand il n'y a plus rien à découvrir. Social × 0,3 quand personne d'autre n'est en ligne.
- **Exploration et lieux :** le monde est vu en **cases de lieu de 256 unités**.
  - Chaque aventurier garde ses cases visitées.
  - `Simulation` garde, par case de lieu, la minute de son dernier changement : décor ou déblocage.
  - Explorer, c'est aller vers une case jamais vue ou changée depuis la dernière visite, en tirant parmi les 3 plus proches.
- **Noms de lieu** (`PlaceNamer`) :
  - **la famille de décor dominante** dans un rayon de 300 donne le lieu : « la forêt », « les rochers », « les buissons », « les vieux bois » ou « la plaine » ;
  - **la direction depuis le point d'arrivée**, en 8 secteurs, s'y ajoute : « au nord », « à l'est », « au nord-est »… ;
  - à moins de 400 du point d'arrivée, le lieu devient « près de l'arrivée ».
- **Humeur et patience** : les valeurs de `SimTuning` (voir le plan) donnent les gains et les pertes de la spec.
- **Conversations** : de 2 à 6 répliques, une toutes les 3 minutes de jeu, face à face.
  - Celui qui parle note `dit` dans son journal. L'autre note `repond`, avec le nom de celui qui a parlé.
- **Affinité** : une valeur de −1 à 1, propre à chaque sens de la relation.
  - Étiquettes : **Ami** à partir de 0,45, **Le froisse** sous −0,2, **Connaissance** entre les deux.
- **Bulles** : `Simulation.bubble(adventurer_id, kind, text)` est un signal. L'affichage décide de ce qu'il montre. Le journal, lui, reçoit tout.

### 5. Affichage

- **`AdventurersView`** (`src/view/adventurers/`) :
  - convertit les aventuriers en ligne en `CharacterGroup` d'un membre (pied, direction tirée du mouvement, animation `MARCHE`, `COURSE` ou `REPOS`, et `REPOS` pendant la pause) ;
  - les passe à `CharacterView` avec les mannequins.
- **Passer derrière le décor : des occultants intercalés.**
  - Découper les personnages par rangée de blocs ne suffit pas. Une rangée fait 1 024 unités : un personnage en haut d'une rangée passerait devant un arbre plus bas dans la même rangée.
  - À la place, `CharacterView` reçoit d'`OcclusionPlanner` une **suite triée par `y` du pied**. Elle mêle les individus et les éléments de décor qui **recouvrent au moins un personnage et dont le pied est plus bas que le sien**. Ce sont les « occultants ».
  - La suite est coupée en tronçons. Chaque tronçon de personnages est un `MultiMeshInstance2D` de corps. Chaque tronçon d'occultants est un `MultiMeshInstance2D` du matériau du décor, qui redessine ces éléments par-dessus, avec leur instance (`DecorView.item_instance`) et l'opacité de leur calque.
  - Les instances sont prises dans une réserve et réutilisées.
  - Le décor reste dessiné une fois normalement. Seuls les occultants sont redessinés : quelques-uns par personnage.
  - Les marques au sol des personnages restent sous tous les corps.
- **Reconstruction :** la vue se reconstruit à chaque image où un personnage bouge. À l'échelle du palier (12 aventuriers et des mannequins), c'est quelques centaines d'instances.
- **Bulles** : `BubbleLayer` est un `Control` dans le `CanvasLayer` de l'interface. Il place les bulles à l'écran à chaque image, d'après la caméra.
  - Parole : une carte `#fbfaf6`. Pensée : un contour blanc de 1,5 px et deux points. Émote : un rond blanc et une icône tracée en `_draw`.
  - Au plus **5 bulles de texte** à l'écran. L'aventurier sélectionné ou suivi passe en premier, puis le plus proche du centre.
  - Le texte apparaît à partir d'un zoom de 0,75. En dessous, seules les émotes restent, jusqu'à 0,35.
  - Une bulle dure `1,6 + 0,06 × caractères` secondes réelles, puis s'efface en 0,25 s.
- **Interface** (`src/view/ui/sim/`) :
  - `HudBar` : la barre de trois chiffres ;
  - `ClockChip` : l'horloge, la pause et l'accès aux réglages ;
  - `SimSettingsPanel` : les réglages ;
  - `AdventurerSheet` : la fiche, avec `RadarChart` et `JournalList` ;
  - `PlayerRegistry` : le registre ;
  - `PortraitCache` : rend une fois, dans un `SubViewport`, le portrait de chaque aventurier, et le refait quand sa race change de `revision`.

  Les couleurs et les formes viennent des maquettes (`SimTheme`). La charte de l'interface les reprendra.

### 6. Sauvegarde ([ADR-0004](2026-12-03-0004-format-de-sauvegarde-lisible.md)) : `format_version` 6

- `world.json` gagne un objet `simulation` : horloge, `paused`, réglages, point d'arrivée, `opened`, compteurs, état du tirage et `adventurers`.
- Chaque aventurier y est écrit avec son journal et ses relations : à 12 joueurs, le fichier reste petit.
- Un aventurier parti parce que sa race a été supprimée garde une copie de sa race (`race_snapshot`) pour son portrait.
- **Les mondes de format 5 et avant** s'ouvrent avec un `SimState` neuf, non ouvert. La simulation ouvre alors le serveur à la première image.
- La simulation **marque le monde comme modifié** à chaque connexion, déconnexion, départ et retour. Elle ne passe pas par l'historique d'annulation.

### 7. Mesure (`--bench-adventurers`)

On mesure deux cas, dans une forêt dense sur les 4 × 4 blocs de départ :
- les **12 aventuriers** du palier ;
- **300 aventuriers** forcés en ligne, sans cible.

Pour chacun, on note les images par seconde à 100 % et dézoomé, et le temps par image de `Simulation.step`, de la reconstruction de la vue et des occultants.

- *Mise à jour (2026-12-06, tâche 18) : mesures.* Même machine que l'ADR-0016, fenêtre 1 920 × 1 080, synchronisation verticale coupée, monde exemple. Une forêt dense couvre les 4 × 4 blocs de départ : 7 065 éléments, posés au pinceau de décor comme au banc de l'ADR-0015. Tout le monde est connecté d'un coup, puis vit normalement pendant 3 secondes. La vue et les occultants sont chronométrés à part, sur 20 reconstructions.

  | En ligne | Zoom | Images par seconde | Simulation | Vue (reconstruction) | dont occultants |
  |---|---|---|---|---|---|
  | 12 | 100 % | 250 i/s (pire 6,7 ms) | 0,04 ms | 1,4 ms | 0,8 ms |
  | 12 | 26 % | 333 i/s (pire 5,3 ms) | 0,03 ms | 1,4 ms | 0,8 ms |
  | 300 | 100 % | 30 i/s (pire 40 ms) | 1,7 ms | 19,4 ms | 6,5 ms |
  | 300 | 26 % | 41 i/s (pire 31 ms) | 1,6 ms | 22,6 ms | 9,3 ms |

  - **La cible du palier est tenue :** à 12 aventuriers, on reste très au-dessus de 60 images par seconde (ADR-0006), à tous les zooms.
  - **À 300, la reconstruction prend l'image**, comme prévu (voir « Conséquences ») : environ 20 ms, dont un tiers pour les occultants. La simulation elle-même reste sous 2 ms. La « Grande échelle » partira de ces chiffres.
  - La porte de debug `SimSettings.debug_override_count` (jamais sauvée) force le nombre d'inscrits au-delà de la borne ; `Simulation.debug_connect_all` connecte tout le monde. Les deux ne servent qu'à `--bench-adventurers`.

## Options considérées

- **Tous simulés, réflexion étalée (retenue) :** une seule logique, un journal toujours vrai. Le coût reste faible à l'échelle du palier.
- **Deux niveaux de détail** (simulation abstraite hors de l'écran) : écartée au brainstorming. C'est deux logiques à garder d'accord, pour un volume que le palier ne demande pas.
- **`NavigationServer2D` et maillages cuits par bloc :**
  - avantages : des chemins plus lisses et l'évitement intégré ;
  - inconvénients : une cuisson asynchrone, plus dure à tester en headless, et une mise à jour moins immédiate quand on pose un arbre ;
  - écartée tant que la grille et le cordeau suffisent.
- **Un `MultiMesh` de personnages par rangée de blocs** (piste de l'ADR-0016) : faux à l'intérieur d'une rangée de 1 024 unités (voir §5). Écartée.
- **Un nœud trié en `y` par personnage et par élément de décor :** le décor par nœuds s'est effondré au palier 3. Écartée.

## Conséquences

- **Le décor d'un calque à moitié transparent** qui occulte un personnage est dessiné deux fois à cet endroit. Il y paraît un peu plus opaque. C'est accepté : les calques transparents restent un cas d'édition.
- **La grille de 16 unités** limite la finesse des passages. Deux arbres à moins d'environ 26 unités l'un de l'autre (pied compris) bloquent le passage entre eux. C'est voulu : un aventurier fait 16 unités de large.
- **À 300 aventuriers, la reconstruction complète** reprendra le coût mesuré à l'ADR-0016 (environ 21 ms par image à 500). La « Grande échelle » devra garder les instances relatives au pied de chaque individu. Ce palier ne fait que mesurer.
- **Les mannequins** profitent aussi des occultants : eux aussi passent maintenant derrière le décor.
- **En headless**, les tests vérifient les données, les chemins, les décisions, les journaux, la sauvegarde et le contenu des tampons et des tronçons. Ils ne vérifient pas les pixels.
