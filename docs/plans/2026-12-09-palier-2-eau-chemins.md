# Plan — Palier 2 · eau et chemins (2026-12-09)

> **Pour l'exécution :** suivre `superpowers:executing-plans` (ou `subagent-driven-development`), tâche par tâche, en TDD : un test qui échoue, le code, la suite verte, un commit par tâche (en français, préfixé, fichiers ajoutés un par un).

**But :** tracer des rivières et des chemins, peindre des lacs, avec ponts et décor dégagé ; l'eau arrête les aventuriers ; des sentiers naturels naissent de leurs pas et les attirent, sans file indienne.

**Architecture :** les tracés sont des objets par calque (`TraceSet`), échantillonnés par `TraceGeometry` ; les lacs sont une couverture L8 par bloc et par calque ; `TraceSpace` indexe tout cela pour la session, la navigation et la simulation. L'usure (`WearMap`) vit dans `SimState`, avec une décroissance paresseuse. L'eau s'affiche par bloc depuis une texture de couverture (rivières rastérisées + lacs), les chemins en bandes de triangles, l'usure en calque « terre tassée ».

**Technique :** Godot 4.7.2, GDScript, rendu Compatibility, lanceur de tests maison (`./run_tests.sh`).

**Spec :** [`docs/specs/world/README.md#eau-et-chemins-palier-2`](../specs/world/README.md#eau-et-chemins-palier-2), avec les ajouts aux specs [aventuriers](../specs/aventuriers/README.md#se-déplacer), [interface](../specs/interface/README.md) et [debug](../specs/debug/README.md). **ADR :** [ADR-0020](../adr/2026-12-09-0020-eau-chemins-et-sentiers-naturels.md). **Maquettes :** `docs/maquettes/eau-chemins/` (le code de dessin `eau.js` sert de référence pour les couleurs). Branche `palier-2-eau-chemins`, tirée de `main`.

## Contraintes communes

- Textes affichés en français, exactement ceux de la spec : « Pas de décor sur l'eau ni sur un chemin. », « Nouvelle rivière », « Nouveau chemin », « Supprimer la rivière », « Supprimer le chemin », « Retirer ce point », « Largeur ici », « Dégager le décor », « Sorte de chemin », « Route », « Sentier », « Peindre », « Retirer », « Sentiers naturels », « Montrer l'usure ».
- Largeurs (unités du monde) : rivière 20 / 48 / 160, route 24 / 36 / 60, sentier 8 / 14 / 24 (min / défaut / max).
- Coûts de navigation : herbe 1 ; route 0,45 ; sentier tracé 0,6 ; usure `1 − 0,5 · smoothstep(0,1, 0,7, u)`.
- Usure : cases de 8 unités (128² par bloc), décroissance `exp(−Δt / τ)`, `τ` de départ = 3 jours de jeu (4 320 minutes).
- `format_version` 7 ; les formats 1 à 6 se chargent toujours.
- Les calques cachés **comptent** pour la navigation et le refus du décor, **ne se dessinent pas**.
- Le monde n'est pas modifié par l'affichage (ADR-0002) ; toute édition passe par une commande (ADR-0007).

## Points d'attention pour la relecture

Cas que la spec implique sans les nommer ; chacun a son test dans la tâche indiquée.

1. **Un tracé qui passe sur un bloc verrouillé** : rien n'y est dessiné, rien n'y bloque, et tout apparaît au déblocage (tâches 10 et 12).
2. **Un chemin qui croise deux fois la même rivière** reçoit deux ponts ; un chemin qui passe sous un lac n'en reçoit aucun (tâche 4).
3. **Un aventurier debout là où l'on trace une rivière** est poussé sur une case libre et ne reste jamais dans l'eau (tâche 11).
4. **Annuler un glissement qui a dégagé du décor sur deux calques** remet le tracé et tout le décor, en un seul Ctrl+Z (tâche 6).
5. **Supprimer ou fusionner un calque qui porte des tracés** : les ponts, l'eau et la navigation suivent ; fusionner garde les tracés (tâches 3 et 10).

---

### Task 1: Le catalogue des tracés

**Fichiers :** créer `data/trace_types.json`, `src/core/traces/trace_type_def.gd`, `src/core/traces/trace_type_registry.gd` ; test `tests/core/test_trace_types.gd`.

**Interfaces :**
- Produit : `TraceTypeRegistry.DEFAULT_PATH`, `load_from_file(path) -> PackedStringArray` (erreurs), `get_def(id) -> TraceTypeDef`, `ids() -> PackedStringArray` ; `TraceTypeDef` : `id`, `name`, `famille` (`"eau"`/`"chemin"`), `largeur_min`, `largeur_defaut`, `largeur_max`, `pont` (`""`, `"pierre"`, `"planches"`), `cout`, `ornieres: bool`, `couleurs: Dictionary`.

- [ ] Tests : `test_trois_sortes_dans_l_ordre` (`ids() == ["riviere", "route", "sentier"]`) ; `test_largeurs_de_la_spec` (les neuf valeurs des contraintes) ; `test_ponts_et_couts` (rivière : pont `""`, famille `"eau"` ; route : `"pierre"`, coût 0,45, ornières ; sentier : `"planches"`, coût 0,6, sans ornières) ; `test_fichier_invalide_donne_une_erreur` (largeur min > max).
- [ ] Code : le registre sur le modèle de `DecorTypeRegistry`. Couleurs reprises de `eau.js` (eau bord `#607870`, milieu `#3a585c`, fond `#1c303e`, berge `#54483a` ; route `#7d6a51`, ornière `#5e4f3b` ; sentier `#8a7a5a`).
- [ ] Suite verte, commit `feat: catalogue des tracés`.

### Task 2: Le tracé et sa géométrie

**Fichiers :** créer `src/core/traces/trace_point.gd`, `src/core/traces/trace.gd`, `src/core/traces/trace_geometry.gd` ; test `tests/core/test_trace_geometry.gd`.

**Interfaces :**
- Produit : `TracePoint` (`pos: Vector2`, `handle: Vector2`, `width: float`, `copy()`) ; `Trace` (`id: int`, `type_id: String`, `points: Array[TracePoint]`, `copy()`, `is_equal(other)`, `to_array() -> Array` / `static from_array(id, type_id, a: Array) -> Trace` au format `[[x, y, hx, hy, largeur], …]`) ; `TraceGeometry` (statique) : `STEP := 8.0`, `sample(t: Trace) -> TraceSamples` avec `TraceSamples.pos: PackedVector2Array`, `width: PackedFloat32Array`, `normal: PackedVector2Array`, `length_at: PackedFloat32Array` ; `bounds(t: Trace) -> Rect2` (élargie de la demi-largeur max) ; `distance(s: TraceSamples, p: Vector2) -> Vector2` (x = distance au milieu, y = largeur locale) ; `nearest_index(s, p) -> int` ; `split_at(t: Trace, segment: int, u: float) -> Trace` (de Casteljau, rend une copie avec un point de plus).

- [ ] Tests : `test_deux_points_droits_donnent_un_segment` (poignées nulles : échantillons alignés, espacés d'au plus 8) ; `test_largeur_varie_en_douceur` (20 → 60 : monotone, 40 au milieu) ; `test_distance_et_largeur_locale` ; `test_un_seul_point_n_a_pas_de_geometrie` (`sample` rend 0 échantillon, `bounds` vide) ; `test_inserer_un_point_ne_change_pas_la_courbe` (échantillons avant/après à moins de 0,5 unité) ; `test_aller_retour_tableau`.
- [ ] Code : Bézier cubique `(P_i, P_i + h_i, P_{i+1} − h_{i+1}, P_{i+1})`, nombre d'échantillons par segment = `ceil(longueur approchée / STEP)`, largeur en smoothstep (ADR-0020 §2).
- [ ] Suite verte, commit `feat: tracés et géométrie des courbes`.

### Task 3: Les tracés dans les calques

**Fichiers :** créer `src/core/traces/trace_set.gd` ; modifier `src/core/layers/layer_data.gd`, `src/core/world_data.gd`, `src/core/world_session.gd` (fusion, duplication, suppression de calque) ; test `tests/core/test_trace_layers.gd`.

**Interfaces :**
- Consomme : `Trace`, `TraceGeometry.bounds`.
- Produit : `TraceSet` (`add`, `remove(id) -> Trace`, `get_trace(id)`, `all() -> Array[Trace]`, `in_chunk(c: Vector2i) -> Array[Trace]`, `count()`) ; `LayerData.traces`, `add_trace(t)`, `remove_trace(id) -> Trace`, `replace_trace(t)`, signal `trace_changed(id: int)` ; `WorldData.new_trace_id()`, `reserve_trace_ids(max_id)`, signal `layer_trace_changed(layer_id: int, id: int)`.

- [ ] Tests : `test_index_par_bloc_suit_un_tracé_modifié` ; `test_signal_relayé_par_le_monde` ; `test_identifiants_jamais_réutilisés` ; `test_dupliquer_un_calque_copie_ses_tracés_sous_de_nouveaux_ids` ; `test_fusionner_vers_le_bas_garde_les_tracés` puis annuler la fusion les rend au calque d'origine ; `test_supprimer_un_calque_émet_layers_changed_et_ses_tracés_disparaissent_de_l_index`.
- [ ] Code : comme `DecorSet` (ADR-0015 §1), index par bloc de la boîte englobante.
- [ ] Suite verte, commit `feat: tracés par calque`.

### Task 4: Les ponts et l'index commun

**Fichiers :** créer `src/core/traces/bridge.gd`, `src/core/traces/trace_space.gd` ; modifier `trace_geometry.gd` ; test `tests/core/test_trace_space.gd`.

**Interfaces :**
- Consomme : tâches 1 à 3 ; `LayerData.get_water(c)` de la tâche 5 (rend `null` avant elle : la tâche 5 complète les tests sur les lacs).
- Produit : `Bridge` (`pos`, `angle`, `length`, `width`, `style`) ; `TraceGeometry.bridges(path: Trace, river: Trace, registry) -> Array[Bridge]` ; `TraceSpace.bind(world, registry)`, `water_at(p: Vector2) -> bool`, `path_at(p: Vector2) -> TraceTypeDef` (ou `null`), `on_bridge(p) -> Bridge`, `bridges() -> Array[Bridge]`, `blocks_decor(p: Vector2, radius: float) -> bool`, `traces_near(rect: Rect2) -> Array[Trace]`, signal `changed(rect: Rect2)`.

- [ ] Tests : `test_route_sur_rivière_un_pont_de_pierre_dans_le_sens_de_la_route` (angle, style, longueur = (largeur + 30) / |sin|, plafonnée à 3 × largeur) ; `test_sentier_passerelle_de_planches` ; `test_deux_croisements_deux_ponts` (point d'attention 2) ; `test_pas_de_pont_entre_deux_chemins_ni_deux_rivières` ; `test_calque_caché_compte_toujours` ; `test_blocks_decor_sur_l_eau_un_chemin_un_pont_mais_pas_à_côté` ; `test_changed_émis_avec_l_ancienne_et_la_nouvelle_boîte`.
- [ ] Code : intersections segment × segment des polylignes échantillonnées ; les ponts sont recalculés pour les tracés dont la boîte touche la zone changée.
- [ ] Suite verte, commit `feat: ponts et index des tracés`.

### Task 5: Les lacs

**Fichiers :** créer `src/core/traces/water_chunk.gd`, `src/core/traces/water_brush.gd`, `src/core/commands/water_edit_command.gd` ; modifier `layer_data.gd`, `world_session.gd`, `trace_space.gd` ; test `tests/core/test_lakes.gd`.

**Interfaces :**
- Produit : `WaterChunk` (Image L8 256², `coverage_at(local: Vector2) -> float`, `is_empty()`, `bytes()`/`set_bytes()`) ; `LayerData.get_water(c)`, `set_water(c, w)` (et signal `chunk_water_changed(c)`, relayé par `WorldData.layer_water_changed(layer_id, c)`) ; session `begin_water_stroke(size: float, erase: bool)`, `water_stroke_to(p: Vector2)`, `end_water_stroke()` ; `WaterEditCommand(layer, chunks_before: Dictionary, chunks_after: Dictionary)`.

- [ ] Tests : `test_un_coup_de_pinceau_couvre_un_disque_doux` (centre 255, bord en fondu, hors du disque 0) ; `test_retirer_diminue_la_couverture` ; `test_deux_coups_qui_se_touchent_un_seul_lac` (`water_at` vrai entre les deux) ; `test_un_coup_à_cheval_sur_deux_blocs_les_modifie_tous_les_deux` ; `test_rien_sur_un_bloc_verrouillé` ; `test_calque_caché_ou_verrouillé_refuse` (messages existants) ; `test_un_seul_annuler_par_coup_de_pinceau` ; `test_water_at_au_dessus_de_la_moitié`.
- [ ] Code : segments du trait comme `GroundBrush` (ADR-0011), disque à bord doux (smoothstep sur le dernier quart du rayon).
- [ ] Suite verte, commit `feat: lacs peints au pinceau`.

### Task 6: Éditer un tracé, dégager le décor, annuler

**Fichiers :** créer `src/core/commands/trace_edit_command.gd`, `src/core/traces/decor_clearing.gd` ; modifier `world_session.gd` ; test `tests/core/test_trace_editing.gd`.

**Interfaces :**
- Consomme : tâches 2 à 5, `DecorEditCommand`, `CompositeCommand`.
- Produit (session) : `clear_decor := true` ; `new_trace(type_id: String, p: Vector2) -> int` (crée un tracé d'un point, le choisit) ; `add_trace_point(id, p) -> int` (index du point ajouté ; poignée = 0,3 × (p − dernier point), et le dernier point reçoit la même poignée s'il n'en avait pas) ; `insert_trace_point(id, p) -> int` ; `remove_trace_point(id, index) -> bool` (refuse sous 2 points) ; `delete_trace(id)` ; `set_trace_type(id, type_id)` (largeurs ramenées dans les bornes) ; glissement : `begin_trace_drag(id, index, part: int)` avec `part` ∈ `TraceDrag.POINT`, `HANDLE_OUT`, `HANDLE_IN`, `WIDTH`, puis `trace_drag_to(p: Vector2)`, `end_trace_drag()` ; `decor_preview_cleared() -> Dictionary` (id → true, lu par l'affichage) ; signal `trace_selection_changed`. `DecorClearing.collect(world, space, trace_or_rect) -> Dictionary` (layer_id → `Array[DecorItem]`).

- [ ] Tests : `test_clics_successifs_posent_des_points` ; `test_glisser_un_point_modifie_en_direct_puis_un_seul_annuler` ; `test_largeur_bornée_par_la_sorte` ; `test_poignée_de_courbure_entrante_opposée` ; `test_dégager_retire_le_décor_de_tous_les_calques_sous_le_tracé` ; `test_dégager_désactivé_garde_le_décor` ; `test_pendant_le_glissement_le_décor_est_seulement_masqué` ; `test_annuler_remet_tracé_et_décor_sur_deux_calques` (point d'attention 4) ; `test_retirer_sous_deux_points_refusé` ; `test_changer_de_sorte_change_le_tracé_choisi` ; `test_calque_verrouillé_refuse`.
- [ ] Code : une seule `CompositeCommand` par geste (ADR-0020 §3), intitulés « Tracer une rivière », « Tracer un chemin », « Modifier un tracé », « Supprimer un tracé ».
- [ ] Suite verte, commit `feat: édition des tracés et décor dégagé`.

### Task 7: Pas de décor sur l'eau ni sur les chemins

**Fichiers :** modifier `world_session.gd` (`place_decor`, pinceau de décor), `src/core/decor/decor_brush.gd`, `src/core/decor/decor_generator.gd` ; test `tests/core/test_decor_on_water.gd`.

**Interfaces :** consomme `TraceSpace.blocks_decor(p, radius)` ; produit `WorldSession.MSG_DECOR_ON_WATER := "Pas de décor sur l'eau ni sur un chemin."`.

- [ ] Tests : `test_poser_sur_l_eau_refusé_avec_le_message` ; `test_poser_sur_un_pont_refusé` ; `test_pinceau_de_décor_saute_l_eau_et_les_chemins` ; `test_génération_évite_l_eau` ; `test_chemin_peint_au_pinceau_reçoit_toujours_du_décor`.
- [ ] Suite verte, commit `feat: le décor évite l'eau et les chemins`.

### Task 8: L'usure

**Fichiers :** créer `src/core/sim/wear_map.gd`, `src/core/commands/wear_edit_command.gd` ; modifier `src/core/sim/sim_state.gd`, `src/core/sim/sim_tuning.gd`, `world_session.gd` (gomme : puce « Sentiers naturels ») ; test `tests/core/test_wear_map.gd`.

**Interfaces :**
- Produit : `WearMap.CELL := 8.0`, `PER_CHUNK := 128` ; `value_at(p: Vector2, now: float) -> float` ; `deposit(p: Vector2, amount: float, now: float)` (½ sur les quatre voisines) ; `chunk_values(c: Vector2i, now: float) -> PackedByteArray` (128², pour l'affichage et la sauvegarde) ; `load_chunk(c, bytes, now)` ; `worn_cells() -> Array[Vector2i]` ; `erase_disc(center, radius, strength, now) -> Dictionary` (avant/après pour la commande) ; signal `chunk_worn(c: Vector2i)`. `SimTuning.WEAR_TAU := 4320.0`, `WEAR_PER_UNIT`, `WEAR_FORGET := 0.01`. `SimState.wear: WearMap`.

- [ ] Tests : `test_dépôt_puis_décroissance_paresseuse` (après τ minutes, valeur × e⁻¹ à 1e-4 près, sans aucun appel entre les deux) ; `test_plafond_à_1` ; `test_voisines_reçoivent_la_moitié` ; `test_case_oubliée_sous_le_seuil` ; `test_bloc_créé_au_premier_pas_seulement` ; `test_gomme_efface_et_s_annule` ; `test_chunk_values_cuit_la_valeur_à_now`.
- [ ] Suite verte, commit `feat: carte d'usure du sol`.

### Task 9: Sauvegarde, format 7

**Fichiers :** modifier `src/core/world_serializer.gd`, `src/core/world_session.gd` ; test `tests/core/test_save_traces.gd`.

**Interfaces :** consomme `Trace.to_array/from_array`, `WaterChunk`, `WearMap.chunk_values/load_chunk`.

- [ ] Tests : `test_aller_retour_tracés_lacs_usure_à_l_identique` (usure à 1/255 près, `next_trace_id` gardé) ; `test_monde_format_6_s_ouvre_sans_eau_ni_usure` (fixture d'un monde v6 écrit par le test) ; `test_sorte_inconnue_ignorée_avec_un_avertissement` ; `test_fichiers_d_eau_et_d_usure_retirés_quand_vides`.
- [ ] Code : ADR-0020 §7.
- [ ] Suite verte, commit `feat: sauvegarde des tracés, des lacs et de l'usure (format 7)`.

### Task 10: La navigation pondérée

**Fichiers :** modifier `src/core/sim/nav_grid.gd`, `src/core/sim/simulation.gd` (passage de `TraceSpace` et `WearMap`) ; test `tests/core/test_nav_water.gd`.

**Interfaces :**
- Consomme : `TraceSpace` (tâche 4), `WearMap` (tâche 8).
- Produit : `NavGrid.bind(world, registry, space: TraceSpace, wear: WearMap)` ; `weight_at(p: Vector2) -> float` ; `segment_clear(a, b, max_weight := INF) -> bool` ; `refresh_wear(now: float)` (appelé chaque heure de jeu par la simulation) ; `wear_stepped(p: Vector2, now: float)`.

- [ ] Tests : `test_l_eau_d_une_rivière_est_pleine` ; `test_un_lac_est_plein_au_dessus_de_la_moitié` ; `test_le_tablier_d_un_pont_est_libre` ; `test_le_chemin_passe_par_le_pont` (deux rives : le chemin trouvé touche le pont) ; `test_calque_caché_bloque_toujours` ; `test_route_moins_chère_que_l_herbe` ; `test_petit_détour_par_la_route_mais_pas_un_grand` (route parallèle à 40 unités : prise ; à 400 : ignorée) ; `test_tirer_au_cordeau_ne_coupe_pas_à_travers_l_herbe` ; `test_usure_rend_moins_cher_et_repousse` ; `test_tracé_sur_bloc_verrouillé_ne_bloque_rien_puis_bloque_au_déblocage` (point d'attention 1) ; `test_supprimer_le_calque_libère_l_eau` (point d'attention 5).
- [ ] Code : ADR-0020 §5 ; les cases d'un tracé ou d'un lac modifié sont recalculées sur `TraceSpace.changed(rect)`.
- [ ] Suite verte, commit `feat: l'eau arrête les aventuriers, les chemins les attirent`.

### Task 11: Marcher sans file indienne, user le sol

**Fichiers :** modifier `src/core/sim/simulation.gd`, `src/core/sim/adventurer.gd` (état de session : `lane`, `lane_phase`), `src/core/sim/sim_tuning.gd` ; test `tests/core/test_walking_lanes.gd`.

**Interfaces :** produit `SimTuning.LANE_FREE := 6.0`, `LANE_ON_PATH := 0.7`, `SEPARATION := 14.0`, `SEPARATION_CELL := 32.0`.

- [ ] Tests : `test_deux_aventuriers_sur_le_même_trajet_ne_se_superposent_pas` (sur 200 pas, distance médiane entre eux ≥ 6) ; `test_écart_reste_sur_le_chemin` (sur une route, toujours à moins de la demi-largeur) ; `test_écart_jamais_dans_une_case_pleine` ; `test_personne_ne_reste_dans_l_eau_tracée_sous_ses_pieds` (point d'attention 3) ; `test_marcher_dépose_de_l_usure_mais_pas_sur_une_route_ni_un_pont` ; `test_un_sentier_net_en_trois_à_cinq_jours` (deux lieux, un aller-retour par jour, simulation accélérée : usure au milieu du trajet ≥ 0,7 entre le jour 3 et le jour 5, et < 0,1 deux semaines après le dernier passage). Ce dernier test fixe `WEAR_PER_UNIT`.
- [ ] Code : ADR-0020 §6.
- [ ] Suite verte, commit `feat: écart propre, écartement et usure en marchant`.

### Task 12: L'affichage de l'eau

**Fichiers :** créer `src/view/traces/water_raster.gd`, `src/view/traces/water_view.gd`, `src/view/shaders/water.gdshader` ; modifier `src/view/world_view.gd` ; test `tests/view/test_water_view.gd`.

**Interfaces :**
- Consomme : `TraceSpace`, `WaterChunk`, couleurs du catalogue.
- Produit : `WaterRaster.BORDER := 12`, `static coverage(world, space, c: Vector2i) -> Image` (L8, (256 + 2 × 12)², calques visibles seulement, rien sur les blocs verrouillés) ; `WaterView` (un `Sprite2D` par bloc mouillé, recalculé sur `TraceSpace.changed` pour les blocs de la zone).

- [ ] Tests : `test_rivière_rastérisée_couvre_sa_largeur` (texel au milieu 255, à largeur/2 + 8 unités 0) ; `test_bordure_prise_au_bloc_voisin` ; `test_calque_caché_non_dessiné` ; `test_bloc_verrouillé_rien` ; `test_seuls_les_blocs_de_la_zone_changée_sont_recalculés` (compteur de rastérisations).
- [ ] Code : shader selon ADR-0020 §4.4 (deux anneaux de 8 échantillons, ~16 et ~40 unités ; couleurs bord / milieu / fond ; berge ; reflets).
- [ ] Capture `--demo-water --screenshot=...` regardée : eau sourde, berge, raccord rivière-lac sans joint.
- [ ] Suite verte, commit `feat: affichage de l'eau`.

### Task 13: L'affichage des chemins et des ponts

**Fichiers :** créer `src/view/traces/trace_mesh.gd`, `src/view/traces/paths_view.gd`, `src/view/traces/bridges_view.gd`, `src/view/shaders/path.gdshader` ; modifier `world_view.gd` ; test `tests/view/test_paths_view.gd`.

**Interfaces :** produit `TraceMesh.strip(samples: TraceSamples, widen: float) -> ArrayMesh` (UV.x de −1 à 1, UV.y = distance le long) ; `PathsView` (deux passes : bords puis cœurs) ; `BridgesView` (dessin par code de `TraceSpace.bridges()`).

- [ ] Tests : `test_bande_a_deux_sommets_par_échantillon_et_uv_en_travers` ; `test_tous_les_bords_sous_tous_les_cœurs` (ordre des nœuds) ; `test_un_pont_dessiné_par_croisement` ; `test_tracé_modifié_seul_reconstruit`.
- [ ] Capture `--demo-water` : on reproduit la rivière, le pont et la route de la maquette v2 ; carrefour fondu.
- [ ] Suite verte, commit `feat: affichage des chemins et des ponts`.

### Task 14: L'affichage de l'usure

**Fichiers :** créer `src/view/traces/wear_view.gd`, `src/view/shaders/wear.gdshader` ; modifier `world_view.gd`, `src/view/ui/debug/debug_actions.gd` (interrupteur « Montrer l'usure ») ; test `tests/view/test_wear_view.gd`.

**Interfaces :** produit `WearView.show_heat: bool` ; recuit d'un bloc au plus une fois par seconde réelle après `chunk_worn`, une fois par heure de jeu sinon, quatre blocs par image au plus.

- [ ] Tests : `test_un_bloc_usé_a_son_sprite` ; `test_recuit_limité_à_quatre_blocs_par_image` ; `test_montrer_l_usure_bascule_l_uniforme` ; `test_action_de_debug_présente_en_mode_dev`.
- [ ] Capture `--demo-trails --advance-sim=...` : des sentiers aux bords irréguliers, comme la planche.
- [ ] Suite verte, commit `feat: affichage des sentiers naturels`.

### Task 15: Les outils dans l'interface

**Fichiers :** modifier `src/view/ui/tool_rail.gd`, `src/view/ui/tool_settings.gd`, `src/view/ui/icons.gd` (icônes Keyline pour Rivière, Lac, Chemin, ou tracées comme sur la maquette si Keyline n'en a pas), `src/view/ui/editor_ui.gd`, `src/view/world_view.gd` (saisie) ; créer `src/view/traces/trace_handles.gd` (poignées, au style de la maquette) ; test `tests/view/test_trace_tools.gd`.

**Interfaces :** consomme l'API de session de la tâche 6 et le pinceau de lac de la tâche 5.

- [ ] Tests : `test_rail_range_rivière_lac_chemin_entre_sols_et_décor` ; `test_réglages_de_chaque_outil` (textes de la spec, tableau de l'interface) ; `test_clic_ajoute_un_point_échap_désélectionne` ; `test_suppr_retire_le_point_choisi` ; `test_glisser_une_poignée_appelle_la_session` ; `test_clic_sur_le_tracé_insère_un_point` ; `test_barre_des_gestes_selon_l_outil` ; `test_gomme_a_la_puce_sentiers_naturels`.
- [ ] Capture `--tool=riviere` regardée contre `Main.dc.html`.
- [ ] Suite verte, commit `feat: outils Rivière, Lac et Chemin`.

### Task 16: Démos, mesures et documents

**Fichiers :** modifier `src/main.gd` (`--demo-water`, `--demo-trails`, `--bench-traces`), `docs/adr/2026-12-09-0020-…md` (mesures), `docs/specs/roadmap/README.md` et `docs/specs/README.md` (« En vérification »), `AGENTS.md` (état, options, suite).

- [ ] `--bench-traces` : glissement d'une poignée sur 50 tracés et 300 aventuriers en marche ; noter les temps dans l'ADR. Si la rastérisation de l'eau dépasse le budget d'une image, le noter comme suite (ADR-0020, Conséquences).
- [ ] Captures finales de `--demo-water` et `--demo-trails`, regardées.
- [ ] Suite complète verte et propre (pas de « RID leaked »).
- [ ] Commit `docs: palier 2 en vérification`.
