# Documentation et roadmap

Règle permanente, demandée par l'utilisateur le 2026-12-12. Elle vaut pour tout palier, toute fonctionnalité et tout changement de comportement du jeu.

## Où vit quoi

| Quoi | Où |
|---|---|
| Fonctionnel : ce que le joueur voit et fait, les règles du jeu | `docs/specs/<domaine>/README.md` |
| Technique : chaque décision, datée | `docs/adr/AAAA-MM-JJ-NNNN-titre.md` |
| Façon de travailler, à respecter à chaque session | `.claude/rules/<sujet>.md` |
| Avancement et idées : la roadmap, sous forme de kanban | Notion, base « Paliers » |

La documentation reste dans le dépôt, en Markdown avec des liens relatifs. Pas de coffre Obsidian : essayé puis abandonné par l'utilisateur le 2026-12-12.

## Specs

- Avant de coder une fonctionnalité, écrire ou compléter la spec de son domaine. Un nouveau domaine a son dossier et sa ligne dans `docs/specs/README.md`.
- Uniquement du fonctionnel : ni code, ni format de fichier, ni chiffre de performance.
- Quand le comportement voulu change, mettre la spec à jour dans le même changement que le code.
- Les choix tranchés par l'utilisateur y sont écrits : ne pas les redemander.

## ADR

- Toute décision technique nouvelle a son ADR, dans le même changement que le code : partir de `docs/adr/0000-modele.md`, prendre le numéro suivant, ajouter la ligne dans `docs/adr/README.md`.
- Ne jamais réécrire un ADR accepté : ajouter une note datée, ou le remplacer par un nouvel ADR.

## Règles

- Quand l'utilisateur donne une consigne durable sur la façon de travailler, l'écrire dans `.claude/rules/`, un fichier par sujet, au lieu de compter sur la mémoire de la session.
- Compléter la règle existante plutôt que d'en créer une seconde sur le même sujet.

## Roadmap : le kanban Notion

Base « Paliers » de la page [Projet Sandbox](https://app.notion.com/p/Projet-Sandbox-431431e6d5da80d2ab53fbb656cfd177). Elle fait foi pour l'avancement ; `docs/specs/roadmap/README.md` décrit les phases et l'ordre des paliers.

- **Au début du travail :** lire la carte du palier, contenu compris (l'utilisateur y écrit ses idées). Si elle n'existe pas, la créer.
- **À chaque étape :** mettre à jour `Statut` (Idée, À spécifier, En conception, En cours, En vérification, Fait, Reporté), `Branche`, `Spec ou lien` et `Notes`.
- **À la fin :** passer la carte « En vérification », puis « Fait » seulement quand l'utilisateur a validé. Reporter le statut dans la feuille de route du dépôt.
- Une idée écartée en route devient une carte « Reporté ».
- Si Notion n'est pas accessible, le dire à l'utilisateur et lister les changements de cartes à faire.
