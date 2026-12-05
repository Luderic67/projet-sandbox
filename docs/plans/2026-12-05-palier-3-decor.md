# Palier 3 — Décor : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** 20 types de décor posés un par un ou au pinceau, sur les calques, teintables, sélectionnables, sauvegardés, générés avec le terrain, et affichés dans le style de la maquette v2.

**Architecture :**
- **Cœur.** Chaque calque porte un `DecorSet` d'éléments (`DecorItem`). La session ajoute la pose au clic, le pinceau, la gomme et la sélection. Toute modification passe par une `DecorEditCommand` (copies avant et après).
- **Génération.** Un `DecorGenerator` déterministe sème le décor d'après le sol que la génération vient d'écrire.
- **Affichage.** Trois atlas sont cuits au démarrage. Chaque élément est un `Sprite2D`, rangé dans un nœud trié en `y` par calque, avec une ombre à part.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/world/README.md](../specs/world/README.md), section « Décor (palier 3) » ;
- [ADR-0015](../adr/2026-12-05-0015-decor-objets-par-calque.md), qui fixe les données, les outils, la génération, l'affichage et le format 4 ;
- ADR 0013, 0007, 0008, 0004, 0005 ;
- maquette : `docs/maquettes/decors-catalogue.html`. Ses fonctions `DRAW.*` sont à porter, sans l'herbe de fond ni les ombres.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**. Aucune logique métier dans `src/view/`.
- **Les 20 ids, dans cet ordre :**
  - `chene`, `bouleau`, `saule`, `sapin`, `pin`, `epicea_neige`, `arbre_mort` (famille `arbres`) ;
  - `buisson`, `buisson_baies`, `ronces`, `fougeres`, `roseaux`, `hautes_herbes`, `champignons` (famille `vegetation`) ;
  - `rocher`, `rocher_moussu`, `eboulis`, `menhir` (famille `roches`) ;
  - `souche`, `tronc` (famille `bois`).
- **Familles et titres :** `arbres` « Arbres », `vegetation` « Végétation basse », `roches` « Roches », `bois` « Bois ».
- **Bornes :**
  - taille d'un élément entre `0.25` et `4` ;
  - réglage Taille entre `0.5` et `2` ;
  - variation entre `0` et `1` (`0.25` par défaut) ;
  - densité entre `0.05` et `1` (`0.5` par défaut) ;
  - espacement entre `8` et `200` unités (`40` par défaut) ;
  - variation automatique de taille : ± `12 %` ;
  - écart à variation 1 : teinte ± `0.04`, saturation ± `0.25`, valeur ± `0.20`.
- **Pas de rotation et de taille de la sélection :** `15°` et ×`1.1` (÷`1.1`).
- **Messages au joueur, exactement :**
  - `Cochez au moins un type de décor.` ;
  - `Le décor ne peut pas aller sur un bloc verrouillé.` ;
  - `Type de décor inconnu : %s`.
- **Format de sauvegarde :** `4`. Les champs suivent l'ADR-0015 §5.
- **Tests :** `timeout 170 ./run_tests.sh` reste vert à la fin de chaque tâche.

## Review Focus

1. **Annuler une fusion** de deux calques qui portent du décor : chaque élément revient sur son calque, avec son opacité d'origine.
2. **Déplacer une sélection** dont un seul élément tomberait sur un bloc verrouillé : rien ne bouge, le message s'affiche une fois, aucune étape n'est ajoutée à l'historique.
3. **Pinceau repassé sur la même zone :** aucun élément ne s'ajoute à moins de l'espacement d'un autre.
4. **Monde sauvegardé avec un type inconnu** (fichier retouché à la main) : l'élément est gardé, il est réécrit à l'identique à la sauvegarde suivante, et l'avertissement s'affiche.
5. **Pose au clic sur un calque caché ou verrouillé**, ou sans aucun calque : on obtient le message, ou « Calque 1 » est créé, comme pour la peinture.

---

### Task 1: Decor catalogue

