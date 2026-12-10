# ADR-0021 (2026-12-09) — Bordure du monde : brume, points du vide et ombres de nuages

*Fichier : `2026-12-09-0021-bordure-du-monde-brume-et-points.md`*

- **Statut :** Accepté le 2026-12-10 (proposé le 2026-12-09)
- **Décidé le :** 2026-12-09
- **Spec liée :** [La bordure du monde](../specs/bordure/README.md)

Le numéro 0020 est pris par le palier 2 (eau et chemins), développé en parallèle sur sa propre branche.

## Contexte

Le palier « Fondu de brume » remplace la grille animée du vide (ADR-0010) par des points, ajoute une brume en nappes au bord du terrain, des ombres de nuages, un anneau de pinceau lumineux, et fait disparaître aventuriers et décor dans la brume au bord. Contraintes :

- rendu **Compatibility** (OpenGL 3.3), aucun effet 3D (`FogVolume` n'existe qu'en 3D) ;
- tout doit rester fluide avec 256 blocs débloqués, au dézoom maximum (12 %), avec une forêt dense et des aventuriers (ADR-0006) ;
- les points restent nets de 12 % à 400 %, comme la grille de l'ADR-0010 ;
- la brume doit suivre le bord réel du terrain, qui change à chaque déblocage ;
- le monde fait au plus 16 × 16 blocs (`WorldData.MAX_CHUNKS`).

## Décision

### 1. Un masque des blocs, une texture de 16 × 16

