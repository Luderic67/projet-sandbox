# Les races

*Palier « Races · apparence » : l'aspect des personnages et l'éditeur de races. Les règles des races (stats, bonus) viendront plus tard, en phase C. Les choix techniques sont dans les [ADR](../../adr/README.md), en particulier l'[ADR-0016](../../adr/2026-12-05-0016-personnages-assembles-de-pieces.md).*

## But

Le joueur **invente les peuples de son MMO**. Pour chacun, il règle une **race** dans un éditeur : sa taille, sa carrure, ses couleurs et les pièces qui le composent (oreilles, coiffures, cornes, queue…). Le jeu en tire ensuite des **individus au hasard**, dans les limites de leur race.

- **Chaque race est reconnaissable** au premier coup d'œil, même dans une foule et à la taille réelle de la carte.
- **Deux individus d'une même race ne sont jamais des clones** : couleurs, coiffure, détails et taille varient.
- **Tous les personnages appartiennent au même jeu** : même style, mêmes proportions, mêmes animations.
- **Plusieurs centaines de personnages** s'affichent en même temps sans perte de fluidité.

Ce palier prépare la phase B : les aventuriers qui peupleront le monde seront des individus de ces races.

## Hors périmètre du palier

- **Les règles des races** : stats, bonus et préférences arrivent avec la phase C.
- **L'équipement visible** (armes, armures, chapeaux) : il arrive avec la phase D. Ici, la tenue n'est qu'une couleur.
- **Les aventuriers qui vivent sur la carte** (déplacements, journée type) : phase B. Ici, seuls les mannequins posés à la main montrent des individus sur la carte.
- **La création des groupes par les aventuriers** : phase E (groupes et guildes). Ici, on ne fait que **l'affichage** d'un groupe.
- **L'import de pièces dessinées par le joueur** : plus tard.
- **Le passage des personnages derrière le décor** : à ce palier, un personnage passe toujours devant les arbres et les rochers. Le croisement avec le décor viendra avec les aventuriers.
- **Annuler et rétablir dans l'éditeur de races.**
- **Des poids par variante** : une variante cochée a la même chance que les autres.

## Ce qui ferait échouer le palier

- **Des races qu'on ne distingue pas** à la taille réelle de la carte.
- **Des foules de clones**.
- **Une perte de fluidité** avec quelques centaines de personnages animés à l'écran.
- **Des personnages flous ou pixelisés** quand on zoome au plus près.

---

## Le personnage

L'aspect de référence est celui de la maquette validée (copie dans `docs/maquettes/races-editeur.html`) et du catalogue des pièces (`docs/maquettes/races-catalogue.html`). Le style s'inspire d'une planche chibi fournie par l'auteur, mais **tous les dessins sont les nôtres**.

### Ce qui est commun à tous (le jeu)

- **Le style :** un **chibi au dessin lisse** : grosse tête ronde, petit corps, contour fin et sombre, joues roses, une ombre douce au sol. Le dessin reste net à tous les zooms, comme le décor.
- **Pas de bras.** Un personnage n'a que **des jambes, un torse et une tête**. C'est la signature du jeu.
- **L'échelle :** un individu de taille normale fait environ **22 unités** des pieds au sommet du crâne et **16 de large**, comme le mannequin actuel. Un buisson fait environ un individu de large, un grand arbre trois.
- **Quatre directions :** de face, de dos, de profil vers la droite et de profil vers la gauche. De dos, le visage disparaît et l'arrière des cheveux, les ailes et la queue passent devant. De profil, le visage se décale vers l'avant.
- **Quatre animations,** toutes sans bras :

  | Animation | Ce qu'on voit |
  |---|---|
  | **Repos** | une respiration lente : le corps monte et descend à peine |
  | **Marche** | les jambes se lèvent tour à tour, avec un léger rebond |
  | **Course** | des pas plus rapides et plus hauts, un rebond marqué, le buste penché en avant |
  | **Interaction** | le buste se penche vers l'avant puis se redresse avec un petit rebond, comme pour faire quelque chose |

  Les individus d'une foule ne sont jamais synchronisés : chacun a son propre décalage dans l'animation.
- **Le clignement :** au repos comme en mouvement, chaque individu cligne des yeux de temps en temps, à son rythme. Le clignement **disparaît quand on est très dézoomé**, là où on ne verrait plus les yeux (en dessous de 50 %).
- **Le repère au-dessus de la tête :** chaque individu a un point juste au-dessus du sommet de son crâne. Il suit la taille de l'individu et la taille de tête de sa race. Plus tard, les bulles d'humeur, les marqueurs de quête et les signaux de crise s'y accrocheront. Dans l'éditeur, une case « Montrer le repère » l'affiche sous la forme d'un petit losange.

### Les pièces (le catalogue)

Le jeu fournit un catalogue de **10 pièces**, chacune avec **au moins 5 variantes**. « Aucun » compte comme une variante : une race peut avoir des individus avec et sans cornes, par exemple.

