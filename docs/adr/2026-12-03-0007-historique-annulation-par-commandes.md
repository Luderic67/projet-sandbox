# ADR-0007 (2026-12-03) — Historique d'annulation par commandes

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md)

## Contexte

Tous les outils d'édition doivent pouvoir être annulés, sur au moins 50 étapes. Certaines actions modifient plusieurs systèmes à la fois. Par exemple, tracer une route qui « dégage le décor » change la courbe **et** supprime des arbres, et le joueur doit pouvoir annuler le tout d'un seul geste. Les données de sol sont des images : stocker une copie complète à chaque trait serait trop lourd.

## Décision

L'historique est une pile de **commandes**. Une commande :

- peut **regrouper plusieurs changements**, sur des systèmes différents (sol, eau, courbes, décor) ;
- s'annule et se rétablit d'un bloc.

Pour les images (sols, eau), une commande ne garde **que les zones touchées**, avant et après le changement. L'historique conserve au moins 50 commandes.

## Options considérées

- **Commandes composables, avec des différences locales (retenue) :** les actions multi-systèmes restent cohérentes et la mémoire reste maîtrisée.
- **Instantanés complets du monde :** très simple, mais beaucoup trop lourd avec des images par bloc. Écartée.
- **Un historique par outil :** plus simple, mais il ne permet pas d'annuler d'un geste une action qui touche plusieurs systèmes. Écartée.

## Conséquences

- Chaque outil produit des commandes au lieu de modifier les données directement.
- Toute modification passe par l'API de la couche de données ([ADR-0002](2026-12-03-0002-separation-donnees-affichage.md)).
- Il faut tester qu'annuler puis rétablir redonne exactement le même état.
