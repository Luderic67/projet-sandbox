# Palier 1b — Calques et détails : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** le paysage se peint en calques empilés, en nombre libre (cacher, verrouiller, opacité, réordonner, fusionner, dossiers). Sur chaque calque, on peint des sols et des détails fixes (petites herbes, fleurs, cailloux), en répartition naturelle ou uniforme. L'affichage combine les calques une fois par bloc, pour un coût constant.

**Architecture :**
- **Données (`src/core/`).** Le monde garde ses blocs débloqués et une liste de `LayerData`, du bas vers le haut. Un calque est creux : il ne stocke que les blocs où il porte quelque chose.
  - Un bloc de calque est un `ChunkData` du palier 1, dont la palette contient le type réservé `transparent`, plus une image de détails facultative.
  - Les outils du palier 1 (`GroundCanvas`, pinceau, remplissage, génération) travaillent sur un `LayerData`. Celui-ci expose la même API de blocs que `WorldData` au palier 1.
- **Combinaison.**
  - `LayerMath` (processeur) est la référence testable. Elle sert à fusionner des calques, à vérifier le rendu, et de repli.
  - L'affichage combine sur le GPU : un `SubViewport` par bloc, des `Texture2DArray` de tranches de calques, un shader de combinaison. Le shader d'affichage lit seulement le résultat.
