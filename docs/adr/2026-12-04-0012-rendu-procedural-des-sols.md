# ADR-0012 (2026-12-04) — Rendu procédural des sols (« texturé peint » calculé)

*Fichier : `2026-12-04-0012-rendu-procedural-des-sols.md`*

- **Statut :** Accepté le 2026-12-04
- **Décidé le :** 2026-12-04
- **Spec liée :** [Le monde](../specs/world/README.md#terrain-et-terraforming-palier-1)

## Contexte

Sur maquette, l'auteur a validé l'aspect « texturé peint » obtenu par calcul, sans images : chaque sol a son grain et les transitions sont irrégulières. Le palier 1 doit montrer :
- aucune couture entre blocs ;
- aucune grille ni répétition sur le terrain peint ;
- la grille de repère seulement sur l'espace vierge, ou avec la touche G ([ADR-0010](2026-12-04-0010-fond-verrouille-et-grille.md)).

## Décision

**Grain des sols**
- Chaque type de sol décrit son grain dans `data/ground_types.json` ([ADR-0005](2026-12-03-0005-contenu-defini-par-donnees.md)). En plus de `base_color`, il porte un objet `texture` facultatif :
  - `motif` : le dessin propre au type, choisi dans une liste fermée connue du shader :
    - `prairie` : nuances et touffes ;
    - `cailloux` : points clairs et sombres ;
    - `fissures` : fines lignes sombres le long des courbes de niveau du bruit ;
    - `grain` : grain fin régulier, pour le sable ou la neige ;
    - `aplat` : aucun dessin.
  - Paramètres communs, entre 0 et 1 :
    - `nuance` : grandes variations de teinte ;
    - `grain` : bruit fin ;
    - `densite` : quantité de touffes, cailloux ou fissures ;
    - `contraste` : intensité du motif ;
    - `teinte` : léger décalage chaud ou froid.
- Un type sans `texture`, ou avec un `motif` inconnu, s'affiche en `aplat` et un avertissement apparaît au chargement des définitions.
- On ajoutera de nouveaux motifs au shader au fil des besoins. La liste et les paramètres sont documentés ici, car les fichiers de sols sont modifiables par les joueurs : toute évolution passe par un nouvel ADR.
- Le shader de sol reçoit le motif (sous forme d'entier) et les paramètres des 8 emplacements de la palette du bloc, en tableaux d'uniformes, à côté des couleurs.
- Tous les bruits sont échantillonnés en **coordonnées du monde**, jamais en coordonnées locales au bloc. Deux blocs voisins sont donc continus.
- Les bruits sont calculés dans le shader (bruit de valeur sur plusieurs octaves). Il n'y a **aucune texture image** de sol.

**Transitions irrégulières**
- Le poids interpolé de chaque type est d'abord modulé par un bruit propre au type, en coordonnées monde, puis accentué (puissance d'environ 3) et renormalisé.
- Le réglage exact se fait à l'œil, avec la maquette comme référence.

**Pas de couture entre blocs**
- La texture de poids envoyée à la carte graphique fait **258 × 258** : les 256 × 256 du bloc, plus une bordure d'un texel recopiée chez les voisins débloqués.
- Pour chaque texel de bordure, les poids du voisin sont remappés vers la palette du bloc. Pour un type absent de cette palette, on reprend la valeur du bord du bloc lui-même ([ADR-0011](2026-12-04-0011-peinture-des-sols-par-bloc.md)) : une couture d'un texel n'est possible que si un bloc est plein.
- Face à un bloc verrouillé, la bordure recopie le bord du bloc lui-même.
- Le shader échantillonne avec un décalage d'un demi-texel, ce qui rend l'interpolation continue d'un bloc à l'autre.
- Quand un bloc change, ses voisins renvoient aussi leur bordure.

**Grille de repère**
- La grille de l'espace de jeu est multipliée par la **part de l'espace vierge** dans le mélange final : elle disparaît là où l'on a peint.
- Un uniforme global `grid_everywhere`, activé par la touche G, l'affiche par-dessus tout le terrain, un peu plus marquée.

## Options considérées

- **Grain calculé dans le shader (retenue) :** pas d'assets à produire, réglable dans les données, aucune répétition, coût constant. C'est l'aspect validé sur maquette.
- **Textures peintes par type, répétées sans couture :** le rendu serait plus « fait main », mais il faut produire ces images et masquer la répétition. Reportée : on pourra ajouter plus tard un champ `image` facultatif par type.
- **Lisser les coutures en lisant les voisins dans le shader :** il faudrait 8 textures et 8 palettes de plus par bloc, ce qui est coûteux et complexe. La bordure de 1 texel suffit. Écartée.

## Conséquences

- Le palier 0 s'arrêtait à des aplats ; `ground_flat.gdshader` est remplacé par le shader de sol procédural.
- L'aspect final se règle à l'œil, par des captures d'écran comparées à la maquette.
- La performance est à mesurer avec les 256 blocs débloqués et entièrement peints, au dézoom maximum.

## Mise à jour du 2026-12-04 : herbe en touffes et détails (palier 1b, ADR-0013)

- **Base prairie.** Le motif `prairie` reprend la base de la maquette `docs/maquettes/herbe-details-v3.html` :
  - touffes en cellules de Voronoi aux bords adoucis ;
  - creux interrompus par un bruit ;
  - fines irrégularités.

  Les zones sèche et drue sont relatives à la couleur de base. Elles s'appliquent donc à tout type au motif prairie.
- **Résultat combiné des calques.** Le shader lit le résultat combiné (3 bandes de 258 × 258) au lieu des poids d'un seul bloc. Les poids sont interpolés. Les détails sont lus au texel près, sans interpolation, par un second échantillonneur de la même texture.
- **Détails.** Il y a trois motifs, dessinés dans cet ordre, avec une ombre commune : cailloux, petites herbes (brins), fleurs.
  - Le seuil de chaque motif dépend de la densité lue et de la répartition (îlots naturels ou uniforme).
  - `quantite` et `taille` (`data/detail_types.json`) multiplient la densité et la taille des motifs.
  - Les détails s'effacent quand on dézoome (`vis = 2,2 − 0,8 × unités par pixel`) : presque rien à 40 %.
- **Mesure.** Toute la carte débloquée (256 blocs), 3 calques (herbe, chemin, détails partout), zoom 100 % : 240 i/s, la limite de l'écran sur la machine de l'auteur (RTX 3070), comme au palier 1.
