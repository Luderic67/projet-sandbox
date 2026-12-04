# Le monde

*Phase A : paliers 0 à 3. Les choix techniques sont dans les [ADR](../../adr/README.md).*

## But

Le joueur **crée et façonne un monde plat** :

- il peint les sols ;
- il trace des rivières, peint des lacs et dessine des routes ;
- il place et disperse du décor (arbres, buissons, rochers) ;
- il sauvegarde son monde et le recharge.

L'édition est **libre, comme de la peinture** : aucune grille n'est visible. Le monde est découpé en **blocs** qu'on débloque au fil de la partie. Dès cette phase, le rendu ressemble à la référence visuelle de la [vision](../vision/README.md#référence-visuelle), même si les assets restent provisoires.

## Hors périmètre de la phase A

- **Le relief** : la carte est plate.
- **Les bâtiments et les zones.**
- **Les aventuriers, les monstres** et toute simulation.
- **Les coûts** : débloquer un bloc, peindre ou poser du décor est gratuit.
- **L'import d'assets** par le joueur.
- **Les assets définitifs.**
- **La génération automatique** des rivières et des routes : elles se tracent à la main.

## Ce qui ferait échouer la phase A

- **Une grille ou des carreaux perceptibles**, ou une couture visible entre deux blocs.
- **Un rendu enfantin** ou coloré façon « tycoon ».
- **Une sauvegarde illisible** : les fichiers d'un monde doivent pouvoir s'ouvrir et se modifier hors du jeu.

---

## Monde et blocs (palier 0)

- **Taille :** un monde fait au plus **16 × 16 blocs**. Un bloc est assez grand pour contenir un village, ses abords et un bout de forêt.
- **Au départ**, **4 × 4 blocs** sont débloqués, au centre. Ce sont des espaces de jeu vierges.
- **Les blocs verrouillés ne contiennent rien.** Ils s'affichent comme un **fond sombre et neutre**, sans terrain, parcouru d'une **fine grille gris clair**. Cette grille **respire doucement** et quelques intersections **s'allument puis s'éteignent** au hasard. On ne peut pas les modifier. On voit ainsi les limites du monde et l'espace qui reste à conquérir.
- **Débloquer un bloc** passe par un outil dédié, gratuit en phase A. Plus tard, agrandir le monde coûtera de l'argent et deviendra une décision de gestion.
- **Au déblocage**, le joueur choisit ce que devient le bloc :
  - **un terrain généré** avec sa graine, qui se raccorde naturellement aux blocs voisins, même s'il les a déjà retouchés ;
  - **un espace de jeu vierge** : une surface **ardoise**, unie et fixe, avec sa propre grille fine. Rien n'y est encore peint ; c'est là qu'on posera ensuite les sols, l'eau, les chemins et le décor.

## Caméra (palier 0)

