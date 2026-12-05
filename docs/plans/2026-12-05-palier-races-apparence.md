# Palier Races · apparence : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** des personnages chibi sans bras, assemblés de 10 pièces, tirés au hasard dans les limites de races que le joueur règle dans un onglet « Races ». On les voit en groupes de 1 à 3, dans l'aperçu de l'éditeur et sur la carte grâce au mannequin. Les races sont sauvegardées avec le monde.

**Architecture :**
- **Cœur** (`src/core/races/`) :
  - le catalogue des pièces ;
  - `RaceDef` ;
  - le tirage stable d'un individu (graine, FNV-1a, au plus haut score) ;
  - les formations de groupe et le placement d'une foule ;
  - les races du monde et leurs opérations dans la session, et le format 5.
- **Affichage** (`src/view/characters/`) :
  - un atlas de pièces cuit au démarrage (trois passes, comme le décor) ;
  - un `CharacterView` à deux `MultiMesh` (marques au sol, corps), animé dans `character.gdshader` ;
  - les mannequins de la carte passent par lui ;
  - un `RaceEditor` plein écran derrière l'onglet « Races ».

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/races/README.md](../specs/races/README.md) ;
- [ADR-0016](../adr/2026-12-05-0016-personnages-assembles-de-pieces.md), qui fixe les données, l'atlas, l'affichage, le format 5 et la mesure ;
- ADR 0004, 0005, 0006 et 0015 (le modèle du décor) ;
- maquettes : `docs/maquettes/races-editeur.html`, à porter :
  - `const P` contient les dessins ;
  - `figure()` fixe l'ordre, les directions et les animations ;
  - `races` contient les races d'exemple ;
  - `group()` et `FORM` fixent les groupes.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**. Aucune logique métier dans `src/view/`.
- **Pièces et variantes :** ids dans cet ordre, `id` puis « nom affiché » quand il diffère :
  - `yeux` « Yeux » : `points`, `reflet`, `mi_clos` « mi-clos », `heureux`, `grands` « grands (couleur) », `fentes`, `lueur` ;
  - `oreilles` « Oreilles » : `rondes`, `elfe`, `pointues_courtes` « pointues courtes », `lapin`, `chat`, `ours`, `nageoires` ;
  - `coiffure` « Coiffure » : `aucune`, `courte`, `meche` « mèche », `chignon`, `longue`, `couettes`, `herissee` « hérissée », `crete` « crête » ;
  - `cornes` « Cornes » : `aucune`, `bosses`, `droites`, `belier` « bélier », `licorne`, `bois_de_cerf` « bois de cerf » ;
  - `queue` « Queue » : `aucune`, `pompon`, `chat`, `renard`, `lezard` « lézard », `diable` ;
  - `bouche` « Bouche » : `rien`, `sourire`, `defenses` « défenses », `crocs`, `bec`, `moustaches_chat` « moustaches de chat » ;
  - `nez` « Nez / museau » : `aucun`, `point`, `truffe`, `museau`, `groin`, `long_nez` « long nez » ;
  - `pilosite` « Pilosité » : `aucune`, `courte`, `longue`, `moustache`, `favoris` ;
  - `motifs` « Motifs de peau » : `aucun`, `rousseur`, `taches`, `rayures`, `ecailles` « écailles », `peinture`, `cicatrice` ;
  - `ailes` « Ailes » : `aucune`, `plumes`, `chauve_souris` « chauve-souris », `fee` « fée », `dragonnet`.

  Les variantes `aucune`, `aucun` et `rien` ont `dessin: ""`. Toutes les autres ont `dessin` = `<piece>_<variante>`.
- **Couleur d'une variante :** celle de son dessin dans la maquette :
  - `SKIN` → `peau` ;
  - `HAIR` → `cheveux` ;
  - `CLOTH` → `tenue` ;
  - `HORN` ou une couleur écrite en dur → `fixe`.

  Exceptions : `queue/pompon` et `queue/chat` → `cheveux`, `queue/lezard` → `peau`.
