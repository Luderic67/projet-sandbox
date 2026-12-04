# ADR-0009 (2026-12-04) — Lanceur de tests maison, en headless

- **Statut :** Accepté le 2026-12-04
- **Décidé le :** 2026-12-04
- **Spec liée :** aucune (outillage)

## Contexte

La couche de données ([ADR-0002](2026-12-03-0002-separation-donnees-affichage.md)) doit être testée automatiquement, sans lancer le jeu. Godot n'embarque pas de cadre de tests.

## Décision

- **Un lanceur maison** : `tests/run_tests.gd`, une centaine de lignes. Il découvre les fichiers `tests/**/test_*.gd`, exécute leurs méthodes `test_*` et termine avec un code de sortie différent de 0 si un test échoue.
- **Une classe de base** : `tests/test_case.gd` fournit les assertions et un dossier temporaire par test.
- **Un script d'appel** : `./run_tests.sh` réimporte le projet, lance les tests et **échoue aussi si une erreur de script survient**. GDScript n'a pas d'exceptions, donc une erreur d'exécution ne ferait pas échouer le test à elle seule.

## Options considérées

- **Lanceur maison (retenue)** : aucune dépendance à télécharger ni à suivre au fil des versions de Godot, et il couvre exactement nos besoins actuels.
- **GUT (add-on tiers)** : très complet (mocks, tests paramétrés, interface), mais c'est un add-on de plus à télécharger et à maintenir, et il dépasse nos besoins. Écartée pour l'instant.

## Conséquences

- Les tests passent par `./run_tests.sh`, et jamais directement par Godot sans filtre d'erreurs.
- Si les besoins grandissent (mocks, tests paramétrés, tests d'interface), on réévaluera GUT dans un nouvel ADR.

## Mise à jour du 2026-12-04

Le lanceur attend une première image avant d'exécuter les tests. Les tests d'interface peuvent ainsi ajouter des nœuds à l'arbre de scène.
