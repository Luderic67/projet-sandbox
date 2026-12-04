# ADR-0014 (2026-12-04) — Sols enrichis, catalogue de détails par palette et traces adaptées au sol

*Fichier : `2026-12-04-0014-sols-enrichis-et-catalogue-de-details.md`*

- **Statut :** Proposé le 2026-12-04
- **Décidé le :** 2026-12-04
- **Spec liée :** [Le monde — Sols et détails enrichis](../specs/world/README.md#sols-et-détails-enrichis-palier-1c)
- **Remplace en partie :** l'[ADR-0013](2026-12-04-0013-calques-et-details.md) pour le **stockage des détails** (une image RGBA8, un canal par sorte). Le reste de l'ADR-0013 (calques, combinaison sur GPU, annulation, modèles) reste valable.
- **Étend :** la liste des motifs de l'[ADR-0012](2026-12-04-0012-rendu-procedural-des-sols.md).

## Contexte

L'auteur a revu les sols un par un sur maquette (WebGL, portage direct du shader de sol). Résultat :
- **11 sols** au lieu de 6, chacun avec un aspect propre ;
- un **catalogue de 22 détails**, chacun peignable **sur n'importe quel sol** ;
- des **traces** (pas, sabots, ornières, traces d'animaux, fractures, fissures) qui **s'adaptent au sol** au lieu d'exister en une version par sol ;
- des **pas, sabots et ornières qui suivent le sens du trait** de pinceau.

Le palier 1b ne permet que **4 sortes de détails** par calque (un canal RGBA8 chacune, ADR-0013) et ne connaît pas le sens du trait. Les motifs de sol forment une liste fermée connue du shader (ADR-0012).

Maquettes de référence, copiées dans `docs/maquettes/sols/` (à ouvrir dans un navigateur ; le GLSL est à porter) :

| Fichier | Contenu validé | Fonctions à porter |
|---|---|---|
| `terre-propositions.html` | bases A et B, détails de la terre | `terreBattue`, `terreCraquelee`, `gravel`, `leaves`, `roots`, `dryTufts` |
| `terre-marques.html` | traces au sol | `hooves`, `fractures`, `fissures`, `puddles`, aides `yc`/`across` (chemin de démo) |
| `roche-propositions.html` | base A, mousse, blocs | `rocheDalles`, `moss`, `boulders` (version **initiale**, pas `roche-blocs.html`) |
| `sable-propositions.html` | bases A et B, tous les détails | `sableRides`, `sableFin`, `shells`, `pebbles`, `driftwood`, `duneGrass`, `seaweed` |
| `boue-propositions.html` | bases B et C | `boueRetournee`, `boueArgile` (les détails `prints`, `puddles`, `leaves` sont remplacés par les versions génériques) |
| `neige-propositions.html` | bases A, B, C, plaques de glace | `neigePoudreuse`, `neigeSoufflee`, `neigeTassee`, `icePatches` |
| `traces-adaptatives.html` | traces reçues par 4 sols | `GP`, `groundP`, `markHollow`, `steps`, `animals`, `rutsA`, `fracturesA`, `fissuresA` |

## Décision

### 1. Les sols

- `data/ground_types.json` décrit 11 types peignables, plus `vierge` et `transparent` (ADR-0013) :

| id | nom | motif |
|---|---|---|
| `herbe` | Herbe | `prairie` (inchangé) |
| `terre_battue` | Terre battue | `terre_battue` |
| `terre_craquelee` | Terre craquelée | `terre_craquelee` |
| `roche` | Roche | `dalles` |
| `sable_ride` | Sable ridé | `sable_ride` |
| `sable_fin` | Sable fin | `sable_fin` |
| `boue_retournee` | Boue retournée | `boue_retournee` |
| `boue_argileuse` | Boue argileuse | `boue_argileuse` |
| `neige_poudreuse` | Neige poudreuse | `neige_poudreuse` |
| `neige_soufflee` | Neige soufflée | `neige_soufflee` |
| `neige_tassee` | Neige tassée | `neige_tassee` |

- **Nouveaux motifs** du shader de sol, un par ligne ci-dessus, portés des maquettes. Les motifs de l'ADR-0012 (`cailloux`, `fissures`, `grain`, `aplat`) restent disponibles pour les types ajoutés par les joueurs. Les couleurs de base et les constantes viennent des maquettes ; les paramètres communs (`nuance`, `grain`, `densite`, `contraste`, `teinte`) gardent leur sens et valent 0,5 pour l'aspect de la maquette.
- **Rides et vagues** (`sable_ride`, `neige_soufflee`) : direction **fixe** courbée par un grand bruit de déformation (`fbm(wp/70)*14` pour le sable, `fbm(wp/80)*12` pour la neige). Ne jamais multiplier les coordonnées monde (≈ 6 000) par une direction qui varie avec la position : cela donne des rides invisibles et une étoile.
- **Relief des boues et neiges :** normales par différences finies sur un bruit de hauteur (2 échantillons de plus), éclairage `L3`, reflets spéculaires sur la boue et la glace.
- **Coût :** le shader n'évalue que les motifs des types dont le poids au pixel dépasse un seuil (après le modelage des transitions). C'est déjà le cas au palier 1b ; les nouveaux motifs sont plus chers, d'où la mesure du §8.
- **Conversion au chargement** (mondes `format_version` 1 et 2, dans les palettes) : `terre` → `terre_battue`, `sable` → `sable_fin`, `boue` → `boue_retournee`, `neige` → `neige_poudreuse`. `roche` garde son id. Un id inconnu reste tel quel (type ajouté par un joueur).

### 2. Comment un sol reçoit les traces

- Chaque type de sol porte un objet facultatif `marques` dans `ground_types.json` :
  - `profondeur` (0–1) : part du creux assombri ;
  - `ombre` (couleur `#rrggbb`) : multiplicateur de couleur au fond des creux, et teinte de l'ombre des plantes et objets ;
  - `flou` (unités monde) : élargit la transition du bord des creux et des fentes ;
  - `bourrelet` (0–1) : éclaircissement du bourrelet autour du creux ;
  - `eau` (0–1) : probabilité qu'un creux (pas, tronçon d'ornière) se remplisse d'eau ; sert aussi d'humidité aux feuilles mortes (assombries et moins contrastées en proportion).
- Valeurs validées sur la maquette des traces :

| Type | profondeur | ombre | flou | bourrelet | eau |
|---|---|---|---|---|---|
| `terre_battue` | 0,68 | `#bdab9e` | 0,05 | 0,10 | 0 |
| `boue_retournee` | 0,70 | `#ad9e99` | 0,08 | 0,16 | 0,5 |
| `sable_ride` | 0,62 | `#c7b5a3` | 0,30 | 0,12 | 0 |
| `neige_poudreuse` | 0,85 | `#acbfe4` | 0,08 | 0,05 | 0 |

  Les autres types se règlent à l'œil en partant du plus proche : `terre_craquelee` ← terre battue ; `boue_argileuse` ← boue (eau 0,35) ; `sable_fin` ← sable ; `neige_soufflee`, `neige_tassee` ← neige ; `roche` : profondeur 0,3, flou 0 ; `herbe` : profondeur 0,45, ombre `#a3ad94`. Sans objet `marques`, on prend les valeurs de `terre_battue`.
- **Au pixel**, les réglages sont la moyenne des types présents, pondérée par leurs poids **après** le modelage des transitions (le même que pour la couleur). Une trace qui passe de la terre à la neige change donc d'allure en douceur.
- **Fonction commune** `markHollow` (maquette des traces) : bourrelet autour, creux assombri vers `ombre` du côté de la lumière, paroi opposée éclairée, eau au fond si tirée. Toutes les traces la partagent ; aucune n'a de version par sol.

### 3. Le catalogue des détails

- `data/detail_types.json` : `id`, `name`, `famille`, `motif`, `suit_le_trait` (booléen), `quantite`, `taille`. Le champ `channel` disparaît.
- 22 détails, chacun avec son motif (liste fermée connue du shader, extensible par ADR) :

| Famille | id (motif) |
|---|---|
| Plantes | `petites_herbes` (`brins`), `fleurs` (`fleurs`), `herbes_seches` (`herbes_seches`), `herbes_dunes` (`herbes_dunes`), `mousse` (`mousse`), `racines` (`racines`), `algues` (`algues`) |
| Objets posés | `cailloux` (`cailloux`), `gravillons` (`gravillons`), `galets` (`galets`), `blocs` (`blocs`), `coquillages` (`coquillages`), `bois_flotte` (`bois_flotte`), `feuilles` (`feuilles`) |
| Traces au sol | `pas` (`pas`, suit le trait), `sabots` (`sabots`, suit le trait), `ornieres` (`ornieres`, suit le trait), `traces_animaux` (`traces_animaux`), `fractures` (`fractures`), `fissures` (`fissures`) |
| Eau et glace | `flaques` (`flaques`), `glace` (`glace`) |

- **Dessin des traces :**
  - `pas`, `traces_animaux`, `fractures`, `fissures`, `ornieres` : versions génériques de `traces-adaptatives.html` ;
  - `sabots` : forme de `terre-marques.html`, reçue par `markHollow` ;
  - `flaques` : flaques dispersées en îlots (champ de bruit seuillé, comme `puddles` de la boue), qui reflètent le ciel ;
  - `glace` : `icePatches` de la neige, sur tous les sols.
- **Ordre de dessin :** d'abord ce qui modifie le sol (flaques, glace, fissures, fractures, ornières, sabots, pas, traces d'animaux), puis les plantes et objets posés, chacun avec son ombre teintée par `ombre`.

