# Palier 1 — Terrain et terraforming : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** sur l'espace vierge (ardoise), le joueur peint des sols au rendu « texturé peint » calculé. Il dispose de la gomme, du remplissage, de l'adoucissement et de la génération de terrain. Les raccords entre blocs se font sans couture, l'annulation est exacte, et la sauvegarde restitue tout à l'identique.

**Architecture :**
- **Données (`src/core/`).** Les outils écrivent dans les octets des cartes de poids des blocs, par l'intermédiaire d'un `GroundCanvas`. Pour une opération, le canevas :
  - copie les octets ;
  - garde l'état « avant » ;
  - pousse les changements vers les images à chaque image du jeu ;
  - produit à la fin une commande annulable compressée.
- **Génération.** Elle est déterministe (`FastNoiseLite`, coordonnées monde). Les bandes de raccord des blocs « générés intacts » sont recalculées dans la même commande que l'opération qui les rend nécessaires.
- **Affichage (`src/view/`).** Il reconstruit une texture 258 × 258 par bloc (bordure recopiée chez les voisins) et rend les sols avec un shader procédural.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/world/README.md](../specs/world/README.md), section « Terrain et terraforming (palier 1) » ;
- ADR [0011](../adr/2026-12-04-0011-peinture-des-sols-par-bloc.md), [0012](../adr/2026-12-04-0012-rendu-procedural-des-sols.md), [0008 et sa mise à jour du 2026-12-04](../adr/2026-12-03-0008-generation-par-bloc.md) ;
- ADR [0001](../adr/2026-12-03-0001-godot-gdscript.md) à [0010](../adr/2026-12-04-0010-fond-verrouille-et-grille.md).

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement. Aucune logique métier dans `src/view/` (ADR-0001, ADR-0002).
- Un bloc fait `256` × `256` texels, 1 texel = `4` unités. La palette compte `8` types au plus, avec le poids de `palette[i]` dans le canal `i % 4` de `ground[i / 4]` (ADR-0003).
- **Poids :** des octets dont la somme fait **exactement `255`** sur chaque texel, après chaque opération (ADR-0011).
- **Message de palette pleine**, exactement : `Ce bloc contient déjà 8 types de sol. Retirez-en un pour en peindre un nouveau.` Il s'affiche une seule fois par opération.
- **Pinceau :** de `8` à `512` unités de diamètre. Touches espacées d'un quart du rayon. Budget de `6` ms par image pour les touches (ADR-0011).
- **Remplissage :** 4-connexité, avec un budget de `8` ms par image. La progression s'affiche au-delà de `0,3` s, avec un bouton « Annuler ». Pas de thread.
- **Historique :** au moins `50` étapes, et un plafond de `268435456` octets (256 Mo), avec des instantanés compressés en PNG (ADR-0007, ADR-0011).
- **Génération :**
  - `FastNoiseLite` échantillonné en coordonnées monde, avec `get_image(..., normalize = false)` ;
  - bande de raccord de `16` texels ;
  - champ facultatif `"genere_intact"` par bloc dans `world.json`, et `format_version` reste à `1` (ADR-0008).
