# Les outils de debug

*Petit palier « Outils de debug » (2026-12-07). Les choix techniques sont dans l'[ADR-0018](../../adr/2026-12-07-0018-outils-de-debug.md).*

## But

Pendant le développement, pouvoir provoquer tout de suite ce qu'on veut tester au lieu d'attendre que le jeu y arrive seul. Le premier besoin : **faire se connecter des aventuriers** sans attendre leur heure, un seul pour voir son arrivée, ou plusieurs d'un coup pour voir le serveur se remplir.

## Ce que voit le développeur

- **Le joueur ne voit jamais ces outils.** Ils n'existent qu'en **mode dev** : quand on lance le jeu depuis l'éditeur de Godot ou avec `Lancer le jeu.bat`. La version publiée sur Steam ne les a pas.
- En mode dev, un bouton **Debug** se tient dans la barre du haut, après **Joueurs**. Il ouvre et ferme le **panneau de debug**, et reste enfoncé tant que le panneau est ouvert.
- Le panneau est un **panneau de verre sombre** posé **en bas**, juste à gauche de la colonne de droite (calques, fiche d'un aventurier), au-dessus de la barre d'état, pour que la carte reste visible et qu'on voie l'effet de chaque action en direct.
- Il commence par le titre **DEBUG**, puis une **liste d'actions**. Chaque action a son **nom**, **une phrase** qui dit ce qu'elle fait, et son **bouton**.
- Sous la liste, après la première action, une ligne dit **ce qu'a fait la dernière action** (« Aldric s'est connecté. »).
- Le panneau ne s'affiche que dans l'onglet **Carte**. Le bouton Debug, depuis l'onglet Races, ramène à la carte.
- Ces actions **ne s'annulent pas** (Ctrl+Z) : comme le reste de la vie des aventuriers, elles ne font pas partie de l'historique. Elles marquent le monde comme modifié.

## Les actions

| Action | Phrase d'aide | Ce qu'elle fait |
|---|---|---|
| **Connecter un joueur au hasard** | Un joueur hors ligne, pris au hasard, se connecte tout de suite. | Un joueur qui n'est ni en ligne ni parti se connecte maintenant, pour la durée habituelle de ses sessions. Il apparaît là où il s'était déconnecté (au point d'arrivée pour sa première fois), et son journal note la connexion comme d'habitude. |
| **Connecter plusieurs joueurs** | Ce nombre de joueurs hors ligne, pris au hasard, se connectent tout de suite. | Un champ de nombre (1 à 50, 5 par défaut) et le bouton **Connecter**. S'il reste moins de joueurs hors ligne que demandé, tous ceux qui restent se connectent. |

Résultats affichés :
- un joueur : « *Nom* s'est connecté. » ;
- plusieurs : « *N* joueurs se sont connectés. » ;
- personne : « Personne à connecter : tous les joueurs sont en ligne ou partis. »

Ces actions ne font **pas venir de nouveaux joueurs** : elles connectent ceux qui sont déjà inscrits.

### Montrer l'usure (palier 2)

Un interrupteur du panneau de debug colore la carte selon l'**usure du sol** (la mémoire des pas qui fait naître les sentiers naturels), comme sur la planche des sentiers naturels. Il sert à régler la vitesse à laquelle les sentiers se forment et repoussent.

## Ajouter une action plus tard

Le panneau est fait pour grandir : chaque nouvelle action de debug y prend une ligne, avec son nom, sa phrase d'aide et son bouton (et un nombre à choisir si elle en a besoin).

## Avec la refonte de l'interface

Dans la nouvelle disposition ([L'interface](../interface/README.md), branche `palier-interface`), le bouton **Debug** rejoint le **dock des menus** en bas, après les menus grisés, en mode dev seulement. Le panneau garde la même place et le même contenu.
