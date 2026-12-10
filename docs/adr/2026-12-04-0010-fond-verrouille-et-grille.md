# ADR-0010 (2026-12-04) — Fond verrouillé animé et grille de l'espace de jeu

*Fichier : `2026-12-04-0010-fond-verrouille-et-grille.md`*

- **Statut :** Accepté le 2026-12-04
- **Décidé le :** 2026-12-04
- **Spec liée :** [Le monde](../specs/world/README.md)

## Contexte

Après le premier essai du palier 0, le joueur a demandé deux changements :
- les blocs verrouillés s'affichent comme une fine grille gris clair qui bouge légèrement. L'effet choisi sur maquette : la grille « respire » et des intersections scintillent ;
- un bloc débloqué n'est plus de l'herbe, mais un espace de jeu vierge couleur ardoise, avec sa propre grille, sur lequel on peindra ensuite.

La grille doit rester nette à tous les niveaux de zoom (12 % à 400 %) et ne rien coûter en performance (ADR-0006).

## Décision

- **Fond verrouillé :**
  - Un seul rectangle couvre tout le monde, sous les blocs (`z_index` −1). Il est dessiné par le shader `locked_grid.gdshader`, en coordonnées du monde.
  - Les lignes sont calculées à partir de la position en pixels (`fwidth`). Elles gardent ainsi 1 pixel d'épaisseur, anti-aliasées, quel que soit le zoom.
  - La respiration est une sinusoïde sur l'opacité des lignes.
  - Le scintillement vient d'un hachage par intersection : chacune a sa propre période (10 à 35 s) et reste allumée 6 % de son cycle.
  - Il n'y a aucun nœud ni aucune donnée par intersection.
- **Espace de jeu :**
  - Un nouveau type de sol `vierge` (« Espace vierge », `#34322e`) devient le sol par défaut, au départ comme au déblocage.
  - Le shader de sol ajoute par-dessus une grille fixe de la même finesse, ainsi qu'un liseré discret au bord de chaque bloc.
- **Pas de la grille :** 8 cases par côté de bloc, soit 128 unités par case (`WorldView.GRID_CELLS_PER_CHUNK`).

## Options considérées

- **Option retenue (shaders) :** le coût est constant, quel que soit le nombre de blocs ou de cases. Le rendu reste net à tous les zooms, et il n'y a rien à mettre à jour côté script.
- **Option écartée (lignes dessinées par script, `draw_line`) :** il faudrait des milliers de segments à redessiner à chaque image pour l'animation. Leur épaisseur varierait aussi avec le zoom.
- **Option écartée (texture de grille répétée) :** elle produit du moiré et des lignes floues aux zooms extrêmes. L'animation par intersection devient difficile.

## Conséquences

- L'espace vierge est un type de sol comme les autres. Au palier 1, peindre du sol se fera par-dessus. Gommer reviendra à repeindre en `vierge`.
- La grille de l'espace de jeu s'affiche aussi sur les sols peints. Il faudra sans doute pouvoir l'afficher ou la masquer quand le terrain sera peint (palier 1).
- Les sauvegardes déjà faites gardent leurs blocs en `herbe`, toujours valide : rien à migrer.
- Mesure : 236 i/s avec les 256 blocs débloqués et le dézoom maximum, en 1080p, sur RTX 3070.

*Mise à jour (2026-12-09, palier brume) : la partie « fond verrouillé » (grille qui respire, intersections qui scintillent) est remplacée par l'[ADR-0021](2026-12-09-0021-bordure-du-monde-brume-et-points.md) : points, brume et halo de la souris. L'espace de jeu vierge et sa grille ne changent pas.*

*Mise à jour (2026-12-10, palier eau et îles) : sur les blocs débloqués, l'ardoise et sa grille fine laissent la place à l'océan ; voir ADR-0022. Le fond verrouillé et la grille de repère (touche G) ne changent pas.*
