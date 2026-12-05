# ADR-0016 (2026-12-05) — Personnages assemblés de pièces, dessinés en atlas

- **Statut :** Proposé le 2026-12-05
- **Décidé le :** 2026-12-05
- **Spec liée :** [Les races](../specs/races/README.md)

## Contexte

Le palier « Races · apparence » ajoute les personnages. Un personnage est un chibi sans bras (jambes, torse, tête) composé de pièces : yeux, oreilles, coiffure, cornes, queue, bouche, nez, pilosité, motifs et ailes. Chaque pièce a de 5 à 8 variantes. Le joueur règle des races, et le jeu en tire des individus au hasard.

La spec impose aussi :
- 4 directions ;
- 4 animations (repos, marche, course, interaction), plus un clignement coupé sous 50 % de zoom ;
- un individu stable qui se résume à sa race et à un numéro ;
- des groupes de 1 à 3, en formation, avec un anneau au sol ;
- des races sauvegardées avec le monde ;
- 500 personnages animés à 60 images par seconde sur la machine de référence ([ADR-0006](2026-12-03-0006-rendu-et-performance.md)), mesurés aussi à 2 000 ;
- un dessin net au plus près : 400 % sur la carte, 600 % dans l'aperçu de l'éditeur.

Le décor ([ADR-0015](2026-12-05-0015-decor-objets-par-calque.md)) a montré deux choses. Des atlas cuits, colorés par un shader et dessinés par `MultiMesh`, tiennent des dizaines de milliers d'éléments. Un nœud par élément, lui, s'effondre.

La maquette validée (`docs/maquettes/races-editeur.html`) contient les dessins de toutes les pièces, en Canvas 2D. Sa fonction `figure()` fixe l'ordre de dessin et les transformations de chaque direction.

## Décision

### 1. Données

- **Catalogue des pièces :** `data/race_parts.json` ([ADR-0005](2026-12-03-0005-contenu-defini-par-donnees.md)).
  - Chaque pièce a un `id` : `yeux`, `oreilles`, `coiffure`, `cornes`, `queue`, `bouche`, `nez`, `pilosite`, `motifs`, `ailes`. Elle a aussi un `name` et une liste de `variantes`.
  - Chaque variante porte `id`, `name` et `dessin`, le nom d'une fonction de `CharacterPainter`. Elle porte aussi `couleur`, qui vaut `"peau"`, `"cheveux"`, `"tenue"` ou `"fixe"`. Les variantes « aucun » ont `dessin: ""` et ne dessinent rien.
  - Les variantes et leurs noms sont ceux du tableau de la spec.
  - Les pièces du corps (jambes, torse, tête, ombre, anneau de groupe, yeux fermés) appartiennent au jeu et ne sont pas dans le catalogue.
- **Races d'exemple :** `data/example_races.json`. Elles sont écrites au format de sauvegarde (§5), avec les valeurs de la maquette.
- **Cœur, sans affichage** (`src/core/races/`) :
  - `RacePartRegistry` : charge et valide le catalogue ;
  - `RaceDef` : une race, avec `id: int`, `name`, `taille`, `carrure`, `tete`, `ecart`, les palettes `peaux`, `cheveux` et `tenues` (`PackedColorArray`), et `permis`, un dictionnaire de l'id de pièce vers les ids de variantes permises ;
  - `RaceRoller.look(race, graine) -> IndividualLook` : les trois couleurs, la variante de chaque pièce, `size`, `phase` (0..1) et `blink_period` ;
  - `RaceRoller.head_anchor(race, look) -> Vector2` : le repère au-dessus de la tête, en unités, par rapport au pied ;
  - `GroupFormation.offsets(n, direction) -> PackedVector2Array` et `GroupFormation.ring(n, direction) -> Rect2` ;
  - `CharacterModel` : les constantes du corps, en unités, reprises de la maquette (rayon de tête 6,1, centre de la tête à −16,2, jambes de 3,4, torse de 7,2).
  - **Repère au-dessus de la tête :** 2 unités au-dessus du sommet du crâne. Le crâne est à `−(16,2 + 6,1 × tete)` × `taille` × `size`. Les oreilles et les cornes ne comptent pas.
  - **Formations :** les décalages de la maquette, en unités. À deux : (−6, −1,5) et (6, 1,5). À trois : (0, 5), (−8, −3) et (8, −3). De dos, le `y` est inversé. De profil, `(x, y)` devient `(y × 1,3, x × 0,55)`, et le profil gauche inverse le `x`. Les décalages sont multipliés par la plus grande `taille × carrure` du groupe. L'anneau entoure les pieds avec une marge de 9 unités en largeur et 4 en hauteur.
  - **Clignement :** une période tirée entre 2,5 et 6 secondes par individu, et des yeux fermés pendant 0,12 s.
