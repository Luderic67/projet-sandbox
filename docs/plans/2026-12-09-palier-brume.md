# Palier Bordure du monde (brume) : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** le vide autour du monde devient un fond sombre semé de points pâles, dont quelques-uns s'allument très discrètement près du terrain. La souris allume les points en halo. Une brume froide en nappes entoure le terrain et en efface le bord, avec les aventuriers et le décor qui s'y fondent. Des ombres de nuages passent sur le terrain. Le pinceau devient un anneau lumineux. Le contour de déblocage est arrondi et porte la pastille « Débloquer ce bloc ».

**Architecture :** trois shaders `canvas_item` sur le rectangle du monde (le fond du vide, la nappe de devant, les nuages), qui lisent un masque des blocs de 16 × 16 pixels. Deux petits nœuds de dessin pour le contour de déblocage et l'anneau du pinceau. Rien dans `src/core/`, rien de sauvegardé.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/bordure/README.md](../specs/bordure/README.md) ;
- [ADR-0021](../adr/2026-12-09-0021-bordure-du-monde-brume-et-points.md) ;
- maquettes : [toile](https://claude.ai/artifact/4StjARsMgcjeE72u1KQvds), sources dans `docs/maquettes/brume/`. Référence : **7 · Points qui s'allument autour du terrain**, et les idées **8**, **11** et **14**.

**Branche :** `palier-brume`, partie de `main`. Le palier 2 (eau et chemins) avance en parallèle sur sa branche ; aucun fichier en commun n'est prévu, sauf `src/main.gd` (une option de démo et une de mesure) et `src/view/world_view.gd`.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**.
- **Points du vide** : partout, même intensité à toute distance du terrain (précision de l'utilisateur, 2026-12-10) ; seuls les points qui s'allument dépendent de la distance.
- **Couleurs** (des maquettes) : fond près du bord `#1b1f23`, puis `#0c0e11`, loin `#040506` ; points `#cdcbc4` à 30 % d'opacité au plus ; halo et points allumés `#eef2f6`, lueur `rgba(190,215,240,.45)` ; brume `rgb(0.60, 0.67, 0.76)` ; ombres de nuages `#07090c` à 18 % au plus ; anneau du pinceau `#f0f4f8`.
- **Tailles** : points de 1,5 px de rayon à l'écran ; halo de 230 px de rayon à l'écran ; un point allumé atteint la moitié de l'éclat d'un point du halo ; probabilité qu'un point s'allume `0,35 × exp(−d / 140 px maquette)`, soit `exp(−d / 900 unités)` à l'échelle du monde, nulle au-delà de 2 blocs.
- **Textes** : « Débloquer ce bloc ».
- **Tests** en français : `tests/view/` pour l'affichage. Les shaders ne se testent pas en headless : on teste les données qu'on leur passe (uniformes, masque, ordre d'affichage), et on vérifie l'aspect par des captures.
- La suite reste verte et propre (aucun « RID leaked ») à la fin de chaque tâche. Commits en français, fichiers ajoutés un par un.

### Task 1: Le masque des blocs

**Fichiers :**
- Créer : `src/view/border/border_mask.gd`.
- Tests : `tests/view/test_border_mask.gd`.

**Interfaces :**
- Produit : `BorderMask` (`RefCounted`) : `bind(world: WorldData)`, `texture() -> ImageTexture` (R8, `MAX_CHUNKS × MAX_CHUNKS`), `value_at(c: Vector2i) -> int` (0 ou 255, pour les tests), signal `changed`.

- [ ] **Étape 1 : tests qui échouent** : `test_masque_des_blocs_debloques_au_depart` (4 × 4 au centre à 255, le reste à 0) ; `test_masque_suit_un_deblocage` ; `test_masque_suit_un_reverrouillage` ; `test_masque_change_de_monde` (un second `bind` repart de zéro et se débranche de l'ancien monde) ; `test_texture_garde_sa_taille`.
- [ ] **Étape 2 : lancer** `TEST_FILTER=border_mask ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** : une `Image` R8, `set_pixel` sur `chunk_unlocked` / `chunk_locked`, puis `ImageTexture.update`.
- [ ] **Étape 4 : suite complète** → verte.
- [ ] **Étape 5 : commit** `feat: masque des blocs pour la bordure du monde`.

### Task 2: Le fond du vide en points

**Fichiers :**
- Créer : `src/view/shaders/border_void.gdshader` (remplace `locked_grid.gdshader`, supprimé).
- Créer : `src/view/shaders/border_common.gdshaderinc` (lecture du masque, distance signée au bord sur 5 × 5 blocs, bruit de valeur fractal).
- Modifier : `src/view/world_view.gd` (`LockedBackground` prend le nouveau shader et le masque ; `set_pointer(world_pos: Vector2, on: bool)`).
- Tests : `tests/view/test_world_view_border.gd`.

**Interfaces :**
- Produit : `WorldView.set_pointer(world_pos, on)` ; uniformes `mask`, `chunk_size`, `cell_size`, `pointer_world`, `pointer_on`, `halo_radius_px`, `enabled`.

- [ ] **Étape 1 : tests qui échouent** : `test_fond_du_vide_lit_le_masque` (l'uniforme `mask` est la texture du `BorderMask`) ; `test_pas_des_points_inchange` (`cell_size` = 128) ; `test_la_souris_passe_au_shader` ; `test_souris_hors_carte_eteint_le_halo`.
- [ ] **Étape 2 : code du shader** : fond selon la distance, points nets (`fwidth`), points vivants (hachage, période 11 à 23 s, allumés un tiers du cycle), nappe de brume du fond (4 octaves, dérive lente), halo de la souris. `enabled = false` redonne le fond seul (pour la mesure).
- [ ] **Étape 3 : code** de `set_pointer` et du branchement du masque.
- [ ] **Étape 4 : capture** `--unlock-all` désactivé, dézoom et 100 % : points nets, pas de lignes ni de liseré.
- [ ] **Étape 5 : suite complète** → verte ; **commit** `feat: le vide autour du monde en points, avec la brume du fond`.

### Task 3: La souris allume les points

**Fichiers :**
- Modifier : `src/view/ui/editor_ui.gd` (`_process` appelle `set_pointer`).
- Tests : `tests/view/test_editor_ui.gd` (ajouts).

- [ ] **Étape 1 : tests qui échouent** : `test_souris_sur_la_carte_allume_le_halo` ; `test_vue_races_eteint_le_halo` ; `test_souris_sur_un_panneau_eteint_le_halo` (la souris au-dessus du rail ou d'un panneau).
- [ ] **Étape 2 : code** : `on` est vrai seulement dans la vue Carte et quand aucun contrôle de l'interface n'est sous la souris (`get_viewport().gui_get_hovered_control() == null`).
- [ ] **Étape 3 : suite complète** → verte ; **commit** `feat: la souris allume les points du vide`.

### Task 4: La nappe de devant

**Fichiers :**
- Créer : `src/view/border/edge_fog.gd`, `src/view/shaders/border_fog.gdshader`.
- Modifier : `src/view/world_view.gd` (crée `EdgeFog` après les personnages).
- Tests : `tests/view/test_world_view_border.gd` (ajouts).

**Interfaces :**
- Produit : `EdgeFog` (`Node2D`), `bind(mask: BorderMask, rect: Rect2)`.

- [ ] **Étape 1 : tests qui échouent** : `test_brume_devant_au_dessus_des_personnages` (`z_index` 10 > 9 des personnages et 8 des aventuriers) ; `test_brume_devant_sous_les_noms` (10 < 11) ; `test_brume_devant_couvre_le_monde` ; `test_brume_devant_lit_le_meme_masque`.
- [ ] **Étape 2 : code** : bande de 250 unités à l'intérieur jusqu'à environ 1 bloc à l'extérieur, bruit qui dérive dans une autre direction que celui du fond, léger assombrissement du terrain près du bord, sortie rapide loin du bord.
- [ ] **Étape 3 : capture** `--demo-adventurers` : bord irrégulier, arbres et aventuriers au bord estompés.
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: brume au bord du terrain, devant le décor et les personnages`.

### Task 5: Les ombres de nuages

**Fichiers :**
- Créer : `src/view/border/cloud_shadows.gd`, `src/view/shaders/cloud_shadows.gdshader`.
- Modifier : `src/view/world_view.gd` (crée `CloudShadows` juste avant `EdgeFog`).
- Tests : `tests/view/test_world_view_border.gd` (ajouts).

- [ ] **Étape 1 : tests qui échouent** : `test_nuages_au_dessus_du_decor_et_des_personnages` ; `test_nuages_sous_la_brume` (dans l'arbre, `CloudShadows` vient avant `EdgeFog`, même `z_index`) ; `test_nuages_lisent_le_masque`.
- [ ] **Étape 2 : code** : taches d'environ 2 blocs, un bloc traversé en environ 60 s, 18 % d'assombrissement au plus, seulement à l'intérieur du terrain.
- [ ] **Étape 3 : suite complète** → verte ; **commit** `feat: ombres de nuages sur le terrain`.

### Task 6: Le contour de déblocage

**Fichiers :**
- Créer : `src/view/border/unlock_hover.gd`.
- Modifier : `src/view/world_view.gd` (`set_hover_chunk` pilote `UnlockHover` ; `_draw` et `HOVER_COLOR` disparaissent).
- Tests : `tests/view/test_world_view_border.gd` (ajouts).

**Interfaces :**
- Produit : `UnlockHover` (`Node2D`, `z_index` 12) : `show_chunk(c: Vector2i)`, `hide_chunk()`, `label_text() -> String`.

- [ ] **Étape 1 : tests qui échouent** : `test_contour_sur_un_bloc_debloquable` ; `test_pas_de_contour_sur_un_bloc_lointain` ; `test_pas_de_contour_sur_un_bloc_debloque` ; `test_pastille_debloquer_ce_bloc` ; `test_contour_au_dessus_de_la_brume` (12 > 10).
- [ ] **Étape 2 : code** : `StyleBoxFlat` (coins de 90 unités, bordure 1,5 px et lueur divisées par le zoom) ; pastille de verre avec l'icône `unlock` de Keyline, à l'échelle 1/zoom, centrée au-dessus du bloc.
- [ ] **Étape 3 : capture** avec `--tool=1` (outil Débloquer), souris sur un bloc voisin.
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: contour arrondi et pastille pour débloquer un bloc`.

### Task 7: L'anneau du pinceau

**Fichiers :**
- Modifier : `src/view/world_view.gd` (`BrushCursor`, `BRUSH_COLOR` remplacé).
- Tests : `tests/view/test_world_view_border.gd` (ajouts).

- [ ] **Étape 1 : tests qui échouent** : `test_anneau_du_pinceau_blanc` (couleur `#f0f4f8`) ; `test_anneau_garde_la_taille_du_pinceau` (rayon = diamètre / 2) ; `test_anneau_au_dessus_de_la_brume` (`z_index` 12).
- [ ] **Étape 2 : code** : une lueur large et transparente, puis l'anneau de 1 px, épaisseurs en pixels à l'écran.
- [ ] **Étape 3 : suite complète** → verte ; **commit** `feat: anneau lumineux pour le pinceau`.

### Task 8: Démo, mesure et vérification

**Fichiers :**
- Modifier : `src/main.gd` (`--demo-brume`, `--bench-brume`, et leur ligne dans l'en-tête), `AGENTS.md` (options, état), `docs/specs/roadmap/README.md` et `docs/specs/README.md` (« En vérification »), ADR-0021 (note avec la mesure).

- [ ] **Étape 1 : code** de `--demo-brume` : 4 × 3 blocs, forêt qui touche le bord, quelques aventuriers, caméra sur un coin du terrain.
- [ ] **Étape 2 : code** de `--bench-brume` : images par seconde au dézoom maximum, 16 puis 256 blocs, forêt de `--bench-decor`, sans vsync, bordure active puis `enabled = false`.
- [ ] **Étape 3 : mesure** ; seuil : moins de 10 % de perte. Au-delà : brume à 3 octaves, puis nuages à demi-résolution, et noter le choix dans l'ADR.
- [ ] **Étape 4 : captures** de vérification (démo à 100 % et au dézoom, outil Débloquer, pinceau) comparées à la maquette 7 et aux idées 8, 11 et 14.
- [ ] **Étape 5 : suite complète** → verte ; **commit** `docs: palier brume en vérification`.

## Écarts au plan (2026-12-10)

- Les tâches 2 et 3 sont dans un même commit, et les tâches 4 à 7 dans un autre : elles touchent toutes `world_view.gd` et le même fichier de tests. La suppression de `locked_grid.gdshader` est partie par erreur avec le commit de la tâche 1.
- Tâche 3 : pas de test « souris sur un panneau » (impossible à simuler en headless) ; à la place, `test_vue_joueurs_eteint_le_halo`.
- Tâche 6 : `test_pas_de_contour_sur_un_bloc_lointain` devient `test_pas_de_contour_hors_du_monde` (tout bloc verrouillé du monde peut être débloqué) ; ajout de `test_contour_disparait_quand_l_outil_change`.
- Tâches 4 et 8 : réglages de la brume, des points et des octaves notés dans l'ADR-0021 (mise à jour du 2026-12-10).
- Suite complète au dernier passage : 677 réussis, 1 échec de temps (`test_fusion_de_calques…`, qui passe seul) ; `test_quarante_touches_adoucir…` échoue parfois aussi (209 à 236 ms pour 200). Les deux sont dans `src/core/`, que ce palier ne touche pas ; une autre session utilisait la machine en même temps.