- **Rendu :**
  - texture de poids de `258` × `258` par bloc (bordure d'un texel) ;
  - bruits en coordonnées monde, sans aucune image de sol ;
  - motifs `prairie`, `cailloux`, `fissures`, `grain` et `aplat`, codés `0` à `4` dans cet ordre ;
  - grille de repère multipliée par la part de `vierge`, et touche **G** pour l'afficher partout (ADR-0012).
- **Performance :** 60 i/s en 1080p avec les 16 × 16 blocs (ADR-0006). Mesurer et noter sur la machine de l'auteur.
- Tous les textes affichés au joueur sont en **français**.

**Commandes** (bash, depuis la racine du dépôt) :

```bash
GODOT="/c/Users/frlud/Documents/Création de jeux/Godot 4.7.2/Godot_v4.7.2-stable_win64_console.exe"
./run_tests.sh                                   # ré-import + tous les tests (échoue aussi sur SCRIPT ERROR)
"$GODOT" --path . -- --screenshot=<chemin.png>   # capture après 3 s
"$GODOT" --path . -- --unlock-all --screenshot=<chemin.png>
```

## Points de vigilance

1. **Une ancienne sauvegarde du palier 0**, avec des blocs en `herbe` et sans `genere_intact`. Elle se charge sans avertissement, les blocs ne sont pas « intacts », et le rendu fonctionne (tests : tâches 2 et 9).
2. **Un trait de pinceau sur une frontière de blocs** au plus gros diamètre et avec une dureté de 0. Aucune couture ne doit apparaître : la bordure de 258 texels doit porter les valeurs du voisin (test : tâche 9, et vérification visuelle à la tâche 10).
3. **Annuler un trait qui a touché un bloc généré intact et ses voisins.** Les statuts « intact », les palettes et les bandes reviennent octet pour octet (tests : tâches 5 et 6).
4. **Un 9e type sur un trait à cheval sur deux blocs**, dont un seul est plein. L'autre bloc est peint, et le message apparaît une seule fois (test : tâche 6).
5. **Sauvegarder, peindre ou annuler pendant un remplissage en cours.** Tout est refusé jusqu'à la fin. « Annuler » remet les blocs exactement dans leur état d'avant (tests : tâches 7 et 8).

Autre cas couvert : un fichier `ground_types.json` modifié avec un `motif` inconnu donne un avertissement et un rendu en `aplat`, sans planter (test : tâche 1).

---

## Structure des fichiers

```
data/ground_types.json                 # + objet "texture" par type (motif + paramètres)
data/generation.json                   # couches de génération (nouveau)
src/core/ground_texture.gd             # GroundTexture — motif + 5 paramètres (nouveau)
src/core/ground_type_def.gd            # + texture: GroundTexture
src/core/ground_type_registry.gd       # + lecture de "texture", warnings
src/core/weight_math.gd                # WeightMath — normalisation à 255, profil de touche (nouveau)
src/core/chunk_data.gd                 # + slots, octets, nettoyage, genere_intact, is_blank
src/core/world_data.gd                 # + signal chunk_ground_changed, neighbors4
src/core/world_serializer.gd           # + genere_intact
src/core/ground/chunk_snapshot.gd      # ChunkSnapshot — rectangle compressé avant/après (nouveau)
src/core/ground/ground_canvas.gd       # GroundCanvas — octets en cours d'édition + commande (nouveau)
src/core/commands/ground_edit_command.gd # GroundEditCommand (nouveau)
src/core/commands/command_history.gd   # + plafond mémoire
src/core/commands/edit_command.gd      # + memory_cost()
src/core/ground/terrain_generator.gd   # TerrainGenerator — base + bandes (nouveau)
src/core/ground/generation_rules.gd    # GenerationRules — lecture de data/generation.json (nouveau)
src/core/ground/ground_brush.gd        # GroundBrush — peinture, gomme, adoucissement (nouveau)
src/core/ground/ground_fill.gd         # GroundFill — remplissage par tranches (nouveau)
src/core/world_session.gd              # + mode de déblocage, générer, traits, remplissage, notices
src/view/ground_texture_builder.gd     # GroundTextureBuilder — images 258×258 remappées (nouveau)
src/view/shaders/ground.gdshader       # remplace ground_flat.gdshader
src/view/chunk_view.gd                 # rendu procédural + mise à jour en direct
src/view/world_view.gd                 # rafraîchissement groupé, grille partout, cercle du pinceau
src/view/ui/editor_ui.gd               # nouveaux outils, réglages, progression, notices
tests/core/test_*.gd, tests/view/test_*.gd
```

---

### Task 1: Ground textures in data

**Fichiers :**
- Créer : `src/core/ground_texture.gd`
- Modifier : `src/core/ground_type_def.gd`, `src/core/ground_type_registry.gd`, `data/ground_types.json`
- Test : `tests/core/test_ground_type_registry.gd`

**Interfaces :**
- Produit : `class_name GroundTexture extends RefCounted`, avec :
  - `enum Motif { PRAIRIE, CAILLOUX, FISSURES, GRAIN, APLAT }` ;
  - `const MOTIF_NAMES := ["prairie", "cailloux", "fissures", "grain", "aplat"]` ;
  - `var motif: int = Motif.APLAT`, et les flottants `nuance`, `grain`, `densite`, `contraste`, `teinte`, entre `0` et `1`, valant `0` par défaut ;
  - `func params() -> Vector4` qui renvoie `(nuance, grain, densite, contraste)`.
- Produit : `GroundTypeDef.texture: GroundTexture`, jamais nul (aplat par défaut).
- Produit : `GroundTypeRegistry.warnings: PackedStringArray`, rempli par `load_from_string`. Il n'est pas bloquant, contrairement aux erreurs.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_textures_par_defaut():
	var reg := GroundTypeRegistry.new()
	assert_eq(reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(reg.warnings.size(), 0)
	assert_eq(reg.get_def("herbe").texture.motif, GroundTexture.Motif.PRAIRIE)
	assert_eq(reg.get_def("terre").texture.motif, GroundTexture.Motif.CAILLOUX)
	assert_eq(reg.get_def("roche").texture.motif, GroundTexture.Motif.FISSURES)
	assert_eq(reg.get_def("sable").texture.motif, GroundTexture.Motif.GRAIN)
	assert_eq(reg.get_def("vierge").texture.motif, GroundTexture.Motif.APLAT)

func test_texture_absente_donne_un_aplat_sans_avertissement():
	var reg := GroundTypeRegistry.new()
	reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#102030","priority":0}]}')
	assert_eq(reg.get_def("a").texture.motif, GroundTexture.Motif.APLAT)
	assert_eq(reg.warnings.size(), 0)

func test_motif_inconnu_donne_un_aplat_et_un_avertissement():
	var reg := GroundTypeRegistry.new()
	var errs := reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#102030","priority":0,"texture":{"motif":"spirales","nuance":0.5}}]}')
	assert_eq(errs.size(), 0)
	assert_eq(reg.get_def("a").texture.motif, GroundTexture.Motif.APLAT)
	assert_eq(reg.warnings, PackedStringArray(["Type de sol « a » : motif inconnu « spirales », affiché en aplat."]))

func test_parametres_bornes_entre_0_et_1():
	var reg := GroundTypeRegistry.new()
	reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#102030","priority":0,"texture":{"motif":"grain","nuance":2,"grain":-1,"densite":0.25,"contraste":"x"}}]}')
	var t := reg.get_def("a").texture
	assert_eq(t.params(), Vector4(1.0, 0.0, 0.25, 0.0))
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL, car `GroundTexture` et `warnings` n'existent pas.
- [ ] **Étape 3 : implémenter.**
  - Une valeur non numérique vaut `0`.
  - Ajouter un objet `texture` à chaque type de `data/ground_types.json`. Valeurs de départ, à régler à l'œil à la tâche 10 :

| id | motif | nuance | grain | densite | contraste | teinte |
|---|---|---|---|---|---|---|
| vierge | aplat | 0 | 0 | 0 | 0 | 0 |
| herbe | prairie | 0.6 | 0.35 | 0.5 | 0.5 | 0.4 |
| terre | cailloux | 0.4 | 0.45 | 0.4 | 0.5 | 0.6 |
| roche | fissures | 0.35 | 0.4 | 0.5 | 0.6 | 0.5 |
| sable | grain | 0.25 | 0.3 | 0.3 | 0.3 | 0.6 |
| boue | cailloux | 0.45 | 0.35 | 0.3 | 0.4 | 0.4 |
| neige | grain | 0.2 | 0.2 | 0.2 | 0.25 | 0.3 |

- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: grain des sols décrit dans les données (motif + paramètres)`.

---

### Task 2: Chunk weight primitives and intact flag

**Fichiers :**
- Créer : `src/core/weight_math.gd`
- Modifier : `src/core/chunk_data.gd`, `src/core/world_data.gd`, `src/core/world_serializer.gd`
- Test : `tests/core/test_weight_math.gd`, `tests/core/test_chunk_data.gd`, `tests/core/test_world_serializer.gd`

**Interfaces :**
- Produit : `class_name WeightMath extends RefCounted`, avec :
  - `static func quantize(w: PackedFloat32Array) -> PackedByteArray` : 8 valeurs positives ou nulles, normalisées puis arrondies par la méthode du plus grand reste. La somme fait exactement 255. Si toutes les valeurs sont nulles, le résultat est `[255, 0, …]`.
  - `static func dab_falloff(d: float, hardness: float) -> float` : `d` est la distance relative au rayon, entre 0 et 1. La fonction vaut 1 jusqu'à `hardness * 0.95`, puis décroît en smoothstep jusqu'à 0 en `d = 1`. Elle vaut 0 au-delà.
- Produit sur `ChunkData` :
  - `var genere_intact := false` ;
  - `func slot_of(id: String) -> int` (−1 si absent) ;
  - `func ensure_slot(id: String) -> int` : ajoute `id` en fin de palette s'il reste de la place, sinon renvoie −1 ;
  - `func read_bytes() -> Array[PackedByteArray]` : copies de `ground[0..1].get_data()` ;
  - `func write_bytes(b: Array[PackedByteArray]) -> void` : `set_data` des 2 images en RGBA8 256 × 256 ;
  - `static func byte_index(tx: int, ty: int, slot: int) -> int`, qui renvoie `(ty * 256 + tx) * 4 + slot % 4`, dans le tableau `slot / 4` ;
  - `func free_unused_slots() -> void` : retire les emplacements de poids total nul et compacte les canaux ;
  - `func is_blank() -> bool` : vrai si le bloc est 100 % `vierge` ;
  - `func total_weight(slot: int) -> int`.
  - `is_equal` compare aussi `genere_intact`.
- Produit sur `WorldData` :
  - `signal chunk_ground_changed(coord: Vector2i)` ;
  - `func neighbors4(c: Vector2i) -> Array[Vector2i]`, qui renvoie les 4 voisins dans les limites du monde, dans l'ordre gauche, droite, haut, bas.
- Sauvegarde : `"genere_intact": true` est écrit seulement s'il est vrai. Au chargement, un champ absent vaut faux, et un champ qui n'est pas booléen donne `ERR_UNREADABLE`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_weight_math.gd
func test_quantize_somme_exacte():
	for w in [[1.0, 1.0, 1.0], [0.1, 0.2, 0.7], [0.333, 0.333, 0.334, 0, 0, 0, 0, 0]]:
		var b := WeightMath.quantize(PackedFloat32Array(w))
		var s := 0
		for v in b: s += v
		assert_eq(s, 255, str(w))
	assert_eq(WeightMath.quantize(PackedFloat32Array([0, 0])), PackedByteArray([255, 0]))

func test_profil_de_touche():
	assert_eq(WeightMath.dab_falloff(0.0, 0.0), 1.0)
	assert_eq(WeightMath.dab_falloff(1.0, 0.5), 0.0)
	assert_eq(WeightMath.dab_falloff(0.4, 0.5), 1.0)
	assert_true(WeightMath.dab_falloff(0.7, 0.5) < 1.0 and WeightMath.dab_falloff(0.7, 0.5) > 0.0)

# test_chunk_data.gd
func test_slots_et_nettoyage():
	var c := ChunkData.create_blank(Vector2i(6, 6), "vierge")
	assert_eq(c.ensure_slot("herbe"), 1)
	assert_eq(c.ensure_slot("herbe"), 1)
	for id in ["a", "b", "c", "d", "e", "f"]: c.ensure_slot(id)
	assert_eq(c.ensure_slot("g"), -1)
	c.free_unused_slots()
	assert_eq(c.palette, PackedStringArray(["vierge"]))
	assert_true(c.is_blank())

func test_nettoyage_compacte_les_canaux():
	var c := ChunkData.create_blank(Vector2i(0, 0), "vierge")
	for id in ["a", "b", "c", "d", "e"]: c.ensure_slot(id)
	var b := c.read_bytes()
	b[0][ChunkData.byte_index(3, 4, 0)] = 0
	b[1][ChunkData.byte_index(3, 4, 5)] = 255 # "e" (slot 5) gets texel (3,4)
	c.write_bytes(b)
	c.free_unused_slots()
	assert_eq(c.palette, PackedStringArray(["vierge", "e"]))
	assert_eq(c.weights_at(3, 4)[1], 1.0)
	assert_false(c.is_blank())

# test_world_serializer.gd
func test_genere_intact_aller_retour_et_absent():
	var w := WorldData.create_new("m", 1, "vierge")
	w.get_chunk(Vector2i(6, 6)).genere_intact = true
	var dir := tmp_dir().path_join("m")
	WorldSerializer.save_world(w, dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_true(r.world.get_chunk(Vector2i(6, 6)).genere_intact)
	assert_false(r.world.get_chunk(Vector2i(7, 6)).genere_intact)
	assert_false(FileAccess.get_file_as_string(dir.path_join("world.json")).contains('"genere_intact": false'))

func test_sauvegarde_palier_0_se_charge():
	var dir := tmp_dir().path_join("old")
	WorldSerializer.save_world(WorldData.create_new("old", 1, "herbe"), dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.warnings.size(), 0)
	assert_false(r.world.get_chunk(Vector2i(6, 6)).genere_intact)
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: primitives de poids des blocs et statut « généré intact »`.

---

### Task 3: Ground canvas, snapshots and undoable ground edits

**Fichiers :**
- Créer : `src/core/ground/chunk_snapshot.gd`, `src/core/ground/ground_canvas.gd`, `src/core/commands/ground_edit_command.gd`
- Modifier : `src/core/commands/edit_command.gd`, `src/core/commands/command_history.gd`
- Test : `tests/core/test_ground_canvas.gd`, `tests/core/test_command_history.gd`

**Interfaces :**
- Produit : `class_name ChunkSnapshot extends RefCounted`.
  - Il représente un rectangle de texels d'un bloc : `coord: Vector2i`, `rect: Rect2i`, 2 PNG compressés (`PackedByteArray`), `palette: PackedStringArray` et `genere_intact: bool`.
  - `static func capture(chunk: ChunkData, rect: Rect2i) -> ChunkSnapshot` utilise `Image.get_region` puis `save_png_to_buffer`.
  - `func restore(chunk: ChunkData) -> void` décompresse, puis fait un `blit_rect` à `rect.position`, et remet la palette et le statut.
  - `func byte_size() -> int`.
- Produit : `class_name GroundCanvas extends RefCounted`, qui représente une opération en cours sur les sols :
  - `func _init(world: WorldData, label: String)` ;
  - `func bytes_for(c: Vector2i) -> Array` : renvoie le tableau de 2 `PackedByteArray` du bloc, ou `[]` s'il est verrouillé. Au premier appel pour un bloc, il garde une copie complète « avant », c'est-à-dire les octets, la palette et le statut ;
  - `func ensure_slot(c: Vector2i, id: String) -> int` : délègue à `ChunkData.ensure_slot`. À −1, il ajoute `c` à `refused` et émet `palette_full` une seule fois par canevas ;
  - `func mark_dirty(c: Vector2i, texel_rect: Rect2i) -> void` ;
  - `func flush() -> void` : appelle `write_bytes` pour les blocs sales, émet `world.chunk_ground_changed(c)` pour chacun, puis vide la liste des blocs sales de l'image ;
  - `func finish() -> GroundEditCommand` : fait un `flush`, puis `free_unused_slots` sur les blocs touchés, et renvoie une commande déjà appliquée. Elle contient un instantané avant/après du rectangle sale cumulé de chaque bloc. Renvoie `null` si rien n'a changé ;
  - `func abort() -> void` : restaure l'état « avant » de chaque bloc touché, puis émet `chunk_ground_changed` ;
  - `var refused: Dictionary` (coord → true) et `signal palette_full` ;
  - `var touched: Array[Vector2i]`.
- Produit : `class_name GroundEditCommand extends EditCommand`.
  - `_init(world: WorldData, label: String, before: Array[ChunkSnapshot], after: Array[ChunkSnapshot])` ;
  - `apply()` restaure `after`, `revert()` restaure `before`, et chacun émet `chunk_ground_changed` ;
  - `memory_cost()` renvoie la somme des `byte_size()`.
- Produit : `EditCommand.memory_cost() -> int`, qui vaut `0` par défaut.
- Produit : `CommandHistory.MAX_MEMORY := 268435456`. Après `execute`, on retire les commandes les plus anciennes tant que la somme des `memory_cost()` des piles dépasse le plafond, et on en garde toujours au moins une.
- Produit : `CommandHistory.push_applied(cmd: EditCommand) -> void`. Il empile une commande déjà appliquée, sans rappeler `apply()`, vide la pile « rétablir » et émet `changed`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_canevas_produit_une_commande_exacte():
	var w := WorldData.create_new("m", 1, "vierge")
	var before := w.get_chunk(Vector2i(6, 6)).read_bytes()
	var cv := GroundCanvas.new(w, "Peindre")
	var slot := cv.ensure_slot(Vector2i(6, 6), "herbe")
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	b[0][ChunkData.byte_index(10, 10, 0)] = 0
	b[0][ChunkData.byte_index(10, 10, slot)] = 255
	cv.mark_dirty(Vector2i(6, 6), Rect2i(10, 10, 1, 1))
	var cmd := cv.finish()
	assert_not_null(cmd)
	assert_eq(w.get_chunk(Vector2i(6, 6)).weights_at(10, 10)[1], 1.0)
	cmd.revert()
	assert_eq(w.get_chunk(Vector2i(6, 6)).read_bytes(), before)
	assert_eq(w.get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["vierge"]))
	cmd.apply()
	assert_eq(w.get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["vierge", "herbe"]))