**Files :**
- Create : `data/decor_types.json`, `src/core/decor/decor_type_def.gd`, `src/core/decor/decor_type_registry.gd`
- Test : `tests/core/test_decor_types.gd`

**Interfaces :**
- Produit : `DecorTypeDef` (`id`, `name`, `famille`, `dessin`, `couleur: Color`, `etendue: float`, `rayon: float`, `ombre: Vector2`, `formes: int`) et `const FAMILIES` / `FAMILY_TITLES`.
- Produit : `DecorTypeRegistry` avec :
  - `DEFAULT_PATH`, `load_from_file(path) -> PackedStringArray`, `load_from_string(text) -> PackedStringArray` ;
  - `defs()`, `get_def(id)`, `has(id)`, `by_family(f)` ;
  - `warnings`.

  Comme `DetailTypeRegistry`, un fichier en erreur n'enregistre aucun type. Un `dessin` inconnu ignore le type avec un avertissement.
- Valeurs (`etendue` / `rayon`, `couleur`) :
  - `chene` 84/26 `#3a4e2d` ;
  - `bouleau` 60/18 `#5a6c3b` ;
  - `saule` 84/28 `#56693a` ;
  - `sapin` 64/20 `#2b3f28` ;
  - `pin` 84/26 `#3f513b` ;
  - `epicea_neige` 64/20 `#2b3f2b` ;
  - `arbre_mort` 64/22 `#5a4b3c` ;
  - `buisson` 36/10 `#3b4e2d` ;
  - `buisson_baies` 36/10 `#3a4d2d` ;
  - `ronces` 40/12 `#34462a` ;
  - `fougeres` 36/11 `#55703a` ;
  - `roseaux` 36/10 `#6b7342` ;
  - `hautes_herbes` 36/11 `#7d8248` ;
  - `champignons` 18/6 `#8a5a3a` ;
  - `rocher` 32/10 `#7a766e` ;
  - `rocher_moussu` 56/18 `#6e6c66` ;
  - `eboulis` 48/16 `#7a766e` ;
  - `menhir` 36/9 `#75726a` ;
  - `souche` 28/8 `#4e3826` ;
  - `tronc` 60/14 `#5a4230`.

  `ombre` vaut `[rayon × 1.1, rayon × 0.9]`, sauf `tronc` `[30, 7]` et `menhir` `[18, 6]`. `formes` vaut 3 partout.

- [ ] Tests :
  - les 20 ids dans l'ordre, avec leur famille ;
  - `get_def("chene").etendue == 84`, sa couleur `#3a4e2d`, ses 3 formes ;
  - un JSON sans `couleur` donne une erreur et aucun type ;
  - un `dessin` inconnu donne un avertissement et le type est ignoré ;
  - `formes` < 3 est refusé.
- [ ] Les voir échouer, implémenter, les voir passer. Suite verte. Commit.

### Task 2: Decor items on layers

**Files :**
- Create : `src/core/decor/decor_item.gd`, `src/core/decor/decor_set.gd`
- Modify : `src/core/layers/layer_data.gd`, `src/core/world_data.gd`
- Test : `tests/core/test_decor_set.gd`

**Interfaces :**
- Produit : `DecorItem`, avec :
  - les champs `id`, `type_id`, `pos: Vector2`, `forme`, `taille`, `angle`, `couleur: Color`, `naturelle := true`, `ecart: Vector3`, `opacite := 1.0` ;
  - `const MIN_TAILLE := 0.25`, `MAX_TAILLE := 4.0` ;
  - `copy() -> DecorItem` ;
  - `final_color(natural: Color) -> Color`, qui applique l'écart en TSV, borné à [0, 1].
