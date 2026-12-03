# Palier 0 — Socle technique : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** un projet Godot où l'on crée un monde (nom + graine), on se déplace et on zoome dessus, on débloque des blocs, on annule et rétablit, on sauvegarde et on recharge à l'identique.

**Architecture :** deux couches.
- **Couche de données `src/core/`** : des objets `RefCounted`, sans aucun nœud. On y trouve les types de sol, les blocs, le monde, les commandes annulables, la sauvegarde et la session d'édition. Tout est testé en headless.
- **Couche d'affichage `src/view/`** : des nœuds qui lisent la couche de données et l'appellent par son API publique, sans logique métier ([ADR-0002](../adr/2026-12-03-0002-separation-donnees-affichage.md)).

Les tests passent par un lanceur maison exécuté en headless.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/world/README.md](../specs/world/README.md), sections palier 0 : « Monde et blocs », « Caméra », « Créer, sauvegarder, charger » ;
- [docs/specs/vision/README.md](../specs/vision/README.md) ;
- ADR [0001](../adr/2026-12-03-0001-godot-gdscript.md) à [0008](../adr/2026-12-03-0008-generation-par-bloc.md).

## Périmètre de ce palier

- **Génération :** un monde neuf et chaque bloc débloqué reçoivent un **terrain vierge** (herbe). L'option « terrain généré » (spec, « Au déblocage ») arrive au **palier 1**, avec la génération. Le choix au déblocage n'est donc pas proposé dans ce palier, et la graine est seulement saisie et sauvegardée.
- **Rendu du sol :** il est volontairement plat. On mélange les couleurs de base de la palette selon les poids, sans texture ni bord irrégulier. Le rendu peint arrive au palier 1.
- **Hors palier :** l'eau, les courbes et le décor. La sauvegarde n'écrit donc ni `water.png`, ni courbes, ni décor.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement ([ADR-0001](../adr/2026-12-03-0001-godot-gdscript.md)).
- Pas une ligne de logique métier dans `src/view/` : toute modification passe par l'API de `src/core/` ([ADR-0002](../adr/2026-12-03-0002-separation-donnees-affichage.md)).
- Bloc de `1024` × `1024` unités, `256` × `256` texels (1 texel = `4` unités), monde de `16` × `16` blocs au plus, `4` × `4` blocs débloqués au centre au départ, palette de `8` types de sol au plus par bloc, stockée dans 2 images RGBA ([ADR-0003](../adr/2026-12-03-0003-carte-libre-par-blocs.md)).
- Sauvegarde : un dossier par monde, avec `world.json` (incluant `format_version`) et `chunks/<x>_<y>_ground0.png` / `_ground1.png` en PNG sans perte ([ADR-0004](../adr/2026-12-03-0004-format-de-sauvegarde-lisible.md)).
- Les types de sol sont décrits dans un fichier de données JSON ; les identifiants restent stables ([ADR-0005](../adr/2026-12-03-0005-contenu-defini-par-donnees.md)).
- Moteur de rendu **Compatibility** ; 60 images/s en 1080p avec les 16 × 16 blocs ([ADR-0006](../adr/2026-12-03-0006-rendu-et-performance.md)).
- Annulation par commandes, au moins `50` étapes ([ADR-0007](../adr/2026-12-03-0007-historique-annulation-par-commandes.md)).
- Un bloc verrouillé n'a **aucune donnée** et s'affiche comme un fond neutre grisâtre ; débloquer est une commande annulable ([ADR-0008](../adr/2026-12-03-0008-generation-par-bloc.md)).
- Tous les textes affichés au joueur sont en **français**.

**Commandes** (bash, depuis la racine du dépôt) :

```bash
GODOT="/c/Users/frlud/Documents/Création de jeux/Godot 4.7.2/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --headless --path . --import                  # (ré)import + cache des class_name, après tout ajout de script
"$GODOT" --headless --path . -s res://tests/run_tests.gd   # tous les tests
"$GODOT" --path .                                      # lancer le jeu
```

## Points de vigilance

1. **Une graine plus grande que 2^53**, par exemple `9007199254740993`. Elle doit survivre à l'aller-retour de sauvegarde, alors que le JSON de Godot lit les nombres en flottants. On la stocke donc en **chaîne** (test : tâche 5).
2. **Un nom de monde contenant des caractères interdits** dans un nom de dossier (`Mon monde: été/2026`), ou un nom déjà pris. La sauvegarde doit réussir dans un dossier assaini et unique, tout en gardant le nom affiché d'origine (tests : tâches 5 et 6).
3. **Une sauvegarde corrompue, incomplète ou d'une version future** : `world.json` illisible, PNG manquant ou de mauvaise taille, `format_version` supérieur. Le chargement échoue avec un message clair, sans planter, et **le monde en cours reste ouvert** (tests : tâches 5 et 6).
4. **Un identifiant de type de sol inconnu** dans une sauvegarde (définitions modifiées ou supprimées). Le monde se charge avec un avertissement, s'affiche avec une couleur de repli, et **l'identifiant est conservé** à la sauvegarde suivante (test : tâche 5).
5. **Des modifications non sauvegardées** au moment de faire « Nouveau » ou « Charger ». La session sait qu'elle est « modifiée », et l'interface demande confirmation (tests : tâche 6 ; vérification manuelle : tâche 9).

Autre cas couvert : sauvegarder, annuler un déblocage, puis sauvegarder à nouveau. Le bloc doit être verrouillé au rechargement, et ses anciens PNG supprimés (test : tâche 5).

---

## Structure des fichiers