- **Affichage des détails.** Les motifs (brins, fleurs, cailloux) sont calculés en coordonnées monde dans `ground.gdshader`, à partir d'une texture de densités.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/world/README.md](../specs/world/README.md), section « Calques et détails (palier 1b) » ;
- [ADR-0013](../adr/2026-12-04-0013-calques-et-details.md) ;
- ADR [0011](../adr/2026-12-04-0011-peinture-des-sols-par-bloc.md), [0012](../adr/2026-12-04-0012-rendu-procedural-des-sols.md), [0008](../adr/2026-12-03-0008-generation-par-bloc.md), [0007](../adr/2026-12-03-0007-historique-annulation-par-commandes.md), [0004](../adr/2026-12-03-0004-format-de-sauvegarde-lisible.md) ;
- maquette de référence : [docs/maquettes/herbe-details-v3.html](../maquettes/herbe-details-v3.html). Le GLSL des fonctions `ground`, `sprigs`, `flowers` et `pebbles` est à porter.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility** (OpenGL 3.3). Aucune logique métier dans `src/view/` (ADR-0001, ADR-0002).
- **Blocs :** `256` × `256` texels, 1 texel = `4` unités. Poids en octets dont la somme fait exactement `255` par texel. Palette de `8` entrées au plus par bloc de calque, `transparent` compris (ADR-0011).
- **Types réservés :**
  - `ChunkData.TRANSPARENT = "transparent"`, présent seulement dans les calques. Le registre refuse un type de sol qui porte cet identifiant.
  - `vierge` (l'ardoise) n'existe plus que dans le résultat combiné. Ce n'est plus un sol qu'on peint.
- **Détails :** un octet par sorte et par texel, avec la densité sur 7 bits (`0..127`) dans les bits forts et la répartition dans le bit faible (`0` naturelle, `1` uniforme). Il y a `4` canaux au plus : `0` petites herbes, `1` fleurs, `2` cailloux, `3` libre.
- **Règles de combinaison, de bas en haut**, en partant de 100 % `vierge` et de détails nuls. Pour un calque d'opacité `o`, avec une part transparente `t` au texel :
  - couverture : `a = o × (1 − t)` ;
  - sol : `résultat = résultat × (1 − a) + o × poids du calque`, type par type ;
  - détails : d'abord `détails × (1 − a)`, puis `max(détails, o × détails du calque)`, sorte par sorte. Le bit de répartition suit le maximum.
  - Les calques cachés, ou dans un dossier caché, sont ignorés.
- **Résultat combiné :** au plus `8` types, `vierge` toujours dans l'emplacement 0, puis les 7 types les plus présents. Avertissement unique, exactement : `Un bloc mêle plus de 8 types de sol à travers ses calques : les moins présents ne sont pas affichés.`
- **Messages au joueur, exactement :**
  - `Ce calque est caché.` ;
  - `Ce calque est verrouillé.` ;
  - `Fusion impossible : un bloc contiendrait plus de 8 types de sol.`
- **Noms par défaut :**
  - `Calque N` et `Dossier N`, avec le plus petit `N ≥ 1` libre ;
  - copie : `<nom> (copie)` ;
  - calque issu d'un monde du palier 1 : `Terrain`.
- **Pinceau :**
  - les réglages du palier 1 sont gardés (diamètre de `8` à `512`, budget de `6` ms) ;
  - quantité de détails visée `q = roundi(force × 127)`, modulée par le profil de la touche ;
  - un détail ne descend jamais sous la valeur déjà posée, sauf avec la gomme.
- **Sauvegarde :**
  - `format_version` passe à `2`, et la version `1` reste lisible ;
  - images dans `layers/<id>/<x>_<y>_ground{0,1}.png` et `layers/<id>/<x>_<y>_details.png`.
- **Combinaison sur GPU :** `32` tranches au plus par passe. Au-delà, les calques du bas sont pré-combinés avec `LayerMath` en une tranche.
- **Performance (machine de référence et machine de l'auteur, ADR-0013) :**
  - peinture à 60 i/s avec 20 calques superposés ;
  - cacher un calque qui couvre toute la carte : moins de 50 ms pour les blocs à l'écran, moins d'1 s pour toute la carte ;
  - affichage identique avec 1 ou 50 calques ;
  - au plus 2 Go de RAM et 1,5 Go de mémoire vidéo avec 10 calques pleins.
- Tous les textes affichés au joueur sont en **français**.

**Commandes** (bash, depuis la racine du dépôt) :

```bash
GODOT="/c/Users/frlud/Documents/Création de jeux/Godot 4.7.2/Godot_v4.7.2-stable_win64_console.exe"
timeout 170 ./run_tests.sh                          # ré-import + tous les tests (échoue aussi sur SCRIPT ERROR)
"$GODOT" --path . -- --screenshot=<chemin.png>      # capture après 3 s
"$GODOT" --path . -- --check-composite              # (tâche 9) GPU contre LayerMath
"$GODOT" --path . -- --bench-layers                 # (tâche 13) mesures
```

## Points de vigilance

1. **Annuler la création du calque actif**, ou supprimer le calque actif. Le calque actif devient celui du dessous, sinon celui du dessus, sinon aucun. Le prochain coup de pinceau recrée alors « Calque 1 » (test : tâche 6).
2. **Annuler une fusion ou une suppression.** Les deux calques reviennent à l'identique : poids, détails, palettes, `genere_intact`, nom, opacité et dossier (test : tâche 6).
3. **Un monde du palier 1 ou 0.**
   - Il s'ouvre avec un seul calque « Terrain ». Les blocs 100 % `vierge` n'y sont pas stockés.
   - Les blocs `herbe` du palier 0 deviennent de l'herbe opaque.
   - Le rendu combiné est identique à celui du palier 1 (test : tâche 8).
4. **Un calque dans un dossier caché ou verrouillé.** Il est ignoré par la combinaison, et le pinceau le refuse avec le bon message (tests : tâches 3, 5 et 6).
5. **Générer un bloc dont le voisin a du contenu sur d'autres calques,** mais rien sur le calque actif. La bande de raccord s'estompe vers la transparence du calque actif, pas vers le contenu des autres calques (test : tâche 4).

Autres cas couverts :
- un `detail_types.json` avec un motif inconnu donne un avertissement et la sorte est ignorée (tâche 7) ;
- plus de 32 calques sur un même bloc (tâche 9) ;
- une gomme qui vide entièrement un bloc de calque le retire du calque (tâche 3).

---

## Structure des fichiers

```
docs/maquettes/herbe-details-v3.html            # référence visuelle (copie de la maquette validée)
data/detail_types.json                          # sortes de détails (nouveau)
src/core/chunk_data.gd                          # + TRANSPARENT, is_blank() sur transparent
src/core/ground_type_registry.gd                # refuse l'id réservé "transparent"
src/core/layers/layer_data.gd                   # LayerData — calque creux (nouveau)
src/core/layers/layer_folder.gd                 # LayerFolder (nouveau)
src/core/layers/layer_math.gd                   # LayerMath — combinaison et fusion, côté processeur (nouveau)
src/core/layers/detail_math.gd                  # DetailMath — encodage densité / répartition (nouveau)
src/core/details/detail_type_def.gd             # DetailTypeDef (nouveau)
src/core/details/detail_type_registry.gd        # DetailTypeRegistry (nouveau)
src/core/world_data.gd                          # blocs débloqués + calques + dossiers (refonte)
src/core/world_serializer.gd                    # format 2 + lecture du format 1
src/core/brush_settings.gd                      # BrushSettings — réglages d'un trait ou d'un remplissage (nouveau)
src/core/ground/ground_canvas.gd                # travaille sur un LayerData, + détails, + blocs créés/retirés
src/core/ground/chunk_snapshot.gd               # + existence du bloc, + détails
src/core/ground/ground_brush.gd                 # + détails, gomme ciblée, « aucun sol »
src/core/ground/ground_fill.gd                  # sur un LayerData, + détails cochés
src/core/ground/terrain_generator.gd            # bandes vers transparent, voisins du même calque
src/core/commands/ground_edit_command.gd        # cible un LayerData
src/core/commands/layer_stack_command.gd        # état de la pile de calques avant/après (nouveau)
src/core/commands/unlock_chunk_command.gd       # ne crée plus de sol
src/core/commands/unlock_all_command.gd         # idem
src/core/templates/example_template.gd          # ExampleTemplate — carte d'exemple peinte par code (nouveau)
src/core/world_session.gd                       # calque actif, opérations de calques, réglages de pinceau, modèles
src/view/compositor/composite_plan.gd           # CompositePlan — palette combinée, tranches, correspondances (nouveau)
src/view/compositor/chunk_compositor.gd         # ChunkCompositor — rendu vers texture par bloc (nouveau)
src/view/shaders/layer_composite.gdshader       # shader de combinaison (nouveau)
src/view/ground_texture_builder.gd              # build(layer, c) + build_details(layer, c)
src/view/chunk_view.gd                          # lit le résultat combiné
src/view/world_view.gd                          # tranches par calque, file de recombinaison
src/view/shaders/ground.gdshader                # nouvelle prairie + motifs de détails
src/view/ui/layers_panel.gd                     # LayersPanel — panneau des calques (nouveau)
src/view/ui/editor_ui.gd                        # réglages de détails, gomme ciblée, choix du modèle
src/main.gd                                     # --check-composite, --bench-layers ; demo/bench mis à jour
prototypes/layer_composite/                     # prototype de mesure de la tâche 1 (jetable)
tests/core/test_*.gd, tests/view/test_*.gd
```

---

### Task 1: Measurement prototype for per-chunk GPU compositing

Ce prototype est jetable : il vit dans `prototypes/layer_composite/`, et aucune autre tâche n'en importe de code. Il valide la voie GPU de l'ADR-0013 avant tout le reste.

**Fichiers :**
- Créer : `prototypes/layer_composite/proto.tscn`, `prototypes/layer_composite/proto.gd`, `prototypes/layer_composite/proto_composite.gdshader`
- Modifier : `docs/adr/2026-12-04-0013-calques-et-details.md` (section « Mesures du prototype »)

**Interfaces :** aucune. Les conclusions passent par l'ADR.

- [ ] **Étape 1 : écrire le prototype.**
  - **Données factices :** pour `64` blocs (8 × 8), `20` calques de bruit, chacun avec 2 images RGBA8 de 258 × 258 (poids aléatoires dont la somme fait 255, avec une palette remappée). Les images sont réunies dans deux `Texture2DArray` par bloc (`create_from_images`).
  - **Par bloc :** un `SubViewport` de `258 × 774` (3 bandes : poids 0-3, poids 4-7, détails), avec `transparent_bg = true`, `use_hdr_2d = false` et `render_target_update_mode = UPDATE_ONCE`. Il contient un `ColorRect` plein cadre portant `proto_composite.gdshader`.
  - **Le shader :**
    - il utilise `render_mode blend_disabled;`, `uniform sampler2DArray g0_layers`, `g1_layers`, ainsi que `uniform float opacity[32]` et `uniform int remap[256]` ;
    - il boucle sur `slice_count` et applique la règle de combinaison des contraintes globales, avec `transparent` à l'emplacement 0 de chaque tranche ;
    - il écrit la bande demandée selon `UV.y`.
  - **Affichage :** 64 `Sprite2D` affichent la bande 0 de chaque `ViewportTexture`.
- [ ] **Étape 2 : mesurer** (`"$GODOT" --path prototypes/layer_composite`, ou une scène lancée depuis le projet). Noter :
  1. **Exactitude :** relire un `SubViewport` (`get_texture().get_image()`) et comparer à un calcul GDScript des mêmes règles. L'écart doit rester `≤ 2` par octet. Vérifier en particulier que le canal alpha n'est pas altéré (`blend_disabled`, `transparent_bg`).
  2. **Recombinaison :** temps pour recombiner 1 bloc, puis 64 blocs dans la même image (passer les 64 à `UPDATE_ONCE`). Mesurer avec `Time.get_ticks_usec` autour de `RenderingServer.frame_post_draw`.
  3. **Changement de calque :** temps pour basculer la visibilité d'un calque (uniformes seulement) sur les 64 blocs.
  4. **Mise à jour d'une tranche :** temps d'envoi d'une tranche avec `update_layer(image, i)`.
  5. **Mémoire vidéo :** `Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)` avant et après.
  6. **Limite de tranches :** est-ce que `sampler2DArray`, une boucle à borne uniforme et `remap[256]` compilent avec Compatibility ? Sinon, trouver le plus grand nombre de tranches qui compile.
- [ ] **Étape 3 : décider et noter.** Ajouter à l'ADR-0013 une section « Mesures du prototype (date) » avec les 6 résultats et la conclusion :
  - **Voie GPU retenue** si l'exactitude est atteinte (≤ 2) et si 64 blocs se recombinent en moins de 50 ms. Noter alors `MAX_SLICES_PER_PASS` (32, ou la limite trouvée) et `RENDERS_PER_FRAME` (le nombre de blocs qu'on peut recombiner par image en restant sous 8 ms).
  - **Sinon, voie de repli processeur.** La tâche 9 suit alors sa « branche de repli ».

  Un écart sur une valeur doit être noté comme décision de l'exécutant, avec son coût.
- [ ] **Étape 4 : commit** `proto: mesure de la combinaison des calques sur GPU (ADR-0013)`.

---

### Task 2: Transparent type, sparse layers and the new world model

**Fichiers :**
- Créer : `src/core/layers/layer_data.gd`, `src/core/layers/layer_folder.gd`
- Modifier :
  - `src/core/chunk_data.gd`, `src/core/ground_type_registry.gd`, `src/core/world_data.gd` ;
  - `src/core/commands/unlock_chunk_command.gd`, `src/core/commands/unlock_all_command.gd` ;
  - tous les appelants de `WorldData.get_chunk`, `add_chunk` et `unlock_chunk(c, ground_id)` : ils sont adaptés minimalement ici et réécrits aux tâches 3 et 4. À cette tâche, `world_serializer.gd` et l'affichage peuvent lire le calque 0 en attendant les tâches 8 et 9.
- Test : `tests/core/test_layer_data.gd` (nouveau), `tests/core/test_world_data.gd`, `tests/core/test_chunk_data.gd`, `tests/core/test_ground_type_registry.gd`

**Interfaces :**
- Produit sur `ChunkData` :
  - `const TRANSPARENT := "transparent"` ;
  - `is_blank()` vaut vrai quand le bloc est 100 % `TRANSPARENT` ;
  - `create_blank(c, ground_id)` est inchangé, et les calques l'appellent avec `TRANSPARENT`.
- Produit : `GroundTypeRegistry` refuse l'identifiant `transparent`, avec l'erreur exacte `Type de sol « transparent » : identifiant réservé.`
- Produit : `class_name LayerFolder extends RefCounted`, avec :
  - `var id: int`, `var name: String`, `var visible := true`, `var locked := false`, `var collapsed := false` ;
  - `func copy() -> LayerFolder`.
- Produit : `class_name LayerData extends RefCounted`, avec :
  - `signal chunk_ground_changed(c: Vector2i)` : poids, palette ou détails du bloc de calque modifiés ;
  - `var id: int`, `var name: String`, `var visible := true`, `var locked := false`, `var opacity := 1.0`, `var folder_id := -1` ;
  - `func _init(world: WorldData, p_id: int, p_name: String)` ;
  - l'API de blocs du palier 1 :
    - `func get_chunk(c: Vector2i) -> ChunkData` (null si absent) ;
    - `func is_unlocked(c)`, `func in_bounds(c)`, `func neighbors4(c)`, qui délèguent au monde ;
  - `func ensure_chunk(c: Vector2i) -> ChunkData` : crée un bloc 100 % transparent si le bloc est débloqué ; null sinon ;
  - `func set_chunk(chunk: ChunkData) -> void`, `func remove_chunk(c: Vector2i) -> void` ;
  - `func chunk_coords() -> Array[Vector2i]` (triées en y puis x) ;
  - `func get_details(c) -> Image` (RGBA8 256², null si absente), `func set_details(c: Vector2i, img: Image) -> void` (null pour retirer) ;
  - `func props() -> Dictionary` et `func set_props(d: Dictionary) -> void`, sur les clés `name`, `visible`, `locked`, `opacity`, `folder_id` ;
  - `func duplicate_as(new_id: int, new_name: String) -> LayerData` : copie profonde des blocs et des détails.
- Produit sur `WorldData` (refonte) :
  - `var layers: Array[LayerData]` (du bas vers le haut), `var folders: Array[LayerFolder]` ;
  - `signal chunk_unlocked(c)`, `signal chunk_locked(c)` (inchangés), `signal layers_changed`, `signal layer_chunk_changed(layer_id: int, c: Vector2i)` (relais du signal de chaque calque) ;
  - `func unlock_chunk(c: Vector2i) -> bool` et `func lock_chunk(c: Vector2i) -> void` : seulement l'ensemble des blocs débloqués ;
  - `func unlocked_coords()`, `func is_unlocked(c)`, `func can_unlock(c)` (inchangés) ;
  - `func new_layer_id() -> int` et `func new_folder_id() -> int` : compteurs croissants, jamais réutilisés ;
  - `func layer_by_id(id) -> LayerData`, `func layer_index(id) -> int` (−1 si absent), `func folder_by_id(id) -> LayerFolder` ;
  - `func layer_visible(l: LayerData) -> bool` : vrai si le calque et son dossier sont visibles ;
  - `func layer_locked(l: LayerData) -> bool` : vrai si le calque ou son dossier est verrouillé ;
  - `func set_stack(p_layers: Array[LayerData], p_folders: Array[LayerFolder]) -> void` : remplace la pile, rebranche les signaux et émet `layers_changed` ;
  - `func default_layer_name() -> String` et `func default_folder_name() -> String` ;
  - `get_chunk` et `add_chunk` sont supprimés de `WorldData`.
  - `WorldData.create_new(name, seed)` débloque les 4 × 4 blocs du centre et ne crée aucun calque.
- Produit : `UnlockChunkCommand.new(world, c)` et `UnlockAllCommand.new(world)`, sans type de sol.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_layer_data.gd
func _world() -> WorldData:
	return WorldData.create_new("m", 1)

func test_calque_creux_cree_un_bloc_transparent_a_la_demande():
	var w := _world()
	var l := LayerData.new(w, w.new_layer_id(), "Calque 1")
	assert_null(l.get_chunk(Vector2i(6, 6)))
	var ch := l.ensure_chunk(Vector2i(6, 6))
	assert_eq(ch.palette, PackedStringArray([ChunkData.TRANSPARENT]))
	assert_true(ch.is_blank())
	assert_null(l.ensure_chunk(Vector2i(0, 0))) # verrouillé
	assert_eq(l.chunk_coords(), [Vector2i(6, 6)] as Array[Vector2i])

func test_dupliquer_copie_en_profondeur():
	var w := _world()
	var l := LayerData.new(w, 1, "A")
	l.ensure_chunk(Vector2i(6, 6)).ensure_slot("herbe")
	l.set_details(Vector2i(6, 6), Image.create_empty(256, 256, false, Image.FORMAT_RGBA8))
	var d := l.duplicate_as(2, "A (copie)")
	d.get_chunk(Vector2i(6, 6)).ensure_slot("terre")
	assert_eq(l.get_chunk(Vector2i(6, 6)).palette.size(), 2)
	assert_not_null(d.get_details(Vector2i(6, 6)))
	assert_true(d.get_details(Vector2i(6, 6)) != l.get_details(Vector2i(6, 6)))

# test_world_data.gd
func test_nouveau_monde_sans_calque():
	var w := WorldData.create_new("m", 1)
	assert_eq(w.layers.size(), 0)
	assert_eq(w.unlocked_coords().size(), 16)

func test_visibilite_et_verrou_herites_du_dossier():
	var w := WorldData.create_new("m", 1)
	var f := LayerFolder.new()
	f.id = w.new_folder_id()
	var l := LayerData.new(w, w.new_layer_id(), "A")
	l.folder_id = f.id
	w.set_stack([l] as Array[LayerData], [f] as Array[LayerFolder])
	assert_true(w.layer_visible(l))
	f.visible = false
	assert_false(w.layer_visible(l))
	f.locked = true
	assert_true(w.layer_locked(l))

func test_relais_layer_chunk_changed():
	var w := WorldData.create_new("m", 1)
	var l := LayerData.new(w, w.new_layer_id(), "A")
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	var got := []
	w.layer_chunk_changed.connect(func(id, c): got.append([id, c]))
	l.chunk_ground_changed.emit(Vector2i(6, 6))
	assert_eq(got, [[l.id, Vector2i(6, 6)]])

func test_noms_par_defaut():
	var w := WorldData.create_new("m", 1)
	var a := LayerData.new(w, w.new_layer_id(), "Calque 1")
	var b := LayerData.new(w, w.new_layer_id(), "Calque 3")
	w.set_stack([a, b] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(w.default_layer_name(), "Calque 2")
	assert_eq(w.default_folder_name(), "Dossier 1")

# test_ground_type_registry.gd
func test_identifiant_transparent_reserve():
	var reg := GroundTypeRegistry.new()
	var errs := reg.load_from_string('{"ground_types":[{"id":"transparent","name":"T","base_color":"#000000","priority":0}]}')
	assert_eq(errs, PackedStringArray(["Type de sol « transparent » : identifiant réservé."]))
```

- [ ] **Étape 2 : lancer `timeout 170 ./run_tests.sh`.** Attendu : FAIL, car `LayerData`, `LayerFolder` et `TRANSPARENT` n'existent pas.
- [ ] **Étape 3 : implémenter.**
  - Adapter les tests existants qui utilisaient `WorldData.get_chunk` : ils passent par `world.layers[0]` ou par un calque créé dans le test.
  - Les tests des outils du palier 1 peuvent rester rouges jusqu'à la tâche 3 seulement s'ils sont marqués `# TODO tâche 3` et désactivés par un `return` en tête. Les lister dans le message de commit.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`, sans `SCRIPT ERROR`.
- [ ] **Étape 5 : commit** `feat: calques creux et type transparent (ADR-0013)`.

---

### Task 3: Tools write to a layer

**Fichiers :**
- Modifier :
  - `src/core/ground/ground_canvas.gd`, `src/core/ground/chunk_snapshot.gd`, `src/core/commands/ground_edit_command.gd` ;
  - `src/core/ground/ground_brush.gd`, `src/core/ground/ground_fill.gd` ;
  - `src/core/world_session.gd`, `src/main.gd`.
- Test : `tests/core/test_ground_canvas.gd`, `test_ground_brush.gd`, `test_ground_fill.gd`, `test_world_session.gd` (réactiver les tests désactivés à la tâche 2)

**Interfaces :**
- Consomme : `LayerData` (tâche 2).
- Produit : `GroundCanvas.new(layer: LayerData, label: String)`. Les méthodes du palier 1 restent les mêmes, avec ces changements :
  - `bytes_for(c)` crée le bloc de calque à la demande (`ensure_chunk`) et retient qu'il n'existait pas ;
  - `finish()` retire du calque tout bloc touché qui finit 100 % transparent et sans détails. L'instantané « après » est alors celui d'un bloc absent.
- Produit sur `ChunkSnapshot` : `var existed := true`. `capture_absent(c: Vector2i) -> ChunkSnapshot` crée un instantané de bloc absent. `restore` est remplacé par `func restore_into(layer: LayerData) -> void`, qui crée ou retire le bloc selon `existed`.
- Produit : `GroundEditCommand.new(layer: LayerData, label, before, after)`. Il émet `layer.chunk_ground_changed`.
- Produit sur `WorldSession` :
  - `var active_layer_id := -1`, `signal active_layer_changed(id: int)` ;
  - `func active_layer() -> LayerData` ;
  - `func set_active_layer(id: int) -> void` ;
  - `const MSG_LAYER_HIDDEN := "Ce calque est caché."`, `const MSG_LAYER_LOCKED := "Ce calque est verrouillé."` ;
  - `func _edit_target(parts: Array[EditCommand]) -> LayerData` : renvoie le calque actif s'il est visible et non verrouillé.
    - Sans aucun calque, il crée « Calque 1 » (une commande ajoutée à `parts`) et le rend actif.
    - Si le calque est caché ou verrouillé, il émet `notice` avec le bon message et renvoie null.
  - `begin_stroke`, `start_fill` et `generate_at` passent par `_edit_target`. Une création de calque implicite et l'édition forment une seule étape d'annulation (`CompositeCommand`).
  - Après `undo`/`redo` ou `set_stack`, si `active_layer_id` n'existe plus, le calque actif devient celui du dessous de son ancienne position, sinon celui du dessus, sinon `-1`.
- Le pinceau en mode gomme peint `ChunkData.TRANSPARENT` (au palier 1, la gomme peignait `vierge`).

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_world_session.gd
func _session() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	return s

func test_premier_trait_cree_calque_1_et_sannule_en_une_fois():
	var s := _session()
	s.begin_stroke(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	s.stroke_to(Vector2(6600, 6600))
	s.end_stroke()
	assert_eq(s.world.layers.size(), 1)
	assert_eq(s.world.layers[0].name, "Calque 1")
	assert_eq(s.active_layer_id, s.world.layers[0].id)
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 0)
	assert_eq(s.active_layer_id, -1)

func test_calque_cache_ou_verrouille_refuse_avec_message():
	var s := _session()
	var notices := []
	s.notice.connect(func(t): notices.append(t))
	s.begin_stroke(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	s.end_stroke()
	s.active_layer().visible = false
	s.begin_stroke(GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	assert_false(s.is_busy())
	s.active_layer().visible = true
	s.active_layer().locked = true
	s.start_fill(Vector2(6600, 6600), "terre", 0.5)
	assert_false(s.is_busy())
	assert_eq(notices, ["Ce calque est caché.", "Ce calque est verrouillé."])

# test_ground_brush.gd (adapter _world() pour renvoyer un calque)
func test_gomme_vide_le_bloc_et_le_retire_du_calque():
	var w := WorldData.create_new("m", 1)
	var l := LayerData.new(w, w.new_layer_id(), "A")
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	var p := GroundBrush.new(GroundCanvas.new(l, "Peindre"), GroundBrush.Mode.PAINT, "herbe", 64.0, 1.0, 1.0)
	p.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	p.finish()
	assert_not_null(l.get_chunk(Vector2i(6, 6)))
	var e := GroundBrush.new(GroundCanvas.new(l, "Gommer"), GroundBrush.Mode.PAINT, ChunkData.TRANSPARENT, 200.0, 1.0, 1.0)
	for i in 30:
		e.stroke_to(Vector2(6 * 1024 + 512 + (i % 2) * 20, 6 * 1024 + 512))
	var cmd := e.finish()
	assert_null(l.get_chunk(Vector2i(6, 6)))
	cmd.revert()
	assert_not_null(l.get_chunk(Vector2i(6, 6)))
	cmd.apply()
	assert_null(l.get_chunk(Vector2i(6, 6)))
```

  Les tests du palier 1 (brosse, remplissage, canevas, session) sont réactivés. Leurs attentes sur `vierge` deviennent des attentes sur `ChunkData.TRANSPARENT`.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL sur ces tests.
- [ ] **Étape 3 : implémenter.**
  - `GroundFill` reçoit son canevas et lit par `canvas.bytes_for`. Un bloc absent compte comme 100 % transparent, donc comme une zone de plus.
  - `main.gd` (`--demo-paint`, `--bench-stroke`) est adapté. Il travaille sur le calque actif, créé au premier trait.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: les outils de sol travaillent sur le calque actif`.

---

### Task 4: Generation per layer

**Fichiers :**
- Modifier : `src/core/ground/terrain_generator.gd`, `src/core/ground/ground_canvas.gd`, `src/core/world_session.gd`
- Test : `tests/core/test_seam_bands.gd`, `tests/core/test_terrain_generator.gd`, `tests/core/test_world_session.gd`

**Interfaces :**
- Produit : `TerrainGenerator.banded_bytes(layer: LayerData, c: Vector2i) -> Dictionary`, qui lit les voisins **du même calque**.
  - **Voisin « vide » :** verrouillé, sans bloc sur ce calque, ou bloc 100 % transparent. La bande s'estompe vers `ChunkData.TRANSPARENT`. La constante `VIERGE` devient `TRANSPARENT`.
- Produit : `GroundCanvas.write_generated(c)` remplace aussi les détails du bloc par rien (`set_details(c, null)`, mémorisé pour l'annulation à la tâche 7).
- Produit sur `WorldSession` :
  - `unlock_at` en mode `VIERGE` ne fait que débloquer (`UnlockChunkCommand`), sans canevas ;
  - en mode `GENERE`, il débloque, passe par `_edit_target`, puis génère sur le calque actif. Le tout forme une seule étape d'annulation.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_seam_bands.gd
func test_bande_vers_transparent_si_le_voisin_na_rien_sur_ce_calque():
	var s := _session()  # helper de test_world_session (copier)
	s.generate_at(Vector2(6.5, 6.5) * 1024)
	var terrain := s.active_layer()
	var autre_id := s.add_layer("Autre")           # tâche 6 : en attendant, construire la pile à la main
	s.set_active_layer(autre_id)
	s.begin_stroke(GroundBrush.Mode.PAINT, "roche", 512.0, 1.0, 1.0)
	for i in 8:
		s.stroke_to(Vector2(7 * 1024 + 128 * i, 6 * 1024 + 512))
	s.end_stroke()
	s.set_active_layer(terrain.id)
	s.generate_at(Vector2(7.5, 6.5) * 1024)          # voisin de (6, 6) sur Terrain
	var ch := terrain.get_chunk(Vector2i(7, 6))
	# bord droit (vers le bloc 8, vide sur Terrain) : fondu vers transparent
	assert_eq(ch.weights_at(255, 128)[ch.slot_of(ChunkData.TRANSPARENT)], 1.0)
	# aucune roche (venue de l'autre calque) dans le bloc généré
	assert_eq(ch.slot_of("roche") < 0 or ch.total_weight(ch.slot_of("roche")) == 0, true)

func test_generer_efface_les_details_du_bloc_et_sannule():
	pass # écrit à la tâche 7 (les détails n'existent pas encore). Le laisser comme rappel.
```

  Si `add_layer` n'existe pas encore, le test construit la pile avec `world.set_stack` et `LayerData.new`.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** Les tests du palier 1 sur les bandes (voisin intact, voisin retouché, coins) restent valides calque par calque. Adapter leurs attentes de `vierge` en `transparent`.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: génération et bandes de raccord calque par calque`.

---

### Task 5: Layer combine math

**Fichiers :**
- Créer : `src/core/layers/layer_math.gd`, `src/core/layers/detail_math.gd`
- Test : `tests/core/test_layer_math.gd` (nouveau)

**Interfaces :**
- Produit : `class_name DetailMath extends RefCounted`, avec :
  - `static func encode(density: int, regular: bool) -> int` : `(clampi(density, 0, 127) << 1) | int(regular)` ;
  - `static func density(byte: int) -> int` ;
  - `static func regular(byte: int) -> bool`.
- Produit : `class_name LayerMath extends RefCounted`, avec :
  - `static func composite(world: WorldData, c: Vector2i) -> Dictionary` : renvoie `{"palette": PackedStringArray, "bytes": Array[PackedByteArray] (2), "details": PackedByteArray (256²×4), "dropped": PackedStringArray}`.
    - La combinaison se fait en flottants sur les calques visibles (`world.layer_visible`) qui ont un bloc en `c`, selon les règles des contraintes globales.
    - Le palette met `vierge` en 0, puis les types classés par présence décroissante (la somme des poids combinés sur le bloc), sans dépasser 8.
    - Les types en trop vont dans `dropped`. Le texel est renormalisé sans eux, puis quantifié avec `WeightMath.quantize`.
  - `static func merge(lo: LayerData, hi: LayerData, c: Vector2i) -> Dictionary` : renvoie `{"palette", "bytes", "details"}` d'un bloc de calque (avec `transparent`), ou `{}` si le résultat dépasse 8 entrées.
    - Les opacités des deux calques sont intégrées dans le résultat, d'opacité 1 : `a_lo = o_lo × (1 − t_lo)`, `a_hi = o_hi × (1 − t_hi)`. Chaque type vaut `w_lo × o_lo × (1 − a_hi) + o_hi × w_hi`, et la transparence prend le reste.
    - Détails : `max(d_lo × o_lo × (1 − a_hi), o_hi × d_hi)`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_layer_math.gd
func _w() -> WorldData:
	return WorldData.create_new("m", 1)

func _layer(w: WorldData, fill_id: String, share: float) -> LayerData:
	# bloc (6,6) : fill_id à `share`, le reste transparent, sur tout le bloc
	var l := LayerData.new(w, w.new_layer_id(), fill_id)
	var ch := l.ensure_chunk(Vector2i(6, 6))
	var s := ch.ensure_slot(fill_id)
	var b := ch.read_bytes()
	var v := roundi(share * 255)
	for t in 256 * 256:
		b[0][t * 4] = 255 - v   # transparent en slot 0
		b[s / 4][t * 4 + s % 4] = v
	ch.write_bytes(b)
	return l

func test_detail_encodage():
	assert_eq(DetailMath.encode(127, true), 255)
	assert_eq(DetailMath.density(DetailMath.encode(40, false)), 40)
	assert_false(DetailMath.regular(DetailMath.encode(40, false)))

func test_couverture_et_opacite():
	var w := _w()
	var bas := _layer(w, "herbe", 1.0)
	var haut := _layer(w, "terre", 1.0)
	haut.opacity = 0.25
	w.set_stack([bas, haut] as Array[LayerData], [] as Array[LayerFolder])
	var r := LayerMath.composite(w, Vector2i(6, 6))
	assert_eq(r.palette[0], "vierge")
	var h: int = r.bytes[0][r.palette.find("herbe")]
	var t: int = r.bytes[0][r.palette.find("terre")]
	assert_true(abs(h - 191) <= 1 and abs(t - 64) <= 1)

func test_calque_cache_ignore_et_rien_donne_vierge():
	var w := _w()
	var l := _layer(w, "herbe", 1.0)
	l.visible = false
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	var r := LayerMath.composite(w, Vector2i(6, 6))
	assert_eq(r.palette, PackedStringArray(["vierge"]))
	assert_eq(r.bytes[0][0], 255)

func test_details_seuls_visibles_et_recouverts_par_un_sol_au_dessus():
	var w := _w()
	var fleurs := LayerData.new(w, w.new_layer_id(), "Fleurs")
	fleurs.ensure_chunk(Vector2i(6, 6))
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0, DetailMath.encode(100, false), 0, 0))
	fleurs.set_details(Vector2i(6, 6), img)
	w.set_stack([fleurs] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(DetailMath.density(LayerMath.composite(w, Vector2i(6, 6)).details[1]), 100)
	var herbe := _layer(w, "herbe", 0.5)
	w.set_stack([fleurs, herbe] as Array[LayerData], [] as Array[LayerFolder])
	assert_eq(DetailMath.density(LayerMath.composite(w, Vector2i(6, 6)).details[1]), 50)

func test_fusion_garde_lapparence():
	var w := _w()
	var bas := _layer(w, "herbe", 0.8)
	var haut := _layer(w, "terre", 0.6)
	bas.opacity = 0.5
	w.set_stack([bas, haut] as Array[LayerData], [] as Array[LayerFolder])
	var avant := LayerMath.composite(w, Vector2i(6, 6))
	var m := LayerMath.merge(bas, haut, Vector2i(6, 6))
	var seul := LayerData.new(w, w.new_layer_id(), "fusion")
	seul.set_chunk(ChunkData.from_images(Vector2i(6, 6), m.palette, _img(m.bytes[0]), _img(m.bytes[1])))
	w.set_stack([seul] as Array[LayerData], [] as Array[LayerFolder])
	var apres := LayerMath.composite(w, Vector2i(6, 6))
	for id in ["vierge", "herbe", "terre"]:
		assert_true(abs(avant.bytes[0][avant.palette.find(id)] - apres.bytes[0][apres.palette.find(id)]) <= 2, id)

func test_plus_de_8_types_garde_les_plus_presents():
	pass # construire 9 calques de types distincts (enregistrer des types de test dans le registre n'est pas requis : LayerMath ne lit que les ids). Vérifier palette.size() == 8, palette[0] == "vierge", dropped.size() == 2 (le moins présent en premier retiré), somme 255.
```

  Le dernier test est à écrire en entier, avec 9 identifiants `t1`…`t9` et des parts croissantes. Ajouter le helper `_img(bytes) -> Image` (RGBA8 256²).
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** La combinaison se fait sur des tableaux plats par type. Les performances ne comptent pas ici : `LayerMath` sert aux tests, à la fusion et au repli.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: combinaison et fusion des calques côté processeur`.

---

### Task 6: Layer stack commands

**Fichiers :**
- Créer : `src/core/commands/layer_stack_command.gd`
- Modifier : `src/core/world_session.gd`
- Test : `tests/core/test_layer_commands.gd` (nouveau)

**Interfaces :**
- Consomme : `WorldData.set_stack`, `LayerData.props/set_props`, `LayerFolder.copy`, `LayerMath.merge`, `GroundCanvas` (pour écrire le calque fusionné).
- Produit : `class_name LayerStackCommand extends EditCommand`.
  - `_init(world: WorldData, p_label: String, before: Dictionary, after: Dictionary)`.
  - Un état vaut `{"layers": Array[LayerData], "props": Array[Dictionary], "folders": Array[LayerFolder]}`, construit par `static func capture(world) -> Dictionary`.
  - `apply` et `revert` appellent `world.set_stack`, puis réappliquent les `props`.
  - `memory_cost()` vaut `524288 ×` le nombre de blocs des calques présents dans un seul des deux états.
- Produit sur `WorldSession`. Chaque méthode renvoie `bool`, et une seule étape d'annulation par appel réussi :
  - `add_layer(name := "") -> int` : le calque est inséré au-dessus du calque actif (en haut s'il n'y en a pas), dans son dossier, puis devient actif. Renvoie l'id.
  - `delete_layer(id)`, `duplicate_layer(id) -> int` : la copie est placée juste au-dessus et devient active.
  - `move_layer(id, new_index: int, folder_id := -2)` : `-2` garde le dossier. Les calques d'un même dossier restent contigus : entrer dans un dossier place le calque au-dessus des calques de ce dossier.
  - `rename_layer(id, name)`, `set_layer_visible(id, v)`, `set_layer_locked(id, v)` ;
  - `preview_layer_opacity(id, o)` : application directe, sans historique, avec émission de `layers_changed` ;
  - `set_layer_opacity(id, o, o_start)` : une commande de `o_start` vers `o` ;
  - `merge_layer_down(id)` : le calque `id` et celui juste en dessous fusionnent.
    - Le résultat garde l'id, le nom et le dossier du calque du dessous, avec une opacité de 1.
    - C'est une seule commande : `CompositeCommand` d'une `GroundEditCommand` sur le calque du dessous et d'une `LayerStackCommand` qui retire celui du dessus.
    - Refus avec `MSG_LAYER_LOCKED` si l'un des deux est verrouillé. Refus avec `MSG_MERGE_TOO_MANY` si un bloc dépasse 8 entrées. Aucun calque n'est alors modifié.
  - `add_folder(name := "") -> int`, `delete_folder(id)` : les calques du dossier en sortent et restent en place. Plus `rename_folder(id, name)`, `set_folder_visible(id, v)`, `set_folder_locked(id, v)`.
  - `set_folder_collapsed(id, v)` : état d'affichage, sans historique, mais sauvegardé.
  - `delete_layer` et `merge_layer_down` refusent un calque verrouillé (`MSG_LAYER_LOCKED`).
  - `const MSG_MERGE_TOO_MANY := "Fusion impossible : un bloc contiendrait plus de 8 types de sol."`
- **Libellés d'annulation :**
  - `Nouveau calque`, `Supprimer « %s »`, `Dupliquer « %s »`, `Déplacer « %s »`, `Renommer « %s »` ;
  - `Afficher « %s »`, `Cacher « %s »`, `Verrouiller « %s »`, `Déverrouiller « %s »`, `Opacité de « %s »` ;
  - `Fusionner « %s » vers le bas` ;
  - `Nouveau dossier`, `Supprimer le dossier « %s »`, `Renommer le dossier « %s »`, `Afficher le dossier « %s »`, `Cacher le dossier « %s »`, `Verrouiller le dossier « %s »`, `Déverrouiller le dossier « %s »`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_layer_commands.gd
func _s() -> WorldSession:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	return s

func _paint(s: WorldSession, id: String, x: float) -> void:
	s.begin_stroke(GroundBrush.Mode.PAINT, id, 128.0, 1.0, 1.0)
	s.stroke_to(Vector2(x, 6600))
	s.end_stroke()

func test_ajout_au_dessus_de_lactif_et_noms():
	var s := _s()
	var a := s.add_layer()
	var b := s.add_layer()
	assert_eq(s.world.layers.map(func(l): return l.name), ["Calque 1", "Calque 2"])
	assert_eq(s.active_layer_id, b)
	s.set_active_layer(a)
	var c := s.add_layer()
	assert_eq(s.world.layer_index(c), 1)

func test_supprimer_lactif_puis_annuler_restaure_tout():
	var s := _s()
	s.add_layer()
	_paint(s, "herbe", 6600)
	var l := s.active_layer()
	l.opacity = 0.4
	var avant := l.get_chunk(Vector2i(6, 6)).read_bytes()
	assert_true(s.delete_layer(l.id))
	assert_eq(s.active_layer_id, -1)
	assert_true(s.undo())
	assert_eq(s.world.layers[0], l)
	assert_eq(l.opacity, 0.4)
	assert_eq(l.get_chunk(Vector2i(6, 6)).read_bytes(), avant)

func test_fusion_vers_le_bas_et_annulation():
	var s := _s()
	var bas := s.add_layer()
	_paint(s, "herbe", 6600)
	var haut := s.add_layer()
	_paint(s, "terre", 6650)
	var octets_bas := s.world.layer_by_id(bas).get_chunk(Vector2i(6, 6)).read_bytes()
	assert_true(s.merge_layer_down(haut))
	assert_eq(s.world.layers.size(), 1)
	assert_true(s.world.layer_by_id(bas).get_chunk(Vector2i(6, 6)).slot_of("terre") >= 0)
	assert_true(s.undo())
	assert_eq(s.world.layers.size(), 2)
	assert_eq(s.world.layer_by_id(bas).get_chunk(Vector2i(6, 6)).read_bytes(), octets_bas)

func test_verrou_bloque_suppression_et_fusion_mais_pas_le_deplacement():
	var s := _s()
	var a := s.add_layer()
	var b := s.add_layer()
	s.set_layer_locked(a, true)
	assert_false(s.delete_layer(a))
	assert_false(s.merge_layer_down(b))
	assert_true(s.move_layer(a, 1))
	assert_eq(s.world.layer_index(a), 1)

func test_dossier_contigu_et_suppression_du_dossier_garde_les_calques():
	var s := _s()
	var a := s.add_layer()
	var b := s.add_layer()
	var c := s.add_layer()
	var f := s.add_folder()
	assert_true(s.move_layer(a, 0, f))
	assert_true(s.move_layer(c, 0, f))
	var idx := [s.world.layer_index(a), s.world.layer_index(c)]
	idx.sort()
	assert_eq(idx[1] - idx[0], 1)
	assert_true(s.delete_folder(f))
	assert_eq(s.world.layers.size(), 3)
	assert_eq(s.world.layer_by_id(a).folder_id, -1)

func test_opacite_apercu_puis_une_seule_etape():
	var s := _s()
	var a := s.add_layer()
	s.preview_layer_opacity(a, 0.7)
	s.preview_layer_opacity(a, 0.3)
	assert_true(s.set_layer_opacity(a, 0.3, 1.0))
	assert_true(s.undo())
	assert_eq(s.world.layer_by_id(a).opacity, 1.0)
	assert_true(s.undo())             # annule l'ajout du calque
	assert_eq(s.world.layers.size(), 0)

func test_fusion_refusee_au_dela_de_8_types():
	pass # peindre 5 types sur un calque et 4 autres sur celui du dessus, au même endroit (la palette du registre suffit si l'on ajoute des types de test avec reg.load_from_string). Vérifier false, le message MSG_MERGE_TOO_MANY, et l'absence de commande ajoutée.
```

  Le dernier test est à écrire en entier. Le registre de la session peut être rechargé avec `s.registry.load_from_string(...)` et 9 types de test.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** Utiliser l'aide de test `_s()` de ce fichier pour remplacer la pile construite à la main du test de la tâche 4 par `add_layer`.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: opérations sur les calques et les dossiers, toutes annulables`.

---

### Task 7: Detail types and detail painting

**Fichiers :**
- Créer :
  - `data/detail_types.json` ;
  - `src/core/details/detail_type_def.gd`, `src/core/details/detail_type_registry.gd` ;
  - `src/core/brush_settings.gd`.
- Modifier :
  - `src/core/ground/ground_canvas.gd`, `src/core/ground/chunk_snapshot.gd`, `src/core/ground/ground_brush.gd`, `src/core/ground/ground_fill.gd` ;
  - `src/core/world_session.gd`, `src/main.gd`.
- Test : `tests/core/test_detail_types.gd` (nouveau), `tests/core/test_detail_painting.gd` (nouveau), `tests/core/test_seam_bands.gd` (compléter le test laissé à la tâche 4)

**Interfaces :**
- Produit : `data/detail_types.json`, en contenu exact :

```json
{ "detail_types": [
  { "id": "petites_herbes", "name": "Petites herbes", "channel": 0, "motif": "brins",    "quantite": 1.0, "taille": 1.0 },
  { "id": "fleurs",         "name": "Fleurs",         "channel": 1, "motif": "fleurs",   "quantite": 1.0, "taille": 1.0 },
  { "id": "cailloux",       "name": "Cailloux",       "channel": 2, "motif": "cailloux", "quantite": 1.0, "taille": 1.0 }
] }
```

- Produit : `class_name DetailTypeDef extends RefCounted`, avec :
  - `id`, `name`, `channel: int`, `motif: int` ;
  - `enum Motif { BRINS, FLEURS, CAILLOUX }`, `const MOTIF_NAMES := ["brins", "fleurs", "cailloux"]` ;
  - `quantite: float` et `taille: float`, bornés à `0..4` et valant `1` par défaut.
- Produit : `class_name DetailTypeRegistry extends RefCounted`, avec :
  - `const DEFAULT_PATH := "res://data/detail_types.json"` ;
  - `load_from_file(path) -> PackedStringArray` et `load_from_string(text) -> PackedStringArray` (renvoient les erreurs) ;
  - `var warnings` ;
  - `func defs() -> Array[DetailTypeDef]` (triés par canal), `func by_channel(ch) -> DetailTypeDef`.
  - **Erreurs exactes :**
    - `Sorte de détail « %s » : canal invalide (0 à 3).` ;
    - `Sorte de détail « %s » : canal %d déjà utilisé.` ;
    - `Sorte de détail « %s » : identifiant en double.`
  - **Avertissement exact :** `Sorte de détail « %s » : motif inconnu « %s », ignorée.` (la sorte n'est pas enregistrée).
- Produit : `class_name BrushSettings extends RefCounted`, avec :
  - `var mode := GroundBrush.Mode.PAINT`, `var ground_id := ""` (`""` = aucun sol, et `ChunkData.TRANSPARENT` pour la gomme) ;
  - `var diameter := 96.0`, `var hardness := 0.3`, `var strength := 0.45` ;
  - `var detail_channels := PackedInt32Array()` (détails cochés à peindre), `var regular := false` ;
  - `var erase_ground := true`, `var erase_channels := PackedInt32Array()` (gomme).
- Produit : `GroundBrush.new(canvas: GroundCanvas, settings: BrushSettings)`, qui remplace l'ancienne signature.
  - **PAINT avec un sol :** comme avant, plus les détails cochés.
  - **PAINT avec `ground_id == ""` :** seulement les détails cochés.
  - **Gomme** (`ground_id == TRANSPARENT`) : peint `transparent` seulement si `erase_ground`, et multiplie les canaux de `erase_channels` par le produit de conservation.
  - **SMOOTH :** sol seulement.
  - **Détails peints :** pendant l'image, chaque texel retient `cov = max(cov, profil)`. À l'écriture, le texel prend `max(ancien, roundi(q × cov))` avec `q = roundi(force × 127)`, et la répartition prend `regular` partout où la valeur écrite a augmenté.
- Produit sur `GroundCanvas` :
  - `func details_for(c) -> PackedByteArray` : copie de l'image de détails, ou zéros ;
  - `func mark_details_dirty(c, rect)`.
  - `flush` écrit les détails. `finish` retire une image de détails entièrement nulle et inclut les détails dans les instantanés.
- Produit sur `ChunkSnapshot` : `var details_png := PackedByteArray()`, `var had_details := false` (restauration du rectangle de détails, ou retrait de l'image).
- Produit sur `GroundFill` : `_init(canvas, start_world_pos, settings: BrushSettings, threshold)`. Les texels acceptés reçoivent aussi les détails cochés (`max(ancien, q)`, avec `q` venant de `settings.strength`).
- Produit sur `WorldSession` :
  - `var detail_registry := DetailTypeRegistry.new()`, chargé dans `_init`. Ses erreurs et avertissements rejoignent `registry_errors` et `registry.warnings` ;
  - `begin_stroke(settings: BrushSettings)`, `start_fill(world_pos, settings, threshold)`.
- **Libellés d'annulation :** `Peindre (%s)` avec le sol ; `Peindre des détails` sans sol ; `Gommer` ; `Adoucir` ; `Remplir (%s)`.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_detail_types.gd
func test_sortes_par_defaut():
	var r := DetailTypeRegistry.new()
	assert_eq(r.load_from_file(DetailTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(r.defs().map(func(d): return d.id), ["petites_herbes", "fleurs", "cailloux"])
	assert_eq(r.by_channel(1).motif, DetailTypeDef.Motif.FLEURS)

func test_canal_en_double_et_motif_inconnu():
	var r := DetailTypeRegistry.new()
	var errs := r.load_from_string('{"detail_types":[{"id":"a","name":"A","channel":0,"motif":"brins"},{"id":"b","name":"B","channel":0,"motif":"brins"}]}')
	assert_eq(errs, PackedStringArray(["Sorte de détail « b » : canal 0 déjà utilisé."]))
	r.load_from_string('{"detail_types":[{"id":"c","name":"C","channel":1,"motif":"spirales"}]}')
	assert_eq(r.warnings, PackedStringArray(["Sorte de détail « c » : motif inconnu « spirales », ignorée."]))
	assert_eq(r.defs().size(), 0)

# test_detail_painting.gd
func _settings(ground: String, channels: Array, strength: float) -> BrushSettings:
	var b := BrushSettings.new()
	b.ground_id = ground
	b.detail_channels = PackedInt32Array(channels)
	b.diameter = 128.0
	b.hardness = 1.0
	b.strength = strength
	return b

func _details_at(s: WorldSession, tx: int, ty: int, ch: int) -> int:
	var img := s.active_layer().get_details(Vector2i(6, 6))
	return 0 if img == null else img.get_data()[(ty * 256 + tx) * 4 + ch]

func test_force_vise_une_quantite_sans_la_depasser():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	for i in 5:
		s.begin_stroke(_settings("herbe", [1], 0.3))
		s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
		s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), roundi(0.3 * 127))
	s.begin_stroke(_settings("herbe", [1], 0.1))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), roundi(0.3 * 127))

func test_sol_seul_garde_les_details_du_calque():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.begin_stroke(_settings("herbe", [1], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	s.begin_stroke(_settings("terre", [], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), 127)

func test_details_sans_sol_et_repartition_uniforme():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var b := _settings("", [2], 1.0)
	b.regular = true
	s.begin_stroke(b)
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	var ch := s.active_layer().get_chunk(Vector2i(6, 6))
	assert_true(ch.is_blank()) # aucun sol peint
	assert_true(DetailMath.regular(_details_at(s, 128, 128, 2)))

func test_gomme_ciblee_et_annulation():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	s.begin_stroke(_settings("herbe", [0, 1], 1.0))
	s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
	s.end_stroke()
	var g := _settings(ChunkData.TRANSPARENT, [], 1.0)
	g.erase_ground = false
	g.erase_channels = PackedInt32Array([1])
	for i in 20:
		s.begin_stroke(g)
		s.stroke_to(Vector2(6 * 1024 + 512, 6 * 1024 + 512))
		s.end_stroke()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), 0)
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 0)), 127)
	var ch := s.active_layer().get_chunk(Vector2i(6, 6))
	assert_eq(ch.weights_at(128, 128)[ch.slot_of("herbe")], 1.0)
	for i in 20:
		s.undo()
	assert_eq(DetailMath.density(_details_at(s, 128, 128, 1)), 127)

func test_remplissage_applique_les_details_coches():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var b := _settings("herbe", [1], 0.5)
	s.start_fill(Vector2(6600, 6600), b, 0.5)
	while not s.process_fill(1_000_000):
		pass
	assert_eq(DetailMath.density(_details_at(s, 10, 10, 1)), roundi(0.5 * 127))
```

  Compléter aussi, dans `test_seam_bands.gd`, `test_generer_efface_les_details_du_bloc_et_sannule` : peindre des fleurs, générer le bloc, vérifier l'absence d'image de détails, annuler, puis vérifier que l'image est revenue à l'identique.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
  - L'accumulation par image du pinceau (« Touches accumulées », mise à jour de l'ADR-0011) reçoit un second tableau `cov` par bloc.
  - Mettre à jour tous les appelants de l'ancienne signature : `main.gd`, la session, les tests du palier 1 et ceux des tâches 3 à 6 (`_paint`, `begin_stroke(mode, id, …)`).
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`. Les tests de vitesse de la brosse (150 ms et 200 ms) restent verts.
- [ ] **Étape 5 : commit** `feat: sortes de détails et peinture des détails sur les calques`.

---

### Task 8: Save format 2 and reading format 1

**Fichiers :**
- Modifier : `src/core/world_serializer.gd`, `src/core/world_session.gd`
- Test : `tests/core/test_world_serializer.gd`

**Interfaces :**
- Produit : `WorldSerializer.FORMAT_VERSION := 2`.
- **`world.json` en version 2 :**

```json
{ "format_version": 2, "name": "…", "seed": "…", "size_in_chunks": 16,
  "unlocked": [[6, 6], [7, 6]],
  "active_layer": 3,
  "folders": [{ "id": 1, "name": "Dossier 1", "visible": true, "locked": false, "collapsed": false }],
  "layers": [
    { "id": 3, "name": "Terrain", "visible": true, "locked": false, "opacity": 1.0, "folder": -1,
      "chunks": [{ "x": 6, "y": 6, "palette": ["transparent", "herbe"], "genere_intact": true, "details": true }] }
  ] }
```

  - Les calques sont listés du bas vers le haut.
  - `genere_intact` et `details` ne sont écrits que s'ils sont vrais.
  - Les images vont dans `layers/<id>/<x>_<y>_ground0.png`, `…_ground1.png` et `…_details.png`.
  - Les fichiers et dossiers de calques qui ne sont plus attendus sont supprimés à la sauvegarde, comme `chunks/` au palier 1. Le dossier `chunks/` d'un ancien monde est supprimé à la première sauvegarde en version 2.
- **Lecture de la version 1 :**
  - `unlocked` vient des blocs ;
  - un calque `Terrain` (id 1) reçoit tous les blocs qui ne sont pas 100 % `vierge`, avec `vierge` renommé en `transparent` dans leur palette ;
  - le calque actif est `Terrain` s'il existe ;
  - les avertissements de types inconnus restent ceux du palier 1.
- **Lecture de la version 2 :**
  - un id de calque ou de dossier en double, une opacité non numérique ou un dossier inconnu donnent `ERR_UNREADABLE` ;
  - les compteurs `new_layer_id` et `new_folder_id` reprennent au-delà des ids lus.
- Produit : `WorldLoadResult.active_layer_id: int`, que la session applique au chargement.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_aller_retour_v2_a_lidentique():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("m", "1")
	var b := BrushSettings.new()
	b.ground_id = "herbe"
	b.detail_channels = PackedInt32Array([1])
	s.begin_stroke(b)
	s.stroke_to(Vector2(6600, 6600))
	s.end_stroke()
	var f := s.add_folder()
	var haut := s.add_layer("Haut")
	s.move_layer(haut, 1, f)
	s.set_layer_opacity(haut, 0.4, 1.0)
	s.set_folder_collapsed(f, true)
	assert_eq(s.save(), OK)
	var r := WorldSerializer.load_world(root.path_join(s.dir_name), s.registry)
	assert_eq(r.error, "")
	assert_eq(r.world.layers.size(), 2)
	var l0 := r.world.layers[0]
	assert_true(l0.get_chunk(Vector2i(6, 6)).is_equal(s.world.layers[0].get_chunk(Vector2i(6, 6))))
	assert_eq(l0.get_details(Vector2i(6, 6)).get_data(), s.world.layers[0].get_details(Vector2i(6, 6)).get_data())
	assert_eq(r.world.layers[1].opacity, 0.4)
	assert_true(r.world.folder_by_id(f).collapsed)
	assert_eq(r.active_layer_id, s.active_layer_id)

func test_lecture_v1_devient_un_calque_terrain():
	var dir := _ecrire_monde_v1()   # helper : écrit un world.json format 1 + PNG (un bloc vierge, un bloc herbe/vierge, un bloc 100 % herbe)
	var reg := GroundTypeRegistry.new()
	reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.world.layers.size(), 1)
	var t := r.world.layers[0]
	assert_eq(t.name, "Terrain")
	assert_eq(t.chunk_coords().size(), 2)          # le bloc 100 % vierge n'est pas stocké
	assert_true(t.get_chunk(Vector2i(7, 6)).palette.has("transparent"))
	assert_false(t.get_chunk(Vector2i(7, 6)).palette.has("vierge"))
	assert_eq(r.world.unlocked_coords().size(), 3)

