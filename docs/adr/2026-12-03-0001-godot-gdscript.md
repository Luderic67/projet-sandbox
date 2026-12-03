# ADR-0001 (2026-12-03) — Moteur Godot 4.7 et langage GDScript

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md) · [Vision](../specs/vision/README.md)

## Contexte

Le jeu vise Steam, en 2D légère : un monde peint et des icônes en pixel art. Il sera riche en interface (beaucoup d'éditeurs) et contiendra une simulation qui doit, à terme, gérer des milliers d'aventuriers. L'auteur est développeur et construit le jeu avec l'aide de l'IA. Godot 4.7.2 est déjà installé dans sa version standard, sans support .NET.

## Décision

Le jeu est construit avec **Godot 4.7** et écrit **uniquement en GDScript**.

## Options considérées

- **Godot + GDScript (retenue) :** l'outil est déjà installé, c'est l'itération la plus rapide et il n'y a qu'un seul langage. C'est le choix de l'auteur.
- **Godot .NET (C#) avec une simulation dans une bibliothèque C# séparée :** la simulation serait plus rapide et testable sans le moteur. Mais il faut installer une autre version de Godot et faire cohabiter deux mondes. Écartée par l'auteur.
- **Un autre moteur (Unity, Bevy, MonoGame) :** Unity pose une question de licence et de lourdeur. Bevy offre une interface pauvre et une itération lente. MonoGame n'a pas d'éditeur. Écartée.

## Conséquences

- On démarre vite, sans rien installer de plus.
- **Risque de performance en Phase B** (simulation à grande échelle). On l'atténue avec l'[ADR-0002](2026-12-03-0002-separation-donnees-affichage.md) : les calculs critiques pourront être portés en GDExtension (C++ ou Rust) sans toucher au reste.
- Il faudra mesurer les performances dès les premiers paliers de simulation, sans attendre qu'elles posent problème.