func test_canevas_sans_changement_ne_donne_rien_et_bloc_verrouille_ignore():
	var w := WorldData.create_new("m", 1, "vierge")
	var cv := GroundCanvas.new(w, "x")
	assert_eq(cv.bytes_for(Vector2i(0, 0)), [])
	assert_null(cv.finish())

func test_abort_restaure_tout():
	var w := WorldData.create_new("m", 1, "vierge")
	var ref := w.get_chunk(Vector2i(6, 6)).read_bytes()
	var cv := GroundCanvas.new(w, "x")
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	b[0][0] = 7
	cv.mark_dirty(Vector2i(6, 6), Rect2i(0, 0, 1, 1))
	cv.flush()
	cv.abort()
	assert_eq(w.get_chunk(Vector2i(6, 6)).read_bytes(), ref)

func test_palette_pleine_emise_une_fois():
	var w := WorldData.create_new("m", 1, "vierge")
	var c := w.get_chunk(Vector2i(6, 6))
	for id in ["a", "b", "c", "d", "e", "f", "g"]: c.ensure_slot(id)
	var cv := GroundCanvas.new(w, "x")
	var n := [0]
	cv.palette_full.connect(func(): n[0] += 1)
	assert_eq(cv.ensure_slot(Vector2i(6, 6), "h"), -1)
	assert_eq(cv.ensure_slot(Vector2i(6, 6), "h"), -1)
	assert_eq(n[0], 1)
	assert_true(cv.refused.has(Vector2i(6, 6)))