```
project.godot                       # config, rendu Compatibility, scène principale
data/ground_types.json              # définitions des types de sol (ADR-0005)
src/core/ground_type_def.gd         # GroundTypeDef — un type de sol
src/core/ground_type_registry.gd    # GroundTypeRegistry — chargement + validation des définitions
src/core/chunk_data.gd              # ChunkData — un bloc débloqué (palette + 2 images de poids)
src/core/world_data.gd              # WorldData — le monde, ses blocs, ses constantes
src/core/commands/edit_command.gd   # EditCommand — commande annulable (base)
src/core/commands/command_history.gd# CommandHistory — pile annuler/rétablir
src/core/commands/unlock_chunk_command.gd # UnlockChunkCommand
src/core/world_load_result.gd       # WorldLoadResult — résultat de chargement
src/core/world_serializer.gd        # WorldSerializer — sauvegarde/chargement (ADR-0004)
src/core/world_session.gd           # WorldSession — monde courant + historique + état « modifié »
src/view/camera_math.gd             # CameraMath — calculs purs de zoom/bornage (testés)
src/view/camera_controller.gd       # CameraController (Camera2D)
src/view/shaders/ground_flat.gdshader
src/view/chunk_view.gd              # ChunkView (Sprite2D) — affiche un bloc
src/view/world_view.gd              # WorldView (Node2D) — fond verrouillé + blocs
src/view/ui/editor_theme.gd         # EditorTheme — thème sombre
src/view/ui/editor_ui.gd            # EditorUI (Control) — menu, outils, barre d'état, dialogues
src/main.gd + scenes/main.tscn      # assemblage
tests/test_case.gd                  # TestCase — assertions
tests/run_tests.gd                  # lanceur headless
tests/core/test_*.gd, tests/view/test_*.gd
docs/adr/2026-12-03-0009-lanceur-de-tests-maison.md
```

---

### Task 1: Projet Godot et lanceur de tests