- Produit : `DecorSet`, avec :
  - `add(item)`, `remove(id) -> DecorItem`, `get_item(id)`, `has(id)` ;
  - `ids() -> PackedInt32Array` (triés), `count()` ;
  - `in_rect(r: Rect2) -> Array[DecorItem]`, `in_circle(p, radius) -> Array[DecorItem]`, `in_chunk(c) -> Array[DecorItem]` ;
  - `any_within(p, dist) -> bool` ;
  - `pick(p, registry) -> int` : −1 quand rien ne touche. Sinon, le pied le plus bas parmi les éléments où `pos.distance_to(p) <= rayon × taille`.
- Produit : sur `LayerData`, `decor: DecorSet`, `add_decor(item)`, `remove_decor(id)`, `replace_decor(item)` et le signal `decor_changed(id: int)`. `duplicate_as` copie les éléments sous de nouveaux ids, pris dans `world().new_decor_id()`.
- Produit : sur `WorldData`, `new_decor_id() -> int`, `reserve_decor_ids(max_id)` et le signal relais `layer_decor_changed(layer_id: int, id: int)`, branché dans `set_stack` comme `layer_chunk_changed`.

- [ ] Tests :
  - `in_rect` et `in_chunk` suivent un élément après `replace_decor` qui le déplace d'un bloc à l'autre ;
  - `pick` renvoie l'élément le plus bas de deux cercles qui se chevauchent ;
  - `final_color` avec `ecart = (0, 0, 0)` rend la couleur de base ; avec `naturelle`, il part de la couleur passée ;
  - `duplicate_as` donne des ids neufs et des copies indépendantes ;
  - `decor_changed` est relayé par le monde.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 3: Placing one by one

**Files :**
- Create : `src/core/decor/decor_settings.gd`, `src/core/decor/decor_picker.gd`, `src/core/commands/decor_edit_command.gd`
- Modify : `src/core/world_session.gd`
- Test : `tests/core/test_decor_placing.gd`

**Interfaces :**
- Produit : `DecorSettings`, avec :
  - `choices: Array[Dictionary]`, chacun `{"type": String, "proportion": float, "couleur": Color, "naturelle": bool}` ;
  - `taille := 1.0`, `variation := 0.25`, `diametre := 192.0`, `densite := 0.5`, `espacement := 40.0` ;
  - `static of(type_ids: PackedStringArray) -> DecorSettings`, avec des proportions égales et la couleur naturelle.
- Produit : `DecorPicker.new(seed: int)` et `next(settings, registry) -> DecorItem`. L'élément rendu n'a pas d'id, et sa position est nulle. Il est `null` quand aucun choix n'a une proportion positive.
- Produit : `DecorEditCommand.new(layer, label, before: Array[DecorItem], after: Array[DecorItem])`. `apply` et `revert` suivent l'ADR-0015 §1. `memory_cost` vaut 160 par élément.
- Produit : sur `WorldSession` :
  - `decor_registry` ;
  - `const MSG_NO_DECOR_TYPE`, `MSG_DECOR_LOCKED` ;
  - `next_decor(settings) -> DecorItem`, qui avertit et rend `null` sans type ;
  - `place_decor(item, pos) -> bool` : une étape « Poser (type) ». Elle passe par `_edit_target`, donc crée « Calque 1 » au besoin. Elle est refusée sans bruit quand le pied est sur un bloc verrouillé.
  - `decor_seed(s)`, pour fixer la graine des tests.

- [ ] Tests :
  - sur 2 000 tirages, les proportions 3:1 donnent 75 % ± 4 % du premier type ;
  - `variation = 0` donne un `ecart` nul ; `variation = 1` borne `ecart` à (0,04 ; 0,25 ; 0,20) ;
  - la taille reste dans `taille × [0.88, 1.12]` ;
  - poser puis annuler, puis rétablir : l'élément revient avec le même id ;
  - sans calque, « Calque 1 » est créé, et une seule annulation retire tout ;
  - sur un calque caché, `MSG_LAYER_HIDDEN` et rien n'est posé ;
  - sur un bloc verrouillé, rien n'est posé ;
  - sans type coché, `MSG_NO_DECOR_TYPE`.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 4: Decor brush and decor eraser

