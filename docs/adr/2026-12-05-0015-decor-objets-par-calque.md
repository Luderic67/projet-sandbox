# ADR-0015 (2026-12-05) — Décor : objets posés par calque, dessinés en atlas

- **Statut :** Accepté le 2026-12-05
- **Décidé le :** 2026-12-05
- **Spec liée :** [Le monde — Décor (palier 3)](../specs/world/README.md#décor-palier-3)

## Contexte

Le palier 3 ajoute le **décor** : arbres, plantes basses, roches, souches. Contrairement aux détails ([ADR-0013](2026-12-04-0013-calques-et-details.md), [ADR-0014](2026-12-04-0014-sols-enrichis-et-catalogue-de-details.md)), chaque élément existe à part : il a une position, une forme, une taille, une orientation et une couleur, et le joueur le sélectionne, le déplace et le recolore.

La spec impose aussi :
- 20 types d'au moins trois formes, dans le style de la maquette v2 et du catalogue validé (`docs/maquettes/decors-catalogue.html`) ;
- le décor rangé sur les calques, mais toujours au-dessus de tous les sols ;
- un élément plus bas à l'écran qui passe devant ;
- une ombre toujours en bas à droite ;
- une teinte qui ne touche que la masse principale ;
- une forêt dense sur tous les blocs débloqués sans perte de fluidité.

L'ADR-0013 prévoyait déjà que le décor serait « une autre sorte de calque (des objets, pas des images) ». Ici, ces objets sont portés par les calques existants.

## Décision

### 1. Données

- **Catalogue :** `data/decor_types.json` ([ADR-0005](2026-12-03-0005-contenu-defini-par-donnees.md)). Chaque type a :
  - `id`, `name`, `famille` (`arbres`, `vegetation`, `roches`, `bois`) ;
  - `dessin` : le nom d'une fonction de dessin connue du jeu ;
  - `couleur` : la couleur naturelle de la masse, en `#rrggbb` ;
  - `etendue` : la taille en unités du monde de la case de dessin, à la taille 1 ;
  - `rayon` : le rayon de la masse en unités, pour la sélection au clic ;
  - `ombre` : `[rx, ry]`, les rayons de l'ombre en unités ;
  - `formes` : le nombre de formes, au moins 3.

  Un nouveau type qui reprend un `dessin` existant s'ajoute par les données. Un nouveau dessin demande du code.
- **Élément (`DecorItem`) :**
  - `id` : un entier unique dans le monde, donné par un compteur de `WorldData` qui n'est jamais réutilisé ;
  - `type`, `pos` (le pied, en unités du monde), `forme` ;
  - `taille` : un facteur entre 0,25 et 4 ;
  - `angle` : en radians ;
  - `couleur`, et `naturelle` : vrai quand l'élément suit la couleur naturelle de son type ;
  - `ecart` : un écart de teinte, de saturation et de valeur, tiré à la pose et jamais modifié ensuite ;
  - `opacite` : 1 sauf après une fusion.

  La couleur affichée vaut : la couleur naturelle du type si `naturelle`, sinon `couleur`, puis décalée par `ecart` en TSV.
- **Rangement :** chaque `LayerData` porte un `DecorSet`. Il indexe les éléments par id et par bloc du pied, ce qui permet les recherches par rectangle, par cercle et par point. Les modifications passent par `LayerData`, qui émet `decor_changed(id)`. `WorldData` le relaie en `layer_decor_changed(layer_id, id)`.
- **Annulation ([ADR-0007](2026-12-03-0007-historique-annulation-par-commandes.md)) :** une seule commande, `DecorEditCommand`. Elle garde des copies des éléments touchés, avant et après. Un élément absent d'un côté a été ajouté ou supprimé ; présent des deux côtés, il a été modifié. Un clic de pose, un trait de pinceau ou de gomme, un déplacement, une rotation, un changement de taille, une recoloration ou une suppression font chacun une commande.
- **Calques :**
  - dupliquer un calque copie ses éléments sous de nouveaux ids ;
  - supprimer un calque garde ses éléments dans l'objet calque, que la commande de pile conserve ;
  - fusionner ajoute au calque du dessous les éléments du dessus. Pour que le rendu ne change pas quand le calque fusionné passe à l'opacité 1, l'`opacite` de chaque élément est multipliée par celle de son calque d'origine. Cette étape est une `DecorEditCommand` dans la commande composée de la fusion.

### 2. Outils (cœur, sans affichage)

- **Réglages (`DecorSettings`) :**
  - des choix (type, proportion, couleur, naturelle) ;
  - `taille` (0,5 à 2) ;
  - `variation` (0 à 1, 0,25 par défaut) ;
  - pour le pinceau : `diametre`, `densite` (0,05 à 1) et `espacement` (en unités).
- **Tirage (`DecorPicker`, graine fixable pour les tests) :**
  - le type est tiré selon les proportions, puis la forme au hasard ;
  - l'angle est tiré sur un tour complet ;
  - la taille vaut `taille` × (1 ± 12 %) ;
  - l'écart vaut ± `variation` × (0,04 en teinte, 0,25 en saturation, 0,20 en valeur).

  La pose au clic montre l'élément tiré en fantôme, le pose, puis en tire un autre.
- **Pinceau (`DecorBrush`) :** un tampon tous les quarts de diamètre le long du trait.
  - Chaque tampon vise `densite` × (aire du tampon ÷ (0,9 × `espacement`²)) éléments dans son cercle.
    - *Mise à jour (2026-12-05, tâche 4) :* la cible devient `densite` × 0,7 × aire ÷ `espacement`². 0,7 est le maximum qu'on atteint en posant des points au hasard à `espacement` les uns des autres. Avec l'ancienne formule, la densité 1 saturait et donnait presque le même résultat que 0,3.
  - Il tire des points au hasard et garde ceux dont le pied est sur un bloc débloqué, à au moins `espacement` de tout élément du calque actif, posé avant ou pendant le trait, tant que la cible du tampon n'est pas atteinte.

  On obtient une répartition sans grille ni alignement.
- **Gomme :** la gomme existante gagne `erase_decor` et la liste des types à retirer. Pendant le trait, `DecorEraser` retire les éléments dont le pied est sous le pinceau. Le même trait peut aussi gommer sol et détails ; les commandes sont alors réunies en une seule étape.
- **Sélection (dans la session) :**
  - la liste des ids sélectionnés, toujours sur le calque actif ;
  - un clic prend l'élément de devant : le pied le plus bas parmi ceux dont le cercle `rayon` × `taille` contient le point ;
  - un rectangle prend les éléments dont le pied est dedans ;
  - Maj ajoute ou retire ;
  - la sélection est vidée quand on change de calque actif, quand le calque est caché ou verrouillé, à l'annulation, au rétablissement et au changement de monde.

  Le déplacement est montré en direct puis enregistré au relâchement. Il est refusé en bloc si un pied tombe sur un bloc verrouillé. La rotation et la taille agissent sur chaque élément autour de son propre pied.
- **Règles de pose :** un élément ne se pose que si son pied est sur un bloc débloqué, sur un calque visible et non verrouillé. Sans calque, « Calque 1 » est créé, comme pour la peinture.

### 3. Génération ([ADR-0008](2026-12-03-0008-generation-par-bloc.md))

- `data/generation.json` gagne une section `decor`. Par sol, elle donne :
  - `densite` ;
  - `groupes` : vrai pour suivre un bruit de forêt, faux pour une répartition éparse ;
  - `types` : chaque type avec son poids.

  La même section règle aussi le bruit de forêt (`foret_echelle`, `foret_seuil`).
- `DecorGenerator` parcourt une grille de cases de 40 unités, avec un point décalé au hasard dans chaque case. Pour chaque point, il prend le sol dominant du bloc tel que la génération vient de l'écrire, puis la probabilité `densite` × bruit de forêt. Toutes les décisions viennent d'un hachage (graine, case) : la même graine et le même sol redonnent le même décor.
- `generate_at` retire les éléments du calque actif dont le pied est dans le bloc, puis ajoute ceux du générateur, dans la même commande composée.

### 4. Affichage

- **Atlas :** au démarrage, `DecorAtlas` dessine toutes les formes de tous les types dans trois atlas de même disposition (cases de 192 px, 8 colonnes) :
  - `dessous` : le contour sombre et ce qui passe sous la masse ;
  - `masse` : la masse principale en niveaux de gris. La valeur stockée vaut la luminance du pixel divisée par celle de la couleur naturelle, et le tout divisé par 2 ;
  - `dessus` : les reflets, les baies, les cernes, la mousse.

  Le dessin passe par un `SubViewport` rendu une fois, puis par une relecture en `Image` avec mipmaps. Les fonctions de dessin (`DecorPainter`) portent les esquisses du catalogue. Chaque primitive y est marquée pour l'un des trois atlas.
- **Composition (`decor.gdshader`) :** le fragment reprend `dessous`, pose `masse` × 2 × la teinte, puis pose `dessus`. La teinte et l'opacité arrivent par la couleur de sommet (`self_modulate` de l'élément, `modulate` du calque), gardée par le `vertex()` dans une `varying`.
- **Nœuds :** un `DecorView` au-dessus des blocs. Pour chaque calque, il a un nœud dont la visibilité et l'opacité suivent le calque, dans l'ordre de la pile. Ce nœud contient :
  - les **ombres** : un `Sprite2D` d'ellipse floue par élément, toujours décalé en bas à droite, sous tous les éléments du calque ;
  - les **éléments** : un `Sprite2D` par élément, dans un nœud trié en `y` (`y_sort_enabled`).

  Tous les éléments utilisent le même atlas et le même matériau, ce qui permet de les dessiner par lots. Le fantôme et la sélection sont dessinés par-dessus.
