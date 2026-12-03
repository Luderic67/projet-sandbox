# ADR-0005 (2026-12-03) — Contenu défini par des fichiers de données

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md) · [Vision](../specs/vision/README.md)

## Contexte

Les joueurs créeront leurs propres stats, classes, objets et, plus tard, importeront leurs propres assets. Si les types de contenu sont codés en dur, chaque ajout demandera de modifier le code, et rien ne sera ouvert aux joueurs.

## Décision

Les **types de contenu sont décrits dans des fichiers de données** (JSON), chargés au démarrage. Le code ne connaît que des catégories génériques, pas des contenus précis. C'est déjà le cas en Phase A pour les **types de sol** et les **types de décor**.

## Options considérées

- **Définitions en données (retenue) :** ajouter du contenu ne demande pas de toucher au code, et c'est la base des futurs imports et mods.
- **Énumérations et classes codées en dur :** plus simple au tout début, mais en contradiction avec le pilier « pas de plafond créatif ». Écartée.

## Conséquences

- Le chargement doit valider les définitions et signaler clairement une erreur (champ manquant, identifiant en double).
- Les identifiants de contenu doivent être stables : les sauvegardes s'y réfèrent.
- Le même mécanisme servira pour les stats, races, sorts, classes et objets dans les phases suivantes.
