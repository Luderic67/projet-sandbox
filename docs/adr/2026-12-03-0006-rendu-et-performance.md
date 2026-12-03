# ADR-0006 (2026-12-03) — Moteur de rendu, machine de référence et objectifs de performance

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md)

## Contexte

La spec du monde exige une édition et une navigation fluides, même avec des forêts denses. Pour qu'un critère de réussite soit vérifiable, il faut fixer trois choses : un moteur de rendu, une machine de référence et des chiffres. Le jeu vise Steam, donc un parc de PC très varié. Le rendu est entièrement en 2D.

## Décision

- **Moteur de rendu : Compatibility** (OpenGL 3.3).
- **Machine de référence :**
  - carte graphique de la classe **GTX 1060 / RX 580** ;
  - processeur 4 cœurs de 2017 ou plus récent ;
  - 8 Go de RAM.
  On mesure aussi sur la machine de l'auteur, et on note les deux résultats.
- **Objectifs :**
  - **60 images/s en 1080p** sur la machine de référence, en navigation et pendant l'édition ;
  - avec **les 16 × 16 blocs** du monde, verrouillés compris ;
  - avec **20 000 éléments de décor** sur les blocs débloqués.
- **Décor :** il s'affiche **par lots**, par bloc et par type (MultiMesh ou équivalent), jamais avec un nœud par élément.

## Options considérées

- **Compatibility (retenue) :** c'est lui qui couvre le plus de PC. Les shaders de mélange et le MultiMesh y fonctionnent, et la 2D n'a pas besoin de plus.
- **Forward+ / Mobile :** des effets plus avancés, inutiles en 2D, et un parc de machines compatibles plus restreint. Écartées.

## Conséquences

- Les shaders doivent rester compatibles avec OpenGL 3.3.
- Les critères de performance des paliers 0 et 3 se vérifient sur la machine de référence, ou sur une machine équivalente notée dans le rapport.
- Si le monde doit un jour dépasser ces volumes, on révisera ces objectifs dans un nouvel ADR.