### 4. Stockage des détails : une palette par bloc

- Chaque **bloc de calque** qui porte au moins un détail a :
  - une **palette de détails** : liste ordonnée d'au plus **8** ids ;
  - **2 images RGBA8** de 256 × 256, `details0` (emplacements 0–3) et `details1` (emplacements 4–7). Chaque octet garde le format de l'ADR-0013 : 7 bits de densité, 1 bit de répartition.
- Les deux images sont créées ensemble au premier détail peint dans le bloc.
- **9e sorte demandée** dans un bloc : ce bloc est laissé tel quel pour ce trait, avec l'avertissement unique de la spec. Les autres blocs du trait sont peints.
- **Nettoyage :** un emplacement dont la densité est nulle partout dans le bloc est libéré, sauf si un voisin du même calque porte ce détail sur son bord qui fait face (même règle que les sols, ADR-0011).
- **Bordure d'un texel** prise chez les voisins du même calque, comme les poids de sol. Un détail du voisin absent de la palette du bloc vaut 0 dans la bordure.
- **Combinaison des calques (GPU, ADR-0013)** : les palettes sont rapprochées par des tables de correspondance en uniformes, comme pour les sols. Règles inchangées : le sol d'un calque recouvre les détails du dessous, puis maximum sorte par sorte. Le résultat combiné a lui aussi une palette d'au plus 8 détails et 2 images. S'il y en a plus, on garde les 8 dont la somme des densités dans le bloc est la plus grande, avec un avertissement unique.
- **Affichage :** le shader reçoit les motifs et paramètres des 8 emplacements en tableaux d'uniformes, et n'évalue que les emplacements dont la densité est non nulle dans la cellule. Son coût ne dépend pas de la taille du catalogue.