# test_command_history.gd
func test_plafond_memoire_retire_les_plus_anciennes():
	var h := CommandHistory.new()
	for i in 5:
		h.execute(FakeHeavyCommand.new(CommandHistory.MAX_MEMORY / 2)) # helper defined in the test file
	var n := 0
	while h.undo(): n += 1
	assert_eq(n, 2)
```

  `FakeHeavyCommand` est une petite classe interne du fichier de test qui hérite de `EditCommand` et renvoie le coût passé en argument.
- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: canevas d'édition des sols et commandes compressées`.

---

### Task 4: Deterministic base generation

**Fichiers :**
- Créer : `data/generation.json`, `src/core/ground/generation_rules.gd`, `src/core/ground/terrain_generator.gd`
- Test : `tests/core/test_terrain_generator.gd`

**Interfaces :**
- `data/generation.json` (valeurs de départ, réglées à l'œil à la tâche 10) :

```json
{
  "base": "herbe",
  "band_texels": 16,
  "layers": [
    { "ground": "terre", "scale": 720.0, "threshold": 0.62, "fade": 0.08, "seed_offset": 11 },
    { "ground": "roche", "scale": 440.0, "threshold": 0.74, "fade": 0.05, "seed_offset": 23 },
    { "ground": "boue",  "scale": 240.0, "threshold": 0.80, "fade": 0.06, "seed_offset": 37 }
  ]
}
```

  `scale` est la période du bruit en unités monde. On a donc `frequency = TEXEL_SIZE / scale`, avec un échantillonnage par texel.
- Produit : `class_name GenerationRules extends RefCounted`.
  - `static func load_from_file(path := "res://data/generation.json") -> GenerationRules` ;
  - champs `base: String`, `band_texels: int` et `layers: Array`. Chaque couche est un dictionnaire validé avec `ground`, `scale`, `threshold`, `fade` et `seed_offset`.
  - En cas de fichier invalide, `errors: PackedStringArray` est rempli et les règles restent vides : fond d'herbe sans couche.
- Produit : `class_name TerrainGenerator extends RefCounted`.
  - `func _init(world_seed: int, rules: GenerationRules)` ;
  - `func base_chunk(c: Vector2i) -> ChunkData` : bloc dont la palette vaut `[base] + ids des couches`, sans bande, avec `genere_intact = true`. Il est mis en cache par coordonnée ;
  - `func base_rect_values(texel_rect: Rect2i) -> Array[PackedFloat32Array]` : valeurs brutes entre 0 et 1 de chaque couche, en coordonnées de texels du monde. C'est la primitive testable de la continuité.
  - Pour chaque couche : un `FastNoiseLite` de type `TYPE_SIMPLEX_SMOOTH`, en fractale FBM sur 4 octaves, avec `seed = world_seed + seed_offset`. Il est échantillonné par `get_image(w, h, false, false, false)` avec `offset = Vector3(texel_rect.position.x, texel_rect.position.y, 0)`. On lit le canal rouge.
  - Composition par texel : `s = smoothstep(threshold - fade, threshold + fade, v)`. On applique les couches dans l'ordre : le poids de la couche devient `s`, et les poids existants sont multipliés par `1 - s`. On termine par `WeightMath.quantize`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func _gen(seed := 42) -> TerrainGenerator:
	return TerrainGenerator.new(seed, GenerationRules.load_from_file())

func test_meme_graine_meme_bloc():
	assert_true(_gen().base_chunk(Vector2i(3, 9)).is_equal(_gen().base_chunk(Vector2i(3, 9))))
	assert_false(_gen(42).base_chunk(Vector2i(3, 9)).is_equal(_gen(43).base_chunk(Vector2i(3, 9))))

func test_continuite_entre_blocs():
	var g := _gen()
	var both := g.base_rect_values(Rect2i(256 * 6, 256 * 6, 512, 256))
	var left := g.base_rect_values(Rect2i(256 * 6, 256 * 6, 256, 256))
	var right := g.base_rect_values(Rect2i(256 * 7, 256 * 6, 256, 256))
	for layer in both.size():
		assert_eq(both[layer][255], left[layer][255])
		assert_eq(both[layer][256], right[layer][0])

func test_palette_et_somme():
	var c := _gen().base_chunk(Vector2i(6, 6))
	assert_eq(c.palette, PackedStringArray(["herbe", "terre", "roche", "boue"]))
	assert_true(c.genere_intact)
	var w := c.weights_at(100, 37)
	var s := 0.0
	for v in w: s += v
	assert_true(absf(s - 1.0) < 0.001)

func test_regles_invalides():
	var r := GenerationRules.new()
	r.load_from_string('{"base":"herbe","layers":[{"ground":"terre"}]}')
	assert_true(r.errors.size() > 0)
	assert_eq(r.layers.size(), 0)
```

  `load_from_string` sert aussi à `load_from_file`.
- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** Si `test_continuite_entre_blocs` échoue à cause de l'échantillonnage de `get_image`, revenir à `get_noise_2d` par texel et noter ce choix dans le registre (ruling).
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`. Noter dans le registre le temps de `base_chunk` d'un bloc.
- [ ] **Étape 5 : commit** `feat: génération de base déterministe par bloc`.

---

### Task 5: Seam bands, generate command and intact-neighbor refresh

**Fichiers :**
- Modifier : `src/core/ground/terrain_generator.gd`, `src/core/ground/ground_canvas.gd`
- Créer : `src/core/commands/composite_command.gd`
- Test : `tests/core/test_generation_bands.gd`

**Interfaces :**
- Produit : `TerrainGenerator.banded_bytes(world: WorldData, c: Vector2i) -> Dictionary`, qui renvoie `{ "palette": PackedStringArray, "bytes": Array[PackedByteArray] }`. On part de la base, puis on traite chaque bord selon `world.neighbors4(c)` et l'ADR-0008 :
  - **voisin verrouillé, ou `is_blank()` :** fondu vers 100 % `vierge` ;
  - **voisin `genere_intact` :** rien ;
  - **autre voisin :** fondu vers la rangée de bord réelle du voisin, remappée par identifiant.
  - Profil du fondu : `f = smoothstep(0, band, d)`, où `d` est la distance au bord en texels (0 sur la rangée de bord) et `band = band_texels * (0.6 + 0.4 * n)`. `n` est un bruit 1D le long du bord, en coordonnées monde et fonction de la graine. Le résultat vaut `lerp(cible, base, f)`.
  - Aux coins, on prend le `f` minimal.
  - Un type cible absent qui n'entre pas dans la palette (8 emplacements) est remplacé par `vierge`.
- Produit : `GroundCanvas.set_generator(g: TerrainGenerator)`. Dans `finish()`, avant les instantanés « après » :
  - on collecte les coordonnées « changées » : les blocs touchés, plus ceux passés par `note_state_changed(c)` ;
  - pour chaque voisin 4 de ces coordonnées qui est `genere_intact` et n'est pas lui-même touché par une écriture d'outil, on réécrit ses octets et sa palette avec `banded_bytes`, au sein du même canevas.
- Produit : `GroundCanvas.note_state_changed(c: Vector2i)`, appelé par le déblocage, le verrouillage et la génération.
- Règle « intact » : toute écriture d'outil via `bytes_for(c)` met `genere_intact = false` au `finish()`, sauf pour les blocs passés à `write_generated(c)`.
- Produit : `GroundCanvas.write_generated(c: Vector2i) -> void`. Il écrit `banded_bytes` dans le bloc, met `genere_intact = true` et appelle `note_state_changed(c)`.
- Produit : `class_name CompositeCommand extends EditCommand`, avec `_init(parts: Array[EditCommand], label: String)`. `apply()` applique les parties dans l'ordre, `revert()` les défait en ordre inverse, et `memory_cost()` fait la somme.
- **Générer un bloc verrouillé :** c'est une `CompositeCommand` d'un `UnlockChunkCommand(world, c, "vierge")`, puis du `GroundEditCommand` issu d'un canevas qui a fait `write_generated(c)`. Le déblocage est appliqué avant de créer le canevas.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func _setup() -> Array: # [world, generator]
	var w := WorldData.create_new("m", 42, "vierge")
	return [w, TerrainGenerator.new(42, GenerationRules.load_from_file())]

func _generate(w: WorldData, g: TerrainGenerator, c: Vector2i) -> GroundEditCommand:
	var cv := GroundCanvas.new(w, "Générer")
	cv.set_generator(g)
	cv.write_generated(c)
	return cv.finish()

func test_bord_vers_ardoise_est_vierge():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6))
	var c: ChunkData = s[0].get_chunk(Vector2i(6, 6))
	var v := c.slot_of("vierge")
	assert_true(v >= 0)
	assert_eq(c.weights_at(0, 128)[v], 1.0)         # left neighbor (5,6) is locked
	assert_true(c.weights_at(128, 128)[v] < 0.01)   # center untouched by bands

