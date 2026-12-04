# ADR-0013 (2026-12-04) — Calques de paysage et détails, combinés par bloc

- **Statut :** Accepté le 2026-12-04 · 2026-12-04 : remplacement du stockage des détails proposé par l'[ADR-0014](2026-12-04-0014-sols-enrichis-et-catalogue-de-details.md)
- **Décidé le :** 2026-12-04
- **Spec liée :** [Le monde — Calques et détails](../specs/world/README.md#calques-et-détails-palier-1b)

## Contexte

L'auteur veut construire le paysage en **calques libres et en nombre illimité**, comme dans un logiciel de dessin : cacher, verrouiller, réordonner, fusionner, opacité, dossiers. Sur chaque calque, on peint des sols et des **détails** (petites herbes, fleurs, cailloux). Les décors viendront au palier 3.

Le palier 1 stocke **une seule** carte de poids par bloc : une palette d'au plus 8 types et 2 images RGBA8 de 256 × 256 ([ADR-0011](2026-12-04-0011-peinture-des-sols-par-bloc.md)). Le shader l'affiche directement ([ADR-0012](2026-12-04-0012-rendu-procedural-des-sols.md)).

Trois forces s'opposent :
- un nombre de calques illimité ;
- l'objectif de 60 images/s sur la machine de référence (GTX 1060, 8 Go de RAM, [ADR-0006](2026-12-03-0006-rendu-et-performance.md)) ;
- GDScript seul ([ADR-0001](2026-12-03-0001-godot-gdscript.md)), lent pour les boucles par texel.

L'auteur a choisi l'approche « chaque calque stocke ses données, combinées une fois par bloc », plutôt qu'un empilement dans le shader d'affichage ou une représentation « 4 types par texel ».

## Décision

**Données (source de vérité, côté processeur)**
- Le monde garde la liste de ses blocs débloqués (indépendante des calques) et une **liste ordonnée de calques**, du bas vers le haut. Chaque calque a :
  - un identifiant stable ;
  - un nom ;
  - visible, verrouillé ;
  - une opacité ;
  - un dossier éventuel.
  Les dossiers ont un nom, et leurs propres réglages visible et verrouillé.
- **Un calque est creux :** il ne stocke que les blocs où il porte quelque chose. Un bloc de calque reprend le format du palier 1 :
  - une palette d'au plus 8 entrées ;
  - 2 images RGBA8 de poids ;
  - le statut « généré intact ».
- **La transparence est un type réservé, `transparent`.** Il remplace le rôle de `vierge` à l'intérieur d'un calque. Les poids d'un texel font toujours 255, transparence comprise. La gomme peint `transparent`, et le pinceau, le remplissage et l'adoucissement du palier 1 se réutilisent tels quels sur le calque actif.
  - `vierge` (l'ardoise) n'est plus un type peignable. Il ne sert qu'au résultat combiné, pour la part que rien ne couvre.
- **Détails :** une image RGBA8 de 256 × 256 par bloc de calque, créée seulement au premier détail peint dans ce bloc.
  - Chaque canal correspond à une sorte de détail. Ses 7 bits forts donnent la densité, son bit faible la répartition (0 naturelle, 1 uniforme).
  - Il y a donc 4 sortes de détails au plus pour l'instant : petites herbes, fleurs, cailloux, et une libre.
- **Sortes de détails définies par les données :** `data/detail_types.json` donne, pour chacune, l'identifiant, le nom, le canal, le motif (`brins`, `fleurs`, `cailloux`) et ses paramètres ([ADR-0005](2026-12-03-0005-contenu-defini-par-donnees.md)). Une nouvelle sorte qui reprend un motif existant s'ajoute par les données ; un nouveau motif demande du code dans le shader.

**Combinaison (par bloc, une fois, puis affichée)**
- **Règle pour le sol, de bas en haut :** pour un calque d'opacité `o` dont la part transparente vaut `t` à ce texel, la couverture vaut `a = o × (1 − t)`. Le résultat combiné devient `résultat × (1 − a) + o × poids du calque`, pour chaque type non transparent. On part de 100 % `vierge`.
- **Règle pour les détails, en deux temps :**
  1. Le sol du calque recouvre les détails du dessous : `détails × (1 − a)`.
  2. Ses propres détails s'ajoutent par maximum : `max(détails, o × détails du calque)`, sort par sort. Le bit de répartition suit le calque qui donne ce maximum.

  Un calque qui ne porte que des détails, sans sol, les montre donc par-dessus les calques du dessous.
  - Les calques cachés, ou dont un dossier parent est caché, sont ignorés.
- **Le résultat combiné a exactement le format d'un bloc du palier 1,** plus une image de détails combinés. Le shader d'affichage ne lit que lui. Son coût ne dépend donc pas du nombre de calques.
  - Si le résultat d'un bloc compte plus de 8 types, on garde les 8 plus présents dans le bloc. Les autres sont retirés et le mélange est renormalisé, avec un avertissement unique. Avec les 7 types actuels, ce cas ne peut pas se produire.
- **La combinaison est faite sur la carte graphique :**
  - Chaque bloc de calque visible a ses textures de poids et de détails sur le GPU, avec la bordure d'un texel prise chez les voisins du même calque, comme au palier 1.
  - Une passe de rendu par bloc les combine dans les textures du résultat (rendu vers texture). Les palettes différentes sont rapprochées par des tables de correspondance passées en uniformes.
  - Quand on peint, seul le calque actif change. Seuls son bloc de calque (envoi au GPU, comme aujourd'hui) puis le résultat de ce bloc (une passe) sont refaits.
  - Cacher, réordonner, changer l'opacité ou annuler une action de calque refait la passe des blocs concernés : ceux à l'écran d'abord, les autres ensuite, sur quelques images.
  - Le résultat n'est jamais relu par le processeur pour l'affichage. Un besoin futur de gameplay (par exemple « la boue ralentit ») lira les calques côté processeur, à la demande, dans un ADR à venir.
- **Premier travail du chantier : un prototype de mesure.** Il doit valider le rendu vers texture par bloc avec le moteur Compatibility et mesurer les chiffres ci-dessous. Si cette voie échoue, la solution de repli est une combinaison côté processeur :
  - par rectangle modifié ;
  - avec, pendant un trait, les calques du dessous et ceux du dessus réduits en cache à deux calques équivalents ;
  - en tranches budgétées pour les grandes recombinaisons, à l'écran d'abord.

**Mémoire**
- Les blocs de calque restent **décompressés** en mémoire. La compression des calques non actifs (PNG, comme les instantanés d'annulation) était prévue en réserve ; les mesures du palier (plus bas) ont montré qu'elle n'était pas nécessaire.
- Les textures GPU des blocs de calque sont un **cache avec budget**. Celles des blocs hors écran peuvent être libérées et renvoyées à la demande.

**Outils**
- Tous les outils travaillent sur le calque actif et refusent un calque caché ou verrouillé.
- La génération écrit sur le calque actif. Les bandes de raccord de l'[ADR-0008](2026-12-03-0008-generation-par-bloc.md) s'y appliquent calque par calque : un voisin « entièrement vierge » devient un voisin dont le bloc de ce calque est vide ou entièrement transparent, et le fondu va vers `transparent`.
- Peindre ou générer sans aucun calque crée « Calque 1 ».
- Les détails cochés sont écrits par le même trait que le sol. L'adoucissement ne touche que le sol.
- **Force des détails = quantité visée.** Repasser avec une force de 30 % fait monter la densité jusqu'à 30 %, pas au-delà. Repasser plus faiblement sur une zone plus dense ne la réduit pas : c'est le rôle de la gomme.
- Peindre ou remplir un sol n'écrit pas l'image de détails du calque, sauf pour les détails cochés : les détails déjà posés sur ce calque restent (choix de l'auteur).
- Le remplissage applique aussi les détails cochés. La génération remplace tout le bloc du calque actif et efface donc ses détails.
- **Îlots de la répartition naturelle :** ils viennent d'un bruit en coordonnées monde, calculé à l'affichage, comme les motifs de sol. La donnée ne garde que la densité et le bit de répartition.

**Annulation ([ADR-0007](2026-12-03-0007-historique-annulation-par-commandes.md))**
- Chaque action de calque est une commande : créer, supprimer, dupliquer, réordonner, fusionner, renommer, visibilité, verrou, opacité, dossiers.
- Supprimer garde dans la commande le calque lui-même (non compressé). Fusionner garde les blocs du calque du dessous avant et après, en instantanés compressés, et rend le calque du dessus à l'annulation.

**Sauvegarde ([ADR-0004](2026-12-03-0004-format-de-sauvegarde-lisible.md)) : `format_version` 2**
- `world.json` contient :
  - la liste des blocs débloqués ;
  - la liste ordonnée des calques (identifiant, nom, visible, verrouillé, opacité, dossier) ;
  - la liste des dossiers ;
  - pour chaque calque, ses blocs (coordonnées, palette, `genere_intact`).
- Les images vont dans `layers/<id>/<x>_<y>_ground{0,1}.png` et `layers/<id>/<x>_<y>_details.png`, seulement là où elles existent.
- **Chargement d'un monde version 1 :** un calque « Terrain » reçoit tous les blocs. Dans les palettes, `vierge` est renommé `transparent`, ce qui donne le même rendu.

**Modèles de départ**
- Le modèle d'exemple est peint par code à la création (`ExampleTemplate`), avec l'API de la session : calques `Terrain` (herbe), `Chemins` (chemin de terre) et `Fleurs` (détails). Le calque actif est `Terrain` et rien n'est à annuler. Le modèle vierge est un monde sans calque.
- *Mise à jour (2026-12-04, tâche 12) :* le modèle n'est plus un dossier copié depuis `data/templates/exemple/`. Godot importe les PNG de `res://`, et les fichiers bruts manqueraient dans un jeu exporté. Mesure : 285 ms. Le remplissage d'un bloc qui ne contient qu'un type (cas d'un calque neuf, entièrement transparent) écrit le bloc d'un coup au lieu de parcourir ses texels : 108 ms au lieu de 890 ms pour 16 blocs.

**Affichage de l'herbe et des détails**
- **Référence visuelle :** la maquette `herbe-details-v3.html` validée par l'auteur. Le motif `prairie` de l'[ADR-0012](2026-12-04-0012-rendu-procedural-des-sols.md) évolue vers sa base :
  - touffes irrégulières (cellules déformées, aux bords adoucis) ;
  - zones sèches et drues à grande échelle ;
  - fines irrégularités par texel.
  Les « petites herbes » sont les pousses de cette maquette (3 à 5 brins en étoile, penchés par le vent, en îlots), pas les brins de l'option A.
- Les détails s'estompent quand on dézoome, comme sur la maquette.

**Objectifs de performance (machine de référence, mesurés aussi sur celle de l'auteur)**
- Peindre : 60 images/s avec 20 calques visibles superposés au même endroit.
- Cacher, montrer, réordonner ou changer l'opacité d'un calque qui couvre toute la carte :
  - les blocs à l'écran sont à jour en moins de 50 ms ;
  - toute la carte en moins d'une seconde.
- Navigation : coût d'affichage identique avec 1 ou 50 calques.
- Mémoire, pour un monde de 10 calques couvrant chacun toute la carte, dont des détails sur 3 d'entre eux : au plus 2 Go de RAM et 1,5 Go de mémoire vidéo.
- **Priorités si les objectifs se contredisent :**
  - la fluidité de la peinture et le coût constant de l'affichage ne se négocient pas ;
  - le budget de mémoire vidéo passe ensuite : on libère des textures plutôt que de le dépasser ;
  - le délai pour mettre à jour toute la carte est le premier à céder (mise à jour progressive, à l'écran d'abord).
- **Après le prototype,** le chantier continue sur la voie que les mesures valident (GPU, ou repli processeur), et les mesures sont notées ici. On ne s'arrête pour décider avec l'auteur que si aucune voie ne tient les deux objectifs non négociables.

## Mesures du prototype (2026-12-04)

Prototype jetable dans `prototypes/layer_composite/`, sur la machine de l'auteur (RTX 3070, OpenGL 3.3, moteur Compatibility, synchronisation verticale coupée). Il porte sur 64 blocs, avec 20 calques par bloc (puis 10), et des détails sur un calque sur trois.

Chaque bloc a :
- un `SubViewport` de 258 × 774 en 3 bandes, avec `transparent_bg` et `UPDATE_ONCE` ;
- un `ColorRect` dont le shader utilise `blend_disabled` ;
- trois `Texture2DArray` (poids 0-3, poids 4-7, détails).

Les temps sont des médianes sur 7 essais, mesurés jusqu'à la relecture d'une image, qui force le GPU à finir.

| Mesure | 20 calques | 10 calques |
|---|---|---|
| 1. Exactitude contre le calcul GDScript (écart max par octet) | poids 1, alpha 1, détails 2 | poids 1, alpha 1, détails 2 |
| 2. Recombiner 1 bloc / 64 blocs dans la même image | +0,3 ms / +9,0 ms (0,14 ms par bloc) | +0,6 ms / +6,0 ms (0,09 ms par bloc) |
| 3. Cacher un calque (uniformes seulement) sur 64 blocs | +9,0 ms | +6,3 ms |
| 4. `update_layer` d'une tranche | 0,07 ms (processeur) ; envoi + recombinaison +0,2 ms | 0,09 ms ; +0,9 ms |
| 5. 32 tranches dans une passe | compile et rend, même exactitude | — |
| 6. Mémoire vidéo par bloc (tranches + résultat) | 17,5 Mo | 9,6 Mo |

**Conclusion : la voie GPU est retenue.** L'exactitude est tenue (≤ 2), et 64 blocs se recombinent en 9 ms, loin sous les 50 ms. Le canal alpha passe intact.
- `MAX_SLICES_PER_PASS = 32`.
- `RENDERS_PER_FRAME = 32`. La mesure permet environ 56 blocs en 8 ms sur la machine de l'auteur. On en garde 32 par prudence pour la GTX 1060 de référence, environ 3 fois moins rapide : toute la carte (256 blocs) est alors refaite en 8 images.

**Conséquence sur la mémoire vidéo :**
- Les tranches coûtent environ 0,9 Mo par calque et par bloc. 10 calques sur les 256 blocs feraient environ 2,4 Go, au-delà des 1,5 Go visés.
- Les tranches sont donc bien un cache avec budget, comme décidé plus haut : on libère celles des blocs les plus anciennement utilisés. Elles ne servent qu'à recombiner un bloc ; son résultat (0,8 Mo) reste.
- Un bloc dont les tranches ont été libérées les renvoie au GPU à sa prochaine recombinaison.
- Ce budget est réglé et mesuré à la tâche 13 du plan.

## Mesures du palier (2026-12-04, tâche 13)

Commande `--bench-layers` (build de débogage), sur la machine de l'auteur (RTX 3070, Compatibility). Chaque scénario part d'un monde vierge. Le scénario mémoire passe en premier, dans un processus neuf.

| Scénario | Mesure | Objectif | Tenu |
|---|---|---|---|
| 1. Peinture : trait de 512 sur le calque du dessus, 20 calques visibles sur 4 × 4 blocs | moyenne 13,5 ms par image (74 i/s), pire 32 ms, file max 0 | 60 i/s | oui (moyenne) |
| 2. Cacher un calque qui couvre 16 × 16 blocs | 160 blocs à l'écran en 31 ms, toute la carte en 50 ms | 50 ms à l'écran, 1 s en tout | oui |
| 2. Le montrer de nouveau | 30 ms à l'écran, 49 ms en tout | idem | oui |
| 3. Affichage de toute la carte dézoomée | 1 calque : 241 i/s ; 50 calques : 240 i/s | identique | oui |
| 4. Mémoire : 10 calques pleins sur 16 × 16 blocs, dont 3 avec des détails | RAM 1 340 Mo ; mémoire vidéo 1 471 Mo | 2 Go et 1,5 Go | oui |
| 4b. Puis cacher l'un des 10 calques (tranches libérées à reconstruire) | 15 ms à l'écran, 416 ms pour toute la carte | 50 ms et 1 s | oui |

Pour comparer, le même trait sur un seul calque (`--bench-stroke`) donne 9,2 ms en moyenne et 23 ms au pire.

**Corrections faites pour tenir les objectifs :**
- **Estimation de la présence des types.** Avant la correction, la peinture avec 20 calques tombait à 23 i/s (43,7 ms par image). Chaque recombinaison ré-estimait la présence de chaque type sur chaque calque, soit 3,6 ms par bloc avec 20 calques.
  - L'estimation est maintenant gardée par calque et par bloc (`ChunkState.estimates`).
  - Elle est oubliée quand la tranche du calque est renvoyée ou que les tableaux sont reconstruits, donc exactement quand le contenu du calque change.
- **Budget des tranches : 768 Mo** (`ChunkCompositor.SLICE_BUDGET_BYTES`).
  - Au-delà, on libère les tableaux des blocs, ceux hors écran d'abord, puis les plus anciennement recombinés. Un bloc n'est libéré qu'une image après son rendu.
  - Ses tableaux sont reconstruits à sa prochaine recombinaison.
  - Sans ce budget, la mémoire vidéo atteignait 1 595 Mo.
- **Compression des blocs de calques inactifs : pas nécessaire.** La RAM reste sous 2 Go sans elle.

Non mesuré : la GTX 1060 de référence. Le budget de 32 rendus par image garde la marge prévue par le prototype.

**Après la relecture finale (2026-12-04) :**

| Scénario | Avant | Après |
|---|---|---|
| 1b. Trait de 96 le long d'un bord de bloc, sur un calque neuf au-dessus des 20 | environ 150 ms par image (mesure du relecteur, processeur seul) | moyenne 8,8 ms, pire 67 ms (premières images, création des blocs du calque) |
| 5. Fusionner vers le bas 2 calques qui se recouvrent sur 16 blocs | 2 885 ms | 658 ms |

Causes et corrections :
- **Bord de bloc.** Une tranche renvoyée pour un calque absent du bloc voisin reconstruisait tous les tableaux de ce voisin. Désormais, elle ne fait rien.
- **Pré-combinaison au-delà de 32 calques.** Elle est gardée tant que les calques du bas, leur ordre et leurs opacités ne changent pas. Avant, elle était refaite à chaque rendu.
- **Fusion.**
  - Les blocs sont fusionnés en parallèle (`WorkerThreadPool`).
  - Un bloc présent sur un seul des deux calques, à l'opacité 1, est recopié tel quel.
  - Un texel entièrement transparent et sans détails est sauté.
  - La fusion reste bloquante : environ 10 s pour deux calques qui se recouvrent sur les 16 × 16 blocs. Une fusion par tranches, avec progression et annulation, reste à faire.

## Options considérées

- **Données par calque, combinées une fois par bloc (retenue) :** l'affichage garde un coût constant, et la peinture, l'annulation et la sauvegarde du palier 1 se réutilisent. Combiner sur le GPU évite des boucles par texel en GDScript, trop lentes pour cacher un calque qui couvre toute la carte.
- **Combinaison côté processeur uniquement :** plus simple, mais avec 10 calques, environ 200 ms par bloc estimés. Cacher un calque de toute la carte prendrait plusieurs secondes. Gardée en repli.
- **Empiler les calques dans le shader d'affichage :** rien à combiner, mais chaque calque ajoute du travail à chaque pixel, à chaque image. Contraire à « autant de calques qu'on veut ». Écartée.
- **« 4 types par texel » au lieu de « 8 par bloc » :** plus de limite de types par bloc, mais il faut réécrire tout le palier 1 pour un gain qui ne sert qu'avec beaucoup de types. Reportée.
- **Détails en objets individuels (positions sauvegardées) :** contrôle total, mais des milliers d'objets et un format lourd. Contraire à « détails non modifiables un par un ». Écartée ; ce modèle est réservé aux décors du palier 3.

## Conséquences

- Le palier 1 est en partie revu :
  - la gomme peint `transparent` ;
  - la génération et ses bandes s'appliquent calque par calque ;
  - le format de sauvegarde passe en version 2, avec la lecture de la version 1.
- Le shader d'affichage reste celui de l'[ADR-0012](2026-12-04-0012-rendu-procedural-des-sols.md). Il gagne la lecture des détails combinés et leurs motifs (brins, fleurs, cailloux), tirés de la maquette validée.
- Le risque principal est le rendu vers texture par bloc avec le moteur Compatibility (mémoire vidéo, nombre de cibles, ordre des passes). Le prototype de mesure passe donc en premier.
- 4 sortes de détails au plus tant qu'une seule image de détails est utilisée. Une deuxième image en ajoutera 4.
- Les décors du palier 3 seront une autre sorte de calque (des objets, pas des images), avec des collisions activables. Ils feront l'objet d'un ADR distinct.
