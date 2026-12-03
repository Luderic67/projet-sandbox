# ADR-0003 (2026-12-03) — Carte en édition libre, découpée en blocs

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md)

## Contexte

L'auteur veut une carte **sans grille visible**, qu'on édite librement comme une peinture, ainsi que le montraient les maquettes de direction artistique. La carte doit aussi pouvoir s'agrandir au fil de la partie : on débloque de l'espace pour créer de nouveaux environnements. Elle est plate pour l'instant, sans relief sculptable.

## Décision

**Unités et blocs**
- 1 unité monde = 1 pixel au zoom 1. À titre d'ordre de grandeur, un aventurier mesure environ 20 unités et un arbre environ 40 de diamètre.
- Le monde est découpé en **blocs de 1024 × 1024 unités**, chacun verrouillé ou débloqué.
- Un monde compte au plus **16 × 16 blocs**.

**Sol**
- Pour chaque type de sol, une **carte de poids** donne un poids de 0 à 1 par texel. Un texel couvre 4 unités, soit 256 × 256 texels par bloc.
- Les poids sont normalisés : leur somme vaut 1 sur chaque texel.
- Un shader mélange les sols avec des bords irréguliers, sans tuiles.
- **Palette par bloc :** un monde peut avoir autant de types de sol qu'on veut, mais chaque bloc en référence au plus **8**, stockés dans 2 images RGBA.
- Quand on peint un 9e type, il prend la place d'un type de la palette dont le poids total dans le bloc est nul ou négligeable. S'il n'y en a pas, l'outil refuse et prévient le joueur.
- **Pas de couture entre blocs :** le long de ses bords, chaque bloc lit aussi les poids de ses voisins.

**Eau, routes et décor**
- **Rivières et routes :** des courbes avec points de contrôle et largeur par point. Leur type porte les paramètres de rendu.
- **Lacs :** un **masque d'eau** peint, par bloc, à la même résolution que les sols.
- **Décor :** des instances en **position libre**. Chacune porte un identifiant stable, un type, une position, une rotation, une échelle et une variante.

**Navigation (Phase B)**
- La simulation calculera une structure de navigation **cachée** à partir de ces données (maillage de navigation ou équivalent). Elle ne sera jamais visible ni éditée directement.

## Options considérées

- **Cartes de poids, courbes et positions libres (retenue) :** le rendu est organique et l'édition libre. Le découpage en blocs facilite l'affichage, la sauvegarde et le déblocage progressif.
- **Grille de tuiles avec transitions automatiques :** plus simple à réaliser et à faire naviguer, mais la grille reste perceptible et il faut dessiner les tuiles de transition. C'est contraire à la vision de l'auteur. Écartée.
- **8 types de sol au maximum pour tout le monde :** plus simple, mais cela plafonne la création, en contradiction avec la vision. Écartée au profit de la palette par bloc.

## Conséquences

- Le pinceau, le remplissage et l'annulation travaillent sur des images et doivent gérer les frontières entre blocs.
- Il faut gérer la palette locale de chaque bloc : choisir quel type remplacer et prévenir le joueur quand c'est impossible.
- La navigation des aventuriers (Phase B) demandera une étape de calcul supplémentaire.
- Le relief pourra s'ajouter plus tard sous forme d'une carte de hauteur par bloc, sans remettre en cause ce découpage.