func test_ordre_indifferent():
	var a := _setup(); var b := _setup()
	_generate(a[0], a[1], Vector2i(6, 6)); _generate(a[0], a[1], Vector2i(7, 6))
	_generate(b[0], b[1], Vector2i(7, 6)); _generate(b[0], b[1], Vector2i(6, 6))
	assert_true(a[0].get_chunk(Vector2i(6, 6)).is_equal(b[0].get_chunk(Vector2i(6, 6))))
	assert_true(a[0].get_chunk(Vector2i(7, 6)).is_equal(b[0].get_chunk(Vector2i(7, 6))))

func test_pas_de_bande_entre_deux_generes_intacts():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6)); _generate(s[0], s[1], Vector2i(7, 6))
	var base: ChunkData = s[1].base_chunk(Vector2i(6, 6))
	var c: ChunkData = s[0].get_chunk(Vector2i(6, 6))
	assert_eq(c.weights_at(255, 128)[c.slot_of("herbe")], base.weights_at(255, 128)[base.slot_of("herbe")])

func test_annuler_restaure_bandes_et_statut():
	var s := _setup()
	_generate(s[0], s[1], Vector2i(6, 6))
	var ref: ChunkData = ChunkData.from_images(Vector2i(6, 6), s[0].get_chunk(Vector2i(6, 6)).palette.duplicate(),
		s[0].get_chunk(Vector2i(6, 6)).ground[0].duplicate(), s[0].get_chunk(Vector2i(6, 6)).ground[1].duplicate())
	ref.genere_intact = true
	var cmd := _generate(s[0], s[1], Vector2i(7, 6))   # removes (6,6)'s right band
	assert_false(s[0].get_chunk(Vector2i(6, 6)).is_equal(ref))
	cmd.revert()
	assert_true(s[0].get_chunk(Vector2i(6, 6)).is_equal(ref))
	assert_true(s[0].get_chunk(Vector2i(7, 6)).is_blank())
	assert_false(s[0].get_chunk(Vector2i(7, 6)).genere_intact)
```

  Le chemin complet « générer un bloc verrouillé » est testé à la tâche 8, par `WorldSession.generate_at`.

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: bandes de raccord, génération annulable et blocs intacts`.

---

### Task 6: Brush, eraser and smoothing

**Fichiers :**
- Créer : `src/core/ground/ground_brush.gd`
- Test : `tests/core/test_ground_brush.gd`

**Interfaces :**
- Produit : `class_name GroundBrush extends RefCounted`.
  - `enum Mode { PAINT, SMOOTH }`.
  - `func _init(canvas: GroundCanvas, mode: int, ground_id: String, diameter: float, hardness: float, strength: float)`. Le diamètre est borné entre 8 et 512. La gomme est le mode `PAINT` avec `"vierge"`.
  - `func stroke_to(world_pos: Vector2) -> void` : ajoute à la file des touches espacées de `rayon / 4` depuis la dernière position. Le premier appel ajoute une touche.
  - `func process(budget_usec: int) -> bool` : applique des touches de la file jusqu'à épuiser le budget, puis `canvas.flush()`. Renvoie `true` si la file est vide.
  - `func finish() -> GroundEditCommand` : vide la file sans budget, puis `canvas.finish()`.
- **Touche PAINT** : pour chaque texel à moins d'un rayon, `a = strength * 0.35 * dab_falloff(d, hardness)`. Le poids du type passe de `w` à `w + a * (1 - w)`, les autres sont réduits en proportion, puis `WeightMath.quantize`. Les blocs verrouillés ou présents dans `canvas.refused` sont sautés.
- **Touche SMOOTH** : pour chaque texel du disque, on mélange avec la moyenne 3 × 3 des voisins, lue à travers les blocs via le canevas, avec l'intensité `a`. On renormalise ensuite. Pour les poids des voisins, les types absents de la palette locale sont ignorés.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func _world() -> WorldData:
	return WorldData.create_new("m", 1, "vierge")

func test_peindre_au_centre():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	b.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	var cmd := b.finish()
	var c := w.get_chunk(Vector2i(6, 6))
	assert_true(c.weights_at(128, 128)[c.slot_of("herbe")] > 0.3)
	assert_eq(c.weights_at(0, 0)[c.slot_of("vierge")], 1.0)
	cmd.revert()
	assert_true(c.is_blank())

func test_trait_a_cheval_sur_deux_blocs():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), GroundBrush.Mode.PAINT, "herbe", 128.0, 1.0, 1.0)
	b.stroke_to(Vector2(7 * 1024, 6 * 1024 + 512))
	b.finish()
	assert_false(w.get_chunk(Vector2i(6, 6)).is_blank())
	assert_false(w.get_chunk(Vector2i(7, 6)).is_blank())

func test_bloc_verrouille_ignore():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), GroundBrush.Mode.PAINT, "herbe", 128.0, 1.0, 1.0)
	b.stroke_to(Vector2(6 * 1024, 6 * 1024 + 512))   # border with locked (5,6)
	b.finish()
	assert_false(w.is_unlocked(Vector2i(5, 6)))

