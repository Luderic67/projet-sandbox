# Décisions d'architecture (ADR)

Les ADR contiennent **le technique** : chacun enregistre une décision structurante (contexte, décision, options écartées, conséquences). Le fonctionnel est décrit dans [`../specs`](../specs/README.md).

- **Nommage :** `AAAA-MM-JJ-NNNN-titre-court.md`. La date est celle de la décision, et le numéro n'est jamais réutilisé.
- **Chaque ADR est daté :** la date de décision figure dans son titre et son en-tête, et chaque changement de statut est daté.
- **Statuts :** Proposé · Accepté le … · Remplacé le … par ADR-XXXX · Abandonné le ….
- **On ne réécrit pas un ADR accepté.** Si la décision change, on écrit un nouvel ADR qui le remplace, et on date le changement de statut de l'ancien.
- **Modèle :** [`0000-modele.md`](0000-modele.md).

| N° | Date | Titre | Statut |
|---|---|---|---|
| [0001](2026-12-03-0001-godot-gdscript.md) | 2026-12-03 | Moteur Godot 4.7 et langage GDScript | Accepté le 2026-12-03 |
| [0002](2026-12-03-0002-separation-donnees-affichage.md) | 2026-12-03 | Séparation entre les données et l'affichage | Accepté le 2026-12-03 |
| [0003](2026-12-03-0003-carte-libre-par-blocs.md) | 2026-12-03 | Carte en édition libre, découpée en blocs | Accepté le 2026-12-03 |
| [0004](2026-12-03-0004-format-de-sauvegarde-lisible.md) | 2026-12-03 | Format de sauvegarde lisible (JSON + PNG) | Accepté le 2026-12-03 |
| [0005](2026-12-03-0005-contenu-defini-par-donnees.md) | 2026-12-03 | Contenu défini par des fichiers de données | Accepté le 2026-12-03 |
| [0006](2026-12-03-0006-rendu-et-performance.md) | 2026-12-03 | Moteur de rendu, machine de référence et objectifs de performance | Accepté le 2026-12-03 |
| [0007](2026-12-03-0007-historique-annulation-par-commandes.md) | 2026-12-03 | Historique d'annulation par commandes | Accepté le 2026-12-03 |
| [0008](2026-12-03-0008-generation-par-bloc.md) | 2026-12-03 | Génération déterministe, bloc par bloc | Accepté le 2026-12-03 |
| [0009](2026-12-04-0009-lanceur-de-tests-maison.md) | 2026-12-04 | Lanceur de tests maison, en headless | Accepté le 2026-12-04 |
| [0010](2026-12-04-0010-fond-verrouille-et-grille.md) | 2026-12-04 | Fond verrouillé animé et grille de l'espace de jeu | Accepté le 2026-12-04 |
| [0011](2026-12-04-0011-peinture-des-sols-par-bloc.md) | 2026-12-04 | Peinture des sols dans les données des blocs | Accepté le 2026-12-04 |
| [0012](2026-12-04-0012-rendu-procedural-des-sols.md) | 2026-12-04 | Rendu procédural des sols (« texturé peint » calculé) | Accepté le 2026-12-04 |
| [0013](2026-12-04-0013-calques-et-details.md) | 2026-12-04 | Calques de paysage et détails, combinés par bloc | Accepté le 2026-12-04 ; stockage des détails : remplacement proposé par ADR-0014 |
| [0014](2026-12-04-0014-sols-enrichis-et-catalogue-de-details.md) | 2026-12-04 | Sols enrichis, catalogue de détails par palette et traces adaptées au sol | Proposé le 2026-12-04 |
| [0015](2026-12-05-0015-decor-objets-par-calque.md) | 2026-12-05 | Décor : objets posés par calque, dessinés en atlas | Accepté le 2026-12-05 |
| [0016](2026-12-05-0016-personnages-assembles-de-pieces.md) | 2026-12-05 | Personnages assemblés de pièces, dessinés en atlas | Proposé le 2026-12-05 |
| [0017](2026-12-06-0017-aventuriers-simules.md) | 2026-12-06 | Aventuriers simulés : horloge, navigation, comportement et affichage | Proposé le 2026-12-06 |
| [0018](2026-12-07-0018-outils-de-debug.md) | 2026-12-07 | Outils de debug en mode dev : panneau d'actions, connexions au hasard | Proposé le 2026-12-07 |
| [0019](2026-12-07-0019-refonte-de-l-interface.md) | 2026-12-07 | Refonte de l'interface : un seul thème, icônes Keyline, messages sans fenêtre | Proposé le 2026-12-07 |
| [0020](2026-12-09-0020-eau-chemins-et-sentiers-naturels.md) | 2026-12-09 | Eau, chemins et sentiers naturels : tracés par calque, eau par couverture, carte d'usure, navigation pondérée | Accepté le 2026-12-10 |
| [0021](2026-12-09-0021-bordure-du-monde-brume-et-points.md) | 2026-12-09 | Bordure du monde : brume, points du vide et ombres de nuages | Accepté le 2026-12-10 |
| [0022](2026-12-10-0022-ocean-hauteur-du-sol-et-etendues-d-eau.md) | 2026-12-10 | Océan, hauteur du sol et étendues d'eau | Proposé le 2026-12-10 |