- Le décor ne passe pas par la combinaison des blocs : le coût de l'affichage des sols ne change pas.

### 5. Sauvegarde ([ADR-0004](2026-12-03-0004-format-de-sauvegarde-lisible.md)) : `format_version` 4

- Chaque calque de `world.json` gagne une liste `decors`. Chaque élément y est écrit ainsi : `{"id", "type", "x", "y", "forme", "taille", "angle", "couleur": "naturelle" | "#rrggbb", "ecart": [t, s, v], "opacite"}`. `opacite` est omis quand il vaut 1, et l'angle est en degrés.
- Un monde de format 3 ou plus ancien s'ouvre sans décor.
- Un type inconnu est gardé dans les données, n'est pas affiché et donne l'avertissement « Type de décor inconnu : … ».

## Options considérées

- **Atlas cuits et un `Sprite2D` par élément (retenue) :** quatre sommets par élément, un seul matériau, un tri en `y` fait par le moteur.
- **Un nœud par élément qui redessine ses formes (`_draw`) :** fidèle aux esquisses sans atlas. Mais une forêt dense représente des millions de sommets par image. Écartée.
- **Un `MultiMesh` par bloc :** très rapide. Mais le tri en `y` s'arrête aux frontières de blocs : un arbre du bloc de droite passerait devant un arbre plus bas du bloc de gauche. Gardée en repli si la mesure de la tâche 12 ne tient pas.
- **Dessiner le décor dans la combinaison des blocs :** impossible de sélectionner ou de déplacer, et le décor passerait sous les sols des calques supérieurs. Écartée.
- **Ombre dessinée dans l'atlas :** elle tournerait avec l'élément. Écartée au profit d'une ellipse à part.

## Conséquences

- L'éclairage peint dans l'atlas (reflets en haut à gauche) tourne avec l'élément. L'ombre, elle, reste fixe. On accepte cet écart : il ne se voit pas sur des formes rondes vues de dessus.
- Les atlas coûtent environ 3 × 1 536² × 4 octets, plus les mipmaps, soit environ 38 Mo de mémoire vidéo. C'est à vérifier contre le budget de l'ADR-0013 : le scénario mémoire est remesuré à la tâche 12.
- En headless, les `SubViewport` ne rendent rien. Les atlas y restent vides, et les tests vérifient les données et les nœuds, pas les pixels.
- Le nombre de nœuds croît avec la forêt : deux par élément. La mesure de la tâche 12 dira si une forêt dense sur 16 blocs (et sur 64) reste fluide. Le repli est un `MultiMesh` par rangée de blocs.
- Les règles liées à l'eau et aux routes (palier 2) s'ajouteront à `DecorBrush` et `DecorGenerator`.