func test_rendu_combine_identique_apres_migration():
	pass # même monde v1 : LayerMath.composite du bloc herbe/vierge donne les mêmes octets (à ±1) que les poids lus en v1, avec vierge à la place de transparent.

func test_id_de_calque_en_double_illisible():
	pass # world.json v2 avec deux calques id 1 : r.error == WorldSerializer.ERR_UNREADABLE.
```

  Écrire en entier les deux derniers tests et le helper `_ecrire_monde_v1`. Celui-ci peut passer par l'ancien format, écrit directement en JSON + PNG.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** Mettre à jour l'ADR-0004 par une section « Mise à jour du (date) : format 2 (ADR-0013) », qui renvoie vers ce format.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: sauvegarde des calques (format 2) et lecture du format 1`.

---

### Task 9: Per-chunk compositor and display

**Fichiers :**
- Créer :
  - `src/view/compositor/composite_plan.gd`, `src/view/compositor/chunk_compositor.gd` ;
  - `src/view/shaders/layer_composite.gdshader`.
- Modifier :
  - `src/view/ground_texture_builder.gd`, `src/view/chunk_view.gd`, `src/view/world_view.gd`, `src/main.gd` ;
  - `src/view/shaders/ground.gdshader` (lecture du résultat en 3 bandes ; les motifs viennent à la tâche 10).