- **Tirage stable.** Chaque trait a son propre hachage : FNV-1a 32 bits de `"<graine>|<trait>|<candidat>"` en UTF-8, codé dans `RaceRoller`. On n'utilise pas `hash()` de Godot, qui n'est pas garanti stable d'une version à l'autre.
  - **Variantes et couleurs :** tirage « au plus haut score ». Chaque variante permise reçoit le score `fnv(graine|piece|variante)`, et la plus haute l'emporte. La chance est égale pour toutes. Décocher une variante ne change que les individus qui la portaient. En cocher une ne prend des individus qu'à elle seule. Pour les couleurs, le candidat est le code `#rrggbb` : modifier une couleur redistribue seulement ceux qui l'avaient.
  - **Taille, phase et clignement :** `fnv(graine|trait) / 2³²`, ramené à la plage du trait.
- **Individu :** une paire `{race_id, graine}`. Il n'existe que dans les mannequins à ce palier.
- **Session :** `WorldSession` gagne :
  - `add_race`, `duplicate_race`, `remove_race`, `update_race`, `surprise_race` ;
  - les signaux `races_changed` et `race_changed(id)`.

  Ces fonctions marquent le monde comme modifié. Elles ne passent pas par l'historique d'annulation, que la spec exclut à ce palier. `remove_race` refuse la dernière race.
- **Race surprise :**
  - les réglages du corps sont tirés uniformément dans les plages de la spec ;
  - chaque palette reçoit 2 à 4 couleurs autour d'une teinte de base, avec un petit écart de teinte, de saturation et de valeur (peau dans les teintes de peau et de fourrure, tenues sourdes) ;
  - chaque pièce reçoit 1 à 3 variantes.

### 2. Atlas des pièces

- **`CharacterPainter`** porte les dessins de la maquette : les pièces du corps et chaque variante.
- **Une case par dessin et par vue.**
  - Les vues sont « face » et « dos ». La vue de dos n'existe que pour ce que la maquette dessine autrement de dos : la tête, l'arrière des coiffures, le torse sans son ombrage.
  - **Le profil réutilise les cases de face**, transformé comme dans `figure()` : le visage tassé à 0,55 et décalé vers l'avant, les oreilles tassées à 0,5, le torse rétréci. Le profil gauche est le miroir du profil droit. Ces transformations sont affines : elles passent par la transformation de l'instance, sans case de plus.
- **`CharacterAtlas`** suit le modèle de `DecorAtlas` :
  - trois atlas de même disposition :
    - `dessous` : le contour ;
    - `masse` : ce qui prend une couleur de la race, en niveaux de gris relatifs. Les nuances comme `shade(SKIN, 0.72)` deviennent des gris ;
    - `dessus` : les couleurs fixes, comme les joues, les reflets, l'intérieur des oreilles et les yeux colorés ;
  - des cases de **192 px** qui couvrent **24 × 24 unités**, soit **8 px par unité**. C'est net à 400 % sur la carte, même pour une race à 140 %, et presque à 1 pour 1 dans l'aperçu à 600 % ;
  - un rendu en `SubViewport` sur-échantillonné, lu une fois en `Image` avec mipmaps ;
  - environ 75 cases sur 8 colonnes, soit environ 47 Mo de mémoire vidéo avec les mipmaps. C'est à mesurer. Si c'est trop, on passe à 6 px par unité, ce qui reste à 1 pour 1 à 400 % pour une race normale.
    - *Mise à jour (2026-12-05, tâche 6) :* les cases de 192 px couvrent **32 × 32 unités, soit 6 px par unité**. Les oreilles de lapin montent à 14,7 unités au-dessus du centre de la tête, et les bois de cerf et les ailes débordent aussi d'une case de 24 unités. Chaque case est centrée sur l'ancre de son dessin (`CharacterPainter.anchor`) : le centre de la tête pour les pièces de tête, le point à 12 unités au-dessus du pied pour le corps, la queue et les ailes, le centre pour l'ombre et l'anneau. L'atlas compte 72 cases sur 9 rangées (1 536 × 1 728 px), environ 14 Mo par atlas avec les mipmaps, 42 Mo pour les trois.