**Files :**
- Create : `src/core/decor/decor_brush.gd`, `src/core/decor/decor_eraser.gd`
- Modify : `src/core/world_session.gd`, `src/core/brush_settings.gd`
- Test : `tests/core/test_decor_brush.gd`

**Interfaces :**
- Produit : `DecorBrush.new(layer, label, settings, registry, picker)`, avec `stroke_to(pos)` et `finish() -> DecorEditCommand` (`null` si rien n'a changé). L'algorithme est celui de l'ADR-0015 §2.
- Produit : `DecorEraser.new(layer, label, diameter, type_ids)`, avec `stroke_to(pos)` et `finish()`.
- Produit : `BrushSettings.erase_decor := false` et `erase_decor_ids := PackedStringArray()`.
- Produit : sur la session :
  - `begin_decor_stroke(settings)`, `decor_stroke_to(pos)`, `end_decor_stroke()` ;
  - `is_busy()` vaut aussi pour ce trait ;
  - `begin_stroke` avec `erase_decor` mène un `DecorEraser` en parallèle. `end_stroke` réunit les deux commandes en une étape.

- [ ] Tests :
  - un trait sur un calque vide ne laisse aucune paire d'éléments à moins de `espacement` ;
  - repasser deux fois au même endroit respecte encore l'espacement ;
  - la densité 1 pose au moins 2 fois plus d'éléments que la densité 0,3 ;
  - aucun élément n'est posé sur un bloc verrouillé ;
  - une annulation retire tout le trait ;
  - la gomme limitée à `rocher` laisse les `chene` ;
  - un trait de gomme qui efface sol et décor s'annule en une seule étape.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 5: Selection

**Files :**
- Modify : `src/core/world_session.gd`
- Test : `tests/core/test_decor_selection.gd`

**Interfaces :**
- Produit : sur la session :
  - `selection: PackedInt32Array` et le signal `selection_changed` ;
  - `select_at(pos, toggle: bool)` et `select_rect(r: Rect2, add: bool)` ;
  - `clear_selection()` ;
  - `begin_move()`, `preview_move(delta: Vector2)`, `end_move() -> bool` ;
  - `rotate_selection(degrees: float) -> bool` et `scale_selection(factor: float) -> bool`, la taille bornée ;
  - `recolor_selection(couleur: Color, naturelle: bool) -> bool` ;
  - `delete_selection() -> bool`.

  Chaque action réussie fait une étape. La sélection est vidée dans les cas de l'ADR-0015 §2.

- [ ] Tests :
  - un clic sur deux éléments qui se chevauchent prend celui de devant ; Maj l'ajoute ou le retire ;
  - le rectangle prend les pieds qu'il contient ;
  - déplacer puis annuler ;
  - un déplacement vers un bloc verrouillé ne change rien, avertit une fois et n'ajoute aucune étape ;
  - recolorer garde `ecart` ; `naturelle` rend la couleur du type ;
  - la rotation de 15° garde les positions ;
  - la taille est bornée à 4 ;
  - supprimer puis annuler ;
  - la sélection est vidée par un changement de calque actif, par le verrou du calque, et par une annulation.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 6: Layer operations carry the decor

**Files :**
- Modify : `src/core/world_session.gd` (`merge_layer_down`), `src/core/commands/layer_stack_command.gd` (`memory_cost`)
- Test : `tests/core/test_decor_layers.gd`

- [ ] Tests :
  - fusionner un calque d'opacité 0,5 qui porte 3 éléments : le calque du dessous les reçoit avec `opacite` 0,5 ; ses propres éléments prennent son ancienne opacité ;
  - une annulation rend chaque élément à son calque, à l'identique ;
  - dupliquer un calque copie son décor ; supprimer puis annuler le rend ;
  - un calque qui ne porte que du décor, sans aucun bloc de sol, se fusionne et se duplique.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 7: Save format 4

**Files :**
- Modify : `src/core/world_serializer.gd`
- Test : `tests/core/test_world_serializer.gd`

- [ ] Tests :
  - un aller-retour garde chaque champ de chaque élément : id, type, position, forme, taille, angle (degrés dans le fichier), couleur ou `"naturelle"`, écart, opacité omise à 1 ;
  - le compteur d'ids repart au-dessus du plus grand ;
  - un monde de format 3 s'ouvre sans décor ;
  - un type inconnu est gardé et réécrit, avec l'avertissement ;
  - une entrée de décor invalide rend le monde illisible (`ERR_UNREADABLE`).
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 8: Decor generation

**Files :**
- Create : `src/core/decor/decor_generator.gd`
- Modify : `data/generation.json`, `src/core/ground/generation_rules.gd`, `src/core/world_session.gd` (`generate_at`)
- Test : `tests/core/test_decor_generation.gd`

**Interfaces :**
- Produit : `GenerationRules.decor`, avec :
  - `{"foret_echelle": float, "foret_seuil": float, "sols": {ground_id: {"densite": float, "groupes": bool, "types": {type_id: float}}}}` ;
  - par défaut, aucune règle de sol.
- Produit : `DecorGenerator.new(seed, rules, registry)` et `items_for(layer, c) -> Array[DecorItem]`, sans id.
- Règles de `data/generation.json` :
  - `herbe` : densité 0,55, groupes, `chene` 4, `bouleau` 2, `buisson` 3, `buisson_baies` 1, `fougeres` 1, `souche` 0,5, `tronc` 0,3, `champignons` 0,5 ;
  - `terre_battue` : densité 0,08, éparse, `buisson` 2, `hautes_herbes` 2, `rocher` 1 ;
  - `roche` : densité 0,18, éparse, `rocher` 3, `rocher_moussu` 1, `eboulis` 2, `menhir` 0,2, `pin` 1 ;
  - `boue_retournee` : densité 0,35, éparse, `roseaux` 4, `arbre_mort` 1, `saule` 1 ;
  - `neige_poudreuse` : densité 0,4, groupes, `epicea_neige` 4, `sapin` 2, `rocher` 1 ;
  - aucune entrée pour les sables ;
  - `foret_echelle` 900, `foret_seuil` 0,5.

- [ ] Tests :
  - la même graine donne les mêmes éléments, aux mêmes positions et avec les mêmes types ;
  - un bloc 100 % `sable_fin` ne reçoit rien ;
  - un bloc 100 % `roche` ne reçoit aucun `chene` ;
  - `generate_at` remplace le décor du bloc sur le calque actif, garde celui des blocs voisins, et s'annule en une étape ;
  - le décor reste sur les blocs générés.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 9: Decor display

**Files :**
- Create : `src/view/decor/decor_painter.gd`, `src/view/decor/decor_atlas.gd`, `src/view/decor/decor_view.gd`, `src/view/shaders/decor.gdshader`
- Modify : `src/view/world_view.gd`, `src/main.gd`
- Test : `tests/view/test_decor_view.gd`

**Interfaces :**
- Produit : `DecorPainter.paint(ci: CanvasItem, dessin: String, forme: int, pass_index: int, natural: Color)`. Il dessine dans un repère de 150 × 150 (celui des esquisses), et la case est mise à l'échelle par l'appelant. Les passes sont `0` dessous, `1` masse en gris relatif ÷ 2, `2` dessus.
- Produit : `DecorAtlas`, avec :
  - `const CELL := 192`, `COLUMNS := 8` ;
  - `build(registry)`, qui cuit de façon asynchrone et émet `built` ;
  - `region(type_id, forme) -> Rect2` ;
  - `textures() -> Array[Texture2D]`, les trois atlas ;
  - en headless, des textures vides, et `built` est émis quand même.
- Produit : `DecorView`, avec :
  - `bind(world, registry, atlas)` ;
  - `set_ghost(item: DecorItem)`, `null` pour le cacher ;
  - `set_selection(layer_id, ids)` et `set_selection_rect(r, visible)` ;
  - `item_node(layer_id, id) -> Sprite2D`, `layer_node(layer_id) -> Node2D`.
- Produit : `WorldView`, qui transmet `set_decor_ghost`, `set_decor_selection` et `set_selection_rect`.

- [ ] Tests (headless, sans pixels) :
  - ajouter un élément crée son nœud et son ombre ; le retirer les libère ;
  - le nœud est à `pos`, avec l'angle, la taille × `etendue` ÷ `CELL`, et `self_modulate` = `final_color` × opacité ;
  - les nœuds de calque suivent l'ordre de la pile, la visibilité et l'opacité ;
  - un type inconnu ne crée pas de nœud.
- [ ] Porter les 20 dessins de la maquette dans `DecorPainter`, en marquant chaque primitive pour sa passe. Vérifier en jeu, sur une capture, une rangée de chaque type à 300 %.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 10: Editor UI

**Files :**
- Modify : `src/view/ui/editor_ui.gd`
- Test : `tests/view/test_editor_ui.gd`

- [ ] Outils, avant « Mannequin » : « Poser un décor », « Pinceau de décor », « Sélection ».
- [ ] **Panneau du décor :** les types par famille, une case à cocher par type, une pastille `ColorPickerButton` et un bouton « ↺ » (« naturelle »), un curseur de proportion sous chaque type coché. Puis Taille (50–200 %), Variation (0–100 %), et pour le pinceau Taille du pinceau, Densité et Espacement.
- [ ] **Gomme :** une case « Décors » et la liste des types (tous cochés), qui remplissent `erase_decor` et `erase_decor_ids`.
- [ ] **Sélection :**
  - un clic, ou un glisser en rectangle ;
  - glisser sur un élément sélectionné le déplace ;
  - Maj, Échap, Suppr ;
  - R et Maj+R pour pivoter, + et − pour la taille ;
  - un bloc « N sélectionnés » avec ↺ 15°, ↻ 15°, −, +, une pastille « Recolorer », « Couleur naturelle » et « Supprimer ».
- [ ] **Fantôme :** il suit le curseur avec l'outil de pose ; l'élément suivant est tiré après chaque pose.
- [ ] Tests :
  - les outils et leurs boîtes de réglages ;
  - `decor_settings()` rend les types cochés, leurs couleurs et leurs proportions ;
  - la gomme rend `erase_decor` ;
  - Suppr supprime la sélection.
- [ ] Suite verte. Commit.

### Task 11: Example template

**Files :**
- Modify : `src/core/templates/example_template.gd`
- Test : `tests/core/test_world_session.gd`

- [ ] Ajouter le calque « Décors » au-dessus des trois autres, posé au pinceau de décor avec une graine fixe :
  - une forêt de feuillus au nord-ouest de la prairie ;
  - un bois de conifères et d'épicéas enneigés sur la neige ;
  - des rochers, des éboulis et une pierre dressée sur la crête ;
  - des roseaux, des arbres morts et un saule dans le marais ;
  - des souches, des troncs couchés, des champignons et des fougères en lisière ;
  - quelques ronces et hautes herbes.

  Le calque actif reste « Terrain ».
- [ ] Test : les 4 calques ; les 20 types présents ; aucun élément sur un bloc verrouillé ; l'application reste sous 3 s.
- [ ] Suite verte. Commit.

### Task 12: Measures, visual check, review

- [ ] Ajouter `--bench-decor` :
  - une forêt dense (densité 1, espacement 40) sur les 16 blocs, puis sur 64 blocs ;
  - mesurer les images par seconde dézoomé et à 100 %, le temps par image d'un trait du pinceau de décor, et la mémoire vidéo.

  Noter les résultats dans l'ADR-0015. Si la fluidité ne tient pas, passer au repli de l'ADR.
- [ ] Faire des captures du modèle d'exemple (vue d'ensemble, forêt, neige, marais, crête) et d'une rangée de types teintés. Corriger les dessins si besoin.
- [ ] Relecture finale de la branche et corrections. Feuille de route : palier 3 « En vérification ». Commit.