- Test : `tests/view/test_composite_plan.gd` (nouveau), `tests/view/test_ground_texture_builder.gd`, `tests/view/test_editor_ui.gd` (test du rafraîchissement)

**Interfaces :**
- Consomme : la conclusion de la tâche 1 dans l'ADR-0013 (`MAX_SLICES_PER_PASS`, `RENDERS_PER_FRAME`), `LayerMath`, `world.layer_chunk_changed` et `world.layers_changed`.
- Produit : `GroundTextureBuilder.build(layer: LayerData, c) -> Array[Image]` (2 × 258²). La bordure se lit chez les voisins du même calque. Sans voisin, la bordure répète le bord du bloc ; un bloc absent compte comme 100 % transparent.
- Produit : `GroundTextureBuilder.build_details(layer, c) -> Image` (258², même règle de bordure, sans remappage).
- Produit : `class_name CompositePlan extends RefCounted`, testable sans rendu, avec :
  - `static func build(world: WorldData, c: Vector2i, all_layer_ids: PackedInt32Array) -> CompositePlan` ;
  - `all_layer_ids` est l'ordre des tranches dans les tableaux GPU du bloc : tous les calques qui y ont un bloc, cachés compris ;
  - `palette: PackedStringArray` : `vierge` en 0, puis les types classés par présence estimée (somme sur les calques visibles de `total_weight × opacité`), 8 au plus. Les types écartés vont dans `dropped` ;
  - `slices: Array[Dictionary]`, du bas vers le haut, pour les seuls calques visibles. Chaque tranche contient :
    - `array_index` ;
    - `opacity` ;
    - `remap: PackedInt32Array(8)` : pour chaque emplacement du calque, l'emplacement combiné, `-1` pour `transparent` et `-2` pour un type écarté ;
    - `has_g1: bool`, `g1_index: int` et `details_index: int` (`-1` si absent) ;
  - `prebaked_below: int` : s'il y a plus de `MAX_SLICES_PER_PASS` tranches, le nombre de tranches du bas à pré-combiner avec `LayerMath`.