- Une classe `BorderMask` (`src/view/border/border_mask.gd`) tient une `Image` R8 de `MAX_CHUNKS × MAX_CHUNKS` pixels : 255 pour un bloc débloqué, 0 sinon. Elle la reconstruit depuis `WorldData` et la met à jour sur `chunk_unlocked` / `chunk_locked`, puis rafraîchit une `ImageTexture` (`update`, sans réallocation).
- Les shaders de la bordure lisent ce masque en filtrage **nearest**, avec `texelFetch`.
- **Distance au bord dans le shader :** pour un fragment, le shader parcourt les 5 × 5 blocs autour de lui et calcule la distance exacte au rectangle de chaque bloc débloqué (et, à l'intérieur, au rectangle de chaque bloc verrouillé). Il en tire une **distance signée au bord du terrain**, en unités du monde, juste jusqu'à 2 blocs. Au-delà, la distance est « loin ». Cela fait 25 lectures d'une texture de 256 octets par fragment, sans aucune donnée par point ni par nappe.

### 2. Le fond du vide : un seul shader réécrit

`locked_grid.gdshader` devient `border_void.gdshader`, toujours sur le grand rectangle du monde sous les blocs (`z_index` −1, `WorldView.LockedBackground`). Il dessine, dans l'ordre :

- le **fond** : un bleu-noir près du bord qui va vers le noir avec la distance ;
- les **points** partout dans le vide, de même intensité à toute distance, aux croisements des cases de 128 unités (`GRID_CELLS_PER_CHUNK` inchangé). Leur rayon est fixé en pixels à l'écran avec `fwidth`, comme les lignes de l'ADR-0010, donc nets à tous les zooms. Plus de lignes, plus de liseré de bloc, plus de respiration ;
- les **points qui s'allument** : un hachage par point décide s'il est « vivant », avec une probabilité qui décroît avec la distance au bord (nulle au-delà de 2 blocs). Chaque point vivant a sa période (11 à 23 s) et sa phase. Il s'allume pendant environ un tiers de son cycle, jusqu'à la moitié de l'éclat d'un point du halo ;
- la **nappe de brume du fond** : un bruit fractal (bruit de valeur, 4 octaves) en coordonnées du monde, qui dérive avec `TIME`, et dont l'opacité suit un profil de distance (forte au bord, nulle vers 1,5 bloc) ;
- le **halo de la souris** : uniformes `pointer_world` (position) et `pointer_on`. Le rayon est en pixels à l'écran (`halo_radius_px`), converti avec `fwidth`. Les points y sont éclaircis suivant une courbe douce.

Ce fond n'est visible que hors du terrain, puisque les blocs débloqués sont dessinés par-dessus.

### 3. La nappe de devant : un nœud au-dessus des personnages

- Un nouveau nœud `EdgeFog` (`src/view/border/edge_fog.gd`, shader `border_fog.gdshader`) dessine lui aussi le rectangle du monde, en `z_index` **10** : au-dessus du décor (1), des aventuriers (8) et des personnages (9), sous les noms des aventuriers (8 + 3 = 11) et sous les curseurs.
- Son opacité suit un autre bruit qui dérive dans une autre direction, sur une bande de 250 unités à l'intérieur du terrain jusqu'à environ 1 bloc à l'extérieur. Elle assombrit aussi légèrement le terrain en approchant du bord (fondu au noir).
- C'est ce qui rend le bord **irrégulier**, et ce qui fond dans la brume les aventuriers, les mannequins et le décor qui déborde. Aucun de ces systèmes n'est modifié.
- Le shader sort tôt (alpha 0) loin du bord : à 256 blocs débloqués, presque tous les fragments s'arrêtent après la lecture du masque.

### 4. Les ombres de nuages

- Un nœud `CloudShadows` (`src/view/border/cloud_shadows.gd`, shader `cloud_shadows.gdshader`), rectangle du monde en `z_index` 10, ajouté avant `EdgeFog` pour passer sous la brume.
- Un bruit très basse fréquence (taches d'environ 2 blocs) qui glisse lentement avec `TIME` (un bloc en environ 60 s), converti en ombre douce d'au plus 18 % d'assombrissement. Il ne touche que l'intérieur du terrain, grâce au masque.
- Il assombrit le sol, le décor et les personnages, qui sont dessous. Les noms (11) et l'interface restent clairs.

### 5. Le contour de déblocage et l'anneau du pinceau

- Le contour de déblocage quitte `WorldView._draw` pour un nœud `UnlockHover` en `z_index` 12. Il dessine un `StyleBoxFlat` : coins de 90 unités, bordure de 1,5 px et lueur de quelques pixels, toutes deux divisées par le zoom pour rester constantes à l'écran. Au-dessus, une pastille de verre (`SimTheme.GLASS`, texte `SimTheme.FROST`, police `SimTheme.font()`) avec l'icône de cadenas ouvert de Keyline et « Débloquer ce bloc ». Elle est dessinée à l'échelle 1/zoom, donc de taille constante.
- `BrushCursor` passe en `z_index` 12 et dessine deux arcs : une lueur large et transparente, puis l'anneau de 1 px en `#f0f4f8`. Les deux épaisseurs sont en pixels à l'écran. Le doré de `BRUSH_COLOR` disparaît.

### 6. Qui fournit la souris

`EditorUI._process` appelle déjà `WorldView.set_hover_chunk` et `set_brush_cursor` à chaque image. Il appelle en plus `WorldView.set_pointer(world_pos, on)`. `on` est faux dans la vue Races et quand la souris est sur l'interface. `WorldView` transmet la position aux uniformes de `border_void`.

### 7. Démo et mesure

- `--demo-brume` (debug) : 4 × 3 blocs débloqués, une forêt qui touche le bord, quelques aventuriers, la caméra sur un coin du terrain. Elle sert aux captures de vérification.
- `--bench-brume` (debug) : images par seconde au dézoom maximum avec 16 blocs puis 256 blocs débloqués, avec la forêt de `--bench-decor`, sans vsync. Le palier n'est accepté que si la perte reste sous 10 % par rapport à la même mesure sans la bordure (uniformes `enabled` à faux).

## Options considérées

- **Retenue : shaders sur le rectangle du monde, avec un masque de blocs.** Le coût est constant, quel que soit le nombre de blocs. La bordure suit le bord réel, sans aucune donnée par point, par nappe ou par nuage, et rien n'est enregistré.
- **Écartée : des sprites de brume (particules ou `Sprite2D` qui dérivent).** Il faudrait les placer le long d'un bord qui change, gérer leur nombre et leur tri. Le bord resterait carré sous les sprites.
- **Écartée : un champ de distance précalculé en haute résolution.** Une texture fine donnerait un bord plus doux, mais il faut la recalculer au déblocage, pour un gain invisible sous le bruit de la brume. Le parcours 5 × 5 donne une distance exacte.
- **Écartée : un effet plein écran (`ColorRect` dans un `CanvasLayer`).** Il faudrait projeter la caméra à la main dans le shader, et il passerait devant les noms et les bulles des aventuriers.
- **Écartée : modifier le shader de sol pour effilocher le bord.** Le décor et les personnages, dessinés au-dessus du sol, resteraient coupés net. La nappe de devant règle les trois d'un coup.

## Conséquences

- L'ADR-0010 reste valable pour l'espace de jeu vierge (ardoise et sa grille). Sa partie « fond verrouillé » est remplacée par celui-ci : une note de mise à jour y renvoie.
- Le bord des blocs débloqués voisins d'un bloc vierge ou verrouillé garde son fondu vers l'ardoise (palier 1c). La nappe de devant passe par-dessus.
- La brume passe devant le décor et les personnages au bord. Si un joueur trouve gênant de ne pas voir un aventurier au bord, une silhouette à travers le décor (point connu du palier Aventuriers) servirait aussi ici.
- À surveiller : le coût de `EdgeFog` et de `CloudShadows`, deux rectangles plein écran au-dessus de tout. La mesure du §7 le dit. En cas de besoin, la brume peut passer à 3 octaves, ou les nuages être dessinés à demi-résolution.
- Rien n'est sauvegardé : aucune migration.

*Mise à jour (2026-12-10, tâches 2 à 8) : écarts décidés pendant l'implémentation.*

- **Bord irrégulier (§3).** Une bande de brume seule laissait voir le carré des blocs. La nappe de devant fait maintenant aussi fondre le terrain dans la couleur du vide (`fade_color`, pas le noir, sinon un cadre sombre apparaît autour du terrain) le long d'une ligne **repoussée vers l'intérieur** par deux bruits (jusqu'à environ 480 unités). Le carré des blocs reste ainsi toujours sous le fondu, et la limite visible ondule à l'intérieur. Juste à l'extérieur, la même couleur rejoint le vide le long d'une ligne bruitée elle aussi.
- **Points qui s'allument (§2).** Probabilité `0,25 × exp(−d / 900)` au lieu de 0,35, et éclat au plus 35 % de celui du halo au lieu de 50 % : le premier rendu attirait trop l'œil.
- **Octaves.** La brume du fond et la nappe de devant passent à 3 octaves (au lieu de 4) pour tenir le seuil de la mesure.
- **Classe commune.** `EdgeFog` et `CloudShadows` héritent de `BorderLayer` (le rectangle du monde, son matériau et le masque).
- **Contour de déblocage.** Tout bloc verrouillé du monde peut être débloqué (carte libre, ADR-0003) : le contour ne manque que hors du monde.
- **Mesure (`--bench-brume`, RTX 3070, 1080p, dézoom maximum, forêt dense sur 16 blocs ; une autre session faisait tourner Godot en même temps, d'où l'écart entre deux passages)** :

| Blocs débloqués | Avec la bordure | Sans | Perte |
|---|---|---|---|
| 16 | 422 à 566 i/s | 458 à 523 i/s | −8 % à 8 % |
| 256 | 334 à 351 i/s | 344 à 385 i/s | 3 % à 9 % |

Avant le passage à 3 octaves, la perte était de 10,4 % sur 16 blocs.
