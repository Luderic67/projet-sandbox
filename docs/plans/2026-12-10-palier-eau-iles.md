# Palier Eau et îles : plan d'implémentation

> **Exécution :** tâche par tâche, dans l'ordre, en cochant les étapes (AGENTS.md, « Plans »). Plan validé par l'utilisateur le 2026-12-12, avec la carte par défaut `docs/maquettes/eau-iles/carte-par-defaut.png`.

**Objectif :** le monde sort d'un océan. Le pinceau de sol fait monter la terre tant qu'on appuie (haut-fond, sable sous l'eau, plage mouillée, plage, sol), l'outil Eau creuse, le jeu devine mer ou lac, et un clic choisit une étendue entière pour lui donner un type (mer, lac, marais) et une couleur. Chaque type a son animation.

**Architecture :** une **hauteur du sol** par bloc (L8, niveau de la mer 128), donnée du monde et non des calques. Les étendues d'eau s'en déduisent par remplissage sur la grille de 16 unités ; les choix du joueur sont des ancres. Le composite des sols part du sable et masque les sols sous la plage ; un shader d'eau unique lit la hauteur et une table des étendues. Détail : [ADR-0022](../adr/2026-12-10-0022-ocean-hauteur-du-sol-et-etendues-d-eau.md).

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/world/README.md#eau-et-îles](../specs/world/README.md#eau-et-îles) ;
- [ADR-0022](../adr/2026-12-10-0022-ocean-hauteur-du-sol-et-etendues-d-eau.md) ;
- maquettes : [toile](https://claude.ai/artifact/WNyn6cimyf9EWhGwi4EskB), sources dans `docs/maquettes/eau-iles/` (`ile.js` fait référence pour les couleurs et les effets ; planche **A · TypeEtendue** pour l'interface).

**Branche :** `palier-eau-iles`, partie de `main` à jour le 2026-12-10.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**. `src/core/` sans nœud d'affichage (ADR-0002).
- **Échelle de hauteur** (`HeightMath`) : `OCEAN = 24`, haut-fond `≥ 100`, sable sous l'eau `≥ 116`, **`SEA = 128`**, plage `≥ 134`, sol plein `≥ 148`, **`LAND = 160`** (jamais au-dessus).
- **Types** : `mer`, `lac`, `marais`, `riviere`. **Couleurs** : `eau_de_mer`, `eau_claire`, `eau_calme`, `eau_sale`, `eau_marecageuse` (valeurs `profond` / `peu_profond` reprises de `COLOURS` dans `ile.js`). Défauts : mer → eau de mer, lac → eau calme, marais → eau marécageuse, rivière → eau claire.
- **Textes** (exacts) : outil « Eau » ; modes « Creuser » / « Choisir le type » ; « Vitesse de montée » : « Lente », « Moyenne », « Rapide » ; bandeau « En restant appuyé » : « Océan », « Haut-fond », « Sable », « Plage », « Sol » ; panneau « <Type> choisi · toute l'étendue », « Type », « Couleur » ; libellés de type « Mer », « Lac », « Marais » ; de couleur « Eau de mer », « Eau claire », « Eau calme », « Eau sale », « Eau marécageuse » ; déblocage « Océan » / « Généré ».
- Sauvegarde **`format_version` 8** ; les formats 1 à 7 se chargent (tâche 9).
- **Tests** en français, `tests/core/` (données) et `tests/view/` (affichage, données seulement). Les shaders se vérifient par des captures regardées.
- Suite verte et propre (aucun « RID leaked ») à la fin de chaque tâche. Commits en français, préfixés, fichiers ajoutés un par un.

## Points de vigilance

Cas que la spec implique et qu'aucun test « naturel » ne couvre ; chacun a son test dans la tâche indiquée.

1. **Repeindre un sol sur la terre ferme ne change pas la hauteur** (un monde du palier 1 repeint ne doit pas « monter ») : tâche 3, `test_repeindre_la_terre_ferme_ne_touche_pas_la_hauteur`.
2. **Un coup très lent ne reste pas bloqué** par l'arrondi des octets (Δ < 1 par pas) : tâche 2, `test_petits_pas_accumulés_font_monter`.
3. **Le marais choisi survit à une retouche des rives**, et deux eaux qui se rejoignent gardent le choix de la plus grande : tâche 5.
4. **Le point d'arrivée noyé** se replace sur la terre, et les aventuriers en ligne sur une case devenue eau sont posés sur la terre la plus proche : tâche 8, `test_aventurier_sur_l_eau_replacé_sur_la_terre`.
5. **Un ancien monde** dont un calque caché porte de l'herbe : la terre compte tous les calques, cachés compris (comme la navigation) : tâche 9, `test_calque_caché_compte_pour_la_terre`.

---

### Task 1: Le catalogue de l'eau

**Fichiers :** créer `data/water_types.json`, `data/water_colours.json`, `src/core/water/water_catalog.gd` ; test `tests/core/test_water_catalog.gd`.

**Interfaces :**
- Produit : `WaterCatalog` (`RefCounted`) : `static load_default() -> WaterCatalog` ; `type_ids() -> PackedStringArray` (`mer`, `lac`, `marais`, `riviere`, dans cet ordre) ; `colour_ids() -> PackedStringArray` ; `type_name(id) -> String` ; `colour_name(id) -> String` ; `default_colour(type_id) -> String` ; `anim(type_id) -> Vector4` (houle, rides, courant, roseaux) ; `colour(id) -> Dictionary` (`profond`, `peu_profond` : `Color`) ; `type_index(id) -> int`, `colour_index(id) -> int` (pour la table du shader).

- [x] Tests : `test_quatre_types_dans_l_ordre` ; `test_cinq_couleurs_et_leurs_noms` (textes des contraintes globales) ; `test_couleur_par_défaut_de_chaque_type` ; `test_animations_de_la_maquette` (mer houle 1, lac rides 0,6, marais roseaux 1, rivière courant 1) ; `test_identifiant_inconnu_donne_le_défaut_avec_avertissement`.
- [x] `TEST_FILTER=water_catalog ./run_tests.sh` → échec, puis code (lecture comme `TraceTypeRegistry`), puis suite complète verte.
- [x] Commit `feat: catalogue des types et couleurs d'eau`.

### Task 2: La hauteur du sol et son pinceau

**Fichiers :** créer `src/core/ground/height_chunk.gd`, `src/core/ground/height_math.gd`, `src/core/ground/height_brush.gd` ; modifier `src/core/world_data.gd` ; test `tests/core/test_height.gd`.

**Interfaces :**
- Produit : `HeightMath` (constantes des contraintes globales ; `static at(world: WorldData, p: Vector2) -> float` bilinéaire, `OCEAN` hors des blocs ; `static is_water(world, p) -> bool` = `at < SEA` ; `static stage(h: float) -> int` dans `enum Stage { OCEAN, HAUT_FOND, SABLE, PLAGE_MOUILLEE, PLAGE, SOL }`).
- `HeightChunk` : `coord`, `image` (L8 256²), `static create(c, fill: int)`, `from_bytes`, `bytes()`, `value(tx, ty) -> int`.
- `WorldData` : `get_height(c) -> HeightChunk`, `set_height(c, h)`, signal `height_changed(area: Rect2)` ; à `unlock` sans génération, le bloc reçoit `HeightChunk.create(c, OCEAN)`.
- `HeightBrush` : `begin(world, size: float, speed: float, raise: bool)`, `step_to(p: Vector2, dt: float)`, `end() -> Dictionary` (`{coord: [avant: PackedByteArray, après]}`). Tampon `PackedFloat32Array` par bloc touché pendant le coup ; profil `smoothstep` ; plafond `LAND` en montée, plancher `OCEAN` en creusant. Vitesses : lente 40, moyenne 90, rapide 180 niveaux par seconde au centre.

- [x] Tests : `test_bloc_débloqué_vierge_est_océan` ; `test_monter_au_centre_plus_vite_qu_au_bord` ; `test_monter_s_arrête_à_LAND` ; `test_creuser_s_arrête_à_OCEAN` ; `test_petits_pas_accumulés_font_monter` (100 pas de Δ 0,3 → +30 ± 1) ; `test_étapes_selon_la_hauteur` (24 → OCEAN, 110 → HAUT_FOND, 120 → SABLE, 130 → PLAGE_MOUILLEE, 140 → PLAGE, 150 → SOL) ; `test_coup_sur_deux_blocs` ; `test_end_rend_avant_et_après`.
- [x] Échec, code, suite verte. Commit `feat: hauteur du sol et pinceau de hauteur`.

### Task 3: Peindre fait monter, l'outil Eau creuse, annuler

**Fichiers :** créer `src/core/commands/height_edit_command.gd` ; modifier `src/core/world_session.gd`, `src/core/brush_settings.gd` ; test `tests/core/test_height_session.gd`.

**Interfaces :**
- Consomme : `HeightBrush` (tâche 2), `DecorClearing` (ADR-0020).
- Produit : `BrushSettings.rise_speed: int` (0 lente, 1 moyenne par défaut, 2 rapide). `WorldSession` : le pinceau de sol existant (`begin_stroke / stroke_to / end_stroke`) appelle aussi `HeightBrush` en montée, sauf là où la hauteur est déjà `≥ 148` ; `begin_dig(size: float, speed: int)`, `dig_to(p: Vector2)`, `end_dig()` remplacent `begin_water_stroke / water_stroke_to / end_water_stroke`. `HeightEditCommand(world, bytes: Dictionary, choices_before: Array, choices_after: Array)`. Au lâcher : une `CompositeCommand` (sol, hauteur, décor dont le pied passe sous `SEA`).
- `stroke_to` reçoit le temps écoulé de `process_stroke` ; un test pilote `dt` par `WorldSession.stroke_clock` (Callable injectable).

- [x] Tests : `test_pinceau_de_sol_fait_monter_l_océan` ; `test_repeindre_la_terre_ferme_ne_touche_pas_la_hauteur` ; `test_creuser_fait_descendre` ; `test_décor_noyé_retiré_au_lâcher_et_rendu_par_annuler` ; `test_un_coup_une_étape_d_annulation` (annuler rend sol, hauteur et décor) ; `test_creuser_sur_un_bloc_verrouillé_ne_fait_rien`.
- [x] Échec, code, suite verte (les tests de lacs existants qui utilisaient `begin_water_stroke` passent à `begin_dig`). Commit `feat: la terre monte au pinceau, l'outil Eau creuse`.

### Task 4: Les étendues d'eau

**Fichiers :** créer `src/core/water/water_bodies.gd`, `src/core/water/water_choice.gd` ; modifier `world_data.gd` ; test `tests/core/test_water_bodies.gd`.

**Interfaces :**
- Produit : `WaterChoice` (`anchor: Vector2`, `type_id: String`, `colour_id: String`). `WorldData.water_choices: Array[WaterChoice]`.
- `WaterBodies` (`RefCounted`) : `bind(world, catalog)`, `rebuild()`, `body_at(p: Vector2) -> int` (−1 sur la terre), `body_count() -> int`, `cells_of(id) -> PackedInt32Array`, `type_of(id) -> String`, `colour_of(id) -> String`, `guessed_type(id) -> String`, `size_of(id) -> int`, signal `changed`. Grille de 16 unités sur tous les blocs débloqués ; une case est mouillée si `HeightMath.at(centre) < SEA` ; mer si l'étendue touche une case au bord de la zone débloquée.

- [x] Tests : `test_océan_de_départ_une_seule_étendue_mer` ; `test_lac_creusé_dans_une_île_est_un_lac` ; `test_relier_le_lac_à_la_mer_en_fait_la_mer` ; `test_deux_lacs_séparés_deux_étendues` ; `test_choix_du_joueur_l_emporte_sur_le_type_deviné` ; `test_reconstruction_16_blocs_sous_2_ms` (mesure, avertissement seulement si dépassé en headless).
- [x] Échec, code, suite verte. Commit `feat: étendues d'eau et type deviné`.

### Task 5: Choisir le type et la couleur d'une étendue

**Fichiers :** créer `src/core/commands/water_choice_command.gd` ; modifier `water_bodies.gd`, `world_session.gd` ; test `tests/core/test_water_choice.gd`.

**Interfaces :**
- Produit : `WorldSession.water_body_at(p) -> int` ; `set_water_type(p: Vector2, type_id: String)` et `set_water_colour(p: Vector2, colour_id: String)` (pose ou modifie le choix ancré en `p`, une commande chacun) ; `WaterBodies.reconcile()` appelé après chaque `rebuild` : règles de l'ADR-0022 §4 (fusion : choix de l'étendue la plus grande avant la fusion ; coupure : copie posée sur la case la plus profonde ; ancre sur la terre : déplacée sur la case mouillée la plus proche de la même étendue, sinon retirée). Choisir un type sans couleur choisie applique la couleur par défaut du type.

- [x] Tests : `test_choisir_marais_change_toute_l_étendue` ; `test_couleur_par_défaut_suit_le_type` ; `test_couleur_choisie_reste_en_changeant_de_type` ; `test_retoucher_les_rives_garde_le_marais` ; `test_deux_eaux_qui_se_rejoignent_prennent_le_choix_de_la_plus_grande` ; `test_eau_coupée_en_deux_garde_son_choix_des_deux_côtés` ; `test_combler_l_étendue_retire_son_choix` ; `test_choix_annulable`.
- [x] Échec, code, suite verte. Commit `feat: choisir le type et la couleur d'une eau`.

### Task 6: Rivières en couleur, eau pour la navigation et le décor

**Fichiers :** modifier `src/core/traces/trace.gd` (champ `colour_id`, défaut `eau_claire`), `trace_space.gd` (`water_at`, `blocks_decor` lisent la hauteur ; `lake_at` retiré), `src/core/sim/nav_grid.gd` (case pleine si `h < SEA`, recalcul sur `height_changed`), `world_session.gd` (`set_trace_colour(layer, id, colour_id)`) ; tests `tests/core/test_nav_water.gd`, `tests/core/test_decor_on_water.gd` (adaptés), `tests/core/test_river_colour.gd`.

- [x] Tests : `test_mer_lac_et_marais_bloquent_les_aventuriers` ; `test_terre_montée_libère_les_cases` ; `test_pas_de_décor_sur_l_océan` ; `test_rivière_toujours_bloquante_et_ponts_libres` ; `test_couleur_de_rivière_annulable`.
- [x] Échec, code, suite verte. Commit `feat: l'eau du monde arrête les aventuriers et le décor`.

### Task 7: Blocs générés et monde neuf

**Fichiers :** modifier `src/core/ground/terrain_generator.gd`, `src/core/world_session.gd` (`UnlockMode.VIERGE` devient `OCEAN`, libellé « Océan » ; `new_world` pose l'île), `src/core/templates/example_template.gd` (la carte retenue, `carte-par-defaut.png`, par la méthode de `carte.js` : relief, écoulement, humidité, sols fondus, décor, rivières, route, sentiers, marais) ; test `tests/core/test_island_generation.gd`.

**Interfaces :** `TerrainGenerator.height_for(world, c) -> HeightChunk` : `LAND`, descente bruitée vers `OCEAN` sur 160 unités le long des côtés dont le voisin est un océan jamais retouché ou verrouillé ; quand un voisin se fait générer, la bande commune est refaite des deux côtés. Île du monde neuf : disque bruité de 220 unités de rayon au centre de la zone de départ, à `LAND`, herbe sur « Calque 1 ».

- [x] Tests : `test_bloc_généré_est_une_terre` ; `test_plage_vers_l_océan_voisin` ; `test_pas_de_plage_entre_deux_blocs_générés` ; `test_génération_déterministe` ; `test_monde_vierge_a_une_île_au_centre_avec_l_arrivée` ; `test_modèle_exemple_a_un_lac`.
- [x] Échec, code, suite verte. Commit `feat: blocs générés et monde neuf en îles`.

### Task 8: Point d'arrivée et aventuriers sur la terre

**Fichiers :** modifier `src/core/sim/simulation.gd`, `src/core/sim/sim_state.gd` ; test `tests/core/test_arrival_on_land.gd`.

- [x] Tests : `test_arrivée_noyée_se_replace_sur_la_terre_la_plus_proche` ; `test_aventurier_sur_l_eau_replacé_sur_la_terre` (un en ligne sur une case creusée) ; `test_annuler_le_creusage_ne_déplace_pas_l_arrivée_au_hasard` (l'arrivée reste là où elle a été replacée).
- [x] Échec, code (sur `height_changed` au lâcher : `NavGrid.nearest_free`), suite verte. Commit `feat: arrivée et aventuriers toujours sur la terre`.

### Task 9: Sauvegarde, format 8, et anciens mondes

**Fichiers :** modifier `src/core/world_serializer.gd` ; créer `src/core/water/legacy_water.gd` (migration) ; retirer `src/core/traces/water_chunk.gd` et `water_brush.gd` et leurs usages ; tests `tests/core/test_save_islands.gd`, `tests/core/test_save_traces.gd` (adapté).

**Interfaces :** `height/<x>_<y>.png` (L8) ; `world.json` : `water_choices: [{ancre, type, couleur}]`, tracés : `couleur`. `LegacyWater.migrate(world, lakes: Dictionary)` : `LAND` là où la somme des poids peints de tous les calques (cachés compris) dépasse la moitié, sinon `OCEAN` ; puis `h ← min(h, SEA − 1 − couverture × 80)` pour chaque lac, et un choix `lac / eau_calme` par étendue ainsi creusée.

- [x] Tests : `test_hauteur_et_choix_rechargés_à_l_identique` ; `test_couleur_de_rivière_sauvée` ; `test_monde_format_7_terre_là_où_c_est_peint` ; `test_monde_format_7_lac_devient_lac_creusé` ; `test_calque_caché_compte_pour_la_terre` ; `test_ardoise_nue_devient_océan` ; `test_format_1_se_charge`.
- [x] Échec, code, suite verte. Commit `feat: sauvegarde des îles, format 8`.

### Task 10: Le sable sous les sols

**Fichiers :** modifier `src/view/compositor/chunk_compositor.gd`, `composite_plan.gd`, `src/view/shaders/layer_composite.gdshader`, `src/core/layers/layer_math.gd` (fond `sable_fin` au lieu de l'ardoise) ; retirer la grille fine de l'ardoise ; test `tests/view/test_sand_base.gd`.

**Interfaces :** le compositeur reçoit la texture de hauteur du bloc (uniforme `height_tex`) ; chaque sol peint est multiplié par `smoothstep(134, 148, h)`.

- [x] Tests : `test_fond_du_composite_est_le_sable` ; `test_texture_de_hauteur_passée_au_compositeur` ; `test_hauteur_modifiée_rafraîchit_le_bloc` ; `test_grille_g_toujours_disponible`.
- [x] Capture `--demo-iles` (tâche 13) plus tard ; ici, capture `--demo-adventurers` : la terre générée ne change pas à l'œil.
- [x] Suite verte. Commit `feat: le sable sous les sols`.

### Task 11: L'eau à l'écran

**Fichiers :** réécrire `src/view/traces/water_view.gd`, `water_raster.gd`, `src/view/shaders/water.gdshader` ; créer `src/view/water/water_table.gd`, `src/view/water/marsh_dressing.gd` ; modifier `src/view/world_view.gd` ; test `tests/view/test_water_view.gd` (réécrit).

**Interfaces :**
- `WaterRaster.BORDER := 12` ; `static height(world, space, c) -> Image` (RG8 (256 + 24)² : R hauteur, creux des rivières compris ; G indice d'étendue, rivières sur leur propre indice) ; `static flow(space, c) -> Image` (RG8, direction du courant encodée `0,5 + 0,5 × d`).
- `WaterTable` : `texture() -> ImageTexture` (256×1 RGBA8 : R indice de type, G indice de couleur, B sélection), `rebuild(bodies: WaterBodies, space: TraceSpace)`, `set_selected(id: int)`.
- `MarshDressing` (`Node2D` par bloc, `_draw()` une fois) : nénuphars, fleurs, touffes de roseaux, placés par hachage des cases de marais (fréquences de `ile.js`).
- Shader : couleurs du catalogue en uniformes (tableaux de 5), effets de l'ADR-0022 §5 repris de `ile.js` (crêtes de la mer, écume, éclats ; reflet des rives, risées, rides, ronds du lac ; algues du marais ; traînées, eau vive, flocons et feuilles de la rivière). Ordre : composite → usure → eau → chemins → ponts → décor.

- [x] Tests : `test_un_sprite_par_bloc_débloqué` ; `test_bordure_prise_au_voisin` ; `test_rivière_écrit_son_creux_et_son_indice` ; `test_courant_suit_le_tracé` ; `test_table_suit_le_choix_du_joueur` ; `test_sélection_dans_la_table` ; `test_marais_a_ses_nénuphars_au_même_endroit_après_rechargement` ; `test_eau_sous_les_chemins`.
- [x] Captures `--demo-iles --screenshot=...` à trois zooms, regardées contre la planche « Les types et les couleurs » : on reconnaît chaque type sans son nom ; côte sans escalier ni couture entre blocs.
- [x] Suite verte. Commit `feat: affichage de l'océan et des types d'eau`.

### Task 12: Les outils dans l'interface

**Fichiers :** modifier `src/view/ui/editor_ui.gd` (`Tool.LAKE` devient `Tool.WATER`, libellé « Eau »), `tool_settings.gd`, `tool_rail.gd`, `icons.gd`, `src/view/world_view.gd` (saisie, éclairage de la sélection) ; créer `src/view/ui/water_panel.gd` ; test `tests/view/test_water_tools.gd`.

**Interfaces :** consomme `begin_dig / dig_to / end_dig`, `water_body_at`, `set_water_type`, `set_water_colour`, `BrushSettings.rise_speed`, `set_trace_colour`.

- [x] Tests : `test_pinceau_a_vitesse_de_montée_et_bandeau_des_étapes` (textes exacts) ; `test_outil_eau_modes_creuser_et_choisir` ; `test_clic_en_mode_choisir_ouvre_le_panneau_de_l_étendue` (titre « Lac choisi · toute l'étendue ») ; `test_choisir_un_type_appelle_la_session` ; `test_cinq_couleurs_en_liste` ; `test_échap_ne_choisit_plus_rien` ; `test_clic_sur_la_terre_ne_choisit_rien` ; `test_réglages_rivière_ont_la_couleur` ; `test_déblocage_propose_océan_et_généré`.
- [x] Capture `--tool=<Eau>` regardée contre `TypeEtendue.dc.html`.
- [x] Suite verte. Commit `feat: outil Eau et choix des étendues`.

### Task 13: Démos, mesures et documents

**Fichiers :** modifier `src/main.gd` (`--demo-iles`, `--bench-iles`), `docs/adr/2026-12-10-0022-…md` (mesures), `docs/specs/roadmap/README.md` et `docs/specs/README.md` (« En vérification »), `AGENTS.md` (état, options, suite), mémoire du projet, carte Notion « Water System and Island » (statut, branche, notes).

- [x] `--demo-iles` : 4 × 4 blocs, une grande île, un lac, un marais, une rivière qui va à la mer, 8 aventuriers.
- [x] `--bench-iles` : temps d'une image (16 blocs d'eau au dézoom maximum), d'un pas de pinceau de hauteur (taille maximale), d'un recalcul des étendues ; résultats notés dans l'ADR-0022 §10. Si l'image dépasse le budget de l'ADR-0006, couper les effets fins sous un zoom, comme prévu par l'ADR.
- [x] Captures finales regardées ; suite complète verte ; commit `docs: palier eau et îles en vérification`.

---

## Écarts au plan (2026-12-12)

- **Tâches 3 à 6, 8 et 9 écrites ensemble** : retirer `WaterChunk` et `WaterBrush` touchait d'un coup la session, la navigation, la sauvegarde et les tests. Elles tiennent en un seul commit, après une suite verte.
- **Modèle `TERRE`** ajouté pour les tests et les démos de debug (terre ferme sans calque).
- **Tâche 7** : la carte par défaut est cuite par `tools/example_map.js` dans `data/example_map/`, pour être fidèle à l'image validée.
- **Tâche 10** : le sable est posé par le shader du sol et non par le composite ; les tests portent sur la texture de hauteur partagée (`test_sand_base.gd`).
- **Tâche 11** : trois textures au lieu d'une RG8 et d'une table globale.
- **Tâche 12** : noms de tests un peu différents (`tests/view/test_water_tools.gd`). L'icône de l'outil Eau est faite de vagues. La bascule « Retirer » de l'ancien lac disparaît : on rebouche avec le Pinceau.
- **Tâche 13** : `--demo-iles` est la carte par défaut avec 8 aventuriers, puisqu'elle contient déjà tout ce que la démo devait montrer. `--pick-water=x,y` choisit une eau pour les captures.

Le détail technique est dans l'ADR-0022, « Mises à jour ».