- Produit : `class_name ChunkCompositor extends Node`, avec :
  - `func bind(world: WorldData) -> void` ;
  - `func request(c: Vector2i, layers_dirty: bool) -> void` : `layers_dirty` reconstruit les `Texture2DArray` du bloc, sinon seuls les uniformes changent ;
  - `func result_texture(c) -> Texture2D` (la `ViewportTexture` 258 × 774) et `func result_palette(c) -> PackedStringArray` ;
  - `signal composited(c: Vector2i)` ;
  - `_process` traite au plus `RENDERS_PER_FRAME` blocs par image, ceux à l'écran d'abord. Le rectangle de caméra est passé par `set_view_rect(r: Rect2)`.
  - Il émet l'avertissement des contraintes globales une fois par session de jeu, par `WorldView.notice(text)`. `EditorUI` le relaie dans la barre d'état.
- `ChunkView.setup(world, c, compositor, registry, grid_everywhere)` lit `result_texture` et `result_palette`. `refresh` ne reconstruit plus rien lui-même : il recharge la palette et les uniformes.
- **Flux dans `WorldView` :**
  1. `layer_chunk_changed(id, c)` reconstruit la tranche de ce calque en `c` (`update_layer`), puis celle des voisins de ce calque si le bord a changé (signature de bord par calque, comme au palier 1).
  2. Le compositeur reçoit alors `request(c)` et les voisins touchés.
  3. `layers_changed` appelle `request(c, false)` sur tous les blocs débloqués, sauf quand l'ensemble des calques présents dans un bloc change (création, suppression, fusion), auquel cas c'est `request(c, true)`.
