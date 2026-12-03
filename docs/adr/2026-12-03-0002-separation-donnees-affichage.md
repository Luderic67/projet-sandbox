# ADR-0002 (2026-12-03) — Séparation entre les données et l'affichage

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md) · [Vision](../specs/vision/README.md)

## Contexte

Le jeu est écrit en GDScript ([ADR-0001](2026-12-03-0001-godot-gdscript.md)), qui est lent pour les calculs lourds. Or la simulation (Phase B et suivantes) devra traiter des milliers d'agents, et peut-être tourner en accéléré, sans affichage. Si la logique est mêlée aux nœuds de scène, impossible de la tester, de l'accélérer ou de la porter.

## Décision

L'état du monde et les règles du jeu vivent dans des **objets de données purs** (`RefCounted` / `Resource`), sans dépendance aux nœuds de scène. Les nœuds d'affichage **lisent** ces données, et ne les modifient qu'au travers d'une API de la couche de données. Ils ne contiennent aucune logique métier.

## Options considérées

- **Couche de données séparée (retenue) :** elle est testable sans le moteur, peut tourner sans affichage, et ses parties critiques sont portables en GDExtension.
- **Logique dans les nœuds, à la manière classique de Godot :** plus rapide à écrire au début, mais impossible à faire passer à l'échelle ou à tester isolément. Écartée.

## Conséquences

- Les tests automatisés ciblent la couche de données.
- Il faut un peu plus de code d'interface : signaux ou notifications de changement de la couche de données vers l'affichage.
- C'est la règle à vérifier en revue de code : **aucune logique métier dans un script de nœud d'affichage.**
