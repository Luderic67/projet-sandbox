# L'interface

*Palier « Interface · charte et refonte » : tout l'éditeur passe dans la charte déjà posée par les aventuriers (verre sombre, cartes blanc cassé, icônes au trait), avec une nouvelle disposition de l'écran et des messages qui ne bloquent plus. Les choix techniques sont dans l'[ADR-0019](../../adr/2026-12-07-0019-refonte-de-l-interface.md).*

Maquettes validées (2026-12-06) : la toile « Refonte de l'interface » ([lien](https://claude.ai/artifact/VVkRAkhC4n3gNL4aa9CPqM), privée au compte de l'utilisateur). Ses sources sont copiées dans [`docs/maquettes/refonte-interface/`](../../maquettes/refonte-interface/README.md). Elles font référence pour l'aspect ; les chiffres, noms et sauvegardes qu'on y voit sont des exemples.

## But

- **Un seul style pour tout le jeu.** Aujourd'hui, l'éditeur de carte et l'éditeur des races gardent l'ancien style, alors que les écrans des aventuriers suivent la nouvelle charte. Après ce palier, plus rien ne mélange les deux.
- **La carte reste la vedette.** Les panneaux se tiennent sur les bords, translucides, et se replient.
- **Chaque outil se trouve d'un coup d'œil** et se prend d'un clic.
- **Les messages ne bloquent plus** : plus de fenêtre « Information » à fermer ; succès, avertissements et erreurs arrivent sous l'horloge et attendent d'être lus.
- **Rien ne se perd** : toutes les fonctions et tous les raccourcis d'aujourd'hui restent disponibles.

## Hors périmètre du palier

- **Le fondu de brume** en bordure de carte : un palier à part, spécifié dans [La bordure du monde](../bordure/README.md).
- **Les versions des cartes** (faire des versions, les revoir, les publier) : un palier à part, à concevoir.
- **Le contenu** de la fiche d'un aventurier, du journal et du registre : il ne change pas (voir [Les aventuriers](../aventuriers/README.md)). Seule leur place à l'écran change.
- **Le contenu** de l'éditeur des races : mêmes réglages, mêmes pièces (voir [Les races](../races/README.md)). Seule sa mise en page change.
- **Les écrans qui n'existent pas encore** (Économie, Quêtes) : leur bouton est là, grisé.
- **Un menu principal, les options du jeu** (son, langue, taille du texte) : plus tard.

## Ce qui ferait échouer le palier

