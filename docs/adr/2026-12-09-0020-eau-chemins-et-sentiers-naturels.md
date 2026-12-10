# ADR-0020 (2026-12-09) — Eau, chemins et sentiers naturels

*Fichier : `2026-12-09-0020-eau-chemins-et-sentiers-naturels.md`*

- **Statut :** Accepté le 2026-12-10 (proposé le 2026-12-09)
- **Décidé le :** 2026-12-09
- **Spec liée :** [le monde, palier 2](../specs/world/README.md#eau-et-chemins-palier-2), [les aventuriers](../specs/aventuriers/README.md#se-déplacer)

## Contexte

Le palier 2 ajoute trois choses qui touchent presque toutes les couches du jeu :

- des **tracés** édités au geste (rivières, routes, sentiers : des points, des poignées de courbure et de largeur), avec des **ponts** automatiques et des carrefours fondus ;
- des **lacs** peints au pinceau, qui doivent se raccorder aux rivières sans joint (maquette `docs/maquettes/eau-chemins/`) ;
- des **sentiers naturels** nés du passage des aventuriers, qui attirent à leur tour les marcheurs, sans file indienne.

L'eau bloque désormais la navigation (ADR-0017 §3), les chemins la rendent moins chère, et le décor ne va plus sur l'eau ni sur les chemins (ADR-0015). Tout doit rester annulable (ADR-0007), lisible à la sauvegarde (ADR-0004), défini par données (ADR-0005), et fluide pendant qu'on fait glisser une poignée.

La maquette a validé deux choix de rendu : l'eau dessinée **à partir de la distance à la rive** (rivières et lacs dans un même champ, donc raccord parfait), et des sentiers naturels faits d'une **carte d'usure** (choix de l'utilisateur, 2026-12-09, contre des sentiers-objets).

## Décision

### 1. Catalogue des tracés (`data/trace_types.json`, ADR-0005)