**Fichiers :**
- Créer : `project.godot`, `scenes/main.tscn`, `src/main.gd`, `tests/test_case.gd`, `tests/run_tests.gd`, `tests/core/test_smoke.gd`, `docs/adr/2026-12-03-0009-lanceur-de-tests-maison.md`
- Modifier : `docs/adr/README.md` (ajouter la ligne de l'ADR 0009)

**Interfaces :**
- Produit : `class_name TestCase extends RefCounted`, avec :
  - `assert_eq(actual, expected, msg := "")`, `assert_true(cond: bool, msg := "")`, `assert_false(cond: bool, msg := "")`, `assert_null(v, msg := "")`, `assert_not_null(v, msg := "")`, `fail(msg: String)` ;
  - le crochet optionnel `before_each()` / `after_each()` ;
  - `tmp_dir() -> String`, qui renvoie un dossier `user://test_tmp/<unique>` créé à la demande et supprimé dans `after_each`.
- Produit : `tests/run_tests.gd extends SceneTree`. Il découvre récursivement les `res://tests/**/test_*.gd`, exécute chaque méthode `test_*`, affiche `PASS fichier::méthode` ou `FAIL fichier::méthode — message`, puis `N réussis, M échoués`, et se termine avec `quit(1)` si au moins un test échoue, `quit(0)` sinon.

- [ ] **Étape 1 : créer `project.godot`.**
  - Nom `Projet Sandbox`, scène principale `res://scenes/main.tscn`.
  - `rendering/renderer/rendering_method="gl_compatibility"` et `rendering/renderer/rendering_method.mobile="gl_compatibility"`.
  - Couleur de fond par défaut `Color("#1c1b1a")` (`rendering/environment/defaults/default_clear_color`).
  - Fenêtre 1920 × 1080, redimensionnable.
- [ ] **Étape 2 : créer `scenes/main.tscn`**, avec un nœud racine `Node` nommé `Main` portant le script `src/main.gd`. Le script reste vide pour l'instant (`extends Node`).
- [ ] **Étape 3 : écrire `tests/test_case.gd` et `tests/run_tests.gd`** selon les interfaces ci-dessus. Une assertion qui échoue enregistre le message et l'échec ; le test continue jusqu'à la fin de la méthode.
- [ ] **Étape 4 : écrire le test de fumée `tests/core/test_smoke.gd`.**

```gdscript
extends TestCase

func test_le_lanceur_execute_les_tests():
	assert_eq(1 + 1, 2)
	assert_true(true)
```

- [ ] **Étape 5 : lancer l'import puis les tests.**
  - Commandes : `"$GODOT" --headless --path . --import`, puis `"$GODOT" --headless --path . -s res://tests/run_tests.gd`.
  - Attendu : `PASS test_smoke.gd::test_le_lanceur_execute_les_tests`, `1 réussis, 0 échoués`, code de sortie 0.
- [ ] **Étape 6 : vérifier qu'un échec est bien détecté.** Ajouter temporairement `assert_eq(1, 2)` au test, relancer : on attend `FAIL …` et un code de sortie 1. Retirer ensuite la ligne.
- [ ] **Étape 7 : écrire l'ADR-0009 « Lanceur de tests maison, en headless »**, daté du 2026-12-03, avec le statut « Accepté le 2026-12-03 », selon `docs/adr/0000-modele.md`.
  - **Contexte :** il faut tester la couche de données sans lancer le jeu.
  - **Décision :** un lanceur maison d'une centaine de lignes.
  - **Option écartée :** GUT, un add-on tiers à télécharger et à suivre au fil des versions de Godot, plus que ce dont on a besoin.
  - **Conséquence :** si les besoins grandissent (mocks, tests paramétrés), on réévaluera GUT dans un nouvel ADR.
  - Ajouter sa ligne dans `docs/adr/README.md`.
- [ ] **Étape 8 : commit.**

```bash
git add project.godot scenes src tests docs/adr
git commit -m "chore: projet Godot 4.7 (Compatibility) et lanceur de tests headless"
```

---

### Task 2: Définitions des types de sol

**Fichiers :**
- Créer : `data/ground_types.json`, `src/core/ground_type_def.gd`, `src/core/ground_type_registry.gd`, `tests/core/test_ground_type_registry.gd`

**Interfaces :**
- Produit : `class_name GroundTypeDef extends RefCounted`, avec `id: String`, `display_name: String`, `base_color: Color` et `priority: int`.
- Produit : `class_name GroundTypeRegistry extends RefCounted`, avec :
  - `const DEFAULT_PATH := "res://data/ground_types.json"` ;
  - `const DEFAULT_GROUND_ID := "herbe"` ;
  - `const FALLBACK_COLOR := Color("#c040c0")` ;
  - `func load_from_file(path: String) -> PackedStringArray` : renvoie les erreurs, vide si tout va bien. Un fichier en erreur n'enregistre **aucun** type ;
  - `func load_from_string(json_text: String) -> PackedStringArray` ;
  - `func has(id: String) -> bool` ;
  - `func get_def(id: String) -> GroundTypeDef` : `null` si l'identifiant est inconnu ;
  - `func color_of(id: String) -> Color` : `FALLBACK_COLOR` si l'identifiant est inconnu ;
  - `func ids() -> PackedStringArray` : triés par `priority`.

Format de `data/ground_types.json`, avec les valeurs exactes des 6 types de la spec et les couleurs tirées de la palette de la vision :

```json
{
  "ground_types": [
    { "id": "herbe", "name": "Herbe", "base_color": "#5f7040", "priority": 0 },
    { "id": "terre", "name": "Terre", "base_color": "#746248", "priority": 1 },
    { "id": "roche", "name": "Roche", "base_color": "#7d7a72", "priority": 2 },
    { "id": "sable", "name": "Sable", "base_color": "#b8a67e", "priority": 3 },
    { "id": "boue",  "name": "Boue",  "base_color": "#5a4a36", "priority": 4 },
    { "id": "neige", "name": "Neige", "base_color": "#d8dcd8", "priority": 5 }
  ]
}
```

- [ ] **Étape 1 : écrire les tests qui échouent.**

```gdscript
extends TestCase

func test_charge_les_six_types_par_defaut():
	var reg := GroundTypeRegistry.new()
	assert_eq(reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH).size(), 0)
	assert_eq(reg.ids(), PackedStringArray(["herbe", "terre", "roche", "sable", "boue", "neige"]))
	assert_eq(reg.get_def("terre").display_name, "Terre")
	assert_eq(reg.color_of("herbe"), Color("#5f7040"))

func test_identifiant_inconnu_donne_null_et_couleur_de_repli():
	var reg := GroundTypeRegistry.new()
	reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH)
	assert_null(reg.get_def("lave"))
	assert_false(reg.has("lave"))
	assert_eq(reg.color_of("lave"), GroundTypeRegistry.FALLBACK_COLOR)

func test_identifiant_en_double_est_une_erreur():
	var reg := GroundTypeRegistry.new()
	var errs := reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"#000000","priority":0},{"id":"a","name":"B","base_color":"#ffffff","priority":1}]}')
	assert_eq(errs.size(), 1)
	assert_true(errs[0].contains("a"))
	assert_eq(reg.ids().size(), 0)

func test_champ_manquant_ou_couleur_invalide_est_une_erreur():
	var reg := GroundTypeRegistry.new()
	assert_eq(reg.load_from_string('{"ground_types":[{"id":"a","base_color":"#000000","priority":0}]}').size(), 1)
	assert_eq(reg.load_from_string('{"ground_types":[{"id":"a","name":"A","base_color":"pas une couleur","priority":0}]}').size(), 1)

func test_json_illisible_est_une_erreur():
	assert_eq(GroundTypeRegistry.new().load_from_string("{ pas du json").size(), 1)
```

- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL, car `GroundTypeRegistry` n'existe pas. Lancer d'abord `--import` après la création des fichiers.
- [ ] **Étape 3 : créer le fichier JSON et implémenter les deux classes.**
  - Les messages d'erreur sont en français et nomment l'identifiant ou le champ fautif.
  - Pour valider une couleur : `Color.html_is_valid()`.
- [ ] **Étape 4 : lancer les tests.** Attendu : tout passe.
- [ ] **Étape 5 : commit.** `git add data src/core tests/core && git commit -m "feat: définitions des types de sol pilotées par données"`

---

### Task 3: Blocs et monde

**Fichiers :**
- Créer : `src/core/chunk_data.gd`, `src/core/world_data.gd`, `tests/core/test_chunk_data.gd`, `tests/core/test_world_data.gd`

**Interfaces :**
- Produit : `class_name ChunkData extends RefCounted`.
  - Constante : `const MAX_PALETTE := 8`.
  - Champs : `coord: Vector2i`, `palette: PackedStringArray`, `ground: Array[Image]` (2 images `FORMAT_RGBA8` de 256 × 256 ; le canal `i % 4` de l'image `i / 4` contient le poids du type `palette[i]`).
  - `static func create_blank(c: Vector2i, ground_id: String) -> ChunkData` : `palette = [ground_id]`, `ground[0]` rempli de `Color(1, 0, 0, 0)`, `ground[1]` rempli de `Color(0, 0, 0, 0)`.
  - `func weights_at(tx: int, ty: int) -> PackedFloat32Array` : 8 valeurs.
  - `func is_equal(other: ChunkData) -> bool` : coordonnées, palette et octets des deux images identiques.
- Produit : `class_name WorldData extends RefCounted`.
  - Constantes : `CHUNK_SIZE := 1024`, `TEXELS_PER_CHUNK := 256`, `TEXEL_SIZE := 4`, `MAX_CHUNKS := 16`, `START_UNLOCKED := 4`.
  - Champs : `world_name: String`, `world_seed: int`.
  - Signaux : `chunk_unlocked(coord: Vector2i)`, `chunk_locked(coord: Vector2i)`.
  - `static func create_new(world_name: String, world_seed: int, ground_id: String) -> WorldData` : débloque les blocs `(6..9, 6..9)` **sans** émettre de signaux.
  - `static func parse_seed(text: String) -> int` : un entier valide est gardé tel quel (`text.strip_edges()`) ; un texte vide donne une graine aléatoire (`randi()`) ; tout autre texte donne `text.hash()`.
  - `static func chunk_coord_at(world_pos: Vector2) -> Vector2i` : division entière arrondie vers le bas par 1024, y compris pour les positions négatives.
  - `func in_bounds(c: Vector2i) -> bool`, `func is_unlocked(c: Vector2i) -> bool`, `func can_unlock(c: Vector2i) -> bool` (dans les limites et verrouillé).
  - `func unlock_chunk(c: Vector2i, ground_id: String) -> ChunkData` : renvoie `null` et ne fait rien si `!can_unlock(c)`. Sinon, il crée un bloc vierge et émet `chunk_unlocked`.
  - `func lock_chunk(c: Vector2i) -> void` : retire le bloc et émet `chunk_locked` ; ne fait rien s'il est déjà verrouillé.
  - `func add_chunk(chunk: ChunkData) -> void` : pour le chargement, sans signal.
  - `func get_chunk(c: Vector2i) -> ChunkData`.
  - `func unlocked_coords() -> Array[Vector2i]` : triées par y, puis par x.
  - `func world_rect() -> Rect2` : `Rect2(0, 0, 16384, 16384)`.

- [ ] **Étape 1 : écrire les tests qui échouent.**

```gdscript
# tests/core/test_chunk_data.gd
extends TestCase

func test_bloc_vierge_est_entierement_du_type_donne():
	var c := ChunkData.create_blank(Vector2i(3, 4), "herbe")
	assert_eq(c.palette, PackedStringArray(["herbe"]))
	assert_eq(c.ground.size(), 2)
	assert_eq(c.ground[0].get_size(), Vector2i(256, 256))
	var w := c.weights_at(0, 0)
	assert_eq(w[0], 1.0)
	for i in range(1, 8): assert_eq(w[i], 0.0)
	assert_eq(c.weights_at(255, 255)[0], 1.0)

func test_egalite_detecte_une_difference_de_pixel():
	var a := ChunkData.create_blank(Vector2i(0, 0), "herbe")
	var b := ChunkData.create_blank(Vector2i(0, 0), "herbe")
	assert_true(a.is_equal(b))
	b.ground[1].set_pixel(10, 10, Color(0, 0, 0, 1))
	assert_false(a.is_equal(b))
```

```gdscript
# tests/core/test_world_data.gd
extends TestCase

func test_nouveau_monde_debloque_4x4_au_centre():
	var w := WorldData.create_new("Brumeval", 42, "herbe")
	assert_eq(w.unlocked_coords().size(), 16)
	assert_true(w.is_unlocked(Vector2i(6, 6)))
	assert_true(w.is_unlocked(Vector2i(9, 9)))
	assert_false(w.is_unlocked(Vector2i(5, 6)))
	assert_false(w.is_unlocked(Vector2i(10, 9)))
	assert_eq(w.world_rect(), Rect2(0, 0, 16384, 16384))

func test_debloquer_hors_limites_ou_deja_debloque_ne_fait_rien():
	var w := WorldData.create_new("m", 1, "herbe")
	assert_null(w.unlock_chunk(Vector2i(16, 0), "herbe"))
	assert_null(w.unlock_chunk(Vector2i(-1, 3), "herbe"))
	assert_null(w.unlock_chunk(Vector2i(6, 6), "herbe"))
	assert_eq(w.unlocked_coords().size(), 16)

func test_debloquer_puis_verrouiller_emet_les_signaux():
	var w := WorldData.create_new("m", 1, "herbe")
	var events := []
	w.chunk_unlocked.connect(func(c): events.append(["u", c]))
	w.chunk_locked.connect(func(c): events.append(["l", c]))
	assert_not_null(w.unlock_chunk(Vector2i(0, 0), "terre"))
	assert_eq(w.get_chunk(Vector2i(0, 0)).palette, PackedStringArray(["terre"]))
	w.lock_chunk(Vector2i(0, 0))
	assert_false(w.is_unlocked(Vector2i(0, 0)))
	assert_eq(events, [["u", Vector2i(0, 0)], ["l", Vector2i(0, 0)]])

func test_coordonnees_de_bloc_depuis_une_position():
	assert_eq(WorldData.chunk_coord_at(Vector2(0, 0)), Vector2i(0, 0))
	assert_eq(WorldData.chunk_coord_at(Vector2(1023.9, 1024)), Vector2i(0, 1))
	assert_eq(WorldData.chunk_coord_at(Vector2(-1, -1)), Vector2i(-1, -1))

func test_analyse_de_la_graine():
	assert_eq(WorldData.parse_seed(" 12345 "), 12345)
	assert_eq(WorldData.parse_seed("9007199254740993"), 9007199254740993)
	assert_eq(WorldData.parse_seed("Brumeval"), "Brumeval".hash())
	var a := WorldData.parse_seed("")
	assert_true(a is int)
```

- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL, car les classes n'existent pas.
- [ ] **Étape 3 : implémenter `ChunkData` et `WorldData`** selon les interfaces. Les blocs sont stockés dans un `Dictionary` dont les clés sont des `Vector2i`.
- [ ] **Étape 4 : lancer les tests.** Attendu : tout passe.
- [ ] **Étape 5 : commit.** `git commit -m "feat: modèle de données du monde et des blocs"`

---

### Task 4: Commandes annulables et déblocage

**Fichiers :**
- Créer : `src/core/commands/edit_command.gd`, `src/core/commands/command_history.gd`, `src/core/commands/unlock_chunk_command.gd`, `tests/core/test_command_history.gd`

**Interfaces :**
- Consomme : `WorldData.can_unlock`, `unlock_chunk` et `lock_chunk` (tâche 3).
- Produit : `class_name EditCommand extends RefCounted`, avec `func apply() -> void`, `func revert() -> void` et `func label() -> String`. Ces méthodes sont virtuelles : celles de la base appellent `push_error`.
- Produit : `class_name CommandHistory extends RefCounted`, avec :
  - `const MAX_STEPS := 100` ;
  - le signal `changed` ;
  - `func execute(cmd: EditCommand) -> void` : appelle `apply`, empile la commande, vide la pile « rétablir », retire les plus anciennes au-delà de `MAX_STEPS`, puis émet `changed` ;
  - `func undo() -> bool` et `func redo() -> bool` : renvoient `false` et n'émettent rien si la pile est vide ;
  - `func can_undo() -> bool`, `func can_redo() -> bool` ;
  - `func clear() -> void`.
- Produit : `class_name UnlockChunkCommand extends EditCommand`, avec `func _init(world: WorldData, coord: Vector2i, ground_id: String)`, et `label()` qui renvoie `"Débloquer le bloc (x, y)"`.

- [ ] **Étape 1 : écrire les tests qui échouent.**

```gdscript
extends TestCase

func test_annuler_et_retablir_un_deblocage():
	var w := WorldData.create_new("m", 1, "herbe")
	var h := CommandHistory.new()
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0), "herbe"))
	assert_true(w.is_unlocked(Vector2i(0, 0)))
	assert_true(h.undo())
	assert_false(w.is_unlocked(Vector2i(0, 0)))
	assert_true(h.redo())
	assert_true(w.is_unlocked(Vector2i(0, 0)))
	assert_true(w.get_chunk(Vector2i(0, 0)).is_equal(ChunkData.create_blank(Vector2i(0, 0), "herbe")))

func test_piles_vides():
	var h := CommandHistory.new()
	assert_false(h.undo())
	assert_false(h.redo())

func test_nouvelle_commande_vide_retablir():
	var w := WorldData.create_new("m", 1, "herbe")
	var h := CommandHistory.new()
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0), "herbe"))
	h.undo()
	h.execute(UnlockChunkCommand.new(w, Vector2i(1, 0), "herbe"))
	assert_false(h.can_redo())

func test_au_moins_50_etapes_et_limite_a_100():
	var w := WorldData.create_new("m", 1, "herbe")
	var h := CommandHistory.new()
	var n := 0
	for y in 16:
		for x in 16:
			if w.can_unlock(Vector2i(x, y)) and n < 120:
				h.execute(UnlockChunkCommand.new(w, Vector2i(x, y), "herbe"))
				n += 1
	var undone := 0
	while h.undo(): undone += 1
	assert_eq(undone, CommandHistory.MAX_STEPS)
	assert_true(CommandHistory.MAX_STEPS >= 50)

func test_changed_est_emis():
	var w := WorldData.create_new("m", 1, "herbe")
	var h := CommandHistory.new()
	var count := [0]
	h.changed.connect(func(): count[0] += 1)
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0), "herbe"))
	h.undo(); h.redo()
	assert_eq(count[0], 3)
```

- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter les trois classes.** `UnlockChunkCommand.apply()` appelle `world.unlock_chunk(coord, ground_id)` et `revert()` appelle `world.lock_chunk(coord)`.
- [ ] **Étape 4 : lancer les tests.** Attendu : tout passe.
- [ ] **Étape 5 : commit.** `git commit -m "feat: historique de commandes et déblocage annulable"`

---

### Task 5: Sauvegarde et chargement

**Fichiers :**
- Créer : `src/core/world_load_result.gd`, `src/core/world_serializer.gd`, `tests/core/test_world_serializer.gd`

**Interfaces :**
- Consomme : `WorldData`, `ChunkData` (tâche 3) et `GroundTypeRegistry.has` (tâche 2).
- Produit : `class_name WorldLoadResult extends RefCounted`, avec `world: WorldData` (`null` en cas d'erreur), `error: String` (vide si tout va bien) et `warnings: PackedStringArray`.
- Produit : `class_name WorldSerializer extends RefCounted`, avec :
  - `const FORMAT_VERSION := 1` ;
  - `const WORLDS_ROOT := "user://worlds"` ;
  - `static func save_world(world: WorldData, dir_path: String) -> Error` : crée les dossiers, écrit `world.json` (indenté avec des tabulations) et les PNG, puis **supprime** les PNG de `chunks/` qui ne correspondent à aucun bloc débloqué ;
  - `static func load_world(dir_path: String, registry: GroundTypeRegistry) -> WorldLoadResult` ;
  - `static func list_worlds(root: String) -> PackedStringArray` : les sous-dossiers contenant un `world.json`, triés ;
  - `static func sanitize_dir_name(world_name: String) -> String` : remplace `\ / : * ? " < > |` et les caractères de contrôle par `_`, retire les espaces et les points aux extrémités, et renvoie `"monde"` si le résultat est vide ;
  - `static func unique_dir_name(base: String, existing: PackedStringArray) -> String` : renvoie `base`, ou `base + " 2"`, `" 3"`… selon le premier nom libre.

Format de `world.json`. La graine est une **chaîne**, pour ne pas perdre de précision :

```json
{
	"format_version": 1,
	"name": "Brumeval",
	"seed": "12345",
	"size_in_chunks": 16,
	"chunks": [ { "x": 6, "y": 6, "palette": ["herbe"] } ]
}
```

Messages d'erreur exacts, dans `WorldLoadResult.error` :
- `"Fichier world.json introuvable ou illisible."`
- `"Ce monde vient d'une version plus récente du jeu (format %d)."`
- `"Données du bloc (%d, %d) manquantes ou invalides."` : PNG absent ou de taille différente de 256 × 256.

Avertissement, dans `warnings`, une seule fois par identifiant : `"Type de sol inconnu : %s"`.

- [ ] **Étape 1 : écrire les tests qui échouent.**

```gdscript
extends TestCase

var reg: GroundTypeRegistry

func before_each():
	reg = GroundTypeRegistry.new()
	reg.load_from_file(GroundTypeRegistry.DEFAULT_PATH)

func test_aller_retour_identique():
	var w := WorldData.create_new("Brumeval", 9007199254740993, "herbe")
	w.unlock_chunk(Vector2i(0, 0), "terre")
	w.get_chunk(Vector2i(6, 6)).ground[0].set_pixel(17, 33, Color(0.25, 0.75, 0, 0))
	var dir := tmp_dir().path_join("brumeval")
	assert_eq(WorldSerializer.save_world(w, dir), OK)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.world.world_name, "Brumeval")
	assert_eq(r.world.world_seed, 9007199254740993)
	assert_eq(r.world.unlocked_coords(), w.unlocked_coords())
	for c in w.unlocked_coords():
		assert_true(r.world.get_chunk(c).is_equal(w.get_chunk(c)), "bloc %s" % c)

func test_resauvegarde_apres_verrouillage_supprime_le_bloc():
	var w := WorldData.create_new("m", 1, "herbe")
	w.unlock_chunk(Vector2i(0, 0), "herbe")
	var dir := tmp_dir().path_join("m")
	WorldSerializer.save_world(w, dir)
	w.lock_chunk(Vector2i(0, 0))
	WorldSerializer.save_world(w, dir)
	assert_false(FileAccess.file_exists(dir.path_join("chunks/0_0_ground0.png")))
	assert_false(WorldSerializer.load_world(dir, reg).world.is_unlocked(Vector2i(0, 0)))

func test_json_illisible():
	var dir := tmp_dir().path_join("casse")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("world.json"), FileAccess.WRITE)
	f.store_string("{ pas du json"); f.close()
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Fichier world.json introuvable ou illisible.")

func test_version_future_refusee():
	var w := WorldData.create_new("m", 1, "herbe")
	var dir := tmp_dir().path_join("futur")
	WorldSerializer.save_world(w, dir)
	var txt := FileAccess.get_file_as_string(dir.path_join("world.json")).replace('"format_version": 1', '"format_version": 99')
	var f := FileAccess.open(dir.path_join("world.json"), FileAccess.WRITE); f.store_string(txt); f.close()
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Ce monde vient d'une version plus récente du jeu (format 99).")

func test_png_manquant():
	var w := WorldData.create_new("m", 1, "herbe")
	var dir := tmp_dir().path_join("trou")
	WorldSerializer.save_world(w, dir)
	DirAccess.remove_absolute(dir.path_join("chunks/6_6_ground1.png"))
	var r := WorldSerializer.load_world(dir, reg)
	assert_null(r.world)
	assert_eq(r.error, "Données du bloc (6, 6) manquantes ou invalides.")

func test_type_de_sol_inconnu_conserve_avec_avertissement():
	var w := WorldData.create_new("m", 1, "lave")
	var dir := tmp_dir().path_join("lave")
	WorldSerializer.save_world(w, dir)
	var r := WorldSerializer.load_world(dir, reg)
	assert_eq(r.error, "")
	assert_eq(r.warnings, PackedStringArray(["Type de sol inconnu : lave"]))
	assert_eq(r.world.get_chunk(Vector2i(6, 6)).palette, PackedStringArray(["lave"]))

func test_noms_de_dossier():
	assert_eq(WorldSerializer.sanitize_dir_name("Mon monde: été/2026"), "Mon monde_ été_2026")
	assert_eq(WorldSerializer.sanitize_dir_name("  ..  "), "monde")
	assert_eq(WorldSerializer.unique_dir_name("Brumeval", PackedStringArray(["Brumeval", "Brumeval 2"])), "Brumeval 3")
	assert_eq(WorldSerializer.unique_dir_name("Neuf", PackedStringArray(["Brumeval"])), "Neuf")

func test_liste_des_mondes():
	var root := tmp_dir()
	WorldSerializer.save_world(WorldData.create_new("b", 1, "herbe"), root.path_join("b"))
	WorldSerializer.save_world(WorldData.create_new("a", 1, "herbe"), root.path_join("a"))
	DirAccess.make_dir_recursive_absolute(root.path_join("vide"))
	assert_eq(WorldSerializer.list_worlds(root), PackedStringArray(["a", "b"]))
```

- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter `WorldLoadResult` et `WorldSerializer`.**
  - PNG : `Image.save_png()` pour écrire, `Image.load_from_file()` pour lire, puis conversion en `FORMAT_RGBA8`.
  - JSON : `JSON.stringify(data, "\t")` pour écrire, `JSON.parse_string()` pour lire.
  - La graine se relit avec `String.to_int()`.
- [ ] **Étape 4 : lancer les tests.** Attendu : tout passe.
- [ ] **Étape 5 : commit.** `git commit -m "feat: sauvegarde lisible JSON + PNG avec gestion des erreurs"`

---

### Task 6: Session d'édition

**Fichiers :**
- Créer : `src/core/world_session.gd`, `tests/core/test_world_session.gd`

**Interfaces :**
- Consomme : les tâches 2 à 5.
- Produit : `class_name WorldSession extends RefCounted`.
  - Champs :
    - `registry: GroundTypeRegistry`, chargé depuis `DEFAULT_PATH` dans `_init(worlds_root := WorldSerializer.WORLDS_ROOT)` ;
    - `world: WorldData` ;
    - `history: CommandHistory` ;
    - `dir_name: String` : le dossier de sauvegarde, sous `worlds_root` ;
    - `is_dirty: bool`.
  - Signaux :
    - `world_replaced(world: WorldData)` : après un nouveau monde ou un chargement réussi ;
    - `dirty_changed(is_dirty: bool)`.
  - `func new_world(world_name: String, seed_text: String) -> void` :
    - `WorldData.create_new(world_name, WorldData.parse_seed(seed_text), GroundTypeRegistry.DEFAULT_GROUND_ID)` ;
    - `dir_name` = `unique_dir_name(sanitize_dir_name(world_name), list_worlds(worlds_root))` ;
    - vide l'historique ;
    - `is_dirty = true`, puisque le monde n'existe pas encore sur disque.
  - `func load_world_dir(dir: String) -> WorldLoadResult` : en cas d'échec, `world`, l'historique et `is_dirty` **ne changent pas**. En cas de succès, `dir_name = dir`, l'historique est vidé et `is_dirty = false`.
  - `func save() -> Error` : écrit dans `worlds_root/dir_name` ; si l'écriture réussit, `is_dirty = false`.
  - `func execute(cmd: EditCommand) -> void`, `func undo() -> bool`, `func redo() -> bool` : chacun passe `is_dirty = true` quand il change quelque chose.
  - `func unlock_at(world_pos: Vector2) -> bool` : `true` si un bloc a été débloqué (vierge, `DEFAULT_GROUND_ID`). Ne pousse aucune commande si `!world.can_unlock(...)`.

- [ ] **Étape 1 : écrire les tests qui échouent.**

```gdscript
extends TestCase

func test_nouveau_monde_est_modifie_et_a_un_dossier_unique():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("Mon monde: été", "42")
	assert_eq(s.dir_name, "Mon monde_ été")
	assert_true(s.is_dirty)
	assert_eq(s.save(), OK)
	assert_false(s.is_dirty)
	var s2 := WorldSession.new(root)
	s2.new_world("Mon monde: été", "")
	assert_eq(s2.dir_name, "Mon monde_ été 2")

func test_deblocage_rend_modifie_et_sannule():
	var s := WorldSession.new(tmp_dir())
	s.new_world("m", "1"); s.save()
	assert_true(s.unlock_at(Vector2(100, 100)))
	assert_true(s.is_dirty)
	assert_false(s.unlock_at(Vector2(100, 100)))
	assert_false(s.unlock_at(Vector2(-5, 100)))
	assert_true(s.undo())
	assert_false(s.world.is_unlocked(Vector2i(0, 0)))

func test_chargement_en_echec_garde_le_monde_courant():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("courant", "1")
	s.unlock_at(Vector2(100, 100))
	var before := s.world
	DirAccess.make_dir_recursive_absolute(root.path_join("casse"))
	var r := s.load_world_dir("casse")
	assert_false(r.error.is_empty())
	assert_true(s.world == before)
	assert_true(s.is_dirty)
	assert_true(s.history.can_undo())

func test_chargement_reussi_remplace_et_nest_pas_modifie():
	var root := tmp_dir()
	var s := WorldSession.new(root)
	s.new_world("a", "7"); s.save()
	var replaced := [0]
	s.world_replaced.connect(func(_w): replaced[0] += 1)
	s.new_world("b", "8")
	var r := s.load_world_dir("a")
	assert_eq(r.error, "")
	assert_eq(s.world.world_seed, 7)
	assert_false(s.is_dirty)
	assert_false(s.history.can_undo())
	assert_eq(replaced[0], 2)
```


- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter `WorldSession`.**
- [ ] **Étape 4 : lancer les tests.** Attendu : tout passe.
- [ ] **Étape 5 : commit.** `git commit -m "feat: session d'édition (monde courant, historique, état modifié)"`

---

### Task 7: Caméra

**Fichiers :**
- Créer : `src/view/camera_math.gd`, `src/view/camera_controller.gd`, `tests/view/test_camera_math.gd`

**Interfaces :**
- Produit : `class_name CameraMath extends RefCounted`.
  - Constantes : `ZOOM_MIN := 0.125`, `ZOOM_MAX := 4.0`, `ZOOM_STEP := 1.15`, `PAN_SPEED := 1200.0` (pixels écran par seconde), `EDGE_MARGIN := 12.0`.
  - `static func next_zoom(zoom: float, wheel_steps: int) -> float` : multiplie par `ZOOM_STEP^steps`, puis borne entre `ZOOM_MIN` et `ZOOM_MAX`.
  - `static func zoom_towards(cam_pos: Vector2, old_zoom: float, new_zoom: float, cursor_world: Vector2) -> Vector2` : renvoie la position de caméra qui garde `cursor_world` sous le curseur.
  - `static func clamp_center(pos: Vector2, world_rect: Rect2) -> Vector2` : le centre de la caméra reste dans le monde.
- Produit : `class_name CameraController extends Camera2D`.
  - `var edge_pan_enabled := false`.
  - `func frame_rect(r: Rect2) -> void` : centre la caméra sur `r` et choisit le plus grand zoom qui montre tout `r`, borné.
  - Le zoom de Godot (`zoom.x`, où > 1 rapproche) est le `zoom` de `CameraMath`.

- [ ] **Étape 1 : écrire les tests qui échouent.**

```gdscript
extends TestCase

func test_zoom_borne():
	assert_eq(CameraMath.next_zoom(1.0, 1), 1.15)
	assert_eq(CameraMath.next_zoom(4.0, 3), 4.0)
	assert_eq(CameraMath.next_zoom(0.13, -5), 0.125)

func test_le_point_sous_le_curseur_reste_fixe():
	var cam := Vector2(1000, 1000)
	var cursor := Vector2(1400, 800)
	var new_pos := CameraMath.zoom_towards(cam, 1.0, 2.0, cursor)
	assert_eq(new_pos, Vector2(1200, 900))
	# position écran du curseur conservée : (cursor - cam) * zoom
	assert_eq((cursor - new_pos) * 2.0, (cursor - cam) * 1.0)

func test_centre_borne_au_monde():
	var r := Rect2(0, 0, 16384, 16384)
	assert_eq(CameraMath.clamp_center(Vector2(-50, 20000), r), Vector2(0, 16384))
	assert_eq(CameraMath.clamp_center(Vector2(500, 500), r), Vector2(500, 500))
```

- [ ] **Étape 2 : lancer les tests.** Attendu : FAIL.
- [ ] **Étape 3 : implémenter `CameraMath`, puis `CameraController`.**
  - Le contrôleur gère `_unhandled_input` pour la molette (zoom au curseur) et le glissé au clic molette.
  - Il gère `_process` pour le déplacement :
    - WASD et les flèches. Créer les actions `pan_left`, `pan_right`, `pan_up`, `pan_down` dans `project.godot`, avec Q/Z en plus pour les claviers AZERTY ;
    - les bords d'écran si `edge_pan_enabled`.
  - La vitesse est `PAN_SPEED / zoom`, pour qu'elle reste constante à l'écran.
  - On applique `clamp_center` après chaque mouvement.
- [ ] **Étape 4 : lancer les tests.** Attendu : tout passe.
- [ ] **Étape 5 : commit.** `git commit -m "feat: caméra (déplacement, zoom au curseur, bornage)"`

---

### Task 8: Affichage du monde

**Fichiers :**
- Créer : `src/view/shaders/ground_flat.gdshader`, `src/view/chunk_view.gd`, `src/view/world_view.gd`

**Interfaces :**
- Consomme :
  - `WorldData` : signaux `chunk_unlocked` / `chunk_locked`, `get_chunk`, `unlocked_coords`, `world_rect` ;
  - `GroundTypeRegistry.color_of`.
- Produit : `class_name WorldView extends Node2D`.
  - `const LOCKED_COLOR := Color("#3a3936")` : le fond neutre grisâtre des blocs verrouillés.
  - `func bind_world(world: WorldData, registry: GroundTypeRegistry) -> void` : se déconnecte de l'ancien monde, reconstruit toutes les vues de blocs et se connecte aux signaux du nouveau.
  - `func set_hover_chunk(c: Vector2i, visible: bool) -> void` : pour l'outil de déblocage, un contour clair de 2 px sur le bloc **verrouillé** survolé.
- Produit : `class_name ChunkView extends Sprite2D`, avec `func setup(chunk: ChunkData, registry: GroundTypeRegistry) -> void`.

- [ ] **Étape 1 : écrire le shader `ground_flat.gdshader`** (`shader_type canvas_item`).
  - Uniformes : `sampler2D ground0 : filter_linear, repeat_disable` et `ground1` (idem), `vec4 palette_colors[8]`.
  - `COLOR.rgb` = la somme des poids × couleurs, avec les poids lus dans `ground0.rgba` puis `ground1.rgba` aux coordonnées `UV`.
- [ ] **Étape 2 : implémenter `ChunkView`.**
  - `centered = false`, `position = coord * 1024`, `scale = Vector2(4, 4)`.
  - `texture = ImageTexture.create_from_image(ground[0])`.
  - Un `ShaderMaterial` reçoit les deux textures et les 8 couleurs de palette ; les emplacements vides valent `Color.BLACK` et la couleur de repli vient de `color_of`.
- [ ] **Étape 3 : implémenter `WorldView`.**
  - `_draw()` dessine `world_rect()` en `LOCKED_COLOR`, sous les blocs (les `ChunkView` sont des enfants), puis le contour de survol.
  - Un dictionnaire `Vector2i -> ChunkView` sert à ajouter ou retirer les vues sur signal.
- [ ] **Étape 4 : vérification visuelle**, avec un `main.gd` temporaire qui crée une `WorldSession`, un `WorldView` et un `CameraController` cadré sur la zone débloquée.
  - Lancer `"$GODOT" --path .`.
  - Attendu : un carré vert-olive uni (`#5f7040`) de 4 × 4 blocs au centre, entouré d'un fond gris neutre, puis du fond sombre `#1c1b1a` hors du monde.
  - Aucune ligne ni couture entre les blocs verts.
  - La molette zoome vers le curseur, WASD déplace la vue.
- [ ] **Étape 5 : commit.** `git commit -m "feat: affichage du monde (fond verrouillé, blocs, shader de sol plat)"`

---

### Task 9: Interface d'édition et assemblage

**Fichiers :**
- Créer : `src/view/ui/editor_theme.gd`, `src/view/ui/editor_ui.gd`
- Modifier : `src/main.gd`, `project.godot` (actions clavier), `docs/specs/roadmap/README.md`, `docs/specs/README.md`

**Interfaces :**
- Consomme :
  - `WorldSession` (tâche 6) ;
  - `WorldView.bind_world` et `set_hover_chunk` (tâche 8) ;
  - `CameraController.frame_rect` et `edge_pan_enabled` (tâche 7).
- Produit : `class_name EditorTheme`, avec `static func build() -> Theme` et les couleurs de la maquette v2 :
  - fond `#1c1a17`, bordure `#3a352e` ;
  - texte `#d9d2c0`, titres `#f0e6cc` ;
  - accent `#c8a86a` ;
  - survol `#24211d`.
- Produit : `class_name EditorUI extends Control`, avec `func setup(session: WorldSession, world_view: WorldView, camera: CameraController) -> void`.

**Éléments de l'interface** (textes exacts) :
- **Barre du haut** :
  - les boutons `Nouveau`, `Charger`, `Sauvegarder`, `Annuler`, `Rétablir` ;
  - le nom du monde, suivi d'un ` •` quand `is_dirty`.
- **Panneau d'outils, à gauche** :
  - les outils `Navigation` (par défaut) et `Débloquer un bloc`, exclusifs ;
  - la case `Déplacement par les bords` (décochée), reliée à `edge_pan_enabled`.
- **Barre d'état, en bas** : `x : %d   y : %d · bloc (%d, %d) · zoom %d % · %d i/s`.
- **Dialogue « Nouveau monde »** :
  - les champs `Nom` (par défaut `Nouveau monde`) et `Graine` (indication : `vide = aléatoire`) ;
  - les boutons `Créer` / `Annuler`.
- **Dialogue « Charger un monde »** : la liste de `list_worlds`, avec les boutons `Charger` / `Annuler`. Un double-clic charge aussi.
  - En cas d'erreur, un dialogue affiche `r.error`, et le monde courant reste ouvert.
  - Les avertissements s'affichent dans un dialogue après un chargement réussi.
- **Confirmation avant Nouveau ou Charger** si `is_dirty` :
  - texte : `Des modifications ne sont pas sauvegardées. Continuer quand même ?` ;
  - boutons : `Continuer` / `Annuler`.
- **Après une sauvegarde réussie**, la barre d'état affiche `Monde sauvegardé` pendant 3 s.

**Raccourcis :**
- `Ctrl+N` : nouveau ;
- `Ctrl+O` : charger ;
- `Ctrl+S` : sauvegarder ;
- `Ctrl+Z` : annuler ;
- `Ctrl+Y` et `Ctrl+Maj+Z` : rétablir.

**Outil de déblocage :** un clic gauche sur un bloc verrouillé appelle `session.unlock_at(position monde)` ; le survol appelle `world_view.set_hover_chunk`.

**Debug :** `F9` débloque tous les blocs, uniquement si `OS.is_debug_build()`, pour mesurer la performance. Cela se fait en une seule commande composite, annulable d'un coup : une `UnlockAllCommand` locale à `src/core/commands/` qui regroupe des `UnlockChunkCommand`, avec un test dans `tests/core/test_command_history.gd`.

- [ ] **Étape 1 : écrire le test de `UnlockAllCommand`** : 256 blocs débloqués, puis un seul `undo()` revient à 16. Lancer les tests : FAIL.
- [ ] **Étape 2 : implémenter `UnlockAllCommand`.** Lancer les tests : tout passe.
- [ ] **Étape 3 : implémenter `EditorTheme`, `EditorUI` et `main.gd`.**
  - `main.gd` crée une `WorldSession`, appelle `new_world("Nouveau monde", "")` au lancement, puis instancie `WorldView`, `CameraController` et un `CanvasLayer` qui contient `EditorUI`.
  - Il relie `world_replaced` à `bind_world` et `frame_rect` (cadrage sur la zone débloquée).
- [ ] **Étape 4 : vérification manuelle** avec `"$GODOT" --path .`. Cocher chaque point :
  - [ ] Au lancement : 4 × 4 blocs verts au centre, fond gris autour, barre d'état à jour en bougeant la souris.
  - [ ] Molette : zoom vers le curseur, de 12 % à 400 %. WASD, ZQSD, flèches et glissé au clic molette déplacent la vue. La caméra ne sort pas du monde.
  - [ ] Outil « Débloquer » : le survol d'un bloc gris l'entoure, un clic le rend vert, `Ctrl+Z` le regrise, `Ctrl+Y` le rend vert.
  - [ ] `Ctrl+S`, puis fermer et relancer, puis `Charger` : le monde revient à l'identique (nom, blocs).
  - [ ] Nom `Mon monde: été/2026` : la sauvegarde réussit, et le monde est listé.
  - [ ] Avec des modifications non sauvegardées, `Nouveau` demande confirmation, et `Annuler` garde le monde.
  - [ ] Charger un dossier corrompu (vider à la main un `world.json` dans `%APPDATA%/Godot/app_userdata/Projet Sandbox/worlds/`) : message d'erreur, et le monde courant reste ouvert.
  - [ ] `F9` (débloquer tout) puis dézoom maximum : le compteur reste à **60 i/s ou plus** en 1080p. Noter la valeur et la machine dans le message de commit.
- [ ] **Étape 5 : mettre la doc à jour.**
  - Dans `docs/specs/roadmap/README.md`, le statut du palier 0 passe à `Fait (2026-12-xx)` avec la date réelle. Ajouter une note : « Au déblocage, seul le terrain vierge est proposé ; le terrain généré arrive au palier 1. »
  - Dans `docs/specs/README.md`, l'état du domaine « Le monde » devient `Palier 0 fait`.
- [ ] **Étape 6 : lancer tous les tests.** Attendu : `0 échoués`.
- [ ] **Étape 7 : commit.** `git commit -m "feat: interface d'édition du palier 0 (nouveau, charger, sauvegarder, déblocage, annuler)"`