### 5. Le sens du trait : une image de coordonnées

- Un bloc de calque qui porte un détail `suit_le_trait` a une **image de trace** RGBA8 de 256 × 256, créée au premier de ces détails :
  - **R** : direction du trait, angle 0–2π sur 0–255 ;
  - **G** : distance signée au milieu du trait, en unités monde, `128 + arrondi(4 × d)`, bornée à ±31,75 ;
  - **B** : position le long du trait, modulo 64 unités, par pas de 0,25 ;
  - **A** : 255 si le texel porte une trace, 0 sinon.
- **Écriture :** pendant un trait, le pinceau garde la ligne de ses touches successives. Pour chaque texel couvert par une touche, si un détail `suit_le_trait` est coché, il calcule le point le plus proche sur cette ligne, la tangente, la distance signée et la longueur parcourue depuis le début du trait. Il écrit ces valeurs, **par-dessus** les anciennes : le dernier trait l'emporte. La position le long du trait repart de 0 à chaque trait.
- **Gomme :** là où plus aucun détail `suit_le_trait` n'a de densité, A repasse à 0.
- **Bordure d'un texel** prise chez le voisin du même calque. Les valeurs étant calculées en coordonnées monde, une trace traverse les blocs sans couture.
- **Lecture dans le shader :**
  - G est lu avec filtrage linéaire : la distance au milieu varie linéairement en travers d'un trait droit, l'interpolation est donc exacte ;
  - R et B sont lus au texel le plus proche, puis la position est reconstruite au pixel : `le_long = B_texel + dot(p − centre_du_texel, direction)`, ramenée modulo 64 ;
  - les périodes des traces qui suivent le trait **divisent 64** : pas tous les 64/6 ≈ 10,67 unités, sabots tous les 8 unités.