func test_neuvieme_type_sur_un_seul_bloc():
	var w := _world()
	var full := w.get_chunk(Vector2i(6, 6))
	for id in ["a", "b", "c", "d", "e", "f", "g"]: full.ensure_slot(id)
	var cv := GroundCanvas.new(w, "Peindre")
	var n := [0]
	cv.palette_full.connect(func(): n[0] += 1)
	var b := GroundBrush.new(cv, GroundBrush.Mode.PAINT, "herbe", 128.0, 1.0, 1.0)
	b.stroke_to(Vector2(7 * 1024 - 10, 6 * 1024 + 300))
	b.stroke_to(Vector2(7 * 1024 - 10, 6 * 1024 + 700))
	b.finish()
	assert_eq(n[0], 1)
	assert_eq(full.slot_of("herbe"), -1)
	assert_false(w.get_chunk(Vector2i(7, 6)).is_blank())

func test_peindre_un_bloc_intact_le_rend_retouche_et_annuler_restaure():
	var w := _world()
	var g := TerrainGenerator.new(1, GenerationRules.load_from_file())
	var cv := GroundCanvas.new(w, "Générer"); cv.set_generator(g); cv.write_generated(Vector2i(6, 6)); cv.finish()
	var cv2 := GroundCanvas.new(w, "Peindre"); cv2.set_generator(g)
	var b := GroundBrush.new(cv2, GroundBrush.Mode.PAINT, "sable", 64.0, 1.0, 1.0)
	b.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	var cmd := b.finish()
	assert_false(w.get_chunk(Vector2i(6, 6)).genere_intact)
	cmd.revert()
	assert_true(w.get_chunk(Vector2i(6, 6)).genere_intact)

func test_adoucir_reduit_un_bord_net():
	var w := _world()
	var p := GroundBrush.new(GroundCanvas.new(w, "Peindre"), GroundBrush.Mode.PAINT, "herbe", 200.0, 1.0, 1.0)
	for i in 6: p.stroke_to(Vector2(6 * 1024 + 300, 6 * 1024 + 512))
	p.finish()
	var c := w.get_chunk(Vector2i(6, 6))
	var before := c.weights_at(100, 128)[c.slot_of("herbe")]   # just outside the hard edge
	var s := GroundBrush.new(GroundCanvas.new(w, "Adoucir"), GroundBrush.Mode.SMOOTH, "", 200.0, 0.0, 1.0)
	for i in 4: s.stroke_to(Vector2(6 * 1024 + 300 + 100, 6 * 1024 + 512))
	s.finish()
	assert_true(c.weights_at(100, 128)[c.slot_of("herbe")] > before)

func test_sommes_toujours_255():
	var w := _world()
	var b := GroundBrush.new(GroundCanvas.new(w, "Peindre"), GroundBrush.Mode.PAINT, "terre", 300.0, 0.2, 0.6)
	for i in 10: b.stroke_to(Vector2(6 * 1024 + 50 * i, 6 * 1024 + 400))
	b.finish()
	var bytes := w.get_chunk(Vector2i(6, 6)).read_bytes()
	for t in [0, 1000, 30000, 65535]:
		var s := 0
		for slot in 8: s += bytes[slot / 4][t * 4 + slot % 4]
		assert_eq(s, 255)
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : mesurer.** Mesurer le temps d'une touche de 512 unités de diamètre (`Time.get_ticks_usec`, dans un test temporaire ou un script `-s`) et le noter dans le registre. Au-delà de 6 ms, le budget par image étale les touches : c'est attendu. Au-delà de 60 ms par touche, s'arrêter et rendre une décision avant la suite (ruling).
- [ ] **Étape 6 : commit** `feat: pinceau, gomme et adoucissement des sols`.

---

### Task 7: Incremental fill

**Fichiers :**
- Créer : `src/core/ground/ground_fill.gd`
- Test : `tests/core/test_ground_fill.gd`

**Interfaces :**
- Produit : `class_name GroundFill extends RefCounted`.
  - `func _init(canvas: GroundCanvas, start_world_pos: Vector2, ground_id: String, threshold: float)`. Le type dominant D est lu au texel de départ. Si D est déjà `ground_id`, l'opération est terminée tout de suite sans rien faire. Si le départ est sur un bloc verrouillé, elle est terminée aussi.
  - `func step(budget_usec: int) -> bool` : avance le parcours en largeur (4-connexité, à travers les blocs débloqués, sur les texels où `poids(D) >= threshold`) et le transfert `poids(D)` → `ground_id`. Renvoie `true` quand c'est fini.
  - `func progress() -> float` : entre 0 et 1. On estime le nombre de texels traités par rapport aux texels des blocs débloqués atteignables, comptés au démarrage.
  - `func finish() -> GroundEditCommand` (après `step` → `true`) et `func cancel() -> void` (qui appelle `canvas.abort()`).

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_remplit_la_zone_continue_seulement():
	var w := WorldData.create_new("m", 1, "vierge")
	# herbe island tx/ty 50..80 in chunk (6,6), surrounded by slate
	var cv := GroundCanvas.new(w, "prep")
	var slot := cv.ensure_slot(Vector2i(6, 6), "herbe")
	var b: Array = cv.bytes_for(Vector2i(6, 6))
	for ty in range(50, 81):
		for tx in range(50, 81):
			b[0][ChunkData.byte_index(tx, ty, 0)] = 0
			b[0][ChunkData.byte_index(tx, ty, slot)] = 255
	cv.mark_dirty(Vector2i(6, 6), Rect2i(50, 50, 31, 31))
	cv.finish()
	var f := GroundFill.new(GroundCanvas.new(w, "Remplir"), Vector2(6 * 1024 + 260, 6 * 1024 + 260), "sable", 0.5)
	while not f.step(1000000): pass
	f.finish()
	var c := w.get_chunk(Vector2i(6, 6))
	assert_eq(c.weights_at(65, 65)[c.slot_of("sable")], 1.0)    # inside the island
	assert_eq(c.weights_at(10, 10)[c.slot_of("vierge")], 1.0)   # outside stays slate
	assert_eq(c.slot_of("herbe"), -1)                            # fully replaced, slot freed
	assert_false(w.is_unlocked(Vector2i(5, 6)))

func test_traverse_les_blocs():
	var w := WorldData.create_new("m", 1, "vierge")
	var f := GroundFill.new(GroundCanvas.new(w, "Remplir"), Vector2(6 * 1024 + 5, 6 * 1024 + 5), "terre", 0.5)
	while not f.step(1000000): pass
	f.finish()
	for c in w.unlocked_coords():
		assert_eq(w.get_chunk(c).palette, PackedStringArray(["terre"]))

func test_par_tranches_identique_a_dun_coup():
	var a := WorldData.create_new("m", 1, "vierge")
	var b := WorldData.create_new("m", 1, "vierge")
	var fa := GroundFill.new(GroundCanvas.new(a, "R"), Vector2(6500, 6500), "terre", 0.5)
	while not fa.step(1000000): pass
	fa.finish()
	var fb := GroundFill.new(GroundCanvas.new(b, "R"), Vector2(6500, 6500), "terre", 0.5)
	var steps := 0
	while not fb.step(200): steps += 1
	fb.finish()
	assert_true(steps > 3)
	for c in a.unlocked_coords():
		assert_true(a.get_chunk(c).is_equal(b.get_chunk(c)))

