# ADR-0004 (2026-12-03) — Format de sauvegarde lisible (JSON + PNG)

- **Statut :** Accepté le 2026-12-03
- **Décidé le :** 2026-12-03
- **Spec liée :** [Le monde](../specs/world/README.md)

## Contexte

Le jeu veut lever le « plafond créatif » : les joueurs importeront leurs contenus et pourront modifier leurs mondes hors du jeu. Les données d'une carte sont de deux natures :

- des **structures** : métadonnées, courbes, décor ;
- des **images** : poids de sol et masque d'eau ([ADR-0003](2026-12-03-0003-carte-libre-par-blocs.md)).

## Décision

Chaque monde est sauvegardé dans **un dossier** :

- `world.json` : nom, graine, **version du format**, état des blocs et palette de sols de chaque bloc, courbes, décor ;
- `chunks/<x>_<y>_ground0.png` et `chunks/<x>_<y>_ground1.png` : les poids de sol ;
- `chunks/<x>_<y>_water.png` : le masque d'eau.

Les images sont des PNG sans perte.

## Options considérées

- **Dossier JSON + PNG (retenue) :** lisible, modifiable à la main ou avec des outils, et facile à comparer d'une version à l'autre.
- **Ressources Godot binaires (`.res`) :** rapides, mais opaques et liées au moteur. Écartée.
- **Fichier binaire maison unique :** compact, mais opaque, et il faut l'outiller soi-même. Écartée.

## Conséquences

- La version du format permet d'écrire des migrations quand le modèle de données évolue.
- Un **test d'aller-retour** est obligatoire : sauvegarder puis recharger doit redonner un monde identique, au texel et à l'instance de décor près.
- Si la taille ou la vitesse de sauvegarde pose problème sur les très grands mondes, un nouvel ADR pourra ajouter une compression ou un format compact, en conservant un export lisible.

## Mise à jour du 2026-12-04 : format 2 (ADR-0013)

Le palier 1b introduit les calques. `world.json` passe en `format_version: 2`. Il liste :
- les blocs débloqués (`unlocked`) ;
- le calque actif ;
- les dossiers ;
- les calques du bas vers le haut, avec leurs blocs.

Les images de chaque calque vont dans `layers/<id>/<x>_<y>_ground0.png`, `…_ground1.png` et `…_details.png`. Le format exact est décrit dans l'ADR-0013 et dans le plan du palier 1b (tâche 8).

Un monde au format 1 se lit toujours : ses blocs deviennent un calque « Terrain », et `vierge` y devient `transparent`. Le dossier `chunks/` disparaît à la première sauvegarde. Un jeu du palier 1 ne peut pas lire le format 2 : il le refuse avec le message « version plus récente ».