- **Plages d'une race :**

  | Réglage | Plage |
  |---|---|
  | `taille`, `carrure` | `0.7` à `1.4` |
  | `tete` | `0.8` à `1.25` |
  | `ecart` | `0` à `0.2` |

  Chaque palette a de 1 à 8 couleurs, et chaque pièce au moins une variante.
- **Modèle du corps** (unités, pied en (0, 0)) :
  - tête : rayon `6.1`, centre à `y = −16.2` ;
  - jambes : `3 × 3.4` ;
  - torse : `9.2 × 7.2` en haut de `y = −10.4` (`7.4` de large de profil), ombre `7 × carrure × 2.4`.
- **Formations, anneau et clignement :** valeurs de l'ADR-0016 §1, à reprendre telles quelles.
- **Animations** (`tt = TIME + phase × 10`) :
  - repos : rebond `sin(tt × 2.4) × 0.35` ;
  - marche : `p = sin(tt × 8)`, jambes `max(0, ±p) × 1.0`, rebond `−|p| × 0.5` ;
  - course : `p = sin(tt × 13)`, jambes `× 1.6`, rebond `−|p| × 0.9`, penchée `0.12` ;
  - interaction : `u = fract(tt / 1.4)`, `k = max(0, sin(u × 2π))`, penchée `k × 0.22`, rebond `−k × 0.8`.
- **Messages au joueur, exactement :**
  - `Un monde garde au moins une race.` ;
  - `Une race porte déjà ce nom.` ;
  - `Variante de race inconnue : %s`.
- **Noms par défaut :**
  - `Nouvelle race`, `… (copie)` et `Race surprise` ;
  - en cas de doublon, on ajoute ` 2`, ` 3`, etc. ;
  - pour une copie : `… (copie 2)`.
- **Format de sauvegarde :** `5`, champs de l'ADR-0016 §5.
- **Tests :** `timeout 170 ./run_tests.sh` reste vert à la fin de chaque tâche.
- Ne jamais ajouter `project.godot` à un commit.

## Review Focus

1. **Supprimer une race qui a des mannequins sur la carte :** ses groupes disparaissent, sans erreur ni instance orpheline. Les groupes des autres races restent.
2. **Un `world.json` retouché à la main,** avec une variante inconnue et une pièce absente : le monde s'ouvre avec l'avertissement. La variante inconnue est réécrite à l'identique, et la pièce absente prend sa première variante.
3. **Renommer une race** avec un nom vide ou déjà pris : refusé (message pour le doublon), la race ne change pas.
4. **Retirer la dernière couleur d'une palette** ou décocher la dernière variante d'une pièce : refusé, la race et sa `revision` ne changent pas.
5. **Charger ou créer un monde pendant que l'onglet Races est ouvert :** la liste montre les races du nouveau monde, et la première est choisie.

---

### Task 1: Race parts catalogue

**Files :**
- Create : `data/race_parts.json`, `src/core/races/race_part_registry.gd`
- Test : `tests/core/test_race_parts.gd`

**Interfaces :**
- Produit : `RacePartRegistry`, avec :
  - `DEFAULT_PATH := "res://data/race_parts.json"` ;
  - `load_from_file(path) -> PackedStringArray` et `load_from_string(text) -> PackedStringArray` (erreurs) ;
  - `warnings` ;
  - `part_ids() -> PackedStringArray`, dans l'ordre des contraintes ;
  - `part_name(part) -> String` ;
  - `variant_ids(part) -> PackedStringArray` ;
  - `variant(part, id) -> Dictionary`, qui rend `{id, name, dessin, couleur}` ou `{}` ;
  - `has_variant(part, id) -> bool` ;
  - `dessins() -> PackedStringArray`, tous les `dessin` non vides.

  Un fichier en erreur n'enregistre rien. Une `couleur` hors de `peau|cheveux|tenue|fixe` est une erreur, et une pièce de moins de 5 variantes aussi.

