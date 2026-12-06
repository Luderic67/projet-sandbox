# Vision du jeu

## Intention

Un jeu de gestion **bac à sable** pour Steam, où le joueur **conçoit et fait vivre son propre MMO**. Le monde est peuplé d'aventuriers simulés, pas de vrais joueurs.

Les trois inspirations :

- **MMOS: MMO Simulator** : la boucle « concevoir un MMO et le regarder vivre ».
- **RimWorld** : la profondeur de gestion, la lisibilité de la vue de dessus, les histoires qui naissent de la simulation.
- **Dofus** : la profondeur des mécaniques MMO, et surtout une **économie très poussée**.

L'ambition est d'aller plus loin que MMOS. Le projet est de longue haleine : chaque brique est conçue, construite et testée à fond avant de passer à la suivante.

## Ce qui le distingue de MMOS

Dans MMOS, deux choses limitent le joueur :

- **des visuels trop simples** ;
- **un plafond créatif trop bas** : on ne peut pas importer ses propres icônes ni ses modèles, les stats sont imposées et la carte est petite.

Ici :

- les visuels sont plus aboutis, sans devenir lourds ;
- le joueur importe ses propres assets ;
- il définit ses propres statistiques et formules ;
- la carte est grande et s'agrandit au fil de la partie.

## Piliers

- **C'est un jeu de gestion avant tout.** Il y a des objectifs, des abonnés à garder et de la pression. Les outils de création ont pourtant la puissance d'un éditeur. Un mode bac à sable sans contraintes est proposé en option.
- **Le joueur est spectateur.** Il crée le monde et le regarde vivre, sans jamais intervenir directement : pas d'actions de maître du jeu, pas de bannissement manuel. Les problèmes (bots, inflation…) se règlent par la conception du monde et de ses règles.
- **Les classes sont créées par le joueur.** Le jeu fournit des briques (stats, sorts, rôles), pas de classes toutes faites.
- **Les stats sont définies par le joueur**, avec leurs formules. Les aventuriers simulés comprennent et exploitent ces stats inventées.
- **Le monde tourne en temps réel, les combats se jouent à part.** Sur la carte, on voit les aventuriers se déplacer, faire leurs quêtes, récolter. Un combat y apparaît comme une icône ⚔ avec une jauge de rapport de force. En cliquant, on ouvre une vue tactique **au tour par tour sur une grille**, inspirée de Dofus, où l'on observe sans intervenir. La même vue sert de **labo de combat** pour équilibrer.
- **Créer coûte de l'argent et du temps.** L'argent vient des abonnements et paie la création et les serveurs. Chaque création a aussi un **délai de développement**, ce qui oblige à planifier des patchs. Il n'y a pas d'équipe à gérer, mais le nombre de chantiers en parallèle est limité et peut s'agrandir.
- **La carte est en édition libre, sans grille visible.** Elle est découpée en **blocs**, et on **débloque de l'espace** au fil de la partie.

## Direction artistique

- **Le monde** : 2D peinte, vue de dessus. La palette est terreuse et désaturée, avec des textures de sol, des contours fins, des ombres douces et un léger vignettage. Le ton est adulte et sobre, dans l'esprit de la lisibilité de RimWorld, **sans copier son style graphique**.
- **Les personnages** : des **chibis au dessin lisse et sans bras** (jambes, torse et grosse tête ronde), aux couleurs de vêtements sourdes, avec un contour fin et une ombre douce. Le style est décidé le 2026-12-05, avec l'éditeur de races (voir [Les races](../races/README.md)). Il remplace les silhouettes de trois quarts des premières maquettes. Les couleurs restent sobres, pour ne pas retomber dans le rendu « tycoon » rejeté.
- **Les icônes d'objets** : **pixel art en 16 px**.
- **Les bâtiments** : le traitement reste à décider en jeu, au moment de leur palier (voir [questions ouvertes](#questions-ouvertes)).
- **Le rendu rejeté** : coloré, arrondi, façon « tycoon ». C'était la première série de maquettes, jugée trop enfantine.

### Référence visuelle

Les maquettes de référence sont dans `docs/maquettes/` (copiées le 2026-12-06 depuis le dossier local du brainstorming) :

- `direction-artistique-v2.html` : **la référence validée** pour le terrain, l'eau, les chemins, les arbres, les personnages et le pixel art des objets ;
- `maisons.html` : les trois options pour les bâtiments ;
- `direction-artistique.html` : la première série, **rejetée**.

Palette indicative tirée de la v2 :

| Élément | Couleur |
|---|---|
| Herbe | `rgb(80–114, 96–126, 56–72)` |
| Terre | `rgb(116, 98, 72)` |
| Chemin | `rgb(122–140, 103–117, 78–88)` |
| Ornières | `rgb(100, 84, 62)` |
| Eau profonde | `rgb(38, 62, 72)` |
| Eau près des rives | `rgb(66, 92, 92)` |
| Berge | `rgb(86–106, 76–92, 58–68)` |
| Canopées | `#34472a`, `#3d5230`, `#2f4026` |
| Contour des canopées | `#161d11` |

L'ensemble reçoit un étalonnage chaud et légèrement désaturé, puis un vignettage léger.

## Questions ouvertes

- **Bâtiments :** toits avec intérieur révélé au survol ou au zoom, façades en vue de trois quarts, ou intérieur toujours visible. À trancher en jeu.
- **Production des assets définitifs :** génération par IA (Gemini ou autre), procédural, ou packs.
- **Arrivée de la gestion :** la boucle de gestion arrive en phase E. L'auteur l'accepte, mais on pourra en introduire une partie plus tôt pour « sentir le jeu ».
- **Import d'assets par les joueurs :** formats acceptés et règles.