| Pièce | Variantes | Couleur |
|---|---|---|
| **Yeux** | points, reflet, mi-clos, heureux, grands (couleur), fentes, lueur | propre à la variante (foncés, colorés, lumineux) |
| **Oreilles** | rondes, elfe, pointues courtes, lapin, chat, ours, nageoires | la peau |
| **Coiffure** | aucune, courte, mèche, chignon, longue, couettes, hérissée, crête | les cheveux |
| **Cornes** | aucune, bosses, droites, bélier, licorne, bois de cerf | propre à la variante (ivoire, bois) |
| **Queue** | aucune, pompon, chat, renard, lézard, diable | la peau ou les poils, selon la variante |
| **Bouche** | rien, sourire, défenses, crocs, bec, moustaches de chat | propre à la variante |
| **Nez / museau** | aucun, point, truffe, museau, groin, long nez | la peau |
| **Pilosité** | aucune, courte, longue, moustache, favoris | les cheveux |
| **Motifs de peau** | aucun, rousseur, taches, rayures, écailles, peinture, cicatrice | propre à la variante, ou une nuance de la peau |
| **Ailes** | aucune, plumes, chauve-souris, fée, dragonnet | propre à la variante |

La couleur exacte de chaque variante est celle du catalogue. Le catalogue vit dans un fichier de données : de nouvelles variantes pourront s'ajouter sans toucher au jeu.

### Ce que règle la race (le joueur)