- **Combinaison des calques :** pour chaque texel, l'image de trace du résultat vient du calque qui donne le maximum d'un détail `suit_le_trait` (même règle que le bit de répartition).
- **Annulation :** l'image de trace fait partie des instantanés de bloc, comme les images de détails.

### 6. Sauvegarde : `format_version` 3

- Dans `world.json`, chaque bloc de calque gagne `details` : la liste ordonnée des ids de sa palette de détails.
- Images, seulement là où elles existent : `layers/<id>/<x>_<y>_details0.png`, `<x>_<y>_details1.png`, `<x>_<y>_trace.png`.
- **Chargement d'un monde version 2 :** les canaux de `<x>_<y>_details.png` deviennent la palette `[petites_herbes, fleurs, cailloux]` dans `details0`, la conversion des ids de sol du §1 s'applique, et le monde est réécrit en version 3 à la prochaine sauvegarde. Un monde version 1 passe d'abord par la conversion de l'ADR-0013.

### 7. Ce qui ne change pas

Calques, opacité, dossiers, fusion, annulation par commandes, outils (pinceau, gomme, remplissage, adoucissement, génération), force = quantité visée, répartition naturelle ou uniforme, estompe au dézoom : tout reste comme dans l'ADR-0013. La génération ne pose pas de nouveaux sols dans ce palier (elle reste sur les types de l'ADR-0008, convertis au §1).

### 8. Premier travail : mesurer le shader d'affichage

- Prototype jetable : un bloc plein de chacun des 11 sols, puis le pire cas (4 sols mêlés + 8 détails dont 3 traces), au zoom 300 %, plein écran, sur la machine de l'auteur. Puis une estimation pour la GTX 1060 (ADR-0006).
- **Objectif :** 60 images/s en navigation au pire cas ; temps de compilation du shader sous le moteur Compatibility noté.
- **Si l'objectif n'est pas tenu :** d'abord ne calculer les normales des boues et neiges qu'au zoom rapproché (`detail` > 0) ; ensuite séparer le shader en variantes selon les motifs présents dans le bloc. On ne revient vers l'auteur que si l'aspect validé doit être dégradé.
- **Mémoire :** un calque qui couvre toute la carte avec des détails utilise désormais 2 images au lieu d'une (plus la trace là où il y a des chemins). Vérifier le budget de l'ADR-0013 (2 Go de RAM, 1,5 Go de mémoire vidéo pour 10 calques dont 3 avec détails) avec 2 images de détails partout et des traces sur 10 % de la carte.

## Mesures du palier (2026-12-04, tâche 11)

Commandes `--bench-details` et `--bench-layers` (build de débogage), sur la machine de l'auteur (RTX 3070, Compatibility), 1920 × 1080, synchronisation verticale coupée pour l'affichage.

| Scénario | Mesure | Objectif | Tenu |
|---|---|---|---|
| Un bloc plein de chacun des 11 sols, zoom 300 % | de 526 i/s (boue argileuse) à 659 i/s (terre battue) | 60 i/s | oui |
| Pire cas : 4 sols mêlés + 8 détails dont 3 qui suivent le trait, zoom 300 % | 160 i/s, pire image 8,6 ms | 60 i/s | oui |
| Mémoire : 10 calques pleins sur 16 × 16 blocs, 3 avec détails, traces sur 10 % des blocs | RAM + 1 311 Mo ; mémoire vidéo + 1 037 Mo | 2 Go et 1,5 Go | oui |
| Cacher l'un de ces 10 calques | 15 ms à l'écran, 1 175 ms pour toute la carte | 50 ms et 1 s | à l'écran oui ; toute la carte non (416 ms au palier 1b) |
| Cacher / montrer un calque sur 16 × 16 blocs | 36 / 41 ms à l'écran, 57 / 74 ms en tout | 50 ms et 1 s | oui |
| Fusionner vers le bas 2 calques sur 16 blocs | 810 à 885 ms | — | 658 ms au palier 1b |
| Peinture : trait de 512 sur 20 calques visibles | 20 à 24 ms par image (42 à 50 i/s) | 60 i/s | non (13,5 ms au palier 1b) |
| Pinceau de 512 au plus vite avec `pas` coché | 20 ms de pinceau par image, file qui s'allonge, 0,4 s pour finir | — | même coût qu'avec `cailloux` (pas de surcoût de la trace) |