- **Déplacement** : avec WASD ou les flèches, ou en maintenant le clic molette et en glissant. Le déplacement par les bords de l'écran est proposé en option.
- **Zoom** : à la molette, centré sur le curseur, de très éloigné (vue d'ensemble de la région) à très proche (on distingue les détails des personnages).
- **Fluidité** : elle doit être totale sur tout le monde, blocs verrouillés compris.

## Créer, sauvegarder, charger (palier 0)

- **Nouveau monde** : le joueur choisit un **nom** et une **graine**. La même graine produit toujours le même monde de départ.
- **Sauvegarder et charger** : recharger un monde le restitue **à l'identique**, au moindre coup de pinceau et au moindre arbre près.
- **Sauvegardes ouvertes** : les fichiers d'un monde se lisent et se modifient hors du jeu. C'est la base des futurs mods et imports.
- **Écran d'édition** : un panneau d'outils sobre et sombre, dans l'esprit de l'hôtel des ventes de la maquette v2. Il affiche la position du curseur et le niveau de zoom.

## Terrain et terraforming (palier 1)

- **Types de sol de départ :** herbe, terre, roche, sable, boue, neige.
  - Leur nombre n'est **pas limité**, et de nouveaux types pourront s'ajouter sans toucher au jeu.
  - Une **même zone de taille moyenne** (environ un bloc) peut mêler jusqu'à 8 types différents. Si le joueur en peint un 9e, le jeu le prévient.
- **Transitions entre sols :** elles sont **fondues et irrégulières**, jamais en ligne droite ni en carreaux.
- **Pinceau de sol** :
  - réglages : **taille**, **dureté** (bord net ou flou), **force** (de l'effleurement à la couverture totale) et **type de sol** ;
  - le résultat s'affiche pendant qu'on peint ;
  - le pinceau traverse les frontières entre blocs sans qu'on les remarque.
- **Remplissage** : il remplace le sol dominant d'une zone continue par un autre type. Un seuil règle ce qui compte comme « la même zone ».
- **Adoucissement** : il lisse les transitions sous le pinceau.
- **Génération de départ** : les blocs débloqués d'un monde neuf, et chaque bloc débloqué en mode « terrain généré », reçoivent une répartition naturelle des sols (prairies nuancées, plaques de terre, affleurements rocheux…). Le joueur la retouche ensuite à la main.
- **Annuler et rétablir** : trait par trait, sur au moins 50 étapes.

**Le palier est atteint quand :**
- on peut peindre une prairie nuancée avec des plaques de terre et des transitions douces, comme sur la maquette v2 ;
- aucune grille ni couture n'est visible, à aucun niveau de zoom ;
- la peinture reste fluide ;
- annuler et rétablir restaurent exactement l'état précédent ;
- la même graine redonne le même terrain.

## Eau et chemins (palier 2)

- **Rivières** :
  - on les trace en posant des points, puis on les ajuste en déplaçant ces points et leurs poignées de courbure ;
  - leur **largeur varie** le long du cours ;
  - leur aspect : eau sombre au centre, plus claire vers les rives, une **berge boueuse** et de légers reflets.
- **Lacs** : ils se peignent au pinceau, avec le même aspect que les rivières (eau plus profonde loin des rives, berge).
- **Routes et chemins** :
  - ils se tracent comme les rivières, avec une largeur variable ;
  - deux variantes au minimum : la **route**, large et en terre avec des **ornières**, et le **sentier**, étroit ;
  - leurs bords se fondent dans le sol autour.
- **Raccords** :
  - une route qui croise une rivière affiche un **pont** ;
  - deux routes qui se croisent se fondent l'une dans l'autre ;
  - une rivière qui se jette dans un lac se raccorde à sa rive.
- **Dégager le décor** : tracer une rivière ou une route, ou peindre un lac, sur du décor existant **supprime le décor en dessous**. Cette option est activée par défaut et se désactive. Un seul « annuler » restaure à la fois le tracé et le décor.
- Toute modification d'un tracé se voit **en direct**. Les rivières et les routes traversent les blocs sans couture.

**Le palier est atteint quand :** on peut reproduire la rivière, le pont et la route de la maquette v2.

## Décor (palier 3)

- **Types de départ :** arbre feuillu, conifère, buisson, rocher, avec plusieurs variantes chacun. Comme les sols, de nouveaux types pourront s'ajouter sans toucher au jeu.
- **Aspect :** canopées en grappes, contour fin et sombre, reflets légers et ombre portée, comme sur la maquette v2.
- **Placement à l'unité** :
  - un clic pose l'élément ; on peut ensuite le déplacer, le faire pivoter ou le supprimer ;
  - une légère variation automatique d'orientation et de taille évite l'effet copier-coller.
- **Pinceau de dispersion** :
  - il disperse un type, ou un mélange de types avec leurs proportions ;
  - la **densité** et l'**espacement minimal** se règlent ;
  - le résultat doit paraître naturel, sans alignement.
- **Gomme de décor** : elle retire le décor sous le pinceau. On peut la limiter à certains types.
- **Règles de placement** :
  - pas de décor sur l'eau ni sur les routes, sauf pour les types qui l'autorisent ;
  - repeindre le sol sous du décor existant ne le supprime pas.
- **Génération de départ** : la graine sème aussi des bosquets et des forêts cohérents avec les sols, par exemple aucun arbre sur la roche nue.
- **Annuler et rétablir** couvrent aussi le décor.

**Le palier est atteint quand :**
- on peut recréer la forêt de la maquette v2 ;
- l'édition et la navigation restent fluides avec une forêt dense sur tous les blocs débloqués.