| Réglage | Plage | Effet |
|---|---|---|
| **Nom** | texte non vide, unique dans le monde | affiché dans la liste |
| **Taille** | 70 à 140 % | la hauteur de tous les individus |
| **Carrure** | 70 à 140 % | la largeur du torse et l'écart des jambes |
| **Tête** | 80 à 125 % | la taille de la tête (et de tout ce qui s'y accroche) |
| **Écart de taille** | 0 à ± 20 % | jusqu'où la taille d'un individu s'écarte de celle de sa race |
| **Peaux** | 1 à 8 couleurs | la peau et ce qui en prend la couleur |
| **Cheveux / poils** | 1 à 8 couleurs | la coiffure, la pilosité, certaines queues |
| **Tenues** | 1 à 8 couleurs | le torse et les jambes |
| **Pièces** | pour chacune des 10 pièces, les variantes permises (au moins une) | ce que les individus peuvent porter |

- Une couleur se choisit avec un sélecteur, se modifie en cliquant sa pastille et se retire. La dernière couleur d'une palette ne peut pas être retirée.
- La dernière variante cochée d'une pièce ne peut pas être décochée.

### Ce que tire chaque individu (le hasard)

Un individu tire, dans les limites de sa race :
- **une couleur** dans chaque palette ;
- **une variante** parmi celles permises pour chacune des 10 pièces, chacune avec la même chance ;
- **sa taille**, dans l'écart de sa race ;
- **son décalage** dans les animations et son rythme de clignement.

**Un individu reste lui-même.** Il se résume à sa race et à un numéro : tant que la race ne change pas, il garde le même visage pour toujours, d'une partie à l'autre. Quand on modifie la race, seuls les traits touchés changent. Si on décoche la coiffure « longue », seuls les individus qui la portaient changent de coiffure, et leur couleur de peau ne bouge pas.

### Les groupes

Des personnages qui voyagent ensemble forment un **groupe de 1, 2 ou 3**.

- **Formation :**
  - **à deux**, ils marchent côte à côte, légèrement décalés ;
  - **à trois**, ils forment un triangle : un meneur devant, deux derrière.

  La formation tourne avec la direction du groupe. De dos, le meneur est devant, vers le haut de l'écran. De profil, ils se suivent en quinconce.
- **Repère commun :** un **anneau clair** au sol entoure les membres d'un groupe de deux ou trois. On voit ainsi qu'ils sont ensemble, même à 100 %. Une personne seule n'a pas d'anneau.
- Les membres d'un groupe peuvent être de races différentes.

---

## L'éditeur de races

Un onglet **« Races »** rejoint l'onglet **« Carte »**, en haut de l'écran. Passer d'un onglet à l'autre ne perd rien.

```
┌ Carte │ Races ───────────────────────────────────────────────────────────────┐
│ Races du monde  │  Direction [Face][Profil][Dos]                 │ Humains          │
│ ▸ Humains       │  Animation [Repos][Marche][Course][Interaction]│ Corps            │
│   Elfes         │                                                │  Taille ───●──   │
│   Orcs          │            (un individu à 600 %)               │  Carrure ──●──   │
│   Lapinins      │                                                │  Tête ────●──    │
│                 │   (12 individus à 200 %)                        │  Écart ─●────    │
│ [+ Race]        │                                                │ Couleurs         │
│ [Dupliquer]     │   (60 individus à 100 %)                        │  Peaux ■■■■ +    │
│ [Supprimer]     │                                                │  Cheveux ■■■ +   │
│ [Race surprise] │ [🎲 Retirer] Vue [Individus][Groupes] □ Repère │  Tenues ■■■■ +   │
│                 │                                                │ Pièces (10)      │
│                 │                                                │  Yeux: (points)… │
└─────────────────┴────────────────────────────────────────────────┴──────────────────┘
```

- **À gauche, les races du monde,** chacune avec un petit portrait :
  - **+ Race** crée une race neutre (celle des Humains) nommée « Nouvelle race » ;
  - **Dupliquer** copie la race choisie sous le nom « … (copie) » ;
  - **Supprimer** retire la race choisie après confirmation. Un monde garde au moins une race : la dernière ne se supprime pas, et le jeu le dit : « Un monde garde au moins une race. » ;
  - **Race surprise** crée une race entière au hasard, comme point de départ. Ses réglages de corps sont tirés dans leurs plages, et chaque palette reçoit 2 à 4 couleurs qui vont bien ensemble. Pour chaque pièce, 1 à 3 variantes sont permises. Elle s'appelle « Race surprise », numérotée si le nom est déjà pris.
- **Au centre, l'aperçu,** sur un fond d'herbe :
  - en haut, **un individu à 600 %** ; au milieu, **12 individus à 200 %** ; en bas, **60 individus à 100 %**, la taille réelle sur la carte ;
  - **Direction** et **Animation** s'appliquent au grand individu et aux 12. Les 60 du bas marchent, chacun dans sa direction ;
  - **🎲 Retirer** tire de nouveaux individus ;
  - **Vue « Groupes »** : en haut, un individu seul, un groupe de deux et un groupe de trois, dans la direction et l'animation choisies ; en bas, les 60 individus marchent en groupes de 1 à 3 avec leurs anneaux ;
  - **Repère** montre le point au-dessus de la tête.
- **À droite, les réglages** de la race choisie, dans l'ordre du tableau ci-dessus. Pour chaque pièce, on voit ses variantes en pastilles à cocher et le compte « 3 / 7 ».
- **Tout changement se voit aussitôt** dans l'aperçu, dans la liste et sur les mannequins de la carte.

## Les races du monde

- **Les races appartiennent au monde.** Elles sont sauvegardées avec lui et rechargées à l'identique.
- **Un nouveau monde** démarre avec **quatre races d'exemple**, qu'on garde, modifie ou supprime :

  | Race | Allure |
  |---|---|
  | **Humains** | taille et carrure normales, oreilles rondes, cinq coiffures, barbe ou moustache chez certains, taches de rousseur ou cicatrice chez quelques-uns |
  | **Elfes sylvains** | plus grands et plus fins, tête un peu plus petite, oreilles d'elfe, grands yeux colorés, cheveux longs et clairs, peau pâle tirant sur le vert, parfois une peinture de visage |
  | **Orcs** | carrure large, peau verte, défenses, oreilles pointues courtes, crête ou cheveux hérissés, nez en groin chez certains, bosses sur le front ou cicatrices chez d'autres |
  | **Lapinins** | petits, grosse tête, longues oreilles de lapin, queue en pompon, truffe, pelage clair ou brun, taches chez certains |

- **Un monde déjà sauvegardé** s'ouvre avec ces quatre races, sans autre changement.

## Le mannequin sur la carte

L'outil **Mannequin** sert à juger l'échelle du monde et le rendu des races sur le vrai terrain. Il pose désormais des **individus des races du monde**.

- **Le panneau** propose :
  - la **race** à poser (liste des races du monde) ;
  - **Un** : un clic pose un individu tiré au hasard ;
  - **Foule** : un clic pose **50 individus** en groupes de 1 à 3, répartis dans un cercle d'environ 200 unités autour du curseur, sans que deux groupes se chevauchent, et sur les blocs débloqués seulement ;
  - **Tout retirer** enlève tous les mannequins.
- Un clic sur un mannequin le retire, comme aujourd'hui. Pour un groupe, le clic retire tout le groupe.
- Les mannequins sont au repos, chaque groupe tourné dans une direction tirée au hasard.
- **Les mannequins suivent la race :** modifier ou supprimer une race se voit aussitôt sur la carte. Les mannequins d'une race supprimée disparaissent.
- Comme aujourd'hui, les mannequins **ne font pas partie du monde** : ils ne sont pas sauvegardés et disparaissent quand on change de monde.

---

**Le palier est atteint quand :**
- les 10 pièces existent avec toutes leurs variantes, dans les 4 directions, nettes à 600 % ;
- les 4 animations et le clignement fonctionnent sans bras, et le clignement s'efface quand on dézoome ;
- on peut créer, dupliquer, supprimer et tirer au hasard une race, et régler son corps, ses couleurs et ses pièces, avec un aperçu immédiat ;
- les quatre races d'exemple se distinguent du premier coup d'œil dans une foule à 100 % ;
- deux individus d'une même race diffèrent, et un même individu garde son visage après une sauvegarde et un rechargement ;
- les groupes de 1, 2 et 3 s'affichent en formation, avec leur anneau, dans l'éditeur et sur la carte ;
- le mannequin pose un individu ou une foule de 50 de la race choisie ;
- **500 personnages animés** à l'écran restent fluides (60 images par seconde sur la machine de référence), et on mesure aussi 2 000 ;
- un monde sauvegardé puis rechargé garde ses races à l'identique, et un monde plus ancien s'ouvre avec les quatre races d'exemple.
