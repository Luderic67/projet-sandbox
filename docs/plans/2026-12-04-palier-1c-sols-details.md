# Palier 1c — Sols et détails enrichis : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** 11 sols à l'aspect validé sur maquette, un catalogue de 22 détails peignables sur n'importe quel sol, des traces qui s'adaptent au sol, et des pas, sabots et ornières qui suivent le trait du pinceau.

**Architecture :**
- **Sols.** De nouvelles entrées dans `data/ground_types.json`, chacune avec son motif et ses réglages `marques`. Les motifs sont portés des maquettes dans `ground.gdshader`. Les anciens ids sont convertis au chargement.
- **Détails.** Chaque bloc de calque porte un `DetailChunk` : une palette d'au plus 8 ids, une image de densités et, au besoin, une image de trace. Les outils écrivent dans des emplacements de palette, plus dans des canaux fixes.
- **Combinaison.** `LayerMath` (processeur) et le shader de combinaison rapprochent les palettes de détails par tables de correspondance, comme pour les sols. Le résultat combiné passe de 3 à 5 bandes.
- **Affichage.** Le shader d'affichage reçoit, par bloc, les motifs des 8 emplacements de détails et les réglages `marques` des 8 types de sol. Il boucle sur les emplacements dans l'ordre de dessin.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/world/README.md](../specs/world/README.md), section « Sols et détails enrichis (palier 1c) » ;
- [ADR-0014](../adr/2026-12-04-0014-sols-enrichis-et-catalogue-de-details.md), qui fixe les ids, les motifs, les réglages `marques`, le stockage et le format 3 ;
- ADR [0013](../adr/2026-12-04-0013-calques-et-details.md), [0012](../adr/2026-12-04-0012-rendu-procedural-des-sols.md), [0011](../adr/2026-12-04-0011-peinture-des-sols-par-bloc.md) ;
- maquettes : `docs/maquettes/sols/*.html`. Le GLSL des fonctions listées dans l'ADR-0014 est à porter.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**. Aucune logique métier dans `src/view/`.
- **Blocs :** `256` × `256` texels, 1 texel = `4` unités.
- **Octet de détail :** inchangé (ADR-0013) : 7 bits de densité, 1 bit de répartition.
- **Palette de détails :** `8` ids au plus par bloc de calque, comme dans le résultat combiné.
- **Image de densités, en mémoire :** une seule image RGBA8 de `256` × `512`. Les lignes `0–255` portent les emplacements `0–3` (`details0`), les lignes `256–511` les emplacements `4–7` (`details1`). L'octet de l'emplacement `s` au texel `p = y × 256 + x` est `p × 4 + (s & 3) + (s >> 2) × 262144`. Elle est sauvée en deux PNG, comme le veut l'ADR.
- **Image de trace :** `256` × `256` RGBA8. R = angle (`0–2π` sur `0–255`), G = `128 + round(4 × d)` borné, B = position le long du trait modulo `64`, par pas de `0,25`, A = `255` si écrit.
- **Messages au joueur, exactement :**
  - `Ce bloc contient déjà 8 sortes de détails sur ce calque. Gommez-en une pour en peindre une nouvelle.` ;
  - `Un bloc mêle plus de 8 sortes de détails à travers ses calques : les moins présentes ne sont pas affichées.`
- **Conversion des ids de sol :** `terre` → `terre_battue`, `sable` → `sable_fin`, `boue` → `boue_retournee`, `neige` → `neige_poudreuse`.
- **Tests :** `timeout 170 ./run_tests.sh` reste vert à la fin de chaque tâche.

## Review Focus

1. **Monde 1b rechargé :** les détails (petites herbes, fleurs, cailloux) et les sols convertis doivent réapparaître au même endroit.
2. **9e sorte peinte dans un bloc :** le bloc reste intact, les autres blocs du trait sont peints, le message s'affiche une seule fois.
3. **Annuler un trait** qui a créé la palette de détails et la trace d'un bloc : tout revient comme avant, sans image vide laissée derrière.
4. **Fusion de deux calques** dont l'union des palettes de détails dépasse 8 : la fusion est refusée, comme pour les sols.
5. **Trace qui traverse la limite d'un bloc :** pas de couture visible (bordure d'un texel prise chez le voisin).