- **Une fonction de l'ancienne interface introuvable** dans la nouvelle, ou un raccourci qui ne marche plus.
- **Un mélange des deux styles** : un panneau, une fenêtre ou une liste restée dans l'ancien aspect.
- **Des panneaux qui gênent le travail sur la carte** : on doit toujours pouvoir les replier et peindre jusqu'au bord de l'écran.
- **Une erreur qui passe inaperçue** (un échec de sauvegarde qu'on ne voit pas), ou au contraire des messages qui couvrent la carte.
- **Du texte illisible** sur la carte, quelle que soit la couleur du sol en dessous.
- **Tout ce qui a été rejeté** : parchemin, ornements fantasy, polices à empattement, bulles de BD, texte flottant, lavis d'encre.

---

## La charte

Références : **Tiny Glade** (icônes au trait blanc, poignées rondes, tuiles aux couleurs sourdes, panneaux translucides) et **WareTrack** (cartes blanc cassé, ombres douces, typo sans empattement nette, pastilles de statut).

- **Panneaux de verre sombre** : tout ce qui reste à l'écran pendant qu'on travaille (barres, rail d'outils, réglages, calques, dock). Fond nuit translucide qui floute la carte derrière, fin liseré clair, coins très arrondis, ombre douce.
- **Cartes blanc cassé** : ce qui demande une lecture ou une décision (fenêtres, menu du monde, carte « ce qu'il cherche » de la fiche). Texte couleur encre, ombre portée douce.
- **Texte** : une seule famille sans empattement, nette. Blanc givré sur le verre, encre sur le blanc cassé. Les chiffres qui bougent (heure, compteurs, coordonnées) gardent une largeur fixe pour ne pas trembler.
- **Icônes** : au trait, sans remplissage, toutes du même trait, prises dans le jeu d'icônes **Keyline** (keylineicons.com, style « trait », coins arrondis). Cela vaut pour tout le jeu : l'éditeur, mais aussi la fiche, le journal et le registre des aventuriers, et l'œil et le cadenas des calques. Seules les **émotes** des bulles gardent leur dessin : ce sont des visages du monde du jeu, pas des boutons. La toile « Refonte de l'interface · icônes Keyline » montre l'icône de chaque bouton.
- **États** : le bouton actif prend un fond givré clair et son icône passe en sombre. Un bouton indisponible est pâli et dit pourquoi dans sa bulle d'aide.
- **Couleurs de statut**, toujours sourdes : **vert** (bien, réussi, activé), **rouge brique** (erreur, action qui détruit), **or** (avertissement, modifications non sauvegardées).
- **Contrôles** :
  - **puces** pour cocher plusieurs choix (blanc cassé quand cochées) ;
  - **segments** pour un choix parmi deux à quatre ;
  - **interrupteurs** pour activer/désactiver (verts quand actifs) ;
  - **curseurs** à poignée ronde blanche, la valeur écrite à droite du nom ;
  - **tuiles** de couleur pour les sols et les décors, la tuile choisie entourée d'un anneau clair.
- **Bulles d'aide** : chaque bouton qui n'est qu'une icône a une bulle au survol, avec son nom et son raccourci s'il en a un.
- **Mouvements** : courts et doux (un panneau qui s'ouvre, une carte qui arrive). Jamais de rebond.

## L'écran

```
┌──────────────────────────────────────────────────────────────────────────┐
│ [En ligne│Humeur│On se plaint]   (☾ Jour 3 · 21:40)(🔔 2)   [↶ ↷ │ • Val-Brumeux ▾] │
│                                  ┌ pile de messages ┐                    │
│                                  └──────────────────┘                    │
│   (contenu de la vue : Carte, Races ou Joueurs)                          │
│                                                                          │
│                                                x 1 204 · y 836  Bloc 3, 2  Zoom 100 %  60 i/s │
│           [ Carte │ Races │ Joueurs ┆ Économie  Quêtes ┆ Debug* ]       │
└──────────────────────────────────────────────────────────────────────────┘
```

\* en mode dev seulement.

### Ce qui est toujours là

- **En haut à gauche, la barre des chiffres** : En ligne, Humeur, On se plaint, comme au palier Aventuriers.
- **En haut au centre, l'horloge** : le jour et l'heure du jeu, une lune ou un soleil selon l'heure.
  - **Un clic sur l'horloge**, ou **Espace**, met en pause, comme aujourd'hui ; un second clic relance. En pause, l'horloge passe en blanc cassé et le signe **pause** remplace la lune ou le soleil.
  - **Dans la pastille de l'horloge, à droite de l'heure, un petit bouton Réglages** (icône de curseurs) ouvre les **réglages des joueurs** (joueurs à l'ouverture, patience générale) juste en dessous ; un second clic les referme.
- **Juste à droite de l'horloge, la cloche** : voir [Les messages](#les-messages).
- **En haut à droite, le monde** :
  - **Annuler** et **Rétablir** (Ctrl+Z, Ctrl+Y), pâlis quand il n'y a rien à annuler ou à rétablir ;
  - le **nom du monde**, précédé d'un point or quand des modifications ne sont pas sauvegardées ;
  - un clic sur le nom ouvre le **menu du monde**, une carte blanc cassé : **Nouveau monde** (Ctrl+N), **Charger un monde** (Ctrl+O), **Sauvegarder** (Ctrl+S), avec le raccourci écrit à droite. En bas du menu, une ligne dit où en est la sauvegarde (« Modifié il y a 4 min, pas encore sauvegardé », « Sauvegardé à 21:12 »).
- **En bas à droite, la barre d'état**, en texte nu sur la carte (avec une ombre pour rester lisible) : coordonnées sous la souris, bloc, zoom, images par seconde. Elle n'est là que dans la vue Carte.
- **En bas au centre, le dock des menus** (voir ci-dessous).

### Le dock des menus

- Trois vues : **Carte** (touche **C**), **Races** (touche **R**), **Joueurs** (touche **J**). Chaque bouton montre son icône, son nom en dessous et sa touche en petit dans un coin. La vue ouverte a le bouton givré.
- Après un séparateur, les menus des paliers à venir, **grisés**, avec une bulle qui dit quand ils arrivent : **Économie** (« Arrive avec l'économie »), **Quêtes** (« Arrive avec les quêtes »). D'autres s'ajouteront avec leurs paliers.
- En **mode dev** seulement (voir [Les outils de debug](../debug/README.md)), un dernier bouton **Debug** après un autre séparateur, avec une icône au trait. Il n'ouvre pas de vue : il ouvre et ferme le **panneau de debug** (en bas, à gauche de la colonne de droite, au-dessus de la barre d'état), et reste givré tant que le panneau est ouvert. La version publiée n'a ni ce bouton ni ce séparateur.
- La touche **R**, quand des décors sont sélectionnés dans la vue Carte, continue de les tourner (Maj+R dans l'autre sens) ; sans sélection, elle ouvre les races.

## La vue Carte

Disposition retenue (« B », 2026-12-06) : les outils en rail à gauche, leurs réglages juste à côté, les calques à droite.

### Le rail d'outils

Un rail vertical sur le bord gauche, sous la barre des chiffres. Les outils sont rangés par familles, séparées par un trait fin :

1. **Navigation** ;
2. **Débloquer un bloc**, **Générer un bloc** ;
3. **Pinceau**, **Gomme**, **Remplissage**, **Adoucir** ;
4. **Poser un décor**, **Pinceau de décor**, **Sélection** ;
5. **Mannequin** ;
6. **Calques** : ce dernier bouton n'est pas un outil, il ouvre ou ferme le panneau des calques et reste givré tant que le panneau est ouvert.

### Le panneau des réglages

- Il s'ouvre **à droite du rail**, en haut, pour l'outil choisi : son **nom**, **une phrase** qui dit comment s'en servir, puis ses réglages.
- Un petit bouton en haut à droite le **replie**. Choisir un outil, ou recliquer sur l'outil en cours, le rouvre.
- S'il est plus haut que l'écran, il défile.

| Outil | Phrase d'aide | Réglages |
|---|---|---|
| Navigation | Faites glisser la carte pour vous déplacer, molette pour zoomer. | interrupteur **Déplacement par les bords** |
| Débloquer un bloc | Cliquez un bloc verrouillé au bord du monde pour l'ouvrir. | segments « Un bloc débloqué s'ouvre » : **Océan** / **Généré** |
| Générer un bloc | Cliquez un bloc débloqué pour y générer un terrain. Cet outil n'a pas de réglage. | aucun |
| Pinceau | Peint le sol et ses détails. Sur l'eau, la terre monte tant que vous maintenez le clic. | **Sol** : tuiles de couleur des sols, « Aucun sol » compris, avec le nom du sol choisi ; **Détails** : puces, avec le nombre de détails choisis ; **Répartition** : Naturelle / Uniforme ; curseurs **Taille**, **Dureté**, **Force** ; **Vitesse de montée** (Lente, Moyenne, Rapide) et bandeau **En restant appuyé** |
| Gomme | Retire ce qui est choisi sous le pinceau. | puces **Sol**, **Détails**, **Décors**, **Sentiers naturels** (palier 2) ; curseurs **Taille**, **Dureté**, **Force** |
| Remplissage | Remplit une étendue de même sol. | **Sol** (sans « Aucun sol »), **Détails**, **Répartition** ; curseurs **Force**, **Seuil** |
| Adoucir | Fond les bords entre deux sols. | curseurs **Taille**, **Dureté**, **Force** |
| Rivière | Cliquez sur la carte pour poser des points. Glissez les points et leurs poignées pour dessiner le cours. | carte du **point choisi** (« Point 2 sur 4 ») : curseur **Largeur ici**, **Retirer ce point** ; **Couleur** de l'eau de la rivière choisie ; interrupteur **Dégager le décor** ; **Nouvelle rivière**, **Supprimer la rivière** (rouge brique) |
| Eau | Maintenez le clic pour creuser. Plus vous restez appuyé, plus l'eau est profonde. | segments **Creuser** / **Choisir le type**. Creuser : curseur **Taille**, **Vitesse de creusement**, interrupteur **Dégager le décor**. Choisir : un clic choisit une eau entière, puis son **Type** (Mer, Lac, Marais) et sa **Couleur** (cinq teintes) ; Échap ne choisit plus rien |
| Chemin | Cliquez pour poser des points, comme pour une rivière. Un pont apparaît là où le chemin croise une rivière. | segments **Sorte de chemin** : **Route** / **Sentier**, avec une phrase sur la sorte ; puis comme Rivière (**Nouveau chemin**, **Supprimer le chemin**) |
| Poser un décor | Cliquez pour poser un décor. | **Décors** : une tuile par type, avec le nom du type choisi ; **Couleur** : pastille de couleur et **Couleur naturelle** ; curseurs **Taille**, **Variation** |
| Pinceau de décor | Peint une étendue de décors. | comme Poser un décor, plus les curseurs **Taille du pinceau**, **Densité**, **Espacement** |
| Sélection | Glissez pour choisir des décors, Maj pour en ajouter. | le nombre de décors sélectionnés ; **Tourner** (−15°, +15°), **Réduire**, **Agrandir** ; **Recolorer**, **Couleur naturelle** ; **Supprimer la sélection** (rouge brique) |
| Mannequin | Cliquez sur la carte pour poser un mannequin de la race choisie. | puces des **races** du monde ; interrupteur **Foule** ; **Tout retirer** |

Un réglage d'aujourd'hui qui n'est pas dans ce tableau (par exemple la proportion de chaque type au pinceau de décor) **garde sa place** dans le panneau de son outil, dans le même style.

### Le panneau des calques

- **À droite**, sous le menu du monde. Le bouton **Calques** du rail l'ouvre et le ferme.
- Il garde toutes les fonctions du panneau actuel, dans la charte :
  - l'**arbre** des groupes et des calques, le calque actif surligné ;
  - sur chaque ligne, un **œil** (afficher/masquer) et un **cadenas** (verrouiller), au trait ;
  - **Nouveau calque**, **Nouveau groupe** en tête du panneau ;
  - l'**Opacité** du calque actif, en curseur ;
  - **Dupliquer**, **Fusionner vers le bas**, **Supprimer** en bas du panneau.

### Les aventuriers dans la vue Carte

- Ils restent visibles sur la carte, avec leurs bulles, et leur nom au survol.
- La vue Carte **n'affiche pas leur fiche** : les clics vont aux outils. La fiche s'ouvre dans la vue Joueurs.

## La vue Races

- La carte laisse la place à la **scène des personnages**, sur fond nuit. La barre des chiffres, l'horloge, la cloche, le monde et le dock restent en haut et en bas.
- **À gauche, la liste des races** : un petit portrait et le nom de chaque race, la race choisie surlignée. En dessous, les actions **Nouvelle race**, **Dupliquer**, **Aléatoire** (l'ancien « Race surprise ») et **Supprimer** (rouge brique, avec la fenêtre de confirmation).
- **Au centre, la scène** : la race choisie en grand, sa foule autour, et des personnages à leur taille réelle.
- **Sous la scène, une barre** : **Direction** (Face, Profil, Dos), **Animation** (Repos, Marche, Course, Interaction), **Vue** (Individus, Groupes), et **Retirer la foule**.
- **À droite, les réglages de la race** : le nom, les curseurs du **Corps** (la scène suit en direct), les **Couleurs** (huit au plus), puis les **pièces**, groupe par groupe, en puces.

## La vue Joueurs

- La carte reste en fond, un peu assombrie ; le rail d'outils, les réglages et les calques s'effacent.
- Le **registre des joueurs** s'ouvre à gauche, avec l'aspect déjà validé (`docs/maquettes/aventuriers-registre.html`), et la **fiche** de l'aventurier choisi à droite (`docs/maquettes/aventuriers-fiche.html`).
- Un clic sur un aventurier sur la carte ouvre sa fiche, comme au palier Aventuriers. **Échap** ferme la fiche, puis un second Échap ramène à la vue Carte.
- **J**, ou le bouton Joueurs, referme la vue et ramène à la vue précédente.

## Les fenêtres

- Les fenêtres sont des **cartes blanc cassé** posées au centre sur la carte assombrie : un titre, une croix pour fermer, le contenu, puis les boutons alignés à droite.
- Boutons : **Annuler** au trait ; l'action principale **pleine, foncée** ; une action qui détruit **pleine, rouge brique**. **Entrée** valide l'action principale, **Échap** annule.
- Les fenêtres du jeu :
  - **Nouveau monde** : **Nom**, **Graine** (vide : une graine au hasard), **Modèle** en deux cartes à choisir : **Exemple** (une grande île déjà peinte) et **Vierge** (un océan et une petite île). Boutons Annuler, **Créer le monde**.
  - **Charger un monde** : la liste des mondes sauvegardés, chacun avec son nom et la date de sa dernière sauvegarde, le plus récent en haut. Double-clic pour charger tout de suite. Boutons Annuler, **Charger**.
  - **Modifications non sauvegardées** : « Des modifications ne sont pas sauvegardées. Continuer quand même ? » Boutons Annuler, **Continuer**.
  - **Supprimer une race jouée** : le texte actuel (« 12 joueurs jouent cette race : ils quitteront le jeu. »). Boutons Annuler, **Supprimer** en rouge brique.
- **Un travail long** (un remplissage, par exemple) montre une petite carte de verre sombre au centre : ce qui se passe (« Remplissage en cours… »), une barre d'avancement avec le pourcentage, et **Annuler**.

## Les messages

Proposition retenue (2026-12-06) : la **pile de messages** sous l'horloge, avec la **cloche**.

- **Ce qui donne un message** :
  - **succès** (point vert) : monde sauvegardé, monde chargé ;
  - **avertissement** (point or) : monde chargé avec des avertissements ;
  - **erreur** (point rouge brique) : échec de la sauvegarde, monde impossible à charger, contenu du jeu mal lu au démarrage.
  - Ces messages remplacent la fenêtre « Information » d'aujourd'hui.
- **La cloche** : une pastille à droite de l'horloge, **de la même hauteur et du même verre** que l'horloge, avec une **icône de cloche**. S'il reste des messages **non vus**, leur **nombre** s'écrit à côté de la cloche, en rouge clair si l'un d'eux est une erreur. Sans message non vu, la cloche est seule.
- **La pile** : les messages non vus restent **empilés juste sous l'horloge**. On lit le **dernier** en entier (son point de couleur, son texte, son heure), et on devine le **bord des autres** derrière lui (deux au plus).
- **Un clic sur la pile ou sur la cloche** étale les messages en liste sous l'horloge, du plus récent au plus ancien. Ils sont alors **vus** : le nombre disparaît de la cloche, et la pile ne revient pas quand on referme la liste.
- La liste garde les **derniers messages**, même vus, pour qu'on puisse les relire depuis la cloche. Un bouton **Tout effacer** la vide.
- Un message qui a **des détails** (la liste des avertissements d'un chargement, par exemple) montre son titre, et ses détails quand on l'ouvre dans la liste.
- Quand les **réglages des joueurs** sont ouverts sous l'horloge, la pile se cache derrière eux et revient quand ils se referment.

## Les raccourcis

Rien ne change, sauf l'ajout de **C** et **R** pour le dock.

| Touche | Effet |
|---|---|
| C | Vue Carte |
| R | Vue Races (avec des décors sélectionnés : les tourner ; Maj+R dans l'autre sens) |
| J | Vue Joueurs (registre) |
| Espace | Pause de l'horloge |
| G | Grille des blocs |
| Ctrl+N, Ctrl+O, Ctrl+S | Nouveau monde, Charger un monde, Sauvegarder |
| Ctrl+Z, Ctrl+Y | Annuler, Rétablir |
| Échap | Fermer la fiche ou la fenêtre ouverte ; vider la sélection de décors |
| Suppr | Supprimer la sélection de décors |
| + et − | Agrandir, réduire la sélection de décors |

## Choix faits sans maquette (à relire)

Ces points n'étaient pas dans les maquettes ; ils sont écrits ici pour que l'utilisateur les corrige s'il le faut.

- La touche **R** garde la rotation de la sélection quand des décors sont sélectionnés, et ouvre les races sinon.
- Un clic sur l'**horloge** met en pause, comme aujourd'hui. Les réglages des joueurs s'ouvrent avec un petit bouton **Réglages** dans la pastille de l'horloge (la cloche prend la place de l'ancien bouton), et cachent la pile de messages le temps qu'ils sont ouverts. *Corrigé le 2026-12-07 : la première version disait à tort qu'un clic sur l'horloge ouvrait les réglages.*
- **En pause**, l'horloge passe en blanc cassé avec le signe pause, comme aujourd'hui (validé le 2026-12-07).
- Les icônes viennent de **Keyline**, dans tout le jeu, sauf les émotes des bulles (validé le 2026-12-07).
- La **vue Joueurs** efface le rail et les calques ; la vue Carte n'ouvre pas de fiche.
- **Échap** ferme aussi le registre (point mineur relevé au palier Aventuriers).
- Le bouton **Debug** (mode dev seulement, ajouté le 2026-12-07 avec les outils de debug) se place en dernier dans le dock, après un séparateur.
- La fenêtre **Charger un monde** montre le nom et la date de la dernière sauvegarde, sans aperçu de la carte (la maquette montre une vignette de couleur, qui reste un exemple).
- La liste des messages garde les derniers messages et a un bouton **Tout effacer**.
