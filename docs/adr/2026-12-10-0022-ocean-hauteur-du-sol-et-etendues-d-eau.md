# ADR-0022 (2026-12-10) — Océan, hauteur du sol et étendues d'eau

*Fichier : `2026-12-10-0022-ocean-hauteur-du-sol-et-etendues-d-eau.md`*

- **Statut :** Accepté le 2026-12-12 (proposé le 2026-12-10)
- **Décidé le :** 2026-12-10
- **Spec liée :** [le monde, eau et îles](../specs/world/README.md#eau-et-îles), [les aventuriers](../specs/aventuriers/README.md#le-point-darrivée)

## Contexte

Le palier « eau et îles » change le fond du monde : l'ardoise (ADR-0010, ADR-0013) laisse la place à un **océan profond**, d'où le joueur fait **monter la terre** en restant appuyé avec le pinceau de sol (océan, haut-fond, sable sous l'eau, plage mouillée, plage, sol). Un seul outil **Eau** creuse ; le jeu devine le type d'une eau (reliée au bord : mer ; fermée : lac) et un clic choisit une **étendue entière** pour lui donner un type (mer, lac, marais) et une couleur (cinq teintes). Chaque type a son animation (maquette `docs/maquettes/eau-iles/`, `ile.js`).

Aujourd'hui l'eau est une **couverture** 0–255 par calque (`WaterChunk`, ADR-0020 §2) dont le shader déduit une profondeur par anneaux. Ce modèle ne sait pas dire « la terre monte peu à peu », ni séparer une étendue d'une autre. La maquette a validé un autre modèle : une **hauteur du sol** continue, le niveau de la mer fixe, et tout le reste (plage, profondeur, étendues) qui s'en déduit.

Contraintes : données et affichage séparés (ADR-0002), sauvegarde lisible (ADR-0004), contenu défini par données (ADR-0005), annulation par commandes (ADR-0007), rendu Compatibility (ADR-0006), et la fluidité : peindre et creuser restent fluides, l'eau animée ne coûte presque rien au processeur.

## Décision

### 1. La hauteur du sol, une donnée du monde

- **`HeightChunk`** (`src/core/ground/height_chunk.gd`) : par bloc débloqué, une image **L8 256²** (un texel = 4 unités, la grille des sols, ADR-0011). Elle appartient au **monde** (`WorldData.get_height / set_height`), **pas aux calques** (choix de la spec).
- Échelle fixe (`HeightMath`, statique) : `0` océan le plus profond, **`SEA = 128`** niveau de la mer, et des seuils nommés pour les étapes : haut-fond `≥ 100`, sable sous l'eau `≥ 116`, plage mouillée `≥ 128`, plage `≥ 134`, **sol plein `≥ 148`**. La terre ne monte jamais au-dessus de `LAND = 160` (pas de relief sculptable).
- Un bloc débloqué en **Océan** est rempli à `OCEAN = 24`. Un bloc **généré** reçoit `LAND`, avec une descente en plage vers les voisins océan ou verrouillés (§6).
- Lecture : `HeightMath.at(world, p)` en interpolation bilinéaire ; `is_water(world, p)` vaut `hauteur < SEA`.

### 2. Monter et creuser (`HeightBrush`)

- Pinceau doux, même logique de segments que le pinceau de sol (ADR-0011). À chaque pas, `Δ = vitesse × dt × profil(distance)`, profil en *smoothstep* (plus vite au centre).
- **Pendant un coup**, les blocs touchés ont un **tampon `PackedFloat32Array`** pour accumuler les petits Δ sans perte d'arrondi ; l'image L8 en est réécrite à chaque pas pour l'affichage. Au lâcher, les tampons sont jetés.
- **Pinceau de sol** : il peint le sol comme aujourd'hui sur le calque actif **et** fait monter la hauteur vers `LAND`. Là où la hauteur est déjà `≥ 148`, il ne la touche pas. Réglage **vitesse de montée** (lente, moyenne, rapide) dans `BrushSettings`.
- **Outil Eau, mode Creuser** : fait descendre vers `OCEAN`, avec sa propre vitesse. Il remplace l'outil Lac et `WaterBrush`.
- Le décor dont le pied passe sous `SEA` pendant un coup est **masqué en aperçu** puis retiré au lâcher, comme le dégagement des tracés (ADR-0020 §3).

### 3. Ce que l'on voit de la terre

- `ChunkCompositor` reçoit la hauteur. Le **fond** du composite n'est plus l'ardoise mais le **sable** (`sable_fin`), et chaque sol peint est multiplié par `smoothstep(134, 148, h)` : sous la plage, on voit le sable nu ; au-dessus, le sol peint. Gommer un sol fait aussi réapparaître le sable.
- La **plage mouillée** (`128–134`) assombrit le sable dans le shader de l'eau (§5), avec un bruit fixe pour des bords irréguliers.
- La grille de l'ardoise disparaît ; la grille de repère de la touche G reste (ADR-0010) et passe au-dessus de l'eau.

### 4. Les étendues d'eau

- **`WaterBodies`** (`src/core/water/water_bodies.gd`) étiquette les étendues sur une **grille de 16 unités** (64² cases par bloc, la grille de navigation) par remplissage en largeur sur tous les blocs débloqués : une case est mouillée si la hauteur de son centre est `< SEA`. Les rivières n'en font pas partie (elles gardent leur type).
- **Type deviné** : une étendue qui touche une case au bord de la zone débloquée est la **mer**, sinon un **lac**.
- **Choix du joueur** : `WorldData.water_choices`, une liste `{ancre: Vector2, type, couleur}`. L'ancre est un point de l'étendue (le point cliqué). Après chaque recalcul :
  - une étendue prend le choix dont l'ancre est dedans ; si plusieurs (deux eaux qui se rejoignent), celui de l'étendue **la plus grande avant la fusion**, les autres choix sont retirés ;
  - une étendue coupée en deux : la partie sans ancre en reçoit une copie, posée sur sa case la plus profonde ;
  - un choix dont l'ancre est passée sur la terre est déplacé sur la case mouillée la plus proche de la même étendue, sinon retiré.
- Le recalcul est **incrémental par bloc touché** pendant un coup (pour l'aperçu de la mer et du lac) et complet au lâcher. Coût visé : moins de 2 ms pour 16 blocs.
- `selectAt(p)` rend l'identifiant de l'étendue et un **masque** (cases) pour l'éclairage des rives.

### 5. Le catalogue et le rendu de l'eau

- **`data/water_types.json`** : `mer`, `lac`, `marais`, `riviere`, chacun avec ses forces d'animation (`houle`, `rides`, `courant`, `roseaux`) et sa couleur par défaut. **`data/water_colours.json`** : `eau_de_mer`, `eau_claire`, `eau_calme`, `eau_sale`, `eau_marecageuse`, chacune `profond` / `peu_profond` (les valeurs de `ile.js`). Lus par `WaterCatalog` (ADR-0005).
- **`WaterView`** (refait) : un `Sprite2D` par bloc débloqué, texture **RG8 256² + bordure de 12 texels** prise aux voisins :
  - R : la hauteur ;
  - G : l'indice de l'étendue dans une **table de 256 entrées** (texture 256×1 RGBA8 : type, couleur, sélection), refaite au recalcul des étendues. Les rivières y ont leur propre entrée (type rivière, couleur du tracé) ;
  - une seconde texture RG8 porte, pour les rivières, la **direction du courant** (tangente du tracé la plus proche, pondérée comme dans la maquette), écrite par la rastérisation des rivières (ADR-0020 §4) qui écrit aussi leur creux dans R.
- **Shader `water`** (refait, `canvas_item`) : profondeur `= (SEA − h) / SEA`, couleur entre `peu_profond` et `profond`, fond de sable visible par transparence sous `0,1` de profondeur ; puis, selon le type lu dans la table :
  - **mer** : houle en bandes ; **crêtes parallèles à la côte**, `pow(0,5 + 0,5 sin(profondeur × k − t), 10)` près du rivage ; écume brisée sur la plage mouillée ; éclats au large (bruit seuillé qui clignote) ;
  - **lac** : bande sombre des rives reflétées près du bord ; risées (bruit qui dérive lentement) ; rides courtes qui accrochent la lumière ; **ronds dans l'eau** calculés dans le shader (cellules hachées, un anneau qui s'élargit et s'efface, une chance par cellule et par période) ;
  - **marais** : algues qui dérivent (bruit lent teinté) ;
  - **rivière** : traînées étirées le long du courant et défilant vers l'aval ; chenal plus sombre ; eau vive près des berges ; petits flocons d'écume et feuilles calculés dans le shader le long du courant.
  - La sélection éclaire la rive de l'étendue choisie (table, canal B).
- **Objets fixes du marais** (nénuphars, fleurs, touffes de roseaux) : un nœud `MarshDressing` par bloc qui dessine en `_draw()` une fois, refait quand la hauteur ou le type change, placé au hasard **fixé par l'endroit** (hachage des cases, comme les détails).
- **Ordre de dessin** : sols (composite) → usure → **eau** → chemins → ponts → décor → aventuriers. L'eau passe donc sous les chemins, comme aujourd'hui.
- L'eau **ne s'arrête pas** quand on met le jeu en pause (le shader suit `TIME`, pas l'horloge), comme la brume (ADR-0021) : le monde reste vivant pendant l'édition.

### 6. Les blocs générés

`TerrainGenerator` (ADR-0008) écrit aussi la hauteur : `LAND` partout, puis, sur une bande de 160 unités le long de chaque côté dont le voisin est un océan jamais retouché ou verrouillé, une descente vers `OCEAN` bruitée (le même bruit fixe que les raccords) pour une côte irrégulière. Le voisin d'un bloc généré qui se fait générer plus tard reprend la terre : la bande est recalculée des deux côtés.

### 7. Navigation, décor et point d'arrivée

- `TraceSpace.water_at` et `blocks_decor` lisent **la hauteur** au lieu de la couverture des lacs (`h < SEA`), plus les rivières comme avant. `lake_at` disparaît.
- `NavGrid` : une case est pleine si la hauteur à son centre est `< SEA` (avec la marge `AGENT_RADIUS`), mer, lac et marais compris. Un coup de hauteur recalcule les cases de sa boîte au lâcher.
- **Point d'arrivée** : après chaque coup, s'il est sur l'eau, `SimState.arrival = NavGrid.nearest_free(arrival)` limité à la terre. Un monde neuf (Vierge) reçoit une **île** au centre (un disque bruité de 220 unités à `LAND`, sol herbe sur le calque « Calque 1 ») où est placé le point d'arrivée.

### 8. Annulation (ADR-0007)

- **`HeightEditCommand`** : octets avant et après des `HeightChunk` touchés, plus l'état de `water_choices` avant et après (les ancres peuvent bouger au recalcul). Un coup de pinceau de sol fait **une `CompositeCommand`** : la peinture du sol (existante) + la hauteur + le décor retiré.
- **`WaterChoiceCommand`** : un choix de type ou de couleur (avant, après).

### 9. Sauvegarde (ADR-0004) : `format_version` 8

- `height/<x>_<y>.png` (L8) pour chaque bloc débloqué ;
- `world.json` : `"water_choices": [{"ancre": [x, y], "type": "lac", "couleur": "eau_calme"}]` ; chaque tracé de rivière gagne `"couleur"` (défaut `eau_claire`) ;
- **Formats 1 à 7** : la hauteur est calculée au chargement : `LAND` là où la somme des poids peints de tous les calques dépasse la moitié, sinon `OCEAN` ; puis chaque `WaterChunk` de lac est retranché (`h ← min(h, SEA − 1 − couverture × 80)`) et des choix `lac / eau_calme` sont posés sur ces étendues. Les fichiers `_water.png` ne sont plus écrits ; `WaterChunk` et `WaterBrush` sont retirés une fois la migration en place.

### 10. Debug et mesures

- `--demo-iles` : un monde de 4 × 4 blocs avec une grande île, un lac, un marais, une rivière qui va à la mer ; `--tool=<n>` ouvre sur l'outil Eau.
- `--bench-iles` : temps d'une image avec 16 blocs d'eau animée au dézoom maximum, temps d'un pas de pinceau de hauteur (taille maximale) et d'un recalcul des étendues. Les mesures sont ajoutées ici à la tâche concernée.

## Options considérées

- **Une hauteur du sol, niveau de la mer fixe (retenu)** : c'est la maquette ; « la terre monte tant qu'on appuie » devient une simple addition, les plages et la profondeur s'en déduisent, et les étendues se trouvent par remplissage.
- **Garder la couverture d'eau par calque et ajouter un calque « océan » (écarté)** : pas d'étape progressive naturelle (haut-fond, sable, plage), et une eau par calque rend les étendues ambiguës (quelle eau sur quel calque ?).
- **Hauteur par calque (écarté)** : cacher un calque ferait apparaître ou disparaître des îles, et la navigation devrait combiner les calques. La spec met la terre dans le monde.
- **Hauteur en 16 bits (écarté pour l'instant)** : plus précise, mais le PNG 16 bits se lit mal en Godot ; le tampon flottant pendant le coup suffit à éviter les marches, et 128 niveaux sous la mer suffisent à la couleur.
- **Type d'eau peint au pinceau (maquette B, écartée par l'utilisateur)** : remplacé par le choix d'une étendue entière (maquette A).
- **Objets animés en nœuds (ronds, feuilles, écume) (écarté)** : des centaines de nœuds pour un effet ; dans le shader, ils ne coûtent rien au processeur.

## Conséquences

- L'ardoise disparaît du rendu des blocs débloqués ; ADR-0010 (grille de l'espace de jeu) et ADR-0020 §2 et §4 (lacs en couverture) sont mis à jour par des notes renvoyant ici.
- Un monde gagne 64 Kio par bloc (hauteur) ; la sauvegarde grossit d'autant.
- Peindre un sol touche maintenant deux données (calque et hauteur) : la commande composite le cache à l'annulation, mais les tests de peinture existants doivent vérifier que la hauteur ne change pas sur la terre ferme.
- Le shader de l'eau devient le plus lourd du jeu (plusieurs bruits par pixel) : à surveiller au dézoom maximum, où l'eau couvre tout l'écran. Si le banc le trouve trop cher, on coupera les effets fins (rides, ronds, flocons) en dessous d'un zoom donné.
- Les étendues se recalculent à chaque coup : si un monde de 16 blocs dépasse le budget, on passera à un recalcul limité aux étendues touchées.

## Mises à jour

*Mise à jour (2026-12-12, réalisation du palier).* Ce qui a été fait autrement que prévu ci-dessus :

- **Sable et masque des sols (§3)** : faits dans le **shader du sol**, pas dans le composite. `HeightTextures` (`src/view/water/height_textures.gd`) tient une texture L8 de 280² par bloc (256 + 12 texels de bordure prise aux voisins), partagée par le sol et l'eau ; `ground.gdshader` multiplie les poids peints par la fermeté (134 → 148, bruitée) et donne le reste au sable. Le composite et `LayerMath` ne changent pas.
- **Rendu de l'eau (§5)** : au lieu d'une texture RG8 et d'une table 256×1, trois entrées séparées : la hauteur partagée, les étiquettes des étendues (64², élargies d'une case pour couvrir les rives) avec une table par bloc (type, couleur, choisie ; 63 eaux au plus), et une texture des rivières (`RiverRaster` : distance à la rive, place le long et en travers du cours, couleur). Un coup de pinceau ne refait que la texture touchée.
- **Étendues (§4)** : étiquettes par bloc, reliées entre blocs par *union-find*. Un bloc changé est seul recalculé. Après un coup, une eau garde le choix de l'ancienne eau qu'elle recouvre le plus. La sélection éclaire la rive par un liseré pâle qui respire.
- **Rives des marais** : boue sombre au lieu du sable.
- **Blocs générés (§6)** : la plage regarde les huit voisins (`Coast`), pour que les coins soient justes.
- **Modèles de monde** : `WorldSession.Template` a un troisième modèle, **`TERRE`** (terre ferme sans calque), pour les tests et les démos de debug ; il n'est pas proposé au joueur.
- **Carte par défaut** : la carte validée n'est pas peinte par du code au lancement mais **cuite** par `tools/example_map.js` (Node.js, même algorithme que `docs/maquettes/eau-iles/carte.js`, 12 % de mer en plus autour) dans `data/example_map/` : hauteur, sols et détails en PNG, tracés, décors et point d'arrivée en JSON. `ExampleTemplate` les lit en environ 0,6 s. Pour changer la carte : modifier l'outil, `node tools/example_map.js`, puis réimporter.
- **Icône** : l'outil Eau a des vagues ; la goutte de la maquette est déjà celle de « Adoucir ».

**Mesures (§10, `--bench-iles`, 2026-12-12, sans synchronisation verticale)** :

| Mesure | Résultat |
|---|---|
| 16 blocs de mer au dézoom maximum, avec l'eau | 298 i/s (pire image 7,6 ms) |
| même vue, eau masquée | 258 i/s (pire 8,1 ms) : l'écart est dans le bruit de mesure |
| eau plein écran à 45 % | 254 i/s (pire 10,2 ms) |
| un pas du pinceau de hauteur, taille 512 | 7,0 ms en moyenne, 11,0 ms au pire |
| fin d'un grand coup (étendues, décor, annulation) | 112 ms |
| recalcul complet des étendues de 16 blocs | 4 ms (visé : 2 ms ; un coup ne recalcule que les blocs touchés) |

Les effets fins s'effacent au dézoom (entre 3 et 7 unités par pixel) ; rien d'autre n'a dû être coupé.