- **Branche de repli** (si la tâche 1 a conclu « processeur ») :
  - `ChunkCompositor` garde la même interface ;
  - `_process` appelle `LayerMath.composite` sur les rectangles modifiés, avec un budget de `8` ms par image ;
  - pendant un trait, il garde en cache la réduction des calques du dessous et du dessus en deux calques équivalents ;
  - il écrit des `ImageTexture` (3 bandes) au lieu d'un `SubViewport`.
  Le reste de la tâche est inchangé.
- Produit sur `main.gd` : `--check-composite` (debug).
  - Il construit 3 calques sur 4 blocs (sols, opacités, un calque caché, des détails), attend 10 images, relit chaque résultat GPU et le compare à `LayerMath.composite`.
  - Il affiche `composite OK (écart max N)` si `N ≤ 2`, sinon `composite KO (écart max N au bloc (x, y))`, puis quitte.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_composite_plan.gd
func test_palette_vierge_dabord_puis_par_presence_et_tranches_visibles():
	var w := WorldData.create_new("m", 1)
	var a := _layer(w, "terre", 0.3)   # helper comme en tâche 5
	var b := _layer(w, "herbe", 1.0)
	var c := _layer(w, "roche", 1.0)
	c.visible = false
	w.set_stack([a, b, c] as Array[LayerData], [] as Array[LayerFolder])
	var ids := PackedInt32Array([a.id, b.id, c.id])
	var p := CompositePlan.build(w, Vector2i(6, 6), ids)
	assert_eq(p.palette, PackedStringArray(["vierge", "herbe", "terre"]))
	assert_eq(p.slices.size(), 2)
	assert_eq(p.slices[0].array_index, 0)
	assert_eq(p.slices[1].array_index, 1)
	assert_eq(p.slices[1].remap[b.get_chunk(Vector2i(6, 6)).slot_of("herbe")], 1)
	assert_eq(p.slices[1].remap[0], -1) # transparent