func test_annuler_en_cours_restaure():
	var w := WorldData.create_new("m", 1, "vierge")
	var f := GroundFill.new(GroundCanvas.new(w, "R"), Vector2(6500, 6500), "terre", 0.5)
	f.step(500)
	f.cancel()
	for c in w.unlocked_coords():
		assert_true(w.get_chunk(c).is_blank())
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** Noter dans le registre le temps d'un remplissage des 4 × 4 blocs de départ.
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: remplissage par tranches, annulable en cours de route`.

---

### Task 8: Session API for tools

**Fichiers :**
- Modifier : `src/core/world_session.gd`
- Test : `tests/core/test_world_session.gd`

**Interfaces :**
- Consomme : les tâches 2 à 7.
- Produit sur `WorldSession` :
  - `enum UnlockMode { VIERGE, GENERE }` et `var unlock_mode := UnlockMode.VIERGE` ;
  - `var generator: TerrainGenerator`, recréé à chaque `new_world` et à chaque `load_world_dir` réussi, avec la graine du monde ;
  - `signal notice(text: String)` ;
  - `const MSG_PALETTE_FULL := "Ce bloc contient déjà 8 types de sol. Retirez-en un pour en peindre un nouveau."`, émis via `notice` une fois par opération.
  - `unlock_at(pos)` :
    - en mode `VIERGE`, comme avant, mais avec un canevas qui `note_state_changed`, pour que les voisins intacts recalculent leurs bandes. On empile une `CompositeCommand` du déblocage et du `GroundEditCommand` éventuel ;
    - en mode `GENERE`, il génère.
  - `func generate_at(world_pos: Vector2) -> bool` : génère le bloc sous le point. S'il est verrouillé, il est d'abord débloqué, dans la même commande. Renvoie `false` hors du monde. Libellé : `Générer le bloc (x, y)`.
  - `func begin_stroke(mode: int, ground_id: String, diameter: float, hardness: float, strength: float) -> void`, `func stroke_to(world_pos: Vector2) -> void`, `func process_stroke(budget_usec := 6000) -> void` et `func end_stroke() -> void`. `end_stroke` empile la commande du trait via `history.push_applied`. Libellés : `Peindre (herbe)`, `Gommer`, `Adoucir`.
  - `func start_fill(world_pos: Vector2, ground_id: String, threshold: float) -> void`, `func process_fill(budget_usec := 8000) -> bool`, `func fill_progress() -> float` et `func cancel_fill() -> void`. Libellé : `Remplir (sable)`.
  - `func is_busy() -> bool` : vrai pendant un trait ou un remplissage. Pendant ce temps, `save()` renvoie `ERR_BUSY`, et `undo()`, `redo()`, `execute()`, `unlock_at`, `generate_at`, `begin_stroke`, `start_fill`, `new_world` et `load_world_dir` ne font rien : ils renvoient `false`, un résultat d'échec ou `ERR_BUSY`.
  - `new_world` crée toujours un monde vierge (déjà le cas).

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_generer_a_une_position_et_annuler():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "42")
	assert_true(s.generate_at(Vector2(2 * 1024 + 10, 2 * 1024 + 10)))
	assert_true(s.world.get_chunk(Vector2i(2, 2)).genere_intact)
	assert_true(s.undo())
	assert_false(s.world.is_unlocked(Vector2i(2, 2)))

func test_mode_genere_au_deblocage():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "42")
	s.unlock_mode = WorldSession.UnlockMode.GENERE
	s.unlock_at(Vector2(10, 10))
	assert_true(s.world.get_chunk(Vector2i(0, 0)).genere_intact)

func test_trait_complet_et_annulation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.begin_stroke(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	s.stroke_to(Vector2(6600, 6600))
	assert_true(s.is_busy())
	s.end_stroke()
	assert_false(s.is_busy())
	assert_false(s.world.get_chunk(Vector2i(6, 6)).is_blank())
	assert_true(s.undo())
	assert_true(s.world.get_chunk(Vector2i(6, 6)).is_blank())

func test_occupe_pendant_un_remplissage():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.start_fill(Vector2(6600, 6600), "terre", 0.5)
	s.process_fill(100)
	assert_true(s.is_busy())
	assert_eq(s.save(), ERR_BUSY)
	assert_false(s.undo())
	s.cancel_fill()
	assert_false(s.is_busy())
	assert_true(s.world.get_chunk(Vector2i(6, 6)).is_blank())
	assert_false(s.history.can_undo())

func test_notice_palette_pleine():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	for id in ["a", "b", "c", "d", "e", "f", "g"]: s.world.get_chunk(Vector2i(6, 6)).ensure_slot(id)
	var got := []
	s.notice.connect(func(t): got.append(t))
	s.begin_stroke(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	s.stroke_to(Vector2(6600, 6600)); s.stroke_to(Vector2(6700, 6600))
	s.end_stroke()
	assert_eq(got, [WorldSession.MSG_PALETTE_FULL])
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: session — génération, traits, remplissage et notices`.

---

### Task 9: Procedural ground rendering without seams

**Fichiers :**
- Créer : `src/view/ground_texture_builder.gd`, `src/view/shaders/ground.gdshader`
- Supprimer : `src/view/shaders/ground_flat.gdshader`
- Modifier : `src/view/chunk_view.gd`, `src/view/world_view.gd`
- Test : `tests/view/test_ground_texture_builder.gd`

**Interfaces :**
- Produit : `class_name GroundTextureBuilder extends RefCounted`.
  - `static func build(world: WorldData, c: Vector2i) -> Array[Image]` renvoie 2 images RGBA8 de 258 × 258.
  - L'intérieur, de (1, 1) à (256, 256), est une copie exacte du bloc (`blit_rect`).
  - La bordure vient des voisins débloqués, coins compris (voisin diagonal), avec leurs poids remappés vers la palette du bloc.
  - Si un texel du voisin porte un poids non nul pour un type absent de la palette, le texel de bordure entier recopie le texel de bord du bloc lui-même.
  - Face à un voisin verrouillé, on recopie aussi le bord du bloc.
- Shader `ground.gdshader` :
  - entrées : `ground0`, `ground1` (258², filtrage linéaire, `repeat_disable`), `palette_colors[8]`, `motifs[8]` (int), `tex_params[8]` (vec4 : nuance, grain, densité, contraste), `tex_tint[8]`, `grid_cells`, `grid_everywhere` (bool) ;
  - la position monde est passée par un `varying`, calculée par `MODEL_MATRIX * VERTEX` ;
  - les UV de poids valent `(1.0 + UV * 256.0) / 258.0` ;
  - chaque poids est modulé par un bruit en coordonnées monde propre à l'emplacement (graine = index du type dans le registre), puis élevé à la puissance 3 et renormalisé ;
  - les motifs sont ceux de la maquette `pinceau-sols.html` (prairie, cailloux, fissures, grain), transposés en bruit de valeur GLSL en coordonnées monde ;
  - la grille vaut `max(part de vierge, grid_everywhere ? 1.0 : 0.0)`, et un peu plus marquée quand `grid_everywhere` est actif sur du terrain peint ;
  - les lignes font 1 px quel que soit le zoom (`fwidth`, comme dans ADR-0010).
- `ChunkView` :
  - c'est un `Sprite2D` avec une texture blanche 1 × 1 partagée et `scale = Vector2(1024, 1024)` ;
  - `func refresh(world: WorldData, registry: GroundTypeRegistry) -> void` reconstruit les images avec le builder. Il appelle `ImageTexture.update` si la taille ne change pas, et remet les uniformes de palette.