- [ ] Tests :
  - les 10 pièces dans l'ordre, avec leur nombre de variantes (7, 7, 8, 6, 6, 6, 6, 5, 7, 5) ;
  - `variant("coiffure", "meche").name == "mèche"` et sa couleur `cheveux` ;
  - `variant("cornes", "aucune").dessin == ""` ;
  - `dessins().size() == 55` ;
  - une pièce à 4 variantes donne une erreur ;
  - une couleur `"rouge"` donne une erreur.
- [ ] Les voir échouer, implémenter, les voir passer. Suite verte. Commit `feat: catalogue des pièces de race (ADR-0016)`.

### Task 2: Race definition and stable individuals

**Files :**
- Create : `src/core/races/race_def.gd`, `src/core/races/character_model.gd`, `src/core/races/individual_look.gd`, `src/core/races/race_roller.gd`
- Test : `tests/core/test_race_roller.gd`

**Interfaces :**
- Produit : `RaceDef`, avec :
  - les champs `id: int`, `name`, `taille := 1.0`, `carrure := 1.0`, `tete := 1.0`, `ecart := 0.08`, `peaux`, `cheveux` et `tenues` (`PackedColorArray`), `permis: Dictionary` (pièce → `PackedStringArray`, inconnues comprises), `revision := 0` ;
  - `copy() -> RaceDef` ;
  - `static clamp_value(key: String, v: float) -> float`, qui suit les plages des contraintes.
- Produit : `CharacterModel`, avec :
  - `enum Dir { FACE, DOS, PROFIL, PROFIL_G }` et `enum Anim { REPOS, MARCHE, COURSE, INTERACTION }` ;
  - les constantes du corps : `HEAD_R := 6.1`, `HEAD_Y := -16.2`, `LEG_H := 3.4`, `BODY_W := 9.2`, `BODY_W_PROFIL := 7.4`, `BODY_H := 7.2`, `BODY_TOP := -10.4` ;
  - `ANCHOR_MARGIN := 2.0`.
- Produit : `IndividualLook`, avec :
  - `peau`, `cheveux` et `tenue` (`Color`) ;
  - `variants: Dictionary` (pièce → id) ;
  - `size: float`, `phase: float` (0..1) et `blink_period: float` (2.5..6).
- Produit : `RaceRoller`, avec :
  - `static fnv1a(text: String) -> int` (32 bits, non signé) ;
  - `static look(race: RaceDef, graine: int, parts: RacePartRegistry) -> IndividualLook` ;
  - `static head_anchor(race: RaceDef, look: IndividualLook) -> Vector2` = `(0, −((16.2 + 6.1 × tete) × taille × size + 2))`.
