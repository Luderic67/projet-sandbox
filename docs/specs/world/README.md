# Le monde

*Phase A : paliers 0 à 3. Les choix techniques sont dans les [ADR](../../adr/README.md).*

## But

Le joueur **crée et façonne un monde plat** :

- il peint les sols ;
- il trace des rivières, peint des lacs et dessine des routes ;
- il place et disperse du décor (arbres, buissons, rochers) ;
- il sauvegarde son monde et le recharge.

L'édition est **libre, comme de la peinture** : aucune grille n'est visible sur le terrain peint. Une fine grille de repère ne se montre que sur l'espace encore vierge, ou à la demande. Le monde est découpé en **blocs** qu'on débloque au fil de la partie. Dès cette phase, le rendu ressemble à la référence visuelle de la [vision](../vision/README.md#référence-visuelle), même si les assets restent provisoires.

## Hors périmètre de la phase A

- **Le relief** : la carte est plate.
- **Les bâtiments et les zones.**
- **Les aventuriers, les monstres** et toute simulation.
- **Les coûts** : débloquer un bloc, peindre ou poser du décor est gratuit.
- **L'import d'assets** par le joueur.
- **Les assets définitifs.**
- **La génération automatique** des rivières et des routes : elles se tracent à la main.

## Ce qui ferait échouer la phase A

- **Une grille ou des carreaux perceptibles sur le terrain peint**, ou une couture visible entre deux blocs. La grille de repère de l'espace vierge n'en fait pas partie.
- **Un rendu enfantin** ou coloré façon « tycoon ».
- **Une sauvegarde illisible** : les fichiers d'un monde doivent pouvoir s'ouvrir et se modifier hors du jeu.

---

## Monde et blocs (palier 0)

*Depuis le palier eau et îles, un bloc vierge n'est plus une ardoise mais un océan profond : voir [L'océan remplace l'ardoise](#locéan-remplace-lardoise).*

- **Taille :** un monde fait au plus **16 × 16 blocs**. Un bloc est assez grand pour contenir un village, ses abords et un bout de forêt.
- **Au départ**, **4 × 4 blocs** sont débloqués, au centre. Ce sont des espaces de jeu vierges.
- **Les blocs verrouillés ne contiennent rien.** Ils s'affichent comme un **vide sombre**, sans terrain, semé de **points pâles**, et le terrain se perd dans une **brume froide** : voir [La bordure du monde](../bordure/README.md). On ne peut pas les modifier. On voit ainsi les limites du monde et l'espace qui reste à conquérir.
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

### Les sols

*Au palier 1c, la liste des sols et leur aspect changent : voir [Sols et détails enrichis](#sols-et-détails-enrichis-palier-1c).*

- **Types de sol de départ :** l'espace vierge (ardoise), herbe, terre, roche, sable, boue, neige.
  - Leur nombre n'est **pas limité**, et de nouveaux types pourront s'ajouter sans toucher au jeu.
  - Chaque type a son **grain** propre, dans l'esprit « texturé peint » validé sur maquette : nuances de prairie et touffes pour l'herbe, cailloux pour la terre, fissures pour la roche, grain fin pour le sable… Ce grain est calculé : aucun motif ne se répète en carreaux.
  - Un **même bloc** peut mêler jusqu'à **8 types** réellement présents, espace vierge compris. Un type entièrement recouvert ne compte plus. Si un outil (pinceau, remplissage, adoucissement, génération) a besoin d'un 9e type dans un bloc, ce bloc est laissé tel quel et le jeu prévient une fois : « Ce bloc contient déjà 8 types de sol. Retirez-en un pour en peindre un nouveau. » Les autres blocs touchés par la même action sont modifiés normalement.
- **Transitions entre sols :** elles sont **fondues et irrégulières**, jamais en ligne droite ni en carreaux.
- **La grille de repère :** elle reste visible sur l'espace vierge et **disparaît sous la peinture**. La touche **G** la réaffiche par-dessus tout le terrain, peint ou non, puis la masque à nouveau.

### Les outils

*Au palier 1b, ces outils travaillent sur le calque actif, et la gomme rend transparent au lieu de repeindre l'ardoise : voir [Calques et détails](#calques-et-détails-palier-1b).*

- **Pinceau de sol :**
  - réglages : **type de sol**, **taille**, **dureté** (bord net ou flou) et **force** (de l'effleurement à la couverture totale) ;
  - un cercle suit le curseur et montre la taille du pinceau ;
  - le résultat s'affiche pendant qu'on peint ;
  - le pinceau traverse les frontières entre blocs sans qu'on les remarque, et ne peint rien sur les blocs verrouillés.
- **Gomme :** c'est le pinceau avec l'espace vierge comme sol. On retrouve l'ardoise et sa grille.
- **Remplissage :** un clic remplace le sol dominant d'une zone continue par le sol choisi. Un **seuil** règle ce qui compte comme « la même zone ». Les bords de la zone gardent leurs transitions douces. Un grand remplissage affiche une **barre de progression** et peut être **annulé** en cours de route ; on ne peut pas éditer pendant ce temps.
- **Adoucissement :** il lisse les transitions sous le pinceau, avec les mêmes réglages de taille et de force.
- **Générer un bloc :** un clic sur un bloc débloqué remplace tout son sol par un terrain généré.
- **Mannequin :** un clic pose un personnage à la taille d'un aventurier moyen, pour juger l'échelle du monde ; un clic sur un mannequin le retire. Un mannequin fantôme suit le curseur. Les mannequins sont une aide d'édition : ils ne sont pas sauvegardés et disparaissent quand on change de monde.
- **Annuler et rétablir** : trait par trait, sur au moins 50 étapes. Un remplissage ou une génération compte pour une étape.

### Le terrain généré

- **Un monde neuf démarre vierge** : les 4 × 4 blocs de départ sont en ardoise.
- Le terrain généré apparaît à deux occasions :
  - **au déblocage**, si l'outil « Débloquer » est réglé sur « Généré » plutôt que « Vierge » ;
  - avec l'outil **« Générer un bloc »**, sur un bloc déjà débloqué.
- Il donne une **répartition naturelle** des sols : prairie nuancée, plaques de terre, affleurements rocheux, quelques flaques de boue. Le joueur la retouche ensuite à la main.
- **La même graine redonne le même terrain**, quel que soit l'ordre dans lequel on débloque les blocs.
- **Raccord avec les voisins :** un bloc généré se raccorde en douceur à chacun de ses voisins.
  - **Voisin vierge ou verrouillé :** le terrain **s'estompe vers l'ardoise** sur une courte bande le long de la frontière, sans bord droit.
  - **Voisin généré, jamais retouché :** aucune bande. Les deux terrains se prolongent l'un dans l'autre comme s'ils avaient été générés d'un seul tenant. Générer un bloc à côté d'un bloc généré efface donc sa bande vers l'ardoise.
  - **Voisin retouché à la main :** le terrain généré se fond vers ce que le joueur a peint. Le voisin, lui, n'est jamais modifié.
  - Un bloc généré reste « intact » tant qu'aucun outil ne l'a modifié. Dès qu'on y peint, il est traité comme un bloc retouché à la main, et ses bandes restent telles quelles.
- Le résultat final ne dépend que de la graine et de l'état des blocs, jamais de l'ordre dans lequel on les a générés.

**Le palier est atteint quand :**
- on peut peindre une prairie nuancée avec des plaques de terre et des transitions douces, comme sur la maquette v2 ;
- sur le terrain peint, aucune grille ni couture entre blocs n'est visible, à aucun niveau de zoom (la grille de repère ne revient qu'avec G) ;
- la peinture reste fluide, même avec le plus gros pinceau ;
- annuler et rétablir restaurent exactement l'état précédent ;
- la même graine redonne le même terrain ;
- un monde sauvegardé puis rechargé garde sa peinture à l'identique.

## Calques et détails (palier 1b)

Le paysage se construit en **calques empilés**, comme dans un logiciel de dessin. Sur chaque calque, on peint des sols et des **détails** : petites herbes, fleurs, cailloux. Le décor (arbres, buissons, rochers) viendra au palier 3, posé lui aussi sur les calques : voir [Le décor et les calques](#le-décor-et-les-calques).

### Les calques

- **Un calque couvre tout le monde.** Il est transparent partout où l'on n'a rien peint. On voit chaque calque par-dessus ceux du dessous ; l'ardoise apparaît là où aucun calque visible ne couvre le sol.
- **Contenu libre :** un calque peut porter n'importe quel mélange de sols et de détails.
- **Nombre libre :** le joueur en crée autant qu'il veut.
- **Panneau des calques :** une liste, du calque du dessus à celui du dessous. Pour chaque calque :
  - un **nom**, modifiable ;
  - un œil pour le **cacher** ou le montrer ;
  - un cadenas pour le **verrouiller** ;
  - une **opacité**, de 0 à 100 %.
- **Actions :** créer, dupliquer, supprimer, réordonner par glisser-déposer, **fusionner avec le calque du dessous**, et ranger des calques dans des **dossiers**. Un dossier se cache, se verrouille et se replie d'un coup.
- **Calque actif :** il est toujours mis en évidence dans le panneau. Tous les outils travaillent sur lui seul.
- **Calque caché ou verrouillé :** on ne peut pas y peindre. Le jeu le dit une fois : « Ce calque est caché » ou « Ce calque est verrouillé ». Un calque verrouillé ne peut pas non plus être supprimé ni fusionné ; on peut le cacher et le déplacer dans la liste. La fusion est aussi refusée quand l'un des deux calques est caché, car l'apparence changerait : « Fusion impossible : un des deux calques est caché. »
- **Aucun calque :** si le joueur peint alors qu'il n'existe aucun calque, un « Calque 1 » est créé automatiquement.
- **Annuler et rétablir** couvrent aussi toutes les actions sur les calques (création, suppression, ordre, fusion, nom, visibilité, verrou, opacité).
- **Fluidité :** peindre reste fluide quel que soit le nombre de calques, et l'affichage du monde ne ralentit pas quand il y en a beaucoup.

### Les outils sur les calques

- **Pinceau de sol :** il peint le sol choisi sur le calque actif. L'ardoise n'est plus un sol qu'on peint : c'est le fond.
- **Gomme :** elle rend le calque actif **transparent** sous le pinceau. On retrouve ce qu'il y a dessous, ou l'ardoise si rien ne couvre. Elle efface ce qui est coché : le sol, chaque sorte de détail, ou tout.
- **Remplissage, adoucissement :** ils ne lisent et ne modifient que le calque actif. Pour le remplissage, « transparent » compte comme une couleur de plus : remplir dans le vide d'un calque le peint là où il était transparent.
- **Générer :** au déblocage en mode « Généré », ou avec l'outil « Générer un bloc », le terrain naturel est posé **sur le calque actif**. Ses bandes de raccord s'estompent vers la **transparence** du calque (et non plus vers l'ardoise) quand le bloc voisin n'y porte rien. On peut ainsi relancer ou retoucher un terrain généré sans toucher aux autres calques.
- **La grille de repère** se voit là où l'ardoise est visible, et partout avec G, comme avant.

### Les détails

- **Sortes de détails au départ :** petites herbes, fleurs, petits cailloux. D'autres pourront s'ajouter sans toucher au jeu.
- **Aspect :** celui validé sur maquette.
  - **Petites herbes :** minuscules pousses de quelques brins, penchées par le vent.
  - **Fleurs :** cinq pétales et un cœur jaune ; chaque îlot a surtout une espèce (blanche, jaune, mauve ou bleue).
  - **Cailloux :** galets gris-beige de tailles variées, éclairés en haut à gauche, avec une ombre.
- **Fixes et non modifiables un par un :** on règle où ils poussent et en quelle quantité, pas leur position exacte. Ils ne bougent pas. Ils s'effacent doucement quand on dézoome, pour ne pas faire de bruit à l'écran.
- **Peindre des détails :** dans les réglages du pinceau, on coche les détails voulus.
  - Avec un sol choisi, le pinceau peint le sol **et** les détails cochés en même temps (par exemple de l'herbe avec fleurs et cailloux).
  - Avec « aucun sol », il ne peint que les détails cochés, par-dessus ce qui est déjà là.
  - La **force** règle la quantité de détails visée : repasser à 30 % monte jusqu'à 30 %, pas au-delà, et ne réduit jamais une zone plus fournie (c'est le rôle de la gomme).
  - Le remplissage applique aussi les détails cochés. Générer remplace tout le contenu du calque actif dans le bloc, détails compris.
  - **Repeindre un sol sans détail coché** sur un calque ne touche pas les détails déjà posés sur ce même calque : seuls le pinceau avec détails cochés et la gomme les modifient.
- **Les îlots sont fixés sur la carte :** ils ne dépendent que de l'endroit, comme le grain des sols. Repeindre au même endroit redonne les mêmes îlots ; pour remplir un trou entre deux îlots, on passe en répartition uniforme.
- **Répartition**, au choix sur le pinceau :
  - **Naturelle** (par défaut) : dans la zone peinte, les détails poussent en **îlots** irréguliers, avec de grands espaces nus, comme sur la maquette ;
  - **Uniforme** : ils remplissent régulièrement toute la zone peinte, pour les joueurs qui veulent dessiner eux-mêmes leurs motifs.
- **Les détails appartiennent à la surface :** un sol peint sur un calque du dessus recouvre aussi les détails des calques du dessous, dans la même mesure qu'il recouvre leur sol.
- **Un calque de détails seuls** (sans sol) montre ses détails par-dessus les calques du dessous. Si deux calques portent la même sorte de détail au même endroit, c'est le plus fourni qui se voit.
- **L'herbe elle-même évolue** vers la base de la maquette validée : touffes irrégulières, zones plus sèches ou plus drues, fines irrégularités.

### Les modèles de départ

- En ouvrant l'édition d'un nouveau monde, le joueur choisit :
  - **un modèle d'exemple** : une petite carte déjà peinte sur quelques calques nommés (par exemple « Terrain », « Chemins », « Fleurs »), pour comprendre le système ;
  - **un modèle vierge** : aucun calque, rien que l'ardoise.

### Les mondes du palier 1

- Un monde sauvegardé au palier 1 s'ouvre avec **un seul calque**, « Terrain », qui contient toute sa peinture. L'ardoise peinte y devient de la transparence : à l'écran, rien ne change.

**Le palier est atteint quand :**
- on peut recréer la prairie de la maquette des détails (herbe, îlots d'herbes, de fleurs et de cailloux) en peignant sur plusieurs calques ;
- gommer un calque fait réapparaître exactement ce qu'il y a dessous ;
- cacher, verrouiller, réordonner, fusionner et supprimer des calques fonctionnent, et tout s'annule ;
- la peinture reste fluide avec 20 calques superposés au même endroit, et l'affichage ne ralentit pas avec le nombre de calques ;
- un monde sauvegardé puis rechargé garde ses calques et ses détails à l'identique ;
- un monde du palier 1 s'ouvre sans changement visible.

## Sols et détails enrichis (palier 1c)

Chaque sol gagne un aspect propre, plus riche, et la liste des détails s'agrandit. **Tout détail peut se peindre sur n'importe quel sol.** Les traces au sol (pas, ornières, fissures…) **s'adaptent au sol** qui les reçoit : il n'existe pas de « pas dans la neige » ni de « pas dans la boue », seulement des pas, que chaque sol reçoit à sa façon.

L'aspect de référence est celui validé sur maquette, sol par sol (copies dans `docs/maquettes/sols/`).

### Les sols

Les types de sol deviennent :

| Sol | Aspect |
|---|---|
| **Herbe** | inchangée (prairie du palier 1b) |
| **Terre battue** | terre tassée par le passage, zones plus foulées, grains et petits cailloux |
| **Terre craquelée** | terre sèche découpée en plaques par des fentes, bords légèrement relevés |
| **Roche** | grandes dalles aux joints qui s'estompent, arêtes éclairées, petits creux |
| **Sable ridé** | rides parallèles qui ondulent, ombre derrière chaque ride, grandes ombres de dunes de loin |
| **Sable fin** | clair et presque lisse, traînées dans le sens du vent, grains colorés, plages humides plus foncées |
| **Boue retournée** | boue brassée : bourrelets et sillons emmêlés, creux sombres et mouillés |
| **Boue argileuse** | gris-ocre, lisse, traînées glissantes ; elle s'éclaircit et se fend là où elle sèche |
| **Neige poudreuse** | douces bosses aux ombres bleutées, cristaux qui scintillent |
| **Neige soufflée** | vagues sculptées par le vent, ombre bleue derrière chaque crête |
| **Neige tassée** | neige damée un peu grise, avec des plaques de verglas bleu-gris brillantes |

- Les anciens types « Terre », « Sable », « Boue » et « Neige » d'un monde déjà peint deviennent respectivement Terre battue, Sable fin, Boue retournée et Neige poudreuse. Leur aspect change (c'est le but), leur place sur la carte non.
- Les règles du palier 1 restent : 8 types au plus dans un même bloc, transitions fondues et irrégulières, aucun motif répété.

### Le catalogue des détails

| Famille | Détails |
|---|---|
| **Plantes** | petites herbes, fleurs, herbes sèches, herbes des dunes, mousse, racines, algues séchées |
| **Objets posés** | cailloux, gravillons, galets polis, blocs de pierre, coquillages, bois flotté, feuilles mortes |
| **Traces au sol** | pas, sabots, ornières de charrette, traces d'animaux, fractures, fissures |
| **Eau et glace** | flaques, plaques de glace |

- **Aspect :** celui des maquettes. Les détails restent fixes, s'estompent quand on dézoome, et se peignent comme au palier 1b (cochés sur le pinceau, force = quantité visée, répartition naturelle ou uniforme).
- **Les plantes et les objets** gardent leurs couleurs sur tous les sols. Seule leur ombre prend la teinte du sol (bleutée sur la neige).
- **Les feuilles mortes** se gorgent d'eau sur la boue : elles y paraissent plus sombres et collées. Il n'y a pas de détail « feuilles détrempées » à part.
- **Les flaques** reflètent le ciel. **Les plaques de glace** sont des flaques gelées, lisses et fêlées, avec un bord de givre.
- **Limite :** un même bloc peut contenir jusqu'à **8 sortes de détails** sur un même calque. Si le pinceau en demande une 9e, ce bloc est laissé tel quel et le jeu prévient une fois : « Ce bloc contient déjà 8 sortes de détails sur ce calque. Gommez-en une pour en peindre une nouvelle. » Si l'empilement des calques en montre plus de 8 au même bloc, les 8 plus présentes s'affichent et le jeu prévient une fois.
- De nouveaux détails pourront s'ajouter sans toucher au jeu, tant qu'ils reprennent un dessin existant.

### Les traces s'adaptent au sol

Une trace est dessinée une seule fois ; c'est le sol qui la reçoit qui décide de son allure. Chaque sol dit :
- **la profondeur** des creux ;
- **la couleur de l'ombre** au fond (brun chaud sur la terre, bleu sur la neige…) ;
- **la netteté des bords** (nets sur la neige et la terre, flous sur le sable qui s'effondre) ;
- **le bourrelet** repoussé autour ;
- **l'eau** : sur la boue, une partie des pas et des tronçons d'ornière se remplit d'eau qui reflète le ciel.

| Sol | Ce qu'on voit |
|---|---|
| Terre | creux nets et peu profonds, ombre brun chaud, petit bourrelet |
| Boue | creux profonds, gros bourrelet, eau au fond d'environ un creux sur deux |
| Sable | creux doux aux bords flous |
| Neige | creux profonds aux bords nets, ombre bleue d'un côté, paroi éclairée de l'autre |

Le comportement des autres sols se règle de la même façon. Un sol ajouté plus tard n'a qu'à donner ces cinq réglages.

### Les traces qui suivent le pinceau

- **Les pas, les sabots et les ornières suivent le sens du trait :** on les dessine comme un chemin. Les ornières sont deux sillons continus au même écartement, les pas alternent gauche et droite à intervalle régulier, les sabots se suivent le long du trait.
- La piste est **centrée sur le trait**. Un pinceau plus large que la piste laisse la place autour, un pinceau plus étroit la coupe.
- La **quantité** dit combien le chemin est usé : plus de passages parallèles (ornières doublées, pistes de pas côte à côte).
- **Au croisement de deux traits, le dernier peint l'emporte** : une seule paire d'ornières passe au carrefour. Pour un beau carrefour, on le peint à part ou sur un autre calque.
- Les traces d'animaux, les fractures et les fissures ne suivent pas le trait : elles serpentent d'elles-mêmes dans la zone peinte.
- Les routes tracées du palier 2 auront leurs propres ornières ; ce détail sert aux chemins peints à la main.

**Le palier est atteint quand :**
- chaque sol ressemble à sa maquette validée, sans couture entre blocs ni motif répété ;
- chaque détail du catalogue se peint sur chaque sol, et les traces changent d'allure selon le sol comme sur la maquette des traces ;
- un chemin peint au pinceau avec ornières, pas ou sabots garde des traces continues et dans le sens du trait, y compris à travers les frontières de blocs ;
- la peinture reste aussi fluide qu'au palier 1b, et l'affichage ne ralentit pas avec le nombre de sortes de détails ;
- un monde des paliers 1 et 1b s'ouvre avec ses sols convertis et ses détails intacts ;
- un monde sauvegardé puis rechargé garde ses sols, ses détails et ses traces à l'identique.

## Eau et chemins (palier 2)

*Maquettes validées le 2026-12-09 : [toile « Palier 2 · eau et chemins »](https://claude.ai/artifact/DZrvwmPgPpuqA7hsScSH2P), sources dans `docs/maquettes/eau-chemins/`. Elles font référence pour l'aspect de l'eau, des chemins, des ponts, des poignées et des sentiers naturels.*

Le joueur trace des **rivières** et des **chemins**, et peint des **lacs**. Les aventuriers ne traversent pas l'eau : ils passent par les ponts. En marchant, ils usent le sol, et des **sentiers naturels** naissent là où ils passent souvent.

### Ce qui ferait échouer le palier

- **Des aventuriers qui marchent en file indienne**, l'un derrière l'autre, ou tous pile au milieu du chemin.
- **Un tracé qui se voit comme une suite de segments** ou de carreaux, ou qui se coupe à la frontière d'un bloc.
- **Une eau de dessin animé** : bleu vif, vagues dessinées, contour noir épais.
- **Des sentiers naturels qui couvrent toute la carte**, ou qui apparaissent dès les premières minutes.

### Les trois outils

Ils se rangent dans le rail entre les outils des sols et ceux du décor : **Rivière**, **Lac**, **Chemin**. Comme les autres outils, ils travaillent sur le **calque actif** ; un calque caché ou verrouillé refuse avec le même message qu'ailleurs. Comme le décor, l'eau et les chemins d'un calque caché **comptent toujours** pour les aventuriers : cacher un calque est un confort d'édition, pas un changement du monde.

### Tracer une rivière ou un chemin

- **Poser des points :** un clic sur la carte ajoute un point au bout du tracé choisi. Sans tracé choisi, le clic en commence un nouveau. Le tracé suit une courbe douce d'un point à l'autre.
- **Choisir :** un clic sur une rivière (avec l'outil Rivière) ou sur un chemin (avec l'outil Chemin) le choisit et montre ses points. **Échap** ne choisit plus rien : le prochain clic commence un nouveau tracé. Les boutons **« Nouvelle rivière »** et **« Nouveau chemin »** font de même.
- **Les poignées**, au style de la maquette :
  - les **points**, ronds et blancs. Le point choisi est plus gros, cerclé de blanc ;
  - au point choisi, deux **poignées de courbure** (petits ronds reliés au point par un trait) règlent la courbe ;
  - au point choisi, deux **poignées de largeur** (petites barres de part et d'autre du tracé) règlent la largeur à cet endroit. La largeur varie en douceur d'un point à l'autre.
  - On les fait glisser ; le tracé, ses ponts et le décor dégagé suivent **en direct**.
- **Insérer un point :** un clic sur le tracé choisi, entre deux points, y ajoute un point.
- **Retirer :** **Suppr** (ou « Retirer ce point ») retire le point choisi. Un tracé garde au moins deux points ; pour l'enlever en entier, on utilise « Supprimer la rivière » ou « Supprimer le chemin ».
- **Réglages de l'outil :** le point choisi et sa **largeur**, l'interrupteur **Dégager le décor**, les boutons Nouveau et Supprimer. L'outil Chemin a en plus la **sorte** du chemin : **Route** ou **Sentier**. Changer la sorte change le tracé choisi, ou le prochain tracé quand rien n'est choisi.
- Les tracés **traversent les blocs** sans couture. La partie d'un tracé qui passe sur un bloc verrouillé ne se dessine pas et n'existe pas pour les aventuriers ; elle apparaît quand le bloc est débloqué.
- Une barre en haut de l'écran rappelle les gestes de l'outil (clic, glisser, Suppr, Ctrl+Z).

### Peindre un lac

*Au palier eau et îles, l'outil Lac devient l'outil **Eau**, qui creuse le sol : voir [L'outil Eau](#loutil-eau).*

- Le **pinceau du lac** peint l'eau ; **« Retirer »** la retire. Un seul réglage : la **taille** du pinceau.
- L'eau d'un lac est plus **profonde loin de ses rives**. Deux coups de pinceau qui se touchent forment un seul lac.

### L'aspect

- **L'eau** (rivières et lacs, comme sur la maquette) : sombre au centre, plus claire vers les bords, une **berge boueuse** en fondu, de légers reflets du ciel. Couleurs sourdes, bleu-vert grisé.
- **La route** : large, en terre battue, avec **deux ornières** et du gravier ; ses bords se fondent dans l'herbe.
- **Le sentier** : étroit, terre tassée plus claire, sans ornières, aux bords très fondus.
- **L'ordre :** l'eau et les chemins se dessinent **par-dessus tous les sols**, sous le décor et les aventuriers. Les chemins passent sous l'eau ; les ponts passent sur l'eau.

### Les raccords

- **Un chemin qui croise une rivière** reçoit un **pont**, tout seul, posé dans le sens du chemin et assez long pour enjamber la rivière à cet endroit :
  - sur une **route**, un **pont de pierre** à parapets ;
  - sur un **sentier**, une **passerelle de planches** étroite.
- **Pas de pont sur un lac** : un chemin qui entre dans un lac s'interrompt sous l'eau, et on fait le tour.
- **Deux chemins qui se croisent** se fondent en un seul carrefour (bords, terre et ornières mêlés), qu'ils soient routes ou sentiers.
- **Une rivière qui se jette dans un lac** rejoint sa rive : même eau, même berge, sans joint.

### Le décor

- **Pas de décor sur l'eau, sur un chemin ou sur un pont.** Le pinceau de décor saute ces endroits ; la pose au clic y est refusée : « Pas de décor sur l'eau ni sur un chemin. »
- **Dégager le décor :** tracer ou modifier une rivière ou un chemin, ou peindre un lac, **retire le décor** qui se trouve dessous, sur tous les calques. L'interrupteur est activé par défaut. Désactivé, le décor reste en place (le joueur l'assume). Un seul **Ctrl+Z** remet à la fois le tracé et le décor.
- Pendant qu'on fait glisser une poignée, le décor dégagé suit le tracé ; il ne disparaît pour de bon qu'au lâcher.

### Les sentiers naturels

- **Chaque pas use le sol.** Là où les aventuriers passent souvent, l'herbe s'efface peu à peu et laisse une terre tassée : un **sentier naturel** se dessine. Le sentier s'élargit un peu là où le passage est fort.
- **Il faut du temps :** un sentier net demande **plusieurs jours de jeu** de passages réguliers. Quelques allers et retours ne laissent presque rien.
- **Il repousse :** un sentier qu'on n'emprunte plus pâlit, puis disparaît en **une à deux semaines de jeu**.
- **L'aspect** est celui de la planche des sentiers naturels : bords irréguliers, terre plus ou moins marquée selon l'usure, aucun contour.
- Le sol des **routes et sentiers tracés** et de l'eau ne s'use pas.
- **La gomme** a une puce de plus, **« Sentiers naturels »**, qui efface l'usure sous le pinceau. C'est la seule façon pour le joueur d'y toucher : il ne les dessine pas.
- Les sentiers naturels apparaissent aussi sur les blocs générés, dès que des aventuriers y passent.

### Sauvegarde

Un monde rechargé garde ses rivières, ses lacs, ses chemins, leurs ponts et l'usure du sol, à l'identique. Un monde des paliers précédents s'ouvre sans eau ni chemin tracé, et sans usure.

**Le palier est atteint quand :**

- on peut reproduire la rivière, le pont et la route de la maquette v2 ;
- tracer, courber, élargir, insérer et retirer des points se fait au geste, en direct, et s'annule d'un seul Ctrl+Z ;
- les aventuriers ne traversent jamais l'eau, passent par les ponts, préfèrent les chemins sans y marcher en file ;
- après quelques jours de jeu accéléré, des sentiers naturels relient les lieux fréquentés, et ils repoussent quand plus personne n'y passe ;
- l'affichage reste aussi fluide qu'avant, avec des dizaines de tracés et des aventuriers en marche.

## Eau et îles

*Maquettes validées le 2026-12-10 : [toile « Palier · eau et îles »](https://claude.ai/artifact/WNyn6cimyf9EWhGwi4EskB), sources dans `docs/maquettes/eau-iles/`. Elles font référence pour l'aspect de l'océan, des plages, de l'île qui émerge et des types d'eau.*

Ce palier prolonge l'eau du palier 2. Le monde n'est plus posé sur une ardoise : **il sort d'un océan**. Le joueur fait émerger ses îles en peignant le sol, creuse ses lacs avec un seul outil d'eau, puis donne à chaque eau un **type** (mer, lac, marais) et une **couleur**.

### Ce qui ferait échouer le palier

- **Une eau de dessin animé** : bleu vif, vagues dessinées en traits épais, écume en boudins blancs. Le style reste celui du monde : sourd, peint, sobre.
- **Une côte en escalier** ou en carreaux, ou qui se coupe à la frontière d'un bloc.
- **Des types d'eau qui se ressemblent** : on doit reconnaître une mer, un lac, un marais et une rivière sans lire leur nom.
- **Une terre qui apparaît d'un coup** au lieu de monter peu à peu.

### L'océan remplace l'ardoise

- **Un bloc débloqué en « Vierge » est un océan profond.** Il n'y a plus d'ardoise ni de grille fine sur l'espace de jeu. L'outil Débloquer propose **Océan** ou **Généré**.
- **Le vide autour du monde ne change pas** ([La bordure du monde](../bordure/README.md)) : l'océan se perd dans la brume au bord des blocs débloqués, comme le terrain aujourd'hui.
- **La touche G** montre toujours la grille de repère par-dessus tout, eau comprise.

### Faire sortir la terre

- **Le pinceau de sol fait monter la terre.** Tant que le joueur maintient le clic, le sol monte sous le pinceau, plus vite au centre qu'au bord :
  1. l'eau profonde devient un **haut-fond** plus clair ;
  2. on voit le **sable sous l'eau** ;
  3. une **plage mouillée**, puis une **plage** sortent de l'eau ;
  4. enfin le **sol choisi** (herbe, roche…) recouvre la plage.
- **Plus on reste appuyé, plus la terre monte**, jusqu'au sol plein. Au-delà, rien ne change : la terre reste plate (le relief sculptable reste repoussé).
- **Réglages du pinceau** en plus de ceux d'aujourd'hui : la **vitesse de montée** (lente, moyenne, rapide). Le bandeau « En restant appuyé » rappelle les étapes, de l'océan au sol.
- **Repeindre un sol sur la terre ferme** le change sans rien faire monter, comme aujourd'hui.
- **Une plage se forme toute seule** entre l'eau et le sol peint ; ses bords sont irréguliers et la plage mouillée suit la ligne de l'eau.

### L'outil Eau

- **Un seul outil pour toutes les eaux** remplace l'outil Lac du palier 2. On dessine la forme sans choisir d'avance ce que sera l'eau.
- **Creuser :** tant qu'on maintient le clic, le sol descend sous le pinceau : la terre devient plage, puis haut-fond, puis eau de plus en plus profonde. Un seul réglage en plus de la taille : la **vitesse**.
- **Le jeu devine le type :**
  - une eau **reliée au bord du monde** est la **mer** ;
  - une eau **fermée par la terre** est un **lac**.
- **Choisir le type :** dans l'outil Eau, le mode **« Choisir le type »** fait d'un clic le choix d'une **eau entière** (tout le lac, tout le marais ou toute la mer), qui s'éclaire doucement le long de ses rives. Le panneau propose alors :
  - le **type** : **Mer**, **Lac** ou **Marais** ;
  - la **couleur**, parmi cinq teintes : **Eau de mer**, **Eau claire**, **Eau calme**, **Eau sale**, **Eau marécageuse**. Chaque type a sa couleur par défaut (mer : eau de mer ; lac : eau calme ; marais : eau marécageuse), qu'on peut changer.
  - **Échap** ne choisit plus rien.
- Un type ou une couleur choisis par le joueur **restent** quand il retouche les rives. Le jeu ne devine que pour les eaux auxquelles le joueur n'a rien choisi.
- Pour un marais au bord de la mer, on le sépare d'abord de la mer par une bande de terre.

### Les rivières

- Elles restent **tracées au trait**, comme au palier 2 (points, courbure, largeur, ponts).
- Elles prennent aussi une **couleur** (eau claire par défaut), réglée dans les réglages de l'outil Rivière. Leur type est toujours Rivière.
- Une rivière qui se jette dans la mer ou dans un lac rejoint sa rive sans joint, comme aujourd'hui pour les lacs.

### L'aspect des types d'eau

Toutes les eaux gardent les règles du palier 2 : plus sombres loin des rives, plus claires au bord, couleurs sourdes. Ce qui les distingue :

| Type | Mouvement | Bords |
|---|---|---|
| **Mer** | houle en grandes bandes lentes ; des **vagues roulent vers la plage**, parallèles à la côte ; de petits **éclats de soleil** scintillent au large | l'**écume** se brise sur la plage, irrégulière |
| **Lac** | eau lisse ; le vent y pousse des **risées** qui passent lentement ; de fines **rides** accrochent la lumière par endroits ; de temps en temps, des **ronds dans l'eau** là où un poisson remonte | les **rives se reflètent** en une bande sombre et verte |
| **Marais** | eau **trouble et presque immobile** ; des **algues** dérivent très lentement | **nénuphars**, touffes de **roseaux** à massettes, herbes dans les hauts-fonds |
| **Rivière** | le **courant étire l'eau** dans le sens du tracé, même dans les virages ; de l'**écume** et quelques **feuilles** descendent avec lui | chenal plus sombre au milieu, **eau vive** qui blanchit le long des berges |

### Les aventuriers

- **L'eau les arrête**, mer et marais compris, comme les lacs du palier 2. Ils passent les rivières par les ponts.
- **Le point d'arrivée est toujours sur la terre ferme.**

### Les blocs générés

- **Un bloc généré est une terre** (prairie nuancée, plaques de terre, rochers, comme aujourd'hui) **qui descend en plage vers l'océan** là où son voisin est de l'océan ou verrouillé. Entre deux blocs générés jamais retouchés, aucune plage : la terre se prolonge.
- Les autres règles de raccord du palier 1 restent.

### Sauvegarde

Un monde rechargé garde à l'identique ses terres, ses profondeurs, ses types et ses couleurs d'eau.

### Choix faits sans maquette (à relire)

- **Un monde neuf** (modèle Vierge) commence avec une **petite île au centre**, où se trouve le point d'arrivée, pour que les premiers aventuriers aient où marcher. Le modèle Exemple, la carte par défaut, montre une grande île naturelle et ses îlots : montagnes enneigées, forêts, lac, rivières, marais, chemins, ponts et plages (image validée : `docs/maquettes/eau-iles/carte-par-defaut.png`).
- **Si le joueur noie le point d'arrivée**, il se replace de lui-même sur la terre la plus proche.
- **La terre et l'eau appartiennent au monde, pas aux calques.** Faire monter ou creuser marche quel que soit le calque actif ; le sol choisi, lui, se peint sur le calque actif. Cacher un calque cache son sol (on voit le sable nu dessous), pas la terre.
- **La gomme** garde son rôle : elle efface ce qui est peint sur le calque actif (on retrouve le sable nu), elle ne fait pas descendre la terre. Pour retrouver l'eau, on creuse avec l'outil Eau.
- **Deux eaux qui se rejoignent** prennent le type et la couleur de la plus grande ; une eau coupée en deux garde son type et sa couleur des deux côtés.
- **Le décor sous l'eau disparaît** quand on creuse, comme avec « Dégager le décor » ; un seul Ctrl+Z le remet avec la terre.
- **Les sentiers naturels** et les chemins tracés qui passent sous l'eau ne se voient plus et n'existent plus pour les aventuriers ; ils reviennent si la terre remonte.
- **Un monde des paliers précédents** s'ouvre ainsi : là où un calque porte un sol peint, c'est de la terre ferme ; l'ardoise restée nue devient de l'océan ; les lacs du palier 2 deviennent de l'eau creusée de même profondeur (type Lac, couleur Eau calme). Ses rivières, chemins et ponts ne changent pas.
- **Annuler :** chaque coup de pinceau ou de l'outil Eau, du clic au lâcher, compte pour une étape ; un changement de type ou de couleur aussi.

**Le palier est atteint quand :**

- on peut faire sortir une île de l'océan comme dans la maquette, en voyant passer le haut-fond, le sable, la plage puis le sol ;
- creuser un lac au milieu d'une île en fait un lac, et le relier à la mer en fait la mer ;
- un clic choisit une eau entière et lui donne un type et une couleur ; on reconnaît chaque type sans lire son nom ;
- les aventuriers ne marchent jamais sur l'eau et arrivent toujours sur la terre ;
- aucune côte en escalier ni couture entre blocs, à aucun zoom ;
- l'affichage reste aussi fluide qu'avant, eau animée comprise, sur tout le monde débloqué ;
- un monde sauvegardé puis rechargé est identique, et un monde des paliers précédents s'ouvre comme décrit plus haut.

## Décor (palier 3)

*Le décor passe avant l'eau et les chemins (palier 2). Les règles qui en dépendent (pas de décor sur l'eau ni sur les chemins tracés, décor dégagé par un tracé) sont décrites au [palier 2](#le-décor). Les chemins peints au pinceau restent un sol comme un autre et reçoivent du décor.*

Le décor, ce sont les éléments posés **un par un** sur le terrain : arbres, buissons, rochers, souches. Contrairement aux détails, chacun existe à part : on le pose, on le sélectionne, on le déplace, on change sa couleur.

L'aspect de référence est celui de la maquette v2 et du catalogue validé (copie dans `docs/maquettes/decors-catalogue.html`) : vue de dessus, contour fin et sombre, reflets légers en haut à gauche, ombre portée en bas à droite.

### Le catalogue

20 types au départ :

| Famille | Type | Allure | Taille |
|---|---|---|---|
| **Arbres** | Chêne | grand feuillu en grappes, la base des forêts | grande |
| | Bouleau | feuillu léger, vert clair, quelques traits d'écorce blanche | moyenne |
| | Saule pleureur | rameaux qui retombent tout autour d'un cœur de feuillage | grande |
| | Sapin | conifère sombre en étoile, étagé | moyenne |
| | Pin | plusieurs touffes d'aiguilles bleutées, branches visibles entre elles | grande |
| | Épicéa enneigé | conifère sombre saupoudré de neige | moyenne |
| | Arbre mort | branches nues qui rayonnent du tronc | moyenne |
| **Végétation basse** | Buisson | rond et dense | petite |
| | Buisson à baies | buisson piqué de baies rouges et violettes | petite |
| | Ronces | fourré de tiges emmêlées et de feuilles sombres | petite |
| | Fougères | frondes en étoile | petite |
| | Roseaux | touffe de tiges fines avec des massettes brunes | petite |
| | Hautes herbes | quelques touffes hautes et jaunissantes | petite |
| | Champignons | petit groupe de chapeaux bruns tachetés | très petite |
| **Roches** | Rocher | bloc gris facetté, plus gros qu'un « bloc de pierre » de détail | petite |
| | Gros rocher moussu | grand bloc couvert de plaques de mousse | moyenne |
| | Éboulis | amas de pierres de tailles variées | moyenne |
| | Pierre dressée | pierre haute et étroite, avec une longue ombre et des lichens | petite |
| **Bois** | Souche | tronc coupé, cernes visibles | petite |
| | Tronc couché | tronc abattu, écorce et cernes à un bout, un peu de mousse | moyenne |

- **Échelle :** à côté du mannequin, un grand arbre fait environ trois aventuriers de large, un arbre moyen deux, un buisson un.
- **Variantes :** chaque type a **au moins trois formes** différentes. Au moment de la pose, la forme est tirée au hasard, avec une légère variation de taille et d'orientation, pour qu'aucune forêt ne ressemble à un copier-coller. L'ombre reste toujours en bas à droite, quelle que soit l'orientation.
- **Superposition :** un élément plus bas à l'écran passe devant un élément plus haut, comme si on regardait légèrement de face. Les canopées voisines se chevauchent naturellement.
- **Zoom :** le décor reste visible à tous les niveaux de zoom (contrairement aux détails, qui s'effacent).
- De nouveaux types pourront s'ajouter sans toucher au jeu.
- **Hors du palier :** les objets de village (barrière, tonneau, caisses, charrette, puits, panneau, tas de bûches) et l'arbre fruitier, esquissés dans le catalogue, viendront avec les bâtiments.

### La couleur

- Chaque type a sa **couleur naturelle**, celle du catalogue.
- Dans le panneau, chaque type coché a une **pastille de couleur**. Par défaut elle vaut « naturelle » ; on peut choisir n'importe quelle couleur, puis revenir à « naturelle ». On peut ainsi poser dans un même trait des chênes verts et des bouleaux jaunis.
- **Ce qui se teinte :** la masse principale (le feuillage, la pierre, le bois, les baies restent rouges). Le contour sombre, l'ombre portée et les reflets gardent leur rôle : un arbre teint reste dans le style du monde.
- **Écart de couleur :** chaque élément posé reçoit un petit écart aléatoire autour de la couleur choisie, pour éviter l'effet clonage. Un réglage « Variation » le règle, de nul à marqué ; il est faible par défaut.
- Un élément déjà posé se **recolore** avec l'outil de sélection.

### Les outils

Tous les outils de décor travaillent sur le **calque actif**, comme ceux des sols.

- **Le panneau du décor :** la liste des 20 types, rangés par famille, avec une case à cocher, une pastille de couleur et un curseur de **proportion** pour chaque type. Les proportions sont égales par défaut. On coche un ou plusieurs types ; la pose au clic et le pinceau puisent dans les types cochés. Si rien n'est coché, ces outils ne posent rien et le jeu le dit : « Cochez au moins un type de décor. »
- **Taille :** un réglage commun agrandit ou réduit tout ce qu'on pose, de la moitié au double de la taille normale.
- **Pose au clic :**
  - un **fantôme** suit le curseur : c'est l'élément qui sera posé, avec sa forme, sa couleur et son orientation déjà tirées ;
  - un clic le pose, puis un nouvel élément est tiré parmi les types cochés, selon leurs proportions ;
  - avec un seul type coché, on pose toujours ce type, dans des formes variées ;
  - la pose au clic ignore l'espacement minimal : on peut serrer deux éléments à la main.
- **Pinceau de décor :**
  - il disperse les types cochés sous le pinceau, selon leurs proportions, pendant qu'on le promène ;
  - réglages : **taille** du pinceau, **densité** (de quelques éléments épars à une forêt serrée) et **espacement minimal** entre deux éléments ;
  - l'espacement compte aussi avec le décor déjà posé sur le calque actif : repasser sur une zone la complète sans empiler les arbres les uns sur les autres ;
  - le résultat paraît naturel : ni alignement, ni grille, ni trou régulier.
- **Sélection :**
  - un clic sélectionne l'élément sous le curseur (celui de devant s'ils se chevauchent) ; tirer un **rectangle** sélectionne tout ce qu'il contient ;
  - **Maj** ajoute ou retire de la sélection ; **Échap** la vide ;
  - les éléments sélectionnés sont entourés ;
  - sur la sélection, on peut :
    - la **déplacer** en la faisant glisser ;
    - la **faire pivoter** et l'**agrandir ou la réduire** ;
    - la **recolorer** : une couleur choisie s'applique à tous les éléments sélectionnés, chacun gardant son petit écart ; « naturelle » leur rend leur couleur d'origine ;
    - la **supprimer** (touche Suppr).
  - seule la sélection du calque actif est possible : le décor des autres calques ne réagit pas. Changer de calque actif, ou cacher ou verrouiller le calque, vide la sélection ;
  - un élément ne peut pas être déplacé sur un bloc verrouillé : le déplacement est refusé, la sélection reste à sa place et le jeu le dit une fois : « Le décor ne peut pas aller sur un bloc verrouillé. »
- **Gomme :** la gomme gagne une case **« Décors »**, cochée avec « Tout ». Elle retire les éléments dont le pied est sous le pinceau. Une liste permet de la limiter à certains types (tous par défaut).
- **Annuler et rétablir** couvrent tout : un clic de pose, un trait de pinceau, un trait de gomme ou une action sur la sélection comptent chacun pour une étape.
- **Pas à ce palier :** copier-coller une sélection, et déplacer du décor d'un calque à un autre.

### Le décor et les calques

- **Le décor appartient à un calque.** Cacher un calque cache son décor ; un calque verrouillé ne laisse ni poser, ni sélectionner, ni gommer son décor. L'opacité du calque s'applique aussi à son décor.
- **Le décor est toujours au-dessus du sol** : un sol peint sur un calque du dessus ne recouvre pas les arbres d'un calque du dessous. Pour dégager une clairière, on gomme le décor. Entre deux calques, le décor du calque du dessus passe devant.
- **Repeindre le sol** sous du décor ne le supprime pas.
- **Fusionner** deux calques réunit leur décor ; **dupliquer** un calque duplique son décor.
- **Le décor ne se pose que sur les blocs débloqués.** Un élément peut déborder sur un bloc voisin, même verrouillé : c'est son pied qui compte.

### La génération et les modèles

- **Générer un bloc** (au déblocage en mode « Généré » ou avec l'outil) sème aussi du décor sur le calque actif, en accord avec les sols : bosquets et lisières sur l'herbe, conifères et épicéas enneigés sur la neige, rochers et éboulis sur la roche, roseaux et arbres morts dans la boue, rien sur le sable nu. Comme le reste, la même graine redonne le même décor. Générer remplace tout le contenu du calque actif dans le bloc, décor compris.
- **Le modèle d'exemple** gagne un quatrième calque, « Décors », qui montre tout le catalogue : une forêt de feuillus, un bois de conifères sur la neige, des rochers sur la crête, des roseaux et arbres morts dans le marais, des souches et troncs couchés en lisière.
- **Un monde déjà sauvegardé** s'ouvre sans décor, et sans autre changement.

**Le palier est atteint quand :**
- on peut recréer la forêt de la maquette v2, puis la teinter (par exemple en automne) sans perdre son style ;
- les 20 types existent avec au moins trois formes chacun, et un même trait de pinceau mélange plusieurs types selon leurs proportions, de façon naturelle ;
- poser au clic, sélectionner (clic et rectangle), déplacer, faire pivoter, redimensionner, recolorer, supprimer et gommer fonctionnent, et tout s'annule ;
- cacher, verrouiller, fusionner et dupliquer un calque agissent aussi sur son décor ;
- l'édition et la navigation restent fluides avec une forêt dense sur tous les blocs débloqués ;
- un monde sauvegardé puis rechargé garde son décor à l'identique (position, forme, taille, orientation, couleur, calque).