---

### Task 1: Ground types, `marques` and id migration

**Files:**
- Modify: `data/ground_types.json`, `src/core/ground_texture.gd`, `src/core/ground_type_def.gd`, `src/core/ground_type_registry.gd`
- Modify: `src/core/ground/generation_rules.gd`, `src/core/ground/terrain_generator.gd`, `src/core/templates/*`, `data/generation*.json`
- Create: `src/core/ground_marks.gd`
- Test: `tests/core/test_ground_types.gd` (ou le test du registre existant)

**Interfaces :**
- Produit : `GroundTexture.Motif` gagne `TERRE_BATTUE, TERRE_CRAQUELEE, DALLES, SABLE_RIDE, SABLE_FIN, BOUE_RETOURNEE, BOUE_ARGILEUSE, NEIGE_POUDREUSE, NEIGE_SOUFFLEE, NEIGE_TASSEE` après les motifs existants.
- Produit : `GroundMarks` (`depth: float`, `shadow: Color`, `soft: float`, `rim: float`, `water: float`, `static from_dict(d) -> GroundMarks`, `static default_marks()`) et `GroundTypeDef.marks`.
- Produit : `GroundTypeRegistry.migrate_id(id: String) -> String` (table de conversion, id inconnu rendu tel quel).

- [ ] Tests : les 11 ids peignables chargés avec leur motif ; `marques` de `boue_retournee` = (0,70 ; `#ad9e99` ; 0,08 ; 0,16 ; 0,5) ; un type sans `marques` reçoit celles de `terre_battue` ; `migrate_id("terre") == "terre_battue"`, `migrate_id("xyz") == "xyz"`.
- [ ] Les voir échouer, implémenter, les voir passer.
- [ ] Remplacer les anciens ids dans la génération et les modèles. Suite verte. Commit.

### Task 2: Ground motifs in the display shader

**Files:** Modify `src/view/shaders/ground.gdshader`, `src/view/chunk_view.gd`

- [ ] Porter `terreBattue`, `terreCraquelee`, `rocheDalles`, `sableRides`, `sableFin`, `boueRetournee`, `boueArgile`, `neigePoudreuse`, `neigeSoufflee`, `neigeTassee` dans `shade()`, un `case` par motif. Les constantes et couleurs de la maquette s'appliquent quand les paramètres valent 0,5.
- [ ] Uniformes par bloc : `tex_marks[8]` (`vec4` : profondeur, flou, bourrelet, eau) et `mark_shadow[8]` (`vec3`), remplis par `ChunkView` depuis `GroundTypeDef.marks`.
- [ ] Vérification visuelle : une scène de démonstration avec un bloc par sol (`-- --demo-grounds`), capture d'écran comparée aux maquettes. Suite verte. Commit.

### Task 3: Detail catalogue

**Files:** Modify `data/detail_types.json`, `src/core/details/detail_type_def.gd`, `src/core/details/detail_type_registry.gd`. Test : `tests/core/test_detail_types.gd`.