- Algorithme (ADR-0016 §1) :
  - le score d'un candidat vaut `fnv1a("%d|%s|%s" % [graine, trait, candidat])`, et le plus haut l'emporte ;
  - les traits sont `peau`, `cheveux`, `tenue` (candidat `to_html(false)`) et chaque pièce (candidat l'id de variante, parmi les permises connues du catalogue ; sans aucune, la première variante du catalogue) ;
  - pour `size`, `phase` et `blink` : `u = fnv1a("%d|%s" % [graine, trait]) / 4294967296.0`. Alors `size = 1 + (2u − 1) × ecart`, `phase = u` et `blink_period = 2.5 + 3.5u`.

- [ ] Tests :
  - `fnv1a("") == 2166136261` et `fnv1a("a") == 3826002220` ;
  - la même graine donne le même `look` ; 200 graines donnent au moins 3 coiffures différentes parmi 5 permises ;
  - sur 3 000 graines et 3 variantes permises, chaque variante est tirée à 33 % ± 4 % ;
  - décocher `longue` ne change que les individus qui avaient `longue`, et leur peau ne change pas ;
  - ajouter une couleur de peau ne prend des individus qu'à elle seule ;
  - `size` reste dans `1 ± ecart` ;
  - une variante permise inconnue n'est jamais tirée ;
  - `head_anchor` d'une race `taille 1, tete 1` et d'un individu `size 1` vaut `(0, −24.3)`.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 3: Group formations and crowd placement

**Files :**
- Create : `src/core/races/group_formation.gd`, `src/core/races/crowd_placer.gd`
- Test : `tests/core/test_group_formation.gd`

**Interfaces :**
- Produit : `GroupFormation`, avec :
  - `static offsets(n: int, dir: int, spread := 1.0) -> PackedVector2Array`, aux valeurs de l'ADR-0016 §1 ;
  - `static ring(n: int, dir: int, spread := 1.0) -> Rect2`, la boîte de l'ellipse : pieds ± marge (9, 4) × `spread`, vide pour `n == 1` ;
  - `static draw_order(n: int, dir: int) -> PackedInt32Array`, les indices des membres du haut vers le bas.
- Produit : `CrowdPlacer.place(center: Vector2, total: int, rng_seed: int, can_stand: Callable) -> Array[Dictionary]` :
  - chaque entrée vaut `{"foot": Vector2, "n": int, "dir": int}` ;
  - les groupes ont 1 à 3 membres, et la somme des `n` fait `total` (ou moins si la place manque) ;
  - les pieds sont dans un rayon de 200 autour de `center`, à au moins 44 unités les uns des autres ;
  - `can_stand(foot) -> bool` est vrai pour chaque pied ;
  - on fait au plus 40 essais par groupe.

- [ ] Tests :
  - `offsets(3, FACE)` vaut `[(0, 5), (−8, −3), (8, −3)]`, et `offsets(3, DOS)` inverse les `y` ;
  - `offsets(2, PROFIL)` vaut `[(−1.95, −3.3), (1.95, 3.3)]`, et `PROFIL_G` inverse les `x` ;
  - `ring(1, …)` est vide ; `ring(2, FACE)` contient les deux pieds avec la marge ;
  - `place` avec `total 50` et un `can_stand` toujours vrai : 50 individus, des groupes de 1 à 3, tous à moins de 200, jamais deux groupes à moins de 44, et le même résultat avec la même graine ;
  - avec `can_stand` faux à gauche de `center.x`, aucun pied à gauche.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 4: Races of the world and session operations

**Files :**
- Create : `data/example_races.json`, `src/core/races/race_surprise.gd`
- Modify : `src/core/world_data.gd`, `src/core/world_session.gd`
- Test : `tests/core/test_world_races.gd`

**Interfaces :**
- Produit : sur `WorldData` :
  - `races: Array[RaceDef]`, `new_race_id() -> int`, `reserve_race_ids(max_id)` ;
  - `race_by_id(id) -> RaceDef` ;
  - `signal races_changed`.
- Produit : `RaceDef.static from_dict(d: Dictionary) -> RaceDef` et `to_dict() -> Dictionary`. Ce sont les champs de l'ADR-0016 §5, les couleurs en `#rrggbb`.

  `data/example_races.json` contient `{"races": [...]}` : les 4 races de la maquette (`races` de `races-editeur.html`), avec les noms de variantes convertis en ids.
- Produit : `RaceSurprise.make(rng_seed: int, parts: RacePartRegistry) -> RaceDef`. Elle tire :
  - `taille` et `carrure` dans `U[0.7, 1.4]`, `tete` dans `U[0.8, 1.25]`, `ecart` dans `U[0, 0.2]` ;
  - pour chaque palette, 2 à 4 couleurs autour d'une base (teinte ± 0.02, saturation ± 0.08, valeur ± 0.12) :
    - peau : une fois sur deux une teinte de peau (h `0.03`–`0.10`, s `0.2`–`0.55`, v `0.35`–`0.95`), sinon une teinte libre (s `0.2`–`0.45`, v `0.5`–`0.9`) ;
    - cheveux : h libre, s `0.2`–`0.6`, v `0.15`–`0.85` ;
    - tenues : h libre, s `0.1`–`0.35`, v `0.3`–`0.6` ;
  - pour chaque pièce, 1 à 3 variantes distinctes.
- Produit : sur `WorldSession` :
  - `race_parts: RacePartRegistry`, chargé dans `_init` (ses erreurs vont dans `registry_errors`) ;
  - `MSG_LAST_RACE` et `MSG_RACE_NAME_TAKEN` ;
  - `example_races() -> Array[RaceDef]`, des copies neuves ;
  - `add_race() -> int`, une copie des Humains nommée « Nouvelle race » ;
  - `duplicate_race(id) -> int` ;
  - `remove_race(id) -> bool` ;
  - `surprise_race(rng_seed := -1) -> int` ;
  - `rename_race(id, name) -> bool` ;
  - `set_race_value(id, key, v) -> bool`, pour `taille|carrure|tete|ecart`, borné ;
  - `set_race_colors(id, palette: String, colors: PackedColorArray) -> bool`, pour `peaux|cheveux|tenues`, avec 1 à 8 couleurs ;
  - `set_race_variant(id, part, variant, allowed: bool) -> bool`.

  Chaque changement accepté :
  - incrémente `revision` ;
  - émet `world.races_changed` ;
  - marque le monde modifié ;
  - ne touche pas à l'historique.

  `new_world` met les races d'exemple, avec les ids 1 à 4.

- [ ] Tests :
  - un nouveau monde a Humains, Elfes sylvains, Orcs et Lapinins, avec des ids 1 à 4 ;
  - `add_race` deux fois donne « Nouvelle race » puis « Nouvelle race 2 » ;
  - `duplicate_race` donne « Humains (copie) », une copie indépendante ;
  - `remove_race` sur la dernière race est refusé avec `MSG_LAST_RACE` ;
  - `rename_race` vers « Orcs » est refusé avec `MSG_RACE_NAME_TAKEN` ; vers « » est refusé sans message ;
  - `set_race_value("taille", 3)` borne à 1,4 ;
  - `set_race_colors` avec 0 ou 9 couleurs est refusé, et `revision` ne bouge pas ;
  - décocher la dernière variante est refusé ;
  - chaque changement accepté émet `races_changed` et rend le monde modifié, sans étape d'annulation ;
  - `surprise_race(7)` deux fois sur deux sessions donne la même race, dans les plages, nommée « Race surprise ».
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 5: Save format 5

**Files :**
- Modify : `src/core/world_serializer.gd`, `src/core/world_session.gd` (`load_world_dir`)
- Test : `tests/core/test_world_serializer.gd`

**Interfaces :**
- Produit : `WorldSerializer.load_world(dir, registry, decor_registry, race_parts: RacePartRegistry = null)` et `WARN_UNKNOWN_VARIANT := "Variante de race inconnue : %s"`.
  - Un monde de format ≤ 4, ou de format 5 sans race, reçoit les races d'exemple (depuis `data/example_races.json`).
  - Une entrée de race qui n'est pas un dictionnaire, ou à laquelle il manque `id` ou `nom`, rend le monde illisible (`ERR_UNREADABLE`).
  - Les autres champs absents prennent leur valeur par défaut, et les valeurs sont bornées.

- [ ] Tests :
  - un aller-retour garde chaque champ de chaque race, et le compteur d'ids repart au-dessus du plus grand ;
  - un monde de format 4 s'ouvre avec les 4 races d'exemple ;
  - une variante inconnue est gardée, réécrite à l'identique, et donne l'avertissement ;
  - une pièce absente de `pieces` prend sa première variante, et le monde s'ouvre ;
  - une race sans `nom` rend le monde illisible.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 6: Character painter and parts atlas

**Files :**
- Create : `src/view/characters/character_painter.gd`, `src/view/characters/character_atlas.gd`
- Test : `tests/view/test_character_atlas.gd`

**Interfaces :**
- Produit : `CharacterPainter`, avec :
  - `const DESSOUS := 0`, `MASSE := 1`, `DESSUS := 2` ;
  - `const BODY := ["corps_jambe", "corps_torse", "corps_torse_dos", "corps_tete", "corps_tete_dos", "corps_joues", "corps_yeux_fermes", "sol_ombre", "sol_anneau"]` ;
  - `const BACK := {...}`, les dessins de dos : `coiffure_<v>_dos` pour courte, mèche, chignon, longue, couettes, hérissée et crête, comme dans `figure()` (arrière du crâne, plus la mèche longue, plus le chignon, les couettes ou la crête) ;
  - `known(dessin) -> bool` ;
  - `paint(ci: CanvasItem, dessin: String, pass_index: int, base: Transform2D)`.

  Chaque dessin est fait dans un repère où **son ancre est en (0, 0)** :
  - les pièces de tête : le centre de la tête ;
  - la jambe : le haut de la jambe ;
  - le torse, la queue et les ailes : le pied ;
  - l'ombre et l'anneau : leur centre, rayon 1 pour l'anneau.

  La masse est en gris relatif à la couleur de base de la maquette (`SKIN`, `HAIR`, `CLOTH`), ÷ 2, comme le décor.
- Produit : `CharacterAtlas` (un `Node`), avec :
  - `const CELL := 192`, `COLUMNS := 8`, `UNITS := 32.0` (6 px par unité), `SUPERSAMPLE := 2` ;
  - `signal built`, `is_built` ;
  - `build(parts: RacePartRegistry)` : la disposition connue tout de suite, une cuisson asynchrone, des textures vides en headless ;
  - `cell(dessin) -> int` (−1 si inconnu), `region(cell) -> Rect2`, `size() -> Vector2`, `textures() -> Array[Texture2D]`.

  La case est centrée sur l'ancre. Le torse et les ailes, ancrés au pied, sont décalés de `−12` en `y` dans la case, et l'instance compense.

- [ ] Tests (headless) :
  - chaque `dessin` du catalogue et chaque entrée de `BODY` et de `BACK` sont `known` et ont une case ;
  - `size()` vaut `(8 × 192, lignes × 192)` avant la cuisson ;
  - `cell("inconnu") == -1` ;
  - `built` est émis en headless.
- [ ] Porter les dessins de `const P` et du corps dans `CharacterPainter`, en marquant chaque primitive pour sa passe. *Ruling à écrire dans l'ADR (mise à jour datée) :* 6 px par unité sur des cases de 32 unités, pour que les oreilles de lapin et les bois de cerf y tiennent dans le budget mémoire.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 7: Character view and shader

**Files :**
- Create : `src/view/characters/character_group.gd`, `src/view/characters/character_view.gd`, `src/view/shaders/character.gdshader`
- Test : `tests/view/test_character_view.gd`

**Interfaces :**
- Consomme : `RaceRoller`, `GroupFormation`, `CharacterAtlas` et `CharacterModel`.
- Produit : `CharacterGroup` (`RefCounted`), avec :
  - `foot: Vector2`, `dir: int`, `anim: int`, `display_scale := 1.0` ;
  - `members: Array[Vector2i]`, chacun `(race_id, graine)` ;
  - `id: int`.
- Produit : `CharacterView` (`Node2D`), avec :
  - `bind(parts, atlas)` ;
  - `set_races(races: Array[RaceDef])` ;
  - `set_groups(groups: Array[CharacterGroup])` et `mark_dirty()` ;
  - `body_instances() -> Array[Dictionary]` et `mark_instances() -> Array[Dictionary]`, chaque instance `{dessin, segment, transform: Transform2D, color: Color, custom: Color}`, après un `_flush()` ;
  - `static blink_for_zoom(z: float) -> bool` (`z >= 0.5`) ;
  - `head_anchor(group: CharacterGroup, member: int) -> Vector2`, en coordonnées de la vue.
- Règles :
  - les individus sont rangés par `y` de pied (offsets compris), puis par `id × 4 + membre` ;
  - l'ordre des pièces par direction est celui de `figure()`. De face : ailes, queue, jambe g, jambe d, torse, oreilles, tête, motifs, joues, yeux, nez, pilosité, bouche, coiffure, cornes. De dos : jambes, torse dos, oreilles, tête dos, coiffure dos, cornes, ailes, queue ;
  - le profil réutilise les cases de face, avec les tassements de `figure()`. `PROFIL_G` est le miroir de `PROFIL` ;
  - les variantes vides n'ont pas d'instance ;
  - `INSTANCE_CUSTOM`, comme à l'ADR-0016 §3 :
    - `x` = case + 256 × segment (`0` sol, `1` jambe g, `2` jambe d, `3` corps, `4` tête, `5` yeux) + 2 048 × anim + 8 192 × miroir ;
    - `y` = `round(blink_period × 100) + phase × 0.999` ;
    - `z` = `y` du pied ;
    - `w` = l'échelle (`taille × size × display_scale`) ;
  - les marques au sol : une ombre par individu, et un anneau par groupe de 2 ou 3, couleur `#f0e4be` (alpha 0,55).
  - le clignement : à chaque image, `_process` règle l'uniforme `blink` d'après `blink_for_zoom` appliqué à l'échelle d'écran (`get_global_transform_with_canvas().get_scale().x`). L'aperçu à 100 % et plus clignote donc toujours.
- **Shader** (`character.gdshader`) :
  - les uniformes : les 3 atlas, `columns`, `cell_uv` (vec2), `blink` (bool), `closed_cell` (int) ;
  - `vertex()` décode `x`, calcule l'UV de la case, puis applique les animations des contraintes globales (rebond pour les segments 1 à 5, lever de jambe pour 1 et 2, penchée en cisaillement `dx = penchée × (z − VERTEX.y)`, signe inversé en miroir), et le clignement des yeux ;
  - `fragment()` compose les trois atlas comme `decor.gdshader`.

- [ ] **Étape 0, vérification :** dans un essai jetable, confirmer que `VERTEX` dans le `vertex()` d'un `MultiMesh` 2D en Compatibility inclut déjà la transformation de l'instance. Si ce n'est pas le cas, appliquer le repli de l'ADR-0016 (penchée par la transformation de l'instance). Noter le résultat en mise à jour de l'ADR.
- [ ] Tests :
  - un individu Humain de face donne, dans l'ordre, jambe, jambe, torse, oreilles, tête… sans instance pour `cornes/aucune` ;
  - de dos, aucune instance de pièce du visage ;
  - deux groupes : celui dont le pied est le plus haut est dessiné en premier ;
  - `PROFIL_G` a un `x` de transformation négatif et le bit miroir ;
  - un groupe de 3 a 3 ombres et 1 anneau, un individu seul aucun anneau ;
  - `custom.x` décode la bonne case, le bon segment et la bonne animation ;
  - `set_races` avec une race modifiée change la couleur de tenue des instances ;
  - les membres d'une race inconnue ne produisent rien ;
  - `blink_for_zoom(0.4)` faux, `(0.5)` vrai.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 8: Mannequins of the races on the map

**Files :**
- Modify : `src/view/mannequins.gd`, `src/view/world_view.gd`, `src/view/ui/editor_ui.gd`, `src/main.gd`
- Test : `tests/view/test_mannequins.gd`

**Interfaces :**
- Produit : `WorldView` :
  - `bind_world(world, registry, details, decor, race_parts: RacePartRegistry = null)` crée un `CharacterAtlas` et un `CharacterView` (`z_index` 9), et écoute `world.races_changed` ;
  - `place_mannequin(world_pos, race_id: int, crowd: bool) -> int` rend le nombre d'individus posés. Elle retire le groupe sous le curseur au lieu de poser quand un groupe est touché (anneau, ou ombre pour un individu seul, au moins 10 px à l'écran). La foule passe par `CrowdPlacer` (50, `can_stand` = bloc débloqué) ;
  - `mannequin_groups() -> Array[CharacterGroup]` et `clear_mannequins()` ;
  - `set_mannequin_ghost(world_pos, race_id, visible_flag)` : un individu translucide (alpha 0,55).
- Règles :
  - l'animation est `REPOS` et la direction est tirée par groupe ;
  - quand une race disparaît, ses groupes sont retirés au prochain `races_changed` ;
  - `Mannequins` ne dessine plus de figure : il garde les groupes.
- Panneau « Mannequin » de `EditorUI` :
  - une liste des races (`OptionButton`, mise à jour sur `races_changed` et `world_replaced`) ;
  - « Un » et « Foule » en boutons exclusifs ;
  - « Tout retirer ».

- [ ] Tests :
  - poser « Un » ajoute un groupe d'un membre de la race choisie ; recliquer dessus le retire ;
  - « Foule » ajoute 50 individus en groupes de 1 à 3, tous sur des blocs débloqués ;
  - supprimer la race retire ses groupes et garde les autres ;
  - « Tout retirer » vide ;
  - changer de monde vide les mannequins.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 9: Race editor tab

**Files :**
- Create : `src/view/ui/race_editor.gd`, `src/view/ui/race_preview.gd`
- Modify : `src/view/ui/editor_ui.gd`, `src/main.gd`
- Test : `tests/view/test_race_editor.gd`

**Interfaces :**
- Produit : sur `EditorUI` :
  - `enum Tab { CARTE, RACES }` et `set_tab(t: int)` ;
  - « Carte » et « Races », deux boutons exclusifs au début de la barre du haut.

  `RACES` cache le panneau d'outils, les calques et `WorldView`, coupe les entrées de la caméra et montre le `RaceEditor`. `set_tab` est ignoré quand `session.is_busy()`.
- Produit : `RaceEditor` (`Control`), avec `setup(session, atlas)`, `selected_id: int` et `select(id)`. Il a trois colonnes :
  - **à gauche (210 px) :**
    - la liste : un `ItemList` avec un portrait par race (rendu par `RacePreview.portrait()`, une icône vide en headless) ;
    - « + Race », « Dupliquer », « Supprimer » (avec une confirmation), « Race surprise » ;
  - **au centre, `RacePreview` :**
    - un `SubViewportContainer` à fond `#5f7040`, avec son `CharacterView` ;
    - les boutons Direction (Face, Profil, Dos) et Animation (Repos, Marche, Course, Interaction) ;
    - « 🎲 Retirer », la Vue (Individus ou Groupes), la case « Montrer le repère » (un losange de 3 px `#f0e4be` à `head_anchor` de chaque individu affiché) ;
    - la disposition de la maquette : 1 individu × 6, 12 individus × 2 et 60 individus × 1 qui marchent. En vue Groupes : 1, 2 et 3 en haut, à l'échelle `min(4, largeur ÷ 150)`, et 60 individus en groupes qui marchent de profil en bas ;
  - **à droite (380 px) :** le nom (`LineEdit`, validé à la sortie), les 4 curseurs (en %), les 3 palettes (une pastille `ColorPickerButton` par couleur, un clic droit pour retirer, « + » pour ajouter), puis les 10 pièces : leur titre, le compte « n / m » et une pastille à cocher par variante.

  Chaque action passe par la session. L'éditeur se reconstruit sur `races_changed` (sans perdre la race choisie) et sur `world_replaced` (il choisit alors la première race).

- [ ] Tests :
  - `set_tab(RACES)` cache le panneau d'outils et `WorldView`, et `set_tab(CARTE)` les remontre ;
  - la liste a 4 lignes dans un nouveau monde ;
  - « + Race » ajoute et choisit « Nouvelle race » ;
  - « Supprimer » jusqu'à la dernière race affiche `MSG_LAST_RACE` ;
  - décocher la pastille de la dernière variante la laisse cochée ;
  - le curseur Taille à 140 % donne `taille 1.4` ;
  - un `world_replaced` remet la sélection sur la première race.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 10: Measures, visual check, review

- [ ] Ajouter `--bench-races` (debug, dans les `debug_args`) :
  - 500 puis 2 000 individus des 4 races, en groupes de 1 à 3, qui marchent, à l'écran ;
  - les images par seconde à 100 % et dézoomé ;
  - « en place » d'abord, puis « en déplacement » (tous les pieds bougent à chaque image) ;
  - la mémoire vidéo.

  Noter les résultats dans l'ADR-0016 (mise à jour datée).
- [ ] Ajouter `--demo-races` (debug) : une foule de chaque race d'exemple sur le modèle d'exemple, et une rangée de 4 directions × 4 races. Faire des captures à 100 %, 300 % et 400 %, puis de l'onglet Races (`--tab=races`). Corriger les dessins si besoin.
- [ ] Relecture finale de la branche et corrections. Feuille de route : palier « Races · apparence » en « En vérification ». Commit.