Le temps de compilation du shader n'a pas été isolé : il est compris dans le démarrage, sans attente visible.

**Corrections faites pendant la mesure :**
- **Fusion.** La combinaison des détails écrivait dans l'état partagé à chaque texel (7,8 s pour 16 blocs). Elle travaille maintenant sur des tableaux locaux.
- **Plan de combinaison.** La présence des sortes de détails n'est plus estimée quand le bloc en a 8 ou moins : elle ne sert qu'à choisir lesquelles garder.
- **Combinaison sur GPU.** Les bandes vides sont sautées : détails 4 à 7 quand le bloc a 4 sortes ou moins, trace quand aucune sorte ne suit le trait.
- **Lecture des détails et de la trace.** Elle se fait par `texelFetch` sur la texture du résultat. Un second échantillonneur « au plus proche » sur la même texture imposait son filtre aux poids sous Compatibility : les transitions de sol apparaissaient en escalier.

**Écarts avec la décision :**
- **Trace.** `G` est lu au plus proche, comme `R` et `B`. La position en travers et le long du trait est reconstruite au pixel depuis le centre du texel. C'est exact pour un trait droit, sans mélange entre texels.
- **Plus proche segment.** Le segment retenu pour un texel est le plus proche en distance, pas celui de plus petite valeur absolue en travers. Au coude d'un trait, le côté extérieur prenait sinon le mauvais segment.
- **Sans trace peinte.** Un remplissage ou un ancien monde n'a pas de trace. Les pas et les sabots s'y dessinent en courtes pistes dispersées, les ornières en voies est-ouest tous les 64.

**Reste à faire :**
- Retrouver les 60 i/s en peignant sur 20 calques. Le pinceau, la vue et le shader de sol plus lourd y contribuent chacun.
- Recombiner toute la carte en moins d'une seconde après avoir caché un calque, avec les tranches de détails deux fois plus grosses.

## Options considérées

**Stockage des détails**
- **Palette par bloc (retenue) :** catalogue illimité, coût d'affichage constant, réutilise le système des sols (palettes, tables de correspondance, nettoyage).
- **Canaux fixes, une image par groupe de 4 (écartée) :** aucune limite par bloc, mais l'affichage lit toutes les images partout et le format grossit avec le catalogue.
- **2 détails au plus par texel, id + densité (écartée) :** un troisième détail superposé disparaît, et les bords se mélangent mal.

**Sens du trait**
- **Coordonnées du trait dans une image (retenue) :** ornières continues, pas et sabots réguliers, tout passe par les mêmes mécanismes que les autres détails (calques, gomme, annulation, combinaison GPU). Limite assumée : au croisement, le dernier trait l'emporte.
- **Traits gardés comme tracés vectoriels (écartée) :** croisements propres, mais un second système à côté des calques, plus coûteux à l'affichage et difficile à gommer en partie. À reconsidérer si les chemins deviennent des objets de gameplay ; les routes tracées du palier 2 en sont un autre usage.
- **Angle seul (écartée) :** les ornières ne seraient plus continues.

**Traces**
- **Une version par sol (écartée par l'auteur) :** il veut un seul détail que chaque sol reçoit à sa façon. Les cinq réglages `marques` par sol le permettent.

## Conséquences

- Ajouter un sol = une entrée de données (motif existant + `marques`) ; ajouter un détail qui reprend un motif existant = une entrée de données. Un nouveau motif demande du code dans le shader et un ADR.
- Le shader de sol et de détails grossit beaucoup : la mesure du §8 vient avant tout le reste.
- 8 sortes de détails par bloc et par calque : rarement atteint, mais le message doit être clair.
- Les mondes des paliers 1 et 1b sont convertis au chargement ; leurs sols changent d'aspect, c'est voulu.
- Le pinceau calcule désormais une distance à une ligne pour chaque texel couvert quand un détail `suit_le_trait` est coché : à mesurer avec le plus gros pinceau (objectif de fluidité de l'ADR-0013).