Trois sortes au départ : `riviere`, `route`, `sentier`. Pour chacune : `name`, `famille` (`eau` ou `chemin`), `largeur` `[min, défaut, max]` en unités du monde (rivière 20 / 48 / 160, route 24 / 36 / 60, sentier 8 / 14 / 24), `pont` (`null`, `"pierre"`, `"planches"`), `cout` (facteur de navigation, §5) et les couleurs du rendu. `TraceTypeRegistry` les lit comme les autres catalogues. Les traits fixes du rendu (ornières de la route, berge de l'eau) dépendent de la famille et d'un drapeau `ornieres`.

### 2. Données (cœur, sans affichage)

- **`Trace`** (`src/core/traces/trace.gd`) : `id`, `type_id`, `points: Array[TracePoint]`. Un **`TracePoint`** porte `pos: Vector2`, `handle: Vector2` (la poignée de courbure sortante ; l'entrante est son opposée) et `width: float`.
- **`TraceSet`** par calque (`LayerData.traces`), comme `DecorSet` : index par identifiant et par bloc touché par la boîte englobante. Les changements passent par `LayerData.add_trace / remove_trace / replace_trace`, qui émettent `trace_changed(id)`, relayé par `WorldData.layer_trace_changed(layer_id, id)`. Les identifiants viennent d'un compteur `WorldData.new_trace_id()`, jamais réutilisé, sauvé.
- **`TraceGeometry`** (statique) :
  - chaque segment entre deux points est une **Bézier cubique** `(P_i, P_i + h_i, P_{i+1} − h_{i+1}, P_{i+1})` ;
  - **échantillonnage** à pas d'environ 8 unités : position, largeur (interpolée en *smoothstep* entre les deux points), normale ;
  - requêtes : boîte englobante, distance d'un point au tracé (et largeur locale), point du tracé le plus proche, **insertion** d'un point par découpe de de Casteljau (la courbe ne bouge pas) ;
  - **ponts** : intersections des polylignes chemin × rivière (pas de pont avec un lac). Un `Bridge` porte position, angle du chemin, longueur `(largeur de la rivière + 30) / |sin(angle entre les deux)|`, plafonnée à 3 fois la largeur de la rivière, largeur du chemin + 10, et style du catalogue. Ils ne sont **jamais sauvés** : on les recalcule.
- **Lacs** : par calque et par bloc, un **`WaterChunk`** : image L8 256² (un texel = 4 unités, la grille des sols, ADR-0011), couverture 0–255 laissée par le pinceau doux du lac. Stocké à côté des détails (`LayerData.get_water / set_water`). Le pinceau Retirer diminue la couverture.
- **Usure** : **`WearMap`** dans `SimState` (c'est l'état du monde vivant, pas une couche d'édition) :
  - par bloc débloqué, créé au premier pas, une grille de **128² cases de 8 unités** ;
  - chaque case garde deux `float` : la valeur `v` et la minute de jeu `t` de sa dernière écriture. La valeur à la minute `now` est `v · exp(−(now − t) / τ)` : **la décroissance est paresseuse**, aucune boucle ne parcourt la carte pour la faire baisser ;
  - un dépôt fait `v ← valeur(now) + d`, plafonnée à 1, et `t ← now` ;
  - un index des cases non nulles (vidé des cases retombées sous 0,01) sert à la navigation (§5).

### 3. Outils et annulation (ADR-0007)

- **Session** : `begin_trace_edit(layer, trace_id)`, `trace_drag(...)` (point, poignée de courbure ou de largeur), `end_trace_edit()`, `add_trace_point`, `insert_trace_point`, `remove_trace_point`, `new_trace`, `delete_trace`, `set_trace_type`, et pour le lac `begin_water_stroke / water_stroke_to / end_water_stroke` (même logique de segments que le pinceau de sol, ADR-0011).
- **Pendant un glissement**, le tracé est modifié en place à chaque mouvement (rendu en direct) ; le décor à dégager est seulement **masqué** par l'affichage (un ensemble d'identifiants « dégagés en aperçu »). Au lâcher, la session construit **une seule `CompositeCommand`** : `TraceEditCommand` (copies du tracé avant et après, ou `null` pour une création ou une suppression), `WaterEditCommand` (octets des `WaterChunk` touchés, avant et après) et un `DecorEditCommand` par calque pour le décor retiré.
- **Dégager le décor** : un élément de n'importe quel calque est retiré si son pied (`pied × taille`, ADR-0017) touche l'eau ou un chemin, c'est-à-dire si sa distance au tracé est inférieure à `largeur / 2 + pied × taille`, ou si la couverture du lac sous son pied dépasse la moitié.
- **Refus du décor** : `TraceSpace.blocks_decor(pos, radius)` (tracés de tous les calques, lacs, ponts) est consulté par `place_decor` (message « Pas de décor sur l'eau ni sur un chemin. ») et par le pinceau de décor, qui saute ces endroits.
- **Gomme, puce « Sentiers naturels »** : `WearEditCommand` garde les valeurs des cases touchées avant et après ; c'est la seule commande qui touche `SimState`.
- `TraceSpace` est un index commun à tous les calques (tracés par bloc, lacs), tenu à jour par les signaux du monde, partagé par la session, la navigation et la simulation.

### 4. Affichage

Ordre de dessin, du bas vers le haut, dans un même `Node2D` placé après les blocs (même `z_index` 0, l'ordre de l'arbre tranche) et sous le décor (`z_index` 1) :

1. les sols (inchangés, ADR-0012 et 0013) ;
2. **l'usure** : un `Sprite2D` par bloc usé, texture L8 128² cuite depuis `WearMap` (valeur à `now`), shader « terre tassée » : opacité en *smoothstep* de l'usure modulée par un bruit fixe, pour des bords irréguliers. La texture d'un bloc est recuite au plus une fois par seconde réelle quand il a reçu des pas, et une fois par heure de jeu pour la repousse ; quatre blocs au plus par image ;
3. **les chemins** : un `MeshInstance2D` par tracé, bande de triangles le long des échantillons, `UV.x` de −1 à 1 en travers et `UV.y` = distance le long du tracé. Deux passes : tous les **bords** (bande élargie, alpha fondu et bruité), puis tous les **cœurs** (terre, gravier, ornières à `|UV.x| ≈ 0,5` pour la route). Les bords de tous les chemins passant sous tous les cœurs, les carrefours se fondent ;
4. **l'eau** : un `Sprite2D` par bloc qui contient de l'eau, avec une **texture de couverture** L8 de 256² plus une bordure de 12 texels prise aux blocs voisins (couverture des lacs des calques visibles, plus les rivières rastérisées en GDScript : chaque texel de la boîte d'un segment reçoit la couverture du disque balayé, avec un texel d'anticrénelage). Le shader estime la **profondeur** en moyennant la couverture sur deux anneaux de 8 échantillons (rayons d'environ 16 et 40 unités) : 1 au cœur, faible près de la rive. Il en tire la couleur (bord clair, milieu, fond sombre), la **berge** (hors de l'eau, là où l'anneau voit de l'eau) et de légers reflets. Rivières et lacs passant par la même couverture, le raccord est sans joint ;
5. **les ponts** : dessinés par code (`_draw`) comme sur la maquette : dalles et parapets pour la pierre, planches et garde-corps pour le sentier ;
6. le décor, puis les aventuriers.

Un tracé modifié re-rastérise seulement les blocs de l'ancienne et de la nouvelle boîte englobante. Les calques cachés ne sont pas dessinés.

### 5. Navigation (mise à jour de l'ADR-0017 §3)

- **Eau pleine** : une case de 16 unités est pleine si son centre est à moins de `largeur / 2 + AGENT_RADIUS` d'une rivière, ou si la couverture d'un lac y dépasse la moitié. **Tous les calques comptent**, cachés compris, comme pour le décor.
- **Ponts** : les cases dont le centre est sur le tablier d'un pont sont **libres**, même au-dessus de l'eau.
- **Coût** (`AStarGrid2D.set_point_weight_scale`) : herbe 1 ; route 0,45 ; sentier tracé 0,6 ; pont comme son chemin ; **usure** : `1 − 0,5 · smoothstep(0,1, 0,7, u)` avec `u` la plus forte usure des quatre cases de 8 unités. Le plus bas coût l'emporte. L'heuristique octile reste à l'échelle 1 : elle surestime un peu sur les chemins, ce qui garde les détours petits, comme le veut la spec.
- **Mise à jour** : un tracé ou un lac modifié recalcule les cases de sa boîte ; un dépôt d'usure met à jour la case sous le pied ; une fois par heure de jeu, les cases de l'index d'usure sont recalculées (repousse).
- **Tirer au cordeau** ne doit plus couper à travers l'herbe : on ne saute d'un point à un autre que si aucune case touchée par le segment ne coûte plus que la plus chère des cases du chemin brut qu'on saute (`segment_clear(a, b, max_weight)`).

### 6. Marcher sans file indienne

Dans `Simulation._move` (état de session, non sauvé) :

- **Écart propre** : chaque aventurier tire à la connexion un `lane` dans [−1, 1], qui dérive lentement (bruit sur la minute de jeu). Le point visé est décalé perpendiculairement au segment en cours de `lane × demi-couloir`, où le demi-couloir vaut 70 % de la demi-largeur du chemin sous lui, ou 6 unités hors chemin. Si le point décalé tombe dans une case pleine, l'écart est réduit de moitié, puis annulé.
- **Écartement** : une grille de hachage (cases de 32 unités) des marcheurs ; deux marcheurs à moins de 14 unités se poussent perpendiculairement à leur marche, d'au plus la moitié de leur pas, sans jamais entrer dans une case pleine.
- **Dépôt d'usure** : à chaque pas, `d = USURE_PAR_UNITE × distance parcourue` sur la case sous le pied (et la moitié sur les quatre voisines), sauf sur l'eau, un chemin tracé ou un pont.

Les constantes (`τ`, `USURE_PAR_UNITE`, seuils) vont dans `SimTuning`. Valeurs de départ : `τ` = 3 jours de jeu, réglé pour qu'un sentier délaissé disparaisse en une à deux semaines ; `USURE_PAR_UNITE` réglé avec `--demo-trails` pour qu'un aller-retour quotidien entre deux lieux marque un sentier net en trois à cinq jours de jeu.

### 7. Sauvegarde (ADR-0004) : `format_version` 7

- `world.json` : `next_trace_id` ; chaque calque gagne `"traces": [{"id", "type", "points": [[x, y, hx, hy, largeur], …]}]` ;
- `layers/<id>/<x>_<y>_water.png` (L8) pour chaque `WaterChunk` non vide, signalé par `"water": true` dans l'entrée du bloc ;
- `sim/wear/<x>_<y>.png` (L8) : l'usure **cuite à la minute de la sauvegarde** ; au chargement, `v` = octet / 255 et `t` = minute chargée ;
- les formats 1 à 6 se chargent sans tracé, sans eau ni usure. Une sorte de tracé inconnue du catalogue est ignorée, avec un avertissement, comme un sol inconnu.

### 8. Debug et mesures

- `--demo-trails` : une prairie, quatre lieux, vingt aventuriers et le temps accéléré, pour régler l'usure ; `--demo-water` : la rivière, le pont et la route de la maquette v2.
- Panneau de debug : interrupteur **« Montrer l'usure »** (uniforme du shader d'usure en couleurs chaudes).
- `--bench-traces` : 50 tracés et 300 aventuriers en marche ; on mesure le temps d'une image pendant le glissement d'une poignée et le coût de `_move`. Les mesures seront ajoutées ici à la tâche concernée.

## Options considérées

- **Tracés en objets par calque, géométrie échantillonnée (retenu)** : on édite au geste, la forme est exacte, et les ponts se déduisent des intersections. Coût : une géométrie à recalculer à chaque glissement, limitée aux tracés touchés.
- **Rivières et routes peintes comme un sol (écarté)** : pas de points ni de poignées, largeur et ponts impossibles à déduire, et les sols sont déjà limités à 8 sortes par bloc.
- **Eau en géométrie seule (bandes pour les rivières, masque pour les lacs) (écarté)** : rapide à dessiner, mais la profondeur des deux ne se raccorde pas à l'embouchure ; la maquette l'a montré.
- **Champ de distance exact calculé sur le CPU (écarté)** : rendu de la maquette, mais un chanfrein sur 256² en GDScript coûte trop pendant un glissement. L'estimation par anneaux dans le shader en donne l'essentiel.
- **Sentiers naturels comme tracés-objets (écarté par l'utilisateur)** : plus nets, mais plus « dessinés » et délicats à faire naître.
- **Usure à décroissance globale (écarté)** : une boucle sur toute la carte à chaque heure de jeu ; la décroissance paresseuse ne coûte rien tant qu'on ne lit pas.

## Conséquences

- Le monde gagne une couche d'objets par calque (`TraceSet`) et un état vivant (`WearMap`) qui grossit avec les blocs parcourus (au plus 128 Kio par bloc).
- La navigation devient **pondérée** : les chemins trouvés ne sont plus les plus courts, et le tir au cordeau est plus prudent, donc les chemins ont plus de points. À surveiller au banc de 300 aventuriers.
- La décroissance paresseuse impose de toujours lire l'usure par `WearMap.value_at(now)`, jamais `v` seul.
- La rastérisation des rivières en GDScript est le point chaud des glissements : si le banc la trouve trop lente, la passer sur le GPU (un `SubViewport` par bloc) fera l'objet d'une mise à jour de cet ADR.
- Le décor perd des emplacements : les décors générés (ADR-0015 §3) évitent aussi l'eau et les chemins.

## Mise à jour (2026-12-09, implémentation, tâches 2 à 16)

Écarts au texte ci-dessus, décidés pendant l'implémentation :

- **§2, poignée d'entrée** : un `TracePoint` a deux poignées, `handle` (sortie) et `handle_in` (entrée), opposées sauf après l'insertion d'un point : le découpage de De Casteljau garde la courbe exacte seulement avec des longueurs différentes de chaque côté. Sauvegarde : 5 nombres `[x, y, hx, hy, largeur]` quand les poignées sont opposées, 7 sinon (`… , hix, hiy`).
- **§7, lacs** : chaque calque sauve une liste `"water": [[x, y], …]` des blocs qui ont de l'eau, plutôt qu'un drapeau dans l'entrée du bloc : un calque peut avoir de l'eau sur un bloc sans sol. Les points sont comparés à une tolérance près (le JSON perd la précision des flottants).
- **§5, heuristique** : avec l'heuristique à l'échelle 1, A* ignorait les routes. Les poids sont rangés divisés par `W_MIN` = 0,45 (le coût d'une route) : l'herbe vaut 2,22 pour `AStarGrid2D`, l'heuristique octile ne surestime plus et les chemins trouvés sont les moins chers. Les détours restent petits par les coûts eux-mêmes (un détour `d` ne vaut la route que si `d` < 0,275 × la longueur du trajet). Coût : plus de cases explorées (mesures ci-dessous).
- **§5, tirer au cordeau** : la règle « aucune case plus chère que la plus chère du chemin sauté » ne se déclenchait jamais (les cases d'approche sont de l'herbe). On compare le coût pondéré du raccourci à celui du chemin brut qu'il saute.
- **§5, chemins étroits** : une case compte comme chemin si son centre est à moins de la demi-largeur **plus une demi-case** : un sentier de 8 à 24 unités manquerait sinon le centre des cases de 16.
- **§5, mise à jour** : une modification de tracé ne demande plus l'eau et le chemin case par case ; la grille **tamponne** les tracés de la boîte, segment par segment, puis les ponts. Les croisements chemin-rivière sont gardés par paire de tracés : déplacer un tracé ne recalcule que les siens. Pendant un glissement, l'ancienne et la nouvelle boîte, quand elles se touchent, ne font qu'un seul rafraîchissement.
- **§6, écart** : le `lane` est tiré d'un hachage (graine de l'aventurier, début de session), pas du générateur partagé, pour ne pas décaler les tirages existants. Il s'efface sur les 40 dernières unités avant le but (le but est atteint exactement ; sans cela, un trajet en ligne droite ne montrait aucun écart). « Sur un chemin / sur l'eau » se lit dans les cases de la grille de navigation, pas dans `TraceSpace`, pour le coût par image de 300 marcheurs.
- **§6, usure** : `USURE_PAR_UNITE` = 0,0088 (la valeur de départ 0,0008 donnait dix fois trop peu). Avec ce réglage, le test d'un aller-retour quotidien marque un sentier net entre le 3ᵉ et le 5ᵉ jour. **Constat** : avec les comportements actuels (buts d'exploration tirés au hasard), les aventuriers repassent rarement au même endroit ; en dix jours de `--demo-trails`, l'usure reste faible et diffuse. Les sentiers naturels apparaîtront avec des lieux où l'on revient (quêtes, villes, points d'intérêt).
- **§4, eau** : chaque sprite ne dessine que son bloc (sa région sans la bordure de 12 texels) : les bordures superposées faisaient des coutures sombres. Les rivières sont rastérisées sur un échantillon sur quatre (cordes à une fraction de texel de la courbe), ce qui divise le temps par 2,6.
- **§4, chemins et ponts** : les bandes s'estompent aux deux bouts (alpha de sommet sur ~0,8 largeur) ; un pont n'est dessiné que pour un chemin d'un calque visible (la navigation compte tous les calques).
- **§3, outils** : Rivière, Lac et Chemin sont ajoutés en fin de `EditorUI.Tool` (11, 12, 13). Un clic ne choisit qu'un tracé du calque actif et de la famille de l'outil. Le pinceau du lac va de 32 à 480 unités (160 par défaut). Les icônes, absentes de Keyline, sont dessinées au même trait (`assets/icons/traces/`).

### Mesures (`--bench-traces`, 2026-12-09, RTX 3060 portable, Compatibility)

50 tracés (25 rivières, 25 chemins) sur 4 × 4 blocs :

| Mesure | Avant | Après |
|---|---|---|
| Glisser un point, part de la session (tracés, ponts, grille de navigation) | 1 755 ms/pas | 39 ms/pas |
| Glisser un point, eau re-rastérisée (4 blocs) | 215 ms/pas | 83 ms/pas |
| Glisser un point, chemins redessinés | — | 0,15 ms/pas |
| A* entre deux lieux au hasard (à travers 4 × 4 blocs) | — | 30 ms par chemin |
| 300 aventuriers en ligne parmi les tracés | — | 43 i/s, simulation 2,1 ms/image |

**Suite** : la rastérisation de l'eau en GDScript reste au-dessus du budget d'une image pendant un glissement (environ 12 images par seconde quand une rivière longue traverse quatre blocs). La passer sur le GPU (un `SubViewport` par bloc, ou la bande de la rivière dessinée directement pendant le glissement) fera l'objet d'une prochaine mise à jour. Le coût d'A* vient surtout des longs trajets à travers toute la carte ouverte ; il est payé une fois par trajet, pas par image.

## Mise à jour (2026-12-10, relecture de la branche)

- **Une seule définition d'une case** : la grille de navigation lit toujours les tracés par le tampon (`_stamp_traces`), même pour une case seule ; la boîte rafraîchie est agrandie d'une case (la marge des chemins) et couvre les tabliers des ponts touchés, avant et après la modification. Une grille tenue à jour modification par modification est identique à une grille reconstruite (test).
- **Repousse horaire** : elle ne relit plus les tracés ; elle repart du coût des chemins gardé par case et ne visite que les cases usées (avant : 0,46 s par heure de jeu sur une carte de 30 tracés).
- **Grands lacs** : quand la spirale de `nearest_free` ne trouve rien, la recherche continue en inondation sur toute la grille ; un aventurier au milieu d'un lac rejoint la rive.
- **Blocs verrouillés** : le shader des chemins lit un masque d'un texel par bloc et n'écrit rien sur un bloc verrouillé ; un pont dont le croisement est sur un bloc verrouillé n'est pas dessiné. Tout apparaît au déblocage.
- **Pinceau du lac** (retour de l'utilisateur : peindre un lac saccadait, environ 190 ms par mouvement de souris) : le signal de l'eau d'un bloc porte la zone changée ; le pinceau l'émet une fois par mouvement et par bloc, pour la portée de ses touches, et crée un bloc d'eau vide sans signal. La navigation et l'affichage ne recalculent que cette zone (avant : le bloc entier, à chaque touche). La rastérisation copie les parties des blocs voisins sans maximum texel par texel quand un seul calque les remplit. Résultat : environ 2 ms par mouvement.

*Mise à jour (2026-12-10, palier eau et îles) : les lacs en couverture par calque (`WaterChunk`, §2) et leur rendu par anneaux (§4.4) sont remplacés par la hauteur du sol et les étendues d'eau de l'ADR-0022. Les tracés, les ponts, les chemins et l'usure ne changent pas.*