- La couleur `"fixe"` d'une variante est dessinée telle quelle dans `dessus`, avec un `masse` vide.

### 3. Affichage

- **`CharacterView`** (`src/view/characters/`) affiche une liste d'individus posés (`foot`, `direction`, `animation`, `look`, membres d'un groupe). Il le fait avec deux `MultiMeshInstance2D` partagés par tous :
  - **les marques au sol :** les ombres et les anneaux de groupe, sous tous les personnages ;
  - **les corps :** toutes les pièces de tous les individus.
- **Ordre.**
  - Les individus sont rangés par `y` du pied, puis par id.
  - Les pièces d'un individu se suivent dans un ordre fixe par direction, repris de `figure()`. Par exemple, de face : ailes, queue, jambes, torse, oreilles, tête, motifs, joues, yeux, nez, pilosité, bouche, coiffure, cornes. De dos, les ailes et la queue passent à la fin, et les pièces du visage sont omises.
  - Les variantes « aucun » ne produisent pas d'instance.
- **Données d'instance.**
  - La transformation de l'instance porte la position de la pièce par rapport au pied, la race (taille, carrure, tête), la taille de l'individu et la direction (tassement de profil, miroir).
  - La couleur porte la couleur de la race pour la masse, et l'opacité.
  - `INSTANCE_CUSTOM` porte :
    - **x** : l'index de la case, plus 256 × le segment (`jambe_g`, `jambe_d`, `corps`, `tete`, `sol`), plus 2 048 × l'animation, plus 8 192 si l'instance est en miroir. Ce sont des entiers exacts en flottant ;
    - **y** : la phase de l'individu, plus son rythme de clignement ;
    - **z** : le `y` du pied, en unités du monde ;
    - **w** : l'échelle de l'individu.

  Le shader en déduit l'UV de la case (colonnes et taille en uniformes, comme `DecorAtlas.size()`).
  - *Mise à jour (2026-12-05, tâche 7) :* deux essais ont changé ce découpage.
    - **`VERTEX` ne contient pas la transformation de l'instance.** Dans le `vertex()` d'un `MultiMesh` 2D en Compatibility, c'est le sommet du quad, dans le repère de la pièce ; la transformation de l'instance vient après. Comme cette transformation ne fait jamais tourner (elle agrandit, tasse, retourne et déplace), on garde l'animation dans le shader, en unités locales : il suffit de lui passer deux rapports d'échelle.
    - **Les données personnalisées sont des demi-flottants** en Compatibility : les entiers ne sont exacts que jusqu'à 2 048, et la partie décimale se perd au-delà de quelques centaines. Le découpage devient :
      - **x** = case + 128 × segment + 1 024 si miroir. Les segments : 0 sol, 1 jambe gauche, 2 jambe droite, 3 corps (torse, ailes, queue), 4 tête, 5 yeux. Au plus 128 cases ;
      - **y** = phase en 16 pas + 16 × rythme de clignement en 16 pas (2,5 à 6 s) + 256 × animation ;
      - **z** = l'échelle de l'individu sur l'échelle verticale de la pièce (1 ÷ `tete` pour les pièces de tête, 1 sinon). Le rebond et le lever de jambe, en unités du personnage, sont multipliés par `z` ;
      - **w** = l'échelle verticale de la pièce sur son échelle horizontale, signée par les miroirs.
    - **La penchée** est un cisaillement autour du pied : `dx = penchée × w × (h × z − VERTEX.y)`, où `h` est la hauteur de l'ancre au-dessus du pied en unités du personnage : 12 pour le corps, 16,2 pour la tête. Le repli prévu (une rotation dans la transformation de l'instance) n'est pas nécessaire.
    - **Le quad** mesure `CharacterAtlas.UNITS` unités et il est centré sur l'ancre du dessin. La transformation de l'instance vaut `pied + (m × e × t.x, e × t.y)` et `diag(m × e × k.x, e × k.y)`, avec `e` l'échelle de l'individu (`taille × size × display_scale`), `m` le miroir, `t` l'ancre de la pièce et `k` son tassement (carrure, profil, `tete`).