- `WorldView` :
  - écoute `chunk_ground_changed` et met dans une file le bloc et ses 8 voisins ;
  - dans `_process`, rafraîchit chaque vue en file une seule fois par image ;
  - `var grid_everywhere := false` et `func set_grid_everywhere(on: bool) -> void` ;
  - `func set_brush_cursor(world_pos: Vector2, diameter: float, visible: bool) -> void` dessine un cercle de 1 px de couleur `#c8a86a`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_interieur_et_bordure_du_voisin():
	var w := WorldData.create_new("m", 1, "vierge")
	var right := w.get_chunk(Vector2i(7, 6))
	var slot := right.ensure_slot("herbe")
	var b := right.read_bytes()
	b[0][ChunkData.byte_index(0, 50, 0)] = 0
	b[0][ChunkData.byte_index(0, 50, slot)] = 255
	right.write_bytes(b)
	w.get_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_size(), Vector2i(258, 258))
	assert_eq(imgs[0].get_pixel(1, 1), w.get_chunk(Vector2i(6, 6)).ground[0].get_pixel(0, 0))
	assert_eq(imgs[0].get_pixel(257, 51).g, 1.0)   # neighbor's herbe in our slot 1

func test_type_absent_reprend_le_bord_du_bloc():
	var w := WorldData.create_new("m", 1, "vierge")
	var right := w.get_chunk(Vector2i(7, 6))
	var slot := right.ensure_slot("roche")
	var b := right.read_bytes()
	b[0][ChunkData.byte_index(0, 50, 0)] = 0
	b[0][ChunkData.byte_index(0, 50, slot)] = 255
	right.write_bytes(b)
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))   # (6,6) has no roche slot
	assert_eq(imgs[0].get_pixel(257, 51), imgs[0].get_pixel(256, 51))

func test_voisin_verrouille_recopie_le_bord():
	var w := WorldData.create_new("m", 1, "vierge")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))   # (5,6) locked
	assert_eq(imgs[0].get_pixel(0, 40), imgs[0].get_pixel(1, 40))

func test_sauvegarde_palier_0_en_herbe_se_construit():
	var w := WorldData.create_new("old", 1, "herbe")
	var imgs := GroundTextureBuilder.build(w, Vector2i(6, 6))
	assert_eq(imgs[0].get_pixel(128, 128).r, 1.0)
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : vérifier visuellement.** Ajouter à `main.gd` l'argument de débogage `--demo-paint`, réservé aux versions de débogage. Il peint, par la session :
  - une prairie qui traverse les blocs (6,6), (7,6) et (7,7) ;
  - une plaque de terre ;
  - un affleurement de roche ;
  - puis il génère le bloc (5,6).

  Ensuite, faire des captures :
  - au zoom par défaut ;
  - à 400 % sur une frontière de blocs, en se plaçant avec un argument `--focus=x,y,zoom` ;
  - avec `--unlock-all`, au dézoom maximum, en notant les i/s.

  Attendu : aucune couture ni grille sur le terrain peint, la grille visible sur l'ardoise, et 60 i/s ou plus.
- [ ] **Étape 6 : commit** `feat: rendu procédural des sols sans couture`.

---

### Task 10: Editor tools UI, tuning and docs

**Fichiers :**
- Modifier : `src/view/ui/editor_ui.gd`, `src/view/world_view.gd`, `data/ground_types.json`, `data/generation.json` (réglages), `docs/specs/roadmap/README.md`
- Test : `tests/view/test_editor_ui.gd`

**Interfaces :**
- Consomme : l'API de `WorldSession` (tâche 8), plus `set_grid_everywhere` et `set_brush_cursor` (tâche 9).
- **Panneau d'outils**, dans l'ordre : `Navigation`, `Débloquer un bloc`, `Pinceau`, `Gomme`, `Remplissage`, `Adoucir`, `Générer un bloc`.
- Sous les outils, les **réglages**, visibles selon l'outil :
  - `Débloquer` : bascule `Vierge` / `Généré` ;
  - `Pinceau` : liste des sols du registre, triés par priorité, sans `vierge`, chacun avec une pastille de sa couleur ;
  - `Taille` (8 à 512, valeur de départ 96), `Dureté` (0 à 100 %, départ 30 %), `Force` (5 à 100 %, départ 45 %) : pour le pinceau, la gomme et l'adoucissement ;
  - `Seuil` (5 à 95 %, départ 50 %) : pour le remplissage, avec la même liste de sols.
- **Souris :**
  - clic gauche maintenu : `begin_stroke`, puis `stroke_to` à chaque mouvement, puis `end_stroke` au relâchement ;
  - à chaque image, `process_stroke()` ;
  - clic du remplissage : `start_fill`, puis `process_fill()` à chaque image ;
  - au-delà de 0,3 s, une fenêtre `Remplissage en cours…` avec une barre de progression et un bouton `Annuler` (qui appelle `cancel_fill`).
- **Touche G :** `func _toggle_grid() -> void` bascule `set_grid_everywhere`. Elle est ignorée si un champ de texte a le focus.
- Le bouton « Sauvegarder » est gardé dans `var _save_btn: Button`, et `_refresh()` met aussi à jour l'état occupé.
- **Notices :** `notice` s'affiche dans la barre d'état pendant 4 s.
- **Pendant `is_busy()` :** les boutons Nouveau, Charger, Sauvegarder, Annuler et Rétablir sont désactivés.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_le_remplissage_desactive_la_sauvegarde():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var ui := _make_ui(s)          # helper from palier 0 test file
	s.start_fill(Vector2(6600, 6600), "terre", 0.5)
	ui._refresh()
	assert_true(ui._save_btn.disabled)
	s.cancel_fill()
	ui._refresh()
	assert_false(ui._save_btn.disabled)

func test_g_bascule_la_grille():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var ui := _make_ui(s)
	ui._toggle_grid()
	assert_true(ui._world_view.grid_everywhere)
```

- [ ] **Étape 2 : lancer `./run_tests.sh`.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter l'interface.**
- [ ] **Étape 4 : lancer `./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : régler à l'œil.** Ajuster `data/ground_types.json` et `data/generation.json` en comparant des captures avec la maquette `pinceau-sols.html` (aspect « Texturé peint ») et la maquette v2 (prairie nuancée, plaques de terre). Noter les valeurs retenues dans le registre.
- [ ] **Étape 6 : vérification manuelle par l'auteur** (`"$GODOT" --path .`). Cocher chaque point :
  - [ ] Peindre une prairie nuancée avec des plaques de terre et des transitions douces, comme sur la maquette v2.
  - [ ] Un trait à cheval sur deux blocs ne laisse aucune couture, au zoom 400 % comme au zoom 12 %.
  - [ ] La grille disparaît sous la peinture et revient partout avec G.
  - [ ] La gomme rend l'ardoise et sa grille.
  - [ ] Remplissage : seuil, zone continue, bords doux, barre de progression et « Annuler » sur les 4 × 4 blocs de départ.
  - [ ] Adoucir lisse une transition nette.
  - [ ] Générer un bloc à côté de l'ardoise donne un fondu. Générer son voisin efface la bande entre eux.
  - [ ] `Ctrl+Z` / `Ctrl+Y` après chaque outil restaurent exactement l'état.
  - [ ] Un 9e type de sol affiche le message une fois.
  - [ ] Sauvegarder, fermer, recharger : la peinture est identique.
  - [ ] Peindre avec le pinceau de 512 reste fluide, et les i/s sont notés dans le message de commit.
- [ ] **Étape 7 : documentation.** Dans `docs/specs/roadmap/README.md` :
  - le palier 1 passe à `Fait (date réelle)` ;
  - la note ¹ est remplacée par `¹ Au déblocage, l'outil propose « Vierge » ou « Généré ».`
- [ ] **Étape 8 : lancer `./run_tests.sh`, puis commit** `feat: outils de terraforming du palier 1 (pinceau, gomme, remplissage, adoucir, générer)`.