func test_au_dela_de_32_tranches_le_bas_est_pre_combine():
	pass # 40 calques visibles sur le bloc : prebaked_below == 40 - MAX_SLICES_PER_PASS + 1.

func test_dossier_cache_retire_ses_calques():
	pass # un calque dans un dossier caché n'apparaît pas dans slices.

# test_ground_texture_builder.gd : adapter build(world, c) → build(layer, c) ; ajouter
func test_bordure_lue_dans_le_meme_calque_seulement():
	pass # voisin peint sur un autre calque : la bordure répète le bord du bloc (pas la valeur de l'autre calque).
```

  Écrire en entier les tests marqués `pass`. Adapter `test_vue_rafraichit_le_bloc_peint_et_ses_voisins` de `test_editor_ui.gd` au flux par calque. Il vérifie que la tranche du calque et celle de ses voisins sont reconstruites, en comptant `refresh_count`.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
  - `ground.gdshader` lit `result` (3 bandes) et n'échantillonne jamais hors de sa bande : `uv.y` est borné à la bande, avec la bordure d'un texel.
  - En headless, le compositeur ne doit rien casser : les `SubViewport` existent sans rendu, et aucune erreur de script ne doit apparaître.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : lancer `"$GODOT" --path . -- --check-composite`.** Attendu : `composite OK (écart max N)` avec `N ≤ 2`, sans `SHADER ERROR`.
- [ ] **Étape 6 : capture.** Lancer `"$GODOT" --path . -- --demo-paint --focus=7000,7000,1 --screenshot=<…>`. Vérifier à l'œil :
  - la prairie du palier 1 est rendue comme avant (grain actuel) ;
  - la grille n'est visible que sur l'ardoise ;
  - il n'y a pas de couture entre blocs.
- [ ] **Étape 7 : commit** `feat: combinaison des calques par bloc pour l'affichage (ADR-0013)`.

---

### Task 10: Grass base and detail motifs in the ground shader

**Fichiers :**
- Modifier : `src/view/shaders/ground.gdshader`, `src/view/chunk_view.gd`, `src/main.gd`, `docs/adr/2026-12-04-0012-rendu-procedural-des-sols.md` (section « Mise à jour du (date) »)
- Test : vérification par captures, plus un test de chargement des uniformes dans `tests/view/test_editor_ui.gd`

**Interfaces :**
- Consomme : la bande de détails du résultat combiné (tâche 9) et `DetailTypeRegistry` (tâche 7).
- Produit : des uniformes de `ground.gdshader` pour les détails, remplis par `ChunkView` depuis le registre de détails :
  - `uniform int detail_motif[4]` (`-1` pour un canal vide) ;
  - `uniform float detail_quantite[4]`, `uniform float detail_taille[4]`.
- Produit : `--demo-layers` (debug), qui construit la scène de la maquette : calque Terrain en herbe, calque Chemins en terre, calque Fleurs avec herbes, fleurs et cailloux en répartition naturelle, plus une bande uniforme.

- [ ] **Étape 1 : porter la base de la prairie.**
  - Le motif `prairie` (0) de `shade()` reprend la fonction `ground()` de la maquette :
    - nuances `B` et `F`, touffes `S` ;
    - `voro()` pour les touffes, avec les bords adoucis par `smoothstep(0.0, 0.35, F2 − F1)` ;
    - creux interrompus par un bruit ;
    - fines irrégularités `hash12(floor(wp / 1.3))` et `vnoise(wp / 2.2)`.
  - Les zones sèche et drue deviennent relatives à la couleur de base, pour s'appliquer à tout type au motif prairie :
    - sèche : `base × vec3(1.34, 1.07, 1.08)` mélangée à `0.6 × smoothstep(0.55, 0.75, D)` ;
    - drue : `base × vec3(0.72, 0.87, 0.80)` mélangée à `0.45 × (1 − smoothstep(0.22, 0.42, D))` ;
    - avec `D = fbm(wp / 260, 71, 4)`.
  - Les paramètres `nuance`, `grain`, `densite` et `contraste` gardent leur rôle actuel sur les termes `B`, `F`, `S` et le contraste.
- [ ] **Étape 2 : porter les motifs de détails.** `sprigs`, `flowers` et `pebbles` de la maquette deviennent `detail_brins`, `detail_fleurs` et `detail_cailloux`, appelés pour chaque canal dont `detail_motif ≥ 0`.
  - **Densité au texel :** `d = densité / 127`, lue dans la bande de détails (bit de répartition `r`), puis multipliée par `detail_quantite`.
  - **Remplacement du seuil de la maquette `dens × …`, par motif :**
    - brins : naturel `d × (0.03 + 0.55 × zone)`, uniforme `d × 0.35` ;
    - fleurs : naturel `d × 0.38 × fz`, uniforme `d × 0.2` (en uniforme, `fz` est ignoré) ;
    - cailloux : naturel `d × (0.025 + 0.16 × cl)`, uniforme `d × 0.08`.
  - `detail_taille` multiplie les tailles (`size`, `R`, `r`) et la cellule.
  - **Ordre et ombres :** cailloux, puis brins, puis fleurs, avec l'ombre commune `c *= 1 − sh × 0.22 × vis`. Les détails s'effacent avec `vis = clamp(2.2 − upp × 0.8, 0, 1)`.
  - **Filtrage :** la bande de détails est échantillonnée en `filter_nearest`, car la densité et le bit ne doivent pas être interpolés. La densité est lue au texel courant ; le motif est calculé en coordonnées monde.
- [ ] **Étape 3 : test des uniformes.** Ajouter `test_uniformes_de_details_chargees` : après `setup`, le matériau d'un `ChunkView` a `detail_motif == [0, 1, 2, -1]`. Lancer `timeout 170 ./run_tests.sh`. Attendu : FAIL avant le code, puis `0 échoués`.
- [ ] **Étape 4 : captures.** Lancer `--demo-layers` aux zooms 300 %, 100 % et 40 % (`--focus=x,y,3`, `1`, `0.4`), et comparer à la maquette ouverte dans un navigateur au même zoom :
  - les îlots d'herbes, de fleurs et de cailloux ressemblent à la vue « Tout ensemble » ;
  - la bande uniforme est régulière ;
  - à 40 %, les détails sont presque effacés ;
  - pas de `SHADER ERROR` dans la sortie.
  Noter les réglages ajustés à l'œil (dans `detail_types.json` ou dans les constantes du shader) comme décisions de l'exécutant.
- [ ] **Étape 5 : performance d'affichage.** Lancer `--unlock-all --demo-layers --screenshot=…` et relever `i/s`. Attendu : la limite de l'écran sur la machine de l'auteur (240 i/s au palier 1). Noter le résultat dans l'ADR-0012.
- [ ] **Étape 6 : commit** `feat: herbe en touffes et détails (brins, fleurs, cailloux) dans le shader`.

---

### Task 11: Layers panel and brush settings

**Fichiers :**
- Créer : `src/view/ui/layers_panel.gd`
- Modifier : `src/view/ui/editor_ui.gd`
- Test : `tests/view/test_layers_panel.gd` (nouveau), `tests/view/test_editor_ui.gd`

**Interfaces :**
- Consomme : l'API de calques de `WorldSession` (tâche 6), `BrushSettings` (tâche 7) et `DetailTypeRegistry`.
- Produit : `class_name LayersPanel extends PanelContainer`, placé à droite de l'écran, avec :
  - `func setup(session: WorldSession) -> void` et `func refresh() -> void` ;
  - un `Tree` à 3 colonnes (œil, cadenas, nom). Les lignes vont du calque du dessus à celui du dessous ;
  - les dossiers sont des lignes parentes repliables, et un dossier vide s'affiche en haut ;
  - le calque actif est sélectionné et mis en évidence.
- **Commandes du panneau :**
  - **Boutons :** `+ Calque`, `+ Dossier`, `Dupliquer`, `Fusionner vers le bas`, `Supprimer`.
  - **Opacité :** un curseur « Opacité » de 0 à 100 %, pour le calque actif. Il appelle `preview_layer_opacity` pendant le glissé et `set_layer_opacity` au relâchement.
  - **Renommer :** double-clic sur le nom (cellule éditable), puis `rename_layer` ou `rename_folder`.
  - **Cliquer** l'œil ou le cadenas d'une ligne : `set_layer_visible` / `set_layer_locked`, ou les versions dossier. Cliquer une ligne de calque : `set_active_layer`.