**Interfaces :**
- Produit : `DetailTypeDef` : `id`, `name`, `famille` (`plantes`, `objets`, `traces`, `eau`), `motif: int`, `suit_le_trait: bool`, `quantite`, `taille`, `draw_order: int` (traces et eau d'abord). Plus de `channel`.
- Produit : `DetailTypeDef.Motif` avec les 22 motifs de l'ADR, dans l'ordre du tableau de l'ADR. `DetailTypeRegistry.get_def(id)`, `defs()` (ordre du fichier), `by_family(f)`, `has(id)`.

- [ ] Tests : 22 détails ; `ornieres.suit_le_trait` vrai, `cailloux.suit_le_trait` faux ; un motif inconnu est refusé avec un avertissement ; un id en double est refusé. Échec, implémentation, succès. Commit avec la tâche 4 (le reste du code lit encore `channel`).

### Task 4: Per-chunk detail palette (`DetailChunk`)

**Files:**
- Create: `src/core/layers/detail_chunk.gd`
- Modify: `src/core/layers/detail_math.gd`, `layer_data.gd`, `src/core/ground/ground_canvas.gd`, `ground_brush.gd`, `ground_fill.gd`, `chunk_snapshot.gd`, `src/core/brush_settings.gd`, `src/core/world_session.gd`, `src/core/templates/example_template.gd`, `src/main.gd`
- Test : `tests/core/test_detail_painting.gd`, `test_layer_data.gd`, et les tests existants qui touchent aux détails.

**Interfaces :**
- Produit : `DetailChunk` : `palette: PackedStringArray`, `image: Image` (256 × 512), `trace: Image` (ou `null`) ; `slot_of(id) -> int`, `ensure_slot(id) -> int` (`-1` si 8 déjà pris), `free_unused(keep: PackedStringArray)`, `is_empty() -> bool`, `duplicate_chunk() -> DetailChunk`, `static create() -> DetailChunk`.
- Produit : `DetailMath.index(p: int, s: int) -> int`.
- Produit : `LayerData.get_details(c) -> DetailChunk`, `set_details(c, d: DetailChunk)` (`null` supprime).
- Produit : `BrushSettings.detail_ids: PackedStringArray`, `erase_ids: PackedStringArray` (remplacent `detail_channels` et `erase_channels`).
- Produit : `GroundCanvas` émet `notice` (ou renvoie un drapeau) quand un bloc refuse une 9e sorte.

- [ ] Tests : peindre 3 détails puis gommer l'un d'eux ; peindre une 9e sorte dans un bloc plein (bloc inchangé, autre bloc peint, message exact une fois) ; annuler un trait qui a créé la palette (le bloc n'a plus de `DetailChunk`) ; un emplacement vidé est libéré, sauf si un voisin porte ce détail sur son bord.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 5: Layer combine and merge with detail palettes and trace

**Files:** Modify `src/core/layers/layer_math.gd`. Test : `tests/core/test_layer_math.gd`.

**Interfaces :**
- Produit : `composite_layers` renvoie en plus `"detail_palette": PackedStringArray` (8 au plus), `"details": PackedByteArray` (256 × 512 × 4), `"trace": PackedByteArray` (256² × 4, vide sans trace), `"details_dropped"`.
- Produit : `merge` renvoie `"details": DetailChunk` ou `null`, et `{}` si l'union des palettes de sol **ou** de détails dépasse 8.
- Consomme : `DetailTypeRegistry` pour savoir quels détails suivent le trait (paramètre `directional: PackedStringArray`).

- [ ] Tests : deux calques avec palettes de détails différentes, résultat = union avec maximum sorte par sorte ; 9 sortes à travers les calques → 8 gardées, la moins présente rejetée ; trace prise au calque qui donne le maximum d'un détail qui suit le trait ; fusion refusée au-delà de 8 sortes.
- [ ] Échec, implémentation, succès. Commit.

### Task 6: GPU compositor, 5 bands

**Files:** Modify `src/view/shaders/layer_composite.gdshader`, `src/view/compositor/composite_plan.gd`, `chunk_compositor.gd`, `src/view/ground_texture_builder.gd`. Test : `test_composite_plan.gd`, `test_seam_bands.gd`, `test_ground_texture_builder.gd`.

**Interfaces :**
- Produit : résultat combiné `258 × 1290` : bandes `w0`, `w1`, `det0`, `det1`, `trace`.
- Produit : `CompositePlan.detail_palette`, `detail_dropped`, et par tranche `det_src` (`PackedInt32Array` de 8 : emplacement d'entrée qui alimente chaque emplacement de sortie, `-1` aucun) et `trace_index`.
- Produit : `ChunkCompositor.result_detail_palette(c) -> PackedStringArray`.
- Produit : `GroundTextureBuilder.build_details(layer, c) -> Image` (258 × 516, bordure remappée vers la palette du bloc) et `build_trace(layer, c) -> Image` (258 × 258).

- [ ] Tests : plan d'un bloc à deux calques de détails (union, `det_src`) ; bordure de détails d'un voisin dont la palette diffère ; bordure de trace. La lecture GPU de la scène de démonstration est comparée à `LayerMath` (comme au palier 1b).
- [ ] Échec, implémentation, succès. Commit.

### Task 7: Detail motifs and adaptive marks in the display shader

**Files:** Modify `src/view/shaders/ground.gdshader`, `src/view/chunk_view.gd`.

- [ ] Uniformes par bloc : `detail_motif[8]` (`-1` vide), `detail_quantite[8]`, `detail_taille[8]`, `detail_order[8]` (emplacements triés par ordre de dessin).
- [ ] Porter `GP`/`markHollow` (réglages mélangés au pixel selon les poids modelés), puis les 22 motifs : traces de `traces-adaptatives.html` (`steps`, `animals`, `rutsA`, `fracturesA`, `fissuresA`), `hooves` de `terre-marques.html`, flaques et glace, plantes et objets des maquettes de chaque sol. Une seule boucle sur les emplacements, un `switch` par motif.
- [ ] Vérification visuelle : chaque détail peint sur terre, sable, boue et neige. Suite verte. Commit.

### Task 8: Stroke trace

**Files:**
- Create: `src/core/ground/stroke_math.gd`
- Modify: `src/core/ground/ground_brush.gd`, `src/core/ground/ground_canvas.gd`, `src/view/shaders/ground.gdshader`
- Test : `tests/core/test_stroke_math.gd`, `test_detail_painting.gd`

**Interfaces :**
- Produit : `StrokeMath` : `add_point(p: Vector2)`, `nearest(p: Vector2) -> Dictionary` (`angle`, `across`, `along`), `static encode(angle, across, along) -> Color8`.
- Le pinceau écrit la trace des texels couverts quand un détail coché suit le trait, la plus petite `|across|` du trait l'emportant ; la gomme remet A à 0 là où plus aucun détail qui suit le trait n'a de densité.

- [ ] Tests : trait droit horizontal de (0,0) à (100,0) → au point (50, 3) : angle 0, across 3, along 50 ; encodage G = 140, B = 200 ; trait en L : un point près du coude prend le segment le plus proche ; la trace est dans l'instantané d'annulation.
- [ ] Shader : `pas` (période 64/6), `sabots` (période 8), `ornieres` lisent la trace (`G` linéaire, `R` et `B` au plus proche, position reconstruite). Sans trace, ils gardent leur dessin dispersé.
- [ ] Échec, implémentation, succès. Commit.

### Task 9: Save format 3

**Files:** Modify `src/core/world_serializer.gd`. Test : `tests/core/test_world_serializer.gd`.

- [ ] Tests : aller-retour d'un monde avec palettes de détails et trace (`details`, `_details0.png`, `_details1.png`, `_trace.png`) ; chargement d'un monde version 2 (canaux → `[petites_herbes, fleurs, cailloux]`, ids de sol convertis) ; version 1 inchangée en passant par la conversion du palier 1b.
- [ ] Échec, implémentation, succès. Commit.

### Task 10: Editor UI, details grouped by family

**Files:** Modify `src/view/ui/editor_ui.gd`. Test : `tests/view/test_editor_ui.gd`.

- [ ] Les cases des 22 détails, groupées sous 4 titres (`Plantes`, `Objets posés`, `Traces au sol`, `Eau et glace`), dans un conteneur qui défile ; le pinceau reçoit les ids cochés. Le message de la 9e sorte passe par la barre d'avertissement.
- [ ] Test : cocher `ornieres` et `flaques` → `BrushSettings.detail_ids == ["ornieres", "flaques"]`. Commit.

### Task 11: Measures, visual check, review

- [ ] Mesure (ADR-0014 §8) : un bloc plein de chaque sol, puis le pire cas (4 sols + 8 détails dont 3 traces), zoom 300 %, plein écran. Noter les images/s et le temps de compilation. Appliquer les replis de l'ADR si besoin.
- [ ] Mémoire : 10 calques, 3 avec détails, traces sur 10 % de la carte.
- [ ] Le modèle d'exemple montre les nouveaux sols et quelques détails.
- [ ] Revue de toute la branche, corrections, suite verte. Commit.
