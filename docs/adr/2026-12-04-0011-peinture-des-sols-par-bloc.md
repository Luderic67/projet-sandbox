# ADR-0011 (2026-12-04) — Peinture des sols dans les données des blocs

*Fichier : `2026-12-04-0011-peinture-des-sols-par-bloc.md`*

- **Statut :** Accepté le 2026-12-04
- **Décidé le :** 2026-12-04
- **Spec liée :** [Le monde](../specs/world/README.md#terrain-et-terraforming-palier-1)

## Contexte

Le palier 1 ajoute le pinceau, la gomme, le remplissage, l'adoucissement et la génération. Les données de sol existent déjà depuis le palier 0 ([ADR-0003](2026-12-03-0003-carte-libre-par-blocs.md)) :
- chaque bloc a 2 images RGBA8 de 256 × 256 texels (1 texel = 4 unités) ;
- ces images portent les poids d'une palette locale d'au plus 8 types.

La peinture doit rester fluide (60 i/s pendant l'édition, [ADR-0006](2026-12-03-0006-rendu-et-performance.md)) en GDScript seul ([ADR-0001](2026-12-03-0001-godot-gdscript.md)). L'annulation doit restaurer l'état exact ([ADR-0007](2026-12-03-0007-historique-annulation-par-commandes.md)).

## Décision

**Où l'on peint**
- Les outils écrivent **directement dans les images de poids** des `ChunkData`, côté processeur. La couche de données reste la seule source de vérité ([ADR-0002](2026-12-03-0002-separation-donnees-affichage.md)).
- Les poids restent **normalisés** (somme = 1 par texel). Peindre le type T avec une intensité a :
  - le poids de T devient `w_T + a·(1 − w_T)` ;
  - les autres poids sont réduits en proportion.
  - Les valeurs sont stockées sur 8 bits, comme aujourd'hui. Après chaque modification, on corrige l'arrondi pour que la somme fasse exactement 255.
- À la fin de chaque image, l'affichage **renvoie uniquement les blocs modifiés** à la carte graphique (`ImageTexture.update`).

**Le pinceau**
- Un trait est une suite de **touches** (« dabs ») espacées d'environ un quart du rayon le long du chemin de la souris.
- Profil de la touche : plein jusqu'à `dureté × rayon`, puis décroissance douce jusqu'au bord. La force multiplie le tout.
- Taille : de 8 à 512 unités de diamètre, soit un rayon de 1 à 64 texels.
- **Budget par image :** si les touches en attente dépassent le budget, elles sont reportées à l'image suivante. Le résultat final est identique, seul l'affichage prend un peu de retard. Le budget est mesuré dès la première tâche avec le plus gros pinceau.
- Une touche à cheval sur plusieurs blocs est découpée et appliquée à chacun. Les blocs verrouillés sont ignorés.

**Palette par bloc**
- Une seule règle, partagée par tous les outils (pinceau, gomme, remplissage, adoucissement, génération et raccords) : avant d'écrire le type T dans un bloc, on s'assure que T est dans sa palette.
  - S'il y manque, il prend un emplacement libre.
  - Sinon, le bloc est **sauté** pour toute l'opération, et l'interface affiche le message de la spec une seule fois par opération.
- **Nettoyage :** à la fin de chaque commande, les emplacements dont le poids total dans le bloc est nul sont libérés. Le message ne s'affiche donc que si 8 types sont réellement présents. Le nettoyage fait partie de la commande : annuler restaure l'ancienne palette.
- **Raccord aux bords :** la bordure d'affichage ([ADR-0012](2026-12-04-0012-rendu-procedural-des-sols.md)) remappe les types du voisin vers la palette du bloc.
  - Un type du voisin absent de la palette du bloc reprend, pour ce texel de bordure, la valeur du bord du bloc lui-même.
  - Une couture d'un texel peut donc apparaître, mais seulement si un bloc est plein. C'est un compromis assumé, préférable à refuser des traits ou à remplir les palettes de types fantômes.

**Remplissage**
- Il démarre au texel cliqué et prend son **type dominant** D.
- Il se propage aux texels voisins (4-connexité) où le poids de D est au moins égal au **seuil**, en traversant les blocs débloqués.
- Sur la zone trouvée, le poids de D est transféré au nouveau type. Les autres poids restent intacts, ce qui garde les bords doux.
- **Exécution par morceaux :**
  - Le parcours et l'écriture avancent par tranches, avec un budget de temps par image (environ 8 ms) et sans thread. Rien d'autre ne modifie donc les données pendant le remplissage.
  - Au-delà de 0,3 s, une barre de progression s'affiche avec un bouton « Annuler ». L'édition et la sauvegarde sont bloquées jusqu'à la fin.
  - Annuler en cours de route restaure les blocs déjà touchés, et aucune commande n'entre dans l'historique.
- Objectif : un remplissage sur 4 × 4 blocs se termine en moins de 2 s sur la machine de référence. Un remplissage du monde entier est lent mais possible.

**Adoucissement**
- Sous le pinceau, chaque texel est mélangé avec la moyenne 3 × 3 de ses voisins, en lisant aussi les blocs voisins. L'intensité vaut profil × force.
- Le résultat est renormalisé.

**Annulation**
- Un trait, un remplissage ou une génération forment **une commande**.
- Au premier contact avec un bloc, la commande garde une copie de ses 2 images, de sa palette et de son statut « généré intact » ([ADR-0008](2026-12-03-0008-generation-par-bloc.md)). À la fin, elle ne conserve que le **rectangle modifié**, avant et après, plus les palettes et statuts avant et après.
- Les rectangles sont gardés **compressés** (PNG en mémoire). Les cartes de poids, très uniformes, se compressent fortement : un remplissage de toute l'ardoise ne pèse que quelques mégaoctets.
- **Plafond mémoire :** 256 Mo pour tout l'historique, compressé. Les commandes les plus anciennes sont retirées pour rester sous le plafond. On garde au moins 50 étapes en usage normal.

## Options considérées

- **Peindre dans les données, côté processeur (retenue) :**
  - simple et fidèle aux sauvegardes ;
  - réutilise le palier 0 et donne une annulation exacte.
  - Le risque est la vitesse de GDScript avec un gros pinceau ; il est couvert par le budget par image et mesuré tôt.
- **Peindre sur la carte graphique puis relire les données :** plus fluide avec les très gros pinceaux. Mais il faut relire les données pour sauvegarder et annuler, le code est plus complexe et le résultat plus difficile à garder déterministe. Écartée.
- **Enregistrer les traits et les rejouer :** la sauvegarde est légère, mais elle grossit sans fin, le chargement devient lent, et le format JSON + PNG ([ADR-0004](2026-12-03-0004-format-de-sauvegarde-lisible.md)) n'est plus respecté. Écartée.

## Conséquences

- Le format de sauvegarde ne change pas.
- Les boucles sur les texels sont le point chaud de performance, à mesurer sur la machine de l'auteur et à noter.
- Les outils d'eau du palier 2 (masque peint par bloc) pourront reprendre le même mécanisme : touches, découpage par bloc, commandes à rectangles modifiés.

## Mise à jour du 2026-12-04 (relecture du palier 1)

- **Types partagés au bord :** quand un outil écrit un type sur la rangée de bord d'un bloc (ou sur un coin), ce type entre aussi dans la palette du voisin débloqué qui fait face, avec un poids nul. Sans cela, la bordure d'affichage du voisin ne pourrait pas le porter, et une couture apparaîtrait même entre deux blocs qui ne sont pas pleins.
- **Nettoyage :** un emplacement de poids nul est gardé tant qu'un voisin porte ce type sur son bord qui fait face. La couture d'un texel reste possible seulement si le voisin est plein.
- **Recalcul des bandes ([ADR-0008](2026-12-03-0008-generation-par-bloc.md)) :** une écriture d'outil ne recalcule les bandes des voisins intacts que si le bloc perd son statut « intact », ou du côté où elle touche la rangée de bord. Un trait au milieu d'un bloc retouché ne régénère donc rien.

## Mise à jour du 2026-12-04 (traits rapides)

Premier test de l'auteur : avec un gros pinceau déplacé très vite, les touches s'accumulaient plus vite qu'elles n'étaient peintes. La peinture traînait derrière la souris, puis le reste était appliqué d'un coup au relâchement. Mesures sur la RTX 3070, pinceau de 512 : gel de 0,7 à 1,4 s pour Peindre, de 7 s pour Adoucir.

- **Touches accumulées :** une touche ne modifie plus les poids. Elle multiplie, texel par texel, un facteur de conservation `1 − intensité`, lu dans une table précalculée selon la distance au centre. Les poids sont écrits une fois par image à partir du produit de ces facteurs :
  - pour Peindre et Gommer, les autres types sont multipliés par ce produit et le type peint prend le reste ;
  - pour Adoucir, chaque texel couvert se rapproche de la moyenne 3 × 3 autour de lui, d'une intensité `1 − produit`.
  - pour les détails (palier 1b, ADR-0013), un second tableau retient par texel le maximum du profil des touches (`couverture`) ; chaque détail coché prend `max(ancien, arrondi(q × couverture))` avec `q = arrondi(force × 127)`, et la gomme multiplie les détails visés par le produit de conservation.
- **Conséquences :**
  - une touche de 512 passe d'environ 6 ms à moins de 1 ms, et Adoucir de 33 ms par touche à une passe par image ;
  - le résultat de Peindre ne dépend plus que du chemin parcouru, avec un arrondi par image au lieu d'un arrondi par touche ;
  - Adoucir fait une passe par image : un trait lent adoucit un peu plus qu'un trait rapide sur le même chemin.
- **Bord des blocs pour Adoucir :** un texel voisin verrouillé, ou qui porte un type absent du bloc, est remplacé par le texel de bord du bloc lui-même.