- **Animation dans `character.gdshader`**, sans reconstruire le tampon :
  - le `vertex()` calcule, à partir de `TIME`, de la phase et du segment :
    - le lever de chaque jambe ;
    - le rebond du corps et de la tête ;
    - la penchée, qui est un cisaillement horizontal proportionnel à la hauteur au-dessus de la hanche, calculée avec `z` et `w` ;
  - les amplitudes et les fréquences sont celles de la maquette ;
  - **le clignement :** les instances de la pièce « yeux » prennent, pendant environ 0,12 s par période, la case « yeux fermés ». Un uniforme `blink` à faux coupe le clignement. `CharacterView` le met à faux quand le zoom de la caméra passe sous 0,5.
  - Le `fragment()` compose les trois atlas comme `decor.gdshader`.
- **Reconstruction :** un changement d'individus, de races ou de directions marque la vue. Elle se reconstruit une fois par image (`_flush()`) : tri natif des clés `(y_pied << 32) | id`, puis un seul tampon par `MultiMesh`, comme au §4 de l'ADR-0015.
- **Ordre avec le décor :** `CharacterView` est au-dessus du `DecorView`. Un personnage passe donc devant tout le décor, comme le mannequin actuel, ce que la spec accepte à ce palier.
- **Aperçu de l'éditeur :**
  - un `SubViewport` contient son propre `CharacterView`, qui partage l'atlas. Les trois rangées sont des individus à l'échelle 6, 2 et 1, portée par leur transformation ;
  - le repère au-dessus de la tête est un petit losange dessiné par-dessus ;
  - les portraits de la liste sont un rendu de l'aperçu réduit.
- **Mannequins :** `Mannequins` ne dessine plus de figure. Il garde des groupes `{race_id, graines, foot, direction}` et les passe à `CharacterView`. Un clic retire le groupe dont l'anneau, ou l'ombre pour un individu seul, contient le curseur.

### 4. Interface

- **Le choix des onglets :** la barre du haut de `EditorUI` gagne les onglets « Carte » et « Races ». « Races » cache la carte et ses panneaux et montre `RaceEditor` (`src/view/ui/race_editor.gd`) en plein écran. La carte n'est pas déchargée.
- **`RaceEditor`** est fait de trois colonnes : `RaceList`, l'aperçu et `RaceSettings`. Il passe par la session pour chaque modification.
- **Le panneau du Mannequin** gagne le choix de la race, les modes « Un » et « Foule » et le bouton « Tout retirer ».

### 5. Sauvegarde ([ADR-0004](2026-12-03-0004-format-de-sauvegarde-lisible.md)) : `format_version` 5

- `world.json` gagne une liste `races`. Chaque race y est écrite ainsi :

  ```json
  {"id": 1, "nom": "Humains", "taille": 1.0, "carrure": 1.0, "tete": 1.0, "ecart": 0.08,
   "peaux": ["#f3dcc4", ...], "cheveux": [...], "tenues": [...],
   "pieces": {"yeux": ["points", "reflet"], "oreilles": ["rondes"], ...}}
  ```

- **Mondes plus anciens :** un monde de format 4 ou plus ancien s'ouvre avec les races d'exemple.
- **Variante inconnue :** elle est gardée dans les données, mais ignorée au tirage, avec l'avertissement « Variante de race inconnue : … ». Une pièce dont il ne reste aucune variante connue tire sa première variante du catalogue.
- **Pièce absente :** elle prend sa première variante.

### 6. Mesure (`--bench-races`)

- On mesure 500, puis 2 000 individus de races mélangées, en groupes de 1 à 3, à l'écran, dézoomé puis à 100 %.
- Deux cas sont mesurés :
  - **en place :** tous marchent sans se déplacer. Seul le shader travaille. Cible : 60 images par seconde à 500 ;
  - **en déplacement :** tous les pieds bougent à chaque image, et la vue se reconstruit à chaque image. Ce cas prépare la phase B. On le mesure et on le note, sans cible à ce palier.