- **Glisser-déposer :** `_get_drag_data`, `_can_drop_data` et `_drop_data` du `Tree`, avec `drop_mode_flags = DROP_MODE_INBETWEEN | DROP_MODE_ON_ITEM`. Déposer sur un dossier y range le calque. La logique est exposée pour les tests par `func drop_layer(id: int, target_layer_id: int, section: int, target_folder_id := -1) -> bool` (`section` : −1 au-dessus, 1 en dessous, 0 sur un dossier).
- **Fonctions exposées pour les tests :** `func item_for_layer(id) -> TreeItem`, `func item_for_folder(id) -> TreeItem`, `func press(button_name: String) -> void` (le nom est le texte du bouton).
- **Mise à jour :** sur `layers_changed`, `active_layer_changed` et `world_replaced`.
- **Réglages de pinceau dans `EditorUI`** (construits dans `_build_settings`, et visibles selon l'outil) :
  - **Pinceau et Remplissage :**
    - la liste des sols commence par « Aucun sol » (pinceau seulement), puis les types peignables (`vierge` est exclu) ;
    - une case par sorte de détail, avec le nom du registre, décochées par défaut ;
    - « Répartition » : `Naturelle` (par défaut) ou `Uniforme`.
    - Le remplissage montre aussi le curseur « Force », qui donne la quantité de détails.
  - **Gomme :** les cases « Sol » puis une par sorte de détail, toutes cochées par défaut.
  - `func brush_settings() -> BrushSettings` construit les réglages courants ; `_begin_stroke` et `_start_fill` l'utilisent.
- **Messages :** les notices de session (calque caché, verrouillé, fusion impossible, palette) s'affichent dans la barre d'état comme au palier 1.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
# test_layers_panel.gd
func _panel() -> Array:
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1")
	var p := LayersPanel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(p)   # comme test_editor_ui.gd ; libérer le nœud en fin de test
	p.setup(s)
	return [s, p]

func test_boutons_et_ordre_affiche():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	p.press("+ Calque")
	p.press("+ Calque")
	var top := p.item_for_layer(s.world.layers[1].id)
	var bottom := p.item_for_layer(s.world.layers[0].id)
	assert_true(top.get_index() < bottom.get_index())
	assert_eq(top.get_text(2), "Calque 2")
	assert_true(top.is_selected(2))

func test_glisser_deposer_dans_un_dossier():
	var sp := _panel()
	var s: WorldSession = sp[0]
	var p: LayersPanel = sp[1]
	var a := s.add_layer()
	var f := s.add_folder()
	assert_true(p.drop_layer(a, -1, 0, f))
	assert_eq(s.world.layer_by_id(a).folder_id, f)
	assert_eq(p.item_for_layer(a).get_parent(), p.item_for_folder(f))

func test_supprimer_un_calque_verrouille_affiche_le_message():
	pass # verrouiller via la colonne cadenas, press("Supprimer") : le calque reste, la barre d'état montre « Ce calque est verrouillé. ».

# test_editor_ui.gd
func test_reglages_de_details_et_gomme():
	pass # outil Pinceau : brush_settings().ground_id == "" quand « Aucun sol » est choisi ; cocher « Fleurs » → detail_channels == [1] ; Répartition Uniforme → regular. Outil Gomme : erase_ground et erase_channels == [0, 1, 2] par défaut.
```

  Écrire en entier les tests marqués `pass`.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.**
  - Le panneau suit le thème sombre existant (`editor_theme.gd`).
  - Icônes œil et cadenas : les caractères `👁` et `🔒`. Une icône barrée ou grisée (`modulate`) indique un calque caché ou déverrouillé.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: panneau des calques et réglages de détails`.

---

### Task 12: Starting templates

**Fichiers :**
- Créer : `src/core/templates/example_template.gd`
- Modifier : `src/core/world_session.gd`, `src/view/ui/editor_ui.gd`, `src/main.gd`, `docs/adr/2026-12-04-0013-calques-et-details.md`
- Test : `tests/core/test_world_session.gd`, `tests/view/test_editor_ui.gd`

**Interfaces :**
- Produit : `class_name ExampleTemplate extends RefCounted`, avec `static func apply(session: WorldSession) -> void`, qui peint par code avec l'API de la session sur les 4 × 4 blocs de départ :
  - calque `Terrain` : de l'herbe, par remplissage de chaque bloc ;
  - calque `Chemins` : un chemin de terre en S (pinceau de 96, dureté 0,3, force 0,8) ;
  - calque `Fleurs` : des herbes, des fleurs et des cailloux en répartition naturelle, dans deux zones (pinceau de 512, sans sol).
  - Le calque actif est `Terrain` et l'historique est vidé.
- Produit sur `WorldSession` :
  - `enum Template { EXEMPLE, VIERGE }` ;
  - `new_world(name: String, seed_text: String, template := Template.EXEMPLE)`. Avec le modèle vierge, le monde n'a aucun calque.
- **Fenêtre « Nouveau monde » :** elle ajoute un choix « Modèle », avec `Exemple (quelques calques et une petite carte)` (par défaut) et `Vierge (aucun calque)`.
- **Mise à jour de l'ADR-0013 :** le modèle d'exemple est peint par code, et non plus copié depuis `data/templates/exemple/`. Raison : Godot importe les PNG de `res://`, et les fichiers bruts manqueraient dans un jeu exporté.

- [ ] **Étape 1 : écrire les tests.**

```gdscript
func test_modele_exemple_a_trois_calques_et_rien_a_annuler():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.EXEMPLE)
	assert_eq(s.world.layers.map(func(l): return l.name), ["Terrain", "Chemins", "Fleurs"])
	assert_eq(s.active_layer().name, "Terrain")
	assert_false(s.history.can_undo())
	assert_not_null(s.world.layer_by_id(s.world.layers[2].id).get_details(Vector2i(7, 7)))

func test_modele_vierge_sans_calque():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1", WorldSession.Template.VIERGE)
	assert_eq(s.world.layers.size(), 0)
```

  Dans `test_editor_ui.gd`, `test_choix_du_modele_dans_nouveau_monde` vérifie que l'option existe, avec « Exemple » sélectionné par défaut.
- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter.** Le modèle doit s'appliquer en moins d'1 s sur la machine de l'auteur. Le mesurer avec `Time.get_ticks_msec` dans le test, et noter la valeur dans le message de commit.
- [ ] **Étape 4 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 5 : commit** `feat: modèles de départ (exemple et vierge)`.

---

### Task 13: Performance, memory and verification

**Fichiers :**
- Modifier :
  - `src/main.gd` (`--bench-layers`) ;
  - `docs/adr/2026-12-04-0013-calques-et-details.md` (section « Mesures ») ;
  - `docs/specs/roadmap/README.md`.
- Éventuellement : `src/core/layers/layer_data.gd` (compression des blocs de calque inactifs, voir l'étape 3).

**Interfaces :**
- Produit : `--bench-layers` (debug). Il affiche une ligne par scénario, puis quitte. Scénarios :
  1. **Peinture :** 20 calques visibles qui couvrent les 4 × 4 blocs de départ, puis un trait de 512 sur le calque du dessus, avec la mesure de `_bench_stroke` existante. Afficher la moyenne et le pire temps par image, et la file d'attente maximale.
  2. **Cacher et montrer :** un calque qui couvre les 16 × 16 blocs (`--unlock-all`). Mesurer le temps jusqu'à ce que tous les blocs à l'écran aient émis `composited`, puis jusqu'à toute la carte.
  3. **Affichage :** images par seconde sur toute la carte dézoomée, avec 1 puis 50 calques.
  4. **Mémoire :** 10 calques pleins sur les 16 × 16 blocs, dont 3 avec des détails. Afficher `OS.get_static_memory_usage()` et `Performance.RENDER_VIDEO_MEM_USED`.

- [ ] **Étape 1 : écrire `--bench-layers` et le lancer.** Commande : `"$GODOT" --path . -- --bench-layers`. Noter les 4 lignes.
- [ ] **Étape 2 : comparer aux objectifs** des contraintes globales.
  - Si la peinture ou l'affichage ne tient pas l'objectif, corriger avant de continuer. Ces deux objectifs ne se négocient pas (ADR-0013).
  - Si la mise à jour de toute la carte dépasse 1 s, régler `RENDERS_PER_FRAME`, ou noter le dépassement si les blocs à l'écran restent sous 50 ms.
- [ ] **Étape 3 : mémoire.** Si la RAM dépasse 2 Go :
  - garder compressés (PNG) les blocs de calques autres que le calque actif ;
  - `LayerData.get_chunk` décompresse à la demande, et la compression a lieu quand le calque cesse d'être actif ;
  - ajouter le test `test_bloc_compresse_restitue_a_lidentique` dans `test_layer_data.gd`, RED puis GREEN.

  Si la mémoire vidéo dépasse 1,5 Go, libérer les `Texture2DArray` des blocs hors écran, et les reconstruire à la demande au prochain `request`.

  Si les objectifs sont tenus sans ces mesures, noter dans l'ADR qu'elles n'ont pas été nécessaires.
- [ ] **Étape 4 : noter** les mesures (machine de l'auteur) dans l'ADR-0013, et passer son statut à `Accepté le (date)` si les objectifs sont tenus. Dans la feuille de route, le palier 1b passe à « **En vérification** ».
- [ ] **Étape 5 : lancer `timeout 170 ./run_tests.sh`.** Attendu : `0 échoués`.
- [ ] **Étape 6 : commit** `perf: mesures des calques et vérification (ADR-0013)`.
- [ ] **Étape 7 : liste de vérification pour l'auteur** (à lui remettre, pas à cocher par l'agent) :
  1. Nouveau monde avec le modèle Exemple : 3 calques, et la carte d'exemple est visible.
  2. Nouveau monde avec le modèle Vierge : aucun calque, et le premier trait crée « Calque 1 ».
  3. Peindre de l'herbe avec des fleurs et des cailloux cochés, en répartition Naturelle puis Uniforme.
  4. Gommer seulement les fleurs : le sol et les autres détails restent.
  5. Un calque au-dessus d'un autre : gommer fait réapparaître exactement le calque du dessous.
  6. Cacher, verrouiller (le pinceau est refusé, avec un message), opacité, renommer, glisser-déposer, dossier replié ou caché ou verrouillé.
  7. Fusionner vers le bas : l'apparence ne change pas.
  8. Supprimer un calque, puis annuler.
  9. Générer un bloc sur un calque : la bande s'estompe vers la transparence, et ce qu'il y a dessous apparaît.
  10. Sauvegarder, recharger : tout est identique. Ouvrir un monde du palier 1 : un calque « Terrain », sans changement visible.
  11. Fluidité avec beaucoup de calques, et zoom de très loin à très près (les détails s'effacent de loin).