- *Mise à jour (2026-12-05, tâche 10) : mesures.* Machine : RTX 3070, fenêtre 1 600 × 900, synchronisation verticale coupée, modèle vierge, les 4 races d'exemple qui marchent.

  | Individus | Instances | Zoom | En place | En déplacement | Reconstruction |
  |---|---|---|---|---|---|
  | 500 | 5 400 | 100 % | 1 138 i/s (pire 6,9 ms) | 45 i/s (pire 30 ms) | 21 ms par image |
  | 500 | 5 200 | 25 % | 1 718 i/s (pire 2,3 ms) | 44 i/s (pire 36 ms) | 21 ms par image |
  | 2 000 | 21 200 | 100 % | 1 390 i/s (pire 3,5 ms) | 11 i/s (pire 102 ms) | 89 ms par image |
  | 2 000 | 21 600 | 25 % | 1 742 i/s (pire 2,2 ms) | 11 i/s (pire 104 ms) | 86 ms par image |

  - **La cible est tenue :** en place, le shader seul anime 2 000 individus à plus de 1 000 images par seconde.
  - **La reconstruction coûte environ 4 µs par instance en GDScript** (une dizaine d'instances par individu). La première reconstruction coûte plus cher : elle tire les individus, puis les garde en cache. À 500 individus qui bougent tous, la reconstruction prend toute l'image. Pour la phase B, deux pistes : garder par individu ses instances relatives au pied (un déplacement ne change alors que l'origine), et découper par rangée de blocs comme le décor, pour ne reconstruire que les rangées touchées.
  - **Mémoire vidéo :** l'atlas pèse environ 42 Mo (§2). Les tampons d'instances de 2 000 individus ajoutent moins de 1 Mo.

## Options considérées

- **Pièces assemblées à l'écran, atlas et `MultiMesh` (retenue) :**
  - la technique du décor, qui a fait ses preuves ;
  - quelques milliers d'instances pour 500 personnages ;
  - une race modifiée se voit tout de suite, sans rien recuire ;
  - l'individu tient dans une graine ;
  - c'est net à tous les zooms.
- **Une planche d'images cuite par individu :** l'affichage le plus simple, à une image par personnage. Mais la mémoire croît avec le nombre d'individus, l'animation est saccadée et c'est flou en zoomant. Chaque modification d'une race oblige aussi à tout recuire. Écartée.
- **Un nœud par personnage qui redessine ses formes (`_draw`) :** fidèle à la maquette, mais il s'effondre vers 200 personnages, comme le décor avec un nœud par élément. Écartée.
- **Squelettes `Skeleton2D` et `Polygon2D` :** un nœud par os et par pièce, soit des milliers de nœuds. Écartée pour la même raison.
- **Cuire toutes les combinaisons d'une race :** leur nombre explose avec 10 pièces de 5 variantes et plus. Écartée.
- **Une case par direction, profil compris :** environ 40 % de cases en plus pour un résultat que la transformation de l'instance donne déjà. Écartée.

## Conséquences

- **Un point technique à vérifier en premier :** ce que vaut `VERTEX` dans le `vertex()` d'un `MultiMesh` 2D en Compatibility, et si la transformation de l'instance y est déjà appliquée. Le cisaillement de la penchée en dépend. Repli : la penchée devient une rotation des pièces du haut du corps faite dans la transformation de l'instance, en échange d'une reconstruction quand l'animation change.
- **Le profil tassé** amincit aussi le contour horizontalement. La maquette fait de même, et l'effet a été validé.
- **Un personnage passe toujours devant le décor.** Le croisement avec le décor (un `MultiMesh` de personnages par rangée de blocs, intercalé avec les rangées du décor) viendra avec les aventuriers.
- **Le cas « en déplacement »** dira si la reconstruction complète tient à 2 000 personnages. Sinon, la phase B passera à un `MultiMesh` par rangée de blocs, comme le décor.
- **Le tirage au plus haut score** coûte un hachage par variante permise à chaque tirage. Un individu est tiré une fois, puis mis en cache jusqu'à ce que sa race change.
- **En headless, l'atlas reste vide**, comme celui du décor. Les tests vérifient les données, le tirage, les formations et le contenu des tampons, pas les pixels.
