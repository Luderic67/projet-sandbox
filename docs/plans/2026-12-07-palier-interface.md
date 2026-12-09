# Palier Interface : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** tout le jeu passe dans une seule charte (verre nuit, cartes blanc cassé, icônes Keyline au trait), avec la nouvelle disposition (rail d'outils à gauche, réglages à côté, calques à droite, monde en haut à droite, dock des menus en bas), des fenêtres blanc cassé et des messages qui ne bloquent plus (pile sous l'horloge, cloche). Aucune fonction ni aucun raccourci ne se perd.

**Architecture :**
- `SimTheme` devient le thème unique (`build() -> Theme`) ; `EditorTheme` disparaît.
- `Icons` rastérise les SVG Keyline à la taille d'affichage ; `SimIcon` s'en sert ; `LineIcons` ne garde que les émotes.
- `EditorUI` reste le chef d'orchestre et délègue chaque zone à un nœud : `ToolRail`, `ToolSettings`, `MenuDock`, `WorldMenu`, `StatusLine`, `NoticeStack`, `BellChip`, `PaperDialog`.
- Aucune donnée du monde ne change : pas de nouveau format de sauvegarde.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/interface/README.md](../specs/interface/README.md) ;
- [ADR-0019](../adr/2026-12-07-0019-refonte-de-l-interface.md) ;
- maquettes : `docs/maquettes/refonte-interface/` (toile validée) et la toile « Refonte de l'interface · icônes Keyline » (icône de chaque bouton) ;
- `docs/maquettes/aventuriers-registre.html` et `aventuriers-fiche.html` pour le registre et la fiche, qui ne changent pas.

**Branche :** `palier-interface`, empilée sur `palier-debug`.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**. Rien de ce palier ne va dans `src/core/`.
- **Couleurs** (déjà dans `SimTheme`) : nuit `#0b0f14`, verre `rgba(16,21,28,.80)`, papier `#fbfaf6`, encre `#24262b`, givre `#e9eef3` / `#a9b4bf` / `#7d8893`, vert `#8cc49a`, rouge brique `#d88a6f`, or `#d9b25c` (modifications non sauvegardées : point `#cfa24a`).
- **Police** : `SimTheme.font()` partout ; chiffres qui bougent en largeur fixe (`font_features` `tnum`).
- **Textes affichés** : exactement ceux de la spec (noms d'outils, phrases d'aide, bulles, titres de fenêtres, boutons).
- **Icônes** : uniquement des fichiers de `assets/icons/keyline/`, sauf les émotes de `LineIcons`.
- **Tests** en français, dans `tests/view/` ; la suite doit rester verte et propre (aucun « RID leaked ») à la fin de chaque tâche.
- Commits en français, fichiers ajoutés un par un.

## Correspondances fixées

**Boutons → icônes Keyline** (constantes de `Icons`) :

| Zone | Bouton → icône |
|---|---|
| Rail | Navigation `move` · Débloquer un bloc `grid-2x2-plus` · Générer un bloc `wand-sparkles` · Pinceau `brush` · Gomme `eraser` · Remplissage `paint-bucket` · Adoucir `droplet` · Poser un décor `tree-deciduous` · Pinceau de décor `paintbrush` · Sélection `square-dashed` · Mannequin `person-standing` · Calques `layers` |
| Dock | Carte `map` · Races `dna` · Joueurs `users` · Économie `coins` · Quêtes `scroll` · Debug `bug` |
| Haut | jour `sun` · nuit `moon` · pause `pause` · réglages des joueurs `sliders-horizontal` · cloche `bell` · Annuler `undo` · Rétablir `redo` · menu `chevron-down` · replier `chevron-left` |
| Menu du monde | Nouveau monde `plus` · Charger un monde `folder-open` · Sauvegarder `save` |
| Calques | Nouveau calque `plus` · Nouveau groupe `folder-plus` · `eye` / `eye-off` · `lock` / `unlock` · Dupliquer `copy` · Fusionner vers le bas `layers-merge` · Supprimer `bin` · groupe ouvert `chevron-down` |
| Races | Nouvelle race `plus` · Dupliquer `copy` · Aléatoire `dice-5` · Supprimer `bin` · Retirer la foule `user-minus` · ajouter une couleur `plus` |
| Sélection | −15° `rotate-ccw` · +15° `rotate-cw` · Réduire `minus` · Agrandir `plus` |
| Fenêtres, fiche | fermer `x` · Localiser et suivre `locate-fixed` |

**Anciens identifiants de `LineIcons` → Keyline** (pour `SimIcon` et les écrans des aventuriers) : `sprout`→`sprout`, `pin`→`map-pin`, `flag`→`flag`, `meet`→`messages`, `sword`→`swords`, `clock`→`clock`, `mood`→`face-smile`, `cal`→`calendar`, `star`→`star`, `coin`→`coins`, `camera`→`camera`, `close`→`x`, `search`→`search`, `sliders`→`sliders-horizontal`, `chev`→`chevron-right`, `up`→`chevron-up`, `down`→`chevron-down`, `logout`→`log-out`, `sun`→`sun`, `moon`→`moon`, `pause`→`pause`, `play`→`play`, `people`→`users`. Restent dans `LineIcons` : `content`, `surpris`, `perdu`, `ennui`, `fache`, `reflechit`.

## Points d'attention pour la relecture

Ce que la spec implique sans le dire, et que les tests doivent tenir :

1. **Taper du texte** (nom d'une race, nom ou graine d'un nouveau monde) : C, R, J, G, Espace et Suppr ne doivent rien déclencher. Test dans la tâche 9.
2. **Fenêtre étroite** (1 280 × 720, et sous 1 350 px de large, point connu du palier Aventuriers) : le registre, la fiche, le rail, les réglages et les calques ne se chevauchent pas. Test dans la tâche 9.
3. **Beaucoup de messages d'un coup** (un chargement avec 30 avertissements) : un seul message avec ses détails, pas 30 ; la liste n'en garde que 20. Test dans la tâche 4.
4. **Nom de monde très long** : le nom est coupé avec « … » et ne pousse pas Annuler, Rétablir hors de l'écran. Test dans la tâche 7.
5. **Écran à 125 % ou 150 %** : les icônes restent nettes (rastérisées à la taille réelle). Test dans la tâche 1.

---

### Task 1: Icônes Keyline

**Fichiers :**
- Créer : `assets/icons/keyline/<nom>.svg` (les icônes des deux tableaux ci-dessus, et `bug`), `assets/icons/keyline/LICENSE`, un `.import` par SVG avec `importer="keep"`.
- Créer : `src/view/ui/icons.gd`.
- Modifier : `src/view/ui/sim/sim_icon.gd`, `src/view/ui/sim/line_icons.gd`, les appels de `SimIcon.make()` et `LineIcons` dans `src/view/ui/sim/`, `src/main.gd` (libérer le cache à la fermeture).
- Supprimer : `assets/icons/ui/` (les quatre SVG et leurs `.import`) ; `LayersPanel` passe par `Icons`.
- Tests : `tests/view/test_icons.gd`.

**Interfaces :**
- Produit : `Icons.texture(name: String, side: float) -> Texture2D` (null pour un nom inconnu), `Icons.NAMES: PackedStringArray` (toutes les icônes utilisées), `Icons.release() -> void`, `Icons.LEGACY: Dictionary` (ancien id → nom Keyline), `SimIcon.make(name, color, side)` inchangé mais avec des noms Keyline.

- [ ] **Étape 1 : copier les SVG** depuis `https://raw.githubusercontent.com/keyline-icons/keyline-icons/main/icons/stroke/<nom>.svg`, remplacer `currentColor` par `#ffffff`, ajouter `LICENSE` (texte MIT du dépôt, « Copyright (c) 2026 Keyline Icons »).
- [ ] **Étape 2 : tests qui échouent** : `test_chaque_icone_utilisee_existe` (chaque nom de `Icons.NAMES` a son fichier) ; `test_la_licence_accompagne_les_icones` ; `test_texture_a_la_taille_demandee` (`texture("map", 20).get_size() == Vector2(20, 20)` à l'échelle 1) ; `test_texture_nette_a_150_pour_cent` (avec `content_scale_factor` 1,5, la texture fait 30 px et s'affiche en 20) ; `test_meme_texture_depuis_le_cache` ; `test_nom_inconnu_rend_null` ; `test_anciens_ids_ont_leur_icone` (chaque valeur de `LEGACY` est dans `NAMES`) ; `test_les_emotes_restent_dessinees`.
- [ ] **Étape 3 : lancer** `TEST_FILTER=icons ./run_tests.sh` → échec (`Icons` inconnu).
- [ ] **Étape 4 : code.** `Icons` lit le SVG avec `FileAccess`, `Image.load_svg_from_string(texte, side * échelle / 24.0)`, met en cache par `"nom@px"`. `SimIcon._draw()` dessine la texture avec `color` en modulation. Renommer les ids aux appels (table ci-dessus) ; `LineIcons.IDS` ne garde que les émotes. `main.gd` appelle `Icons.release()` à côté de `SimTheme.release()`.
- [ ] **Étape 5 : suite complète** `./run_tests.sh` → verte, sans « RID leaked ».
- [ ] **Étape 6 : capture** `--demo-adventurers --screenshot=…` : fiche et registre avec les icônes Keyline.
- [ ] **Étape 7 : commit** `feat: icônes Keyline (licence MIT) pour toute l'interface`.

### Task 2: Thème unique et contrôles de la charte

**Fichiers :**
- Modifier : `src/view/ui/sim/sim_theme.gd` (ajout de `build()`).
- Créer : `src/view/ui/segments.gd`.
- Modifier : `src/main.gd` (le thème de la racine de l'interface vient de `SimTheme.build()`).
- Tests : `tests/view/test_ui_theme.gd`.

**Interfaces :**
- Produit : `SimTheme.build() -> Theme` ; `SimTheme.FROST_ACTIVE` (fond givré `#e9eef3`, icône `#0b0f14`) ; `Segments.new(labels: PackedStringArray)`, `selected: int`, signal `changed(index: int)`.

- [ ] **Étape 1 : tests qui échouent** : `test_bouton_actif_givre` (style `pressed` de `Button` : fond `#e9eef3`) ; `test_bouton_desactive_pali` ; `test_curseur_poignee_ronde_blanche` (`grabber` de `HSlider` : 16 px, blanc) ; `test_case_a_cocher_en_puce` ; `test_interrupteur_vert_quand_actif` ; `test_bulle_d_aide_sur_verre` ; `test_segments_un_seul_choix` (cliquer le 2ᵉ décoche le 1ᵉʳ, émet `changed(1)`).
- [ ] **Étape 2 : lancer** `TEST_FILTER=ui_theme ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** de `build()` et de `Segments` (une `HBoxContainer` de `Button` dans un `ButtonGroup`).
- [ ] **Étape 4 : suite complète** → verte.
- [ ] **Étape 5 : commit** `feat: un seul thème pour toute l'interface`.

### Task 3: Flou derrière le verre (mesure)

**Fichiers :**
- Créer : `src/view/ui/glass_blur.gdshader`, `src/view/ui/glass_panel.gd`.
- Modifier : `src/main.gd` (option `--bench-interface`), ADR-0019 (note de mise à jour avec la mesure).
- Tests : `tests/view/test_glass_panel.gd`.

**Interfaces :**
- Produit : `GlassPanel` (`PanelContainer` au style `glass_box`), `GlassPanel.blur_enabled: bool` (statique, décidé par la mesure).

- [ ] **Étape 1 : tests qui échouent** : `test_verre_sans_flou_plus_opaque` (sans flou, opacité 0,88) ; `test_verre_avec_flou_a_son_shader`.
- [ ] **Étape 2 : code** : sous le panneau, un `BackBufferCopy` et un `ColorRect` au shader qui moyenne 9 points de l'écran autour du pixel (pas de mipmaps).
- [ ] **Étape 3 : mesure** `--bench-interface` : temps d'image carte seule, puis avec rail, réglages, calques et dock ouverts, 12 aventuriers. Seuil : **+1 ms** au plus sur la machine de référence (ADR-0006).
- [ ] **Étape 4 : décider** `blur_enabled` selon la mesure ; écrire la mesure dans l'ADR-0019 (« *Mise à jour (2026-12-…, tâche 3)* »).
- [ ] **Étape 5 : suite complète** → verte ; **commit** `feat: panneaux de verre (flou mesuré)`.

### Task 4: Messages : pile sous l'horloge et cloche

**Fichiers :**
- Créer : `src/view/ui/notices.gd`, `src/view/ui/notice_stack.gd`, `src/view/ui/bell_chip.gd`.
- Modifier : `src/view/ui/editor_ui.gd` (`_show_message` et `_message_dialog` supprimés ; sauvegarde, chargement et problèmes de contenu au démarrage passent par `Notices`).
- Tests : `tests/view/test_notices.gd`.

**Interfaces :**
- Produit : `Notices` (`RefCounted`) : `enum Kind { SUCCESS, WARNING, ERROR }`, `push(kind: int, text: String, details := PackedStringArray()) -> void`, `items() -> Array` (du plus récent au plus ancien, 20 au plus), `unseen_count() -> int`, `has_unseen_error() -> bool`, `mark_all_seen() -> void`, `clear() -> void`, signal `changed`. `NoticeStack.new(notices)`, `NoticeStack.expanded: bool`. `BellChip.new(notices)`, signal `pressed`.

- [ ] **Étape 1 : tests qui échouent** :
  - `test_sauvegarde_reussie_donne_un_succes` (« Monde sauvegardé », point vert) ;
  - `test_echec_de_sauvegarde_donne_une_erreur` ;
  - `test_chargement_avec_avertissements_un_seul_message_avec_details` (30 avertissements → 1 message, 30 détails) ;
  - `test_vingt_messages_au_plus` ;
  - `test_cloche_compte_les_non_vus` et `test_nombre_rouge_si_une_erreur` ;
  - `test_pile_montre_le_dernier_et_deux_bords_au_plus` ;
  - `test_clic_sur_la_pile_etale_et_marque_vus` (le nombre disparaît, la pile ne revient pas en refermant) ;
  - `test_tout_effacer_vide_la_liste` ;
  - `test_plus_de_fenetre_information` (aucun `AcceptDialog` dans `EditorUI`).
- [ ] **Étape 2 : lancer** `TEST_FILTER=notices ./run_tests.sh` → échec.
- [ ] **Étape 3 : code.** La pile et la liste se placent sous l'horloge, centrées ; la ligne d'un message : point de couleur, texte, heure `HH:MM` réelle ; un message à détails s'ouvre dans la liste.
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: messages sous l'horloge et cloche`.

### Task 5: Fenêtres blanc cassé

**Fichiers :**
- Créer : `src/view/ui/paper_dialog.gd`.
- Modifier : `src/view/ui/editor_ui.gd` (`_new_dialog`, `_load_dialog`, `_confirm_dialog` deviennent des `PaperDialog` ; la carte de travail en cours devient un `GlassPanel` centré avec barre et pourcentage), `src/view/ui/race_editor.gd` (confirmation « Supprimer une race jouée »).
- Tests : `tests/view/test_paper_dialog.gd`, mise à jour de `tests/view/test_editor_ui.gd` et `tests/view/test_race_editor.gd`.

**Interfaces :**
- Produit : `PaperDialog.new(title: String)`, `content: VBoxContainer`, `add_button(text: String, kind: int, run: Callable) -> Button` avec `enum ButtonKind { CANCEL, PRIMARY, DANGER }`, `open() -> void`, `close() -> void`, `is_open() -> bool`.

- [ ] **Étape 1 : tests qui échouent** : `test_entree_valide_l_action_principale` ; `test_echap_annule` ; `test_croix_ferme` ; `test_genres_de_boutons` (au trait / plein foncé / plein rouge brique) ; `test_la_fenetre_capture_les_clics` ; `test_nouveau_monde_nom_graine_modele` (deux cartes Exemple et Vierge, bouton « Créer le monde ») ; `test_charger_liste_du_plus_recent` (nom et date, double-clic charge) ; `test_modifications_non_sauvegardees_continuer` ; `test_supprimer_race_jouee_bouton_rouge` (texte « 12 joueurs jouent cette race : ils quitteront le jeu. »).
- [ ] **Étape 2 : lancer** `TEST_FILTER=paper_dialog ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** ; les textes exacts viennent de la spec (« Des modifications ne sont pas sauvegardées. Continuer quand même ? »).
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: fenêtres en cartes blanc cassé`.

### Task 6: Horloge, réglages des joueurs et cloche

**Fichiers :**
- Modifier : `src/view/ui/sim/clock_chip.gd`, `src/view/ui/editor_ui.gd` (`_build_sim_hud`).
- Tests : `tests/view/test_sim_hud.gd`.

**Interfaces :**
- Consomme : `BellChip` (tâche 4), `Icons`.
- Produit : `ClockChip` garde `settings_requested` ; le bouton Réglages (`sliders-horizontal`) est **dans** la pastille, à droite de l'heure ; la `BellChip` est une sœur, à droite de la pastille, de même hauteur.

- [ ] **Étape 1 : tests qui échouent** : `test_clic_sur_l_horloge_met_en_pause` (inchangé) ; `test_bouton_reglages_dans_la_pastille_ouvre_les_reglages` (et ne met pas en pause) ; `test_horloge_en_pause_blanc_casse_avec_pause` ; `test_cloche_a_droite_de_l_horloge_meme_hauteur` ; `test_reglages_ouverts_cachent_la_pile`.
- [ ] **Étape 2 : lancer** `TEST_FILTER=sim_hud ./run_tests.sh` → échec.
- [ ] **Étape 3 : code.**
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: horloge avec bouton de réglages, cloche à côté`.

### Task 7: Le monde en haut à droite

**Fichiers :**
- Créer : `src/view/ui/world_menu.gd`.
- Modifier : `src/view/ui/editor_ui.gd` (fin de `_top_bar` : Nouveau, Charger, Sauvegarder, Annuler, Rétablir et le titre passent dans `WorldMenu`).
- Tests : `tests/view/test_world_menu.gd`.

**Interfaces :**
- Produit : `WorldMenu.new(session: WorldSession)`, signaux `new_requested`, `load_requested`, `save_requested` ; `menu_open: bool` ; `status_line() -> String`.

- [ ] **Étape 1 : tests qui échouent** : `test_annuler_retablir_palis_sans_historique` ; `test_point_or_quand_modifie` ; `test_menu_trois_entrees_avec_raccourcis` (« Nouveau monde » Ctrl+N, « Charger un monde » Ctrl+O, « Sauvegarder » Ctrl+S) ; `test_ligne_d_etat_modifie_il_y_a` (« Modifié il y a 4 min, pas encore sauvegardé ») ; `test_ligne_d_etat_sauvegarde_a` (« Sauvegardé à 21:12 ») ; `test_nom_tres_long_coupe` (60 caractères : le nom finit par « … », le bloc ne dépasse pas 360 px).
- [ ] **Étape 2 : lancer** `TEST_FILTER=world_menu ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** (le menu est une carte blanc cassé sous le bouton ; un clic ailleurs ou Échap le ferme).
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: menu du monde en haut à droite`.

### Task 8: Dock des menus et vues

**Fichiers :**
- Créer : `src/view/ui/menu_dock.gd`.
- Modifier : `src/view/ui/editor_ui.gd` (`Tab` devient `View { CARTE, RACES, JOUEURS }`, `set_tab` devient `set_view`, la barre du haut disparaît), `src/main.gd` (`--tab=races` appelle `set_view(EditorUI.View.RACES)`), tests qui utilisent `Tab`.
- Tests : `tests/view/test_menu_dock.gd`, `tests/view/test_debug_tools.gd`.

**Interfaces :**
- Produit : `MenuDock.new(dev_mode: bool)`, signal `view_requested(view: int)`, signal `debug_toggled` ; `set_current(view: int)` ; `EditorUI.set_view(v: int)`, `EditorUI.current_view() -> int`.

- [ ] **Étape 1 : tests qui échouent** :
  - `test_trois_vues_avec_icone_nom_et_touche` ;
  - `test_vue_ouverte_givree` ;
  - `test_economie_et_quetes_grises_avec_leur_bulle` (« Arrive avec l'économie », « Arrive avec les quêtes ») ;
  - `test_debug_en_dernier_en_mode_dev_seulement` (après un séparateur ; givré tant que le panneau est ouvert) ;
  - `test_touche_c_vue_carte`, `test_touche_r_vue_races_sans_selection`, `test_touche_r_tourne_la_selection` (Maj+R dans l'autre sens) ;
  - `test_vue_joueurs_efface_rail_reglages_calques` et `test_j_ramene_a_la_vue_precedente` ;
  - `test_clic_sur_un_aventurier_ouvre_sa_fiche_vue_joueurs` ; `test_vue_carte_n_ouvre_pas_de_fiche`.
- [ ] **Étape 2 : lancer** `TEST_FILTER=menu_dock ./run_tests.sh` → échec.
- [ ] **Étape 3 : code.**
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: dock des menus (Carte, Races, Joueurs)`.

### Task 9: Rail d'outils et panneau des réglages

**Fichiers :**
- Créer : `src/view/ui/tool_rail.gd`, `src/view/ui/tool_settings.gd`.
- Modifier : `src/view/ui/editor_ui.gd` (`_build_tool_panel`, `_build_settings`, `_update_settings_visibility` passent dans `ToolSettings` ; les `OptionButton` à 2–4 choix deviennent des `Segments`, les `CheckBox` des puces, la liste des sols des tuiles), `src/view/ui/decor_panel.gd`, `src/view/ui/mannequin_panel.gd`.
- Tests : `tests/view/test_tool_rail.gd`, `tests/view/test_editor_ui.gd`.

**Interfaces :**
- Produit : `ToolRail.new()`, signal `tool_picked(tool: int)`, signal `layers_toggled(open: bool)`, `set_tool(tool: int)` ; `ToolSettings.show_tool(tool: int)`, `collapsed: bool` ; `ToolSettings.HELP: Dictionary` (outil → phrase d'aide de la spec, mot pour mot).

- [ ] **Étape 1 : tests qui échouent** :
  - `test_rail_six_familles_dans_l_ordre_de_la_spec` (Navigation | Débloquer, Générer | Pinceau, Gomme, Remplissage, Adoucir | Poser un décor, Pinceau de décor, Sélection | Mannequin | Calques) ;
  - `test_chaque_outil_a_sa_bulle_avec_son_nom` ;
  - `test_reglages_nom_et_phrase_d_aide` (une ligne par outil, phrases du tableau de la spec) ;
  - `test_replier_puis_reclic_rouvre` ;
  - `test_reglages_qui_depassent_defilent` ;
  - `test_debloquer_segments_vierge_genere` ; `test_navigation_interrupteur_bords` ; `test_selection_supprimer_rouge_brique` ; `test_proportions_du_pinceau_de_decor_gardees` ;
  - `test_taper_du_texte_ne_declenche_aucun_raccourci` (focus dans un `LineEdit` : C, R, J, G, Espace, Suppr sans effet) ;
  - `test_fenetre_1280_sans_chevauchement` (rail, réglages, calques, fiche, registre : rectangles disjoints à 1 280 × 720).
- [ ] **Étape 2 : lancer** `TEST_FILTER=tool_rail ./run_tests.sh` → échec.
- [ ] **Étape 3 : code.**
- [ ] **Étape 4 : suite complète** → verte ; **commit** `feat: rail d'outils et panneau des réglages`.

### Task 10: Panneau des calques

**Fichiers :**
- Modifier : `src/view/ui/layers_panel.gd`, `src/view/ui/editor_ui.gd` (`_build_layers_panel` : à droite, sous le monde ; ouvert et fermé par le bouton Calques du rail).
- Tests : `tests/view/test_layers_panel.gd`.

- [ ] **Étape 1 : tests qui échouent** : `test_nouveau_calque_et_groupe_en_tete` ; `test_oeil_et_cadenas_au_trait` (icônes `eye`/`eye-off`, `lock`/`unlock`) ; `test_opacite_en_curseur` ; `test_dupliquer_fusionner_supprimer_en_bas` (Supprimer rouge brique) ; `test_bouton_calques_du_rail_ouvre_et_ferme`. Les tests actuels du panneau restent verts.
- [ ] **Étape 2 : lancer** `TEST_FILTER=layers_panel ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** ; **étape 4 : suite complète** → verte ; **commit** `feat: panneau des calques dans la charte`.

### Task 11: Vue Races

**Fichiers :**
- Modifier : `src/view/ui/race_editor.gd`, `src/view/ui/race_preview.gd`.
- Tests : `tests/view/test_race_editor.gd`.

- [ ] **Étape 1 : tests qui échouent** : `test_liste_a_gauche_portrait_et_nom` ; `test_actions_nouvelle_dupliquer_aleatoire_supprimer` (« Aléatoire » remplace « Race surprise ») ; `test_barre_sous_la_scene` (Direction Face/Profil/Dos, Animation Repos/Marche/Course/Interaction, Vue Individus/Groupes, Retirer la foule) ; `test_reglages_a_droite_corps_couleurs_pieces` (huit couleurs au plus) ; `test_haut_et_dock_restent_visibles`.
- [ ] **Étape 2 : lancer** `TEST_FILTER=race_editor ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** ; **étape 4 : suite complète** → verte ; **commit** `feat: vue Races dans la charte`.

### Task 12: Barre d'état, Échap et raccourcis

**Fichiers :**
- Créer : `src/view/ui/status_line.gd`.
- Modifier : `src/view/ui/editor_ui.gd` (`_build_status_bar`, `_unhandled_input`).
- Tests : `tests/view/test_shortcuts.gd`.

- [ ] **Étape 1 : tests qui échouent** :
  - `test_barre_d_etat_texte_nu_vue_carte_seulement` (coordonnées, bloc, zoom, images par seconde ; chiffres en largeur fixe) ;
  - `test_echap_ordre` : fenêtre, puis menu du monde ou liste des messages, puis fiche, puis vue Joueurs (retour à la vue précédente), puis sélection de décors ;
  - un test par ligne du tableau des raccourcis de la spec : C, R, J, Espace, G, Ctrl+N, Ctrl+O, Ctrl+S, Ctrl+Z, Ctrl+Y, Échap, Suppr, + et −, et F9 en mode dev.
- [ ] **Étape 2 : lancer** `TEST_FILTER=shortcuts ./run_tests.sh` → échec.
- [ ] **Étape 3 : code** ; **étape 4 : suite complète** → verte ; **commit** `feat: barre d'état et ordre d'Échap`.

### Task 13: Plus d'ancien style, captures et documents

**Fichiers :**
- Supprimer : `src/view/ui/editor_theme.gd`.
- Modifier : `docs/specs/roadmap/README.md`, `docs/specs/README.md`, `AGENTS.md`.
- Tests : `tests/view/test_ui_theme.gd`.

- [ ] **Étape 1 : test qui échoue** : `test_plus_aucun_ancien_style` (aucun fichier de `src/` ne nomme `EditorTheme`, `AcceptDialog` ni `ConfirmationDialog`).
- [ ] **Étape 2 : supprimer** `EditorTheme` et ses derniers usages ; **suite complète** → verte.
- [ ] **Étape 3 : captures** `--screenshot` : vue Carte (outil Poser un décor, calques ouverts), vue Races, vue Joueurs, une fenêtre, la pile de messages, en 1 600 × 900 puis 1 280 × 720 ; les comparer aux maquettes.
- [ ] **Étape 4 : documents** : palier « En vérification » dans la feuille de route et l'index des specs, `AGENTS.md` à jour (état, ce qui vient ensuite), écarts au plan notés.
- [ ] **Étape 5 : commit** `docs: interface en vérification, guide de reprise à jour`.

## Écarts au plan (implémentation du 2026-12-08 au 2026-12-09)

- Tâche 1 : Icons.texture prend un 3e paramètre scale (au lieu de lire content_scale_factor) — testable sans fenêtre — SimIcon lit le facteur de la racine.
- Tâche 1 : bouton Localiser de la fiche passe de camera à locate-fixed — table des correspondances — aucun.
- Tâche 2 : le thème est posé par EditorUI.setup (comme avant) et non par main.gd — c'est là qu'il l'était — aucun.
- Tâche 2 : les constantes EditorTheme encore lues (TITLE, MUTED, TEXT, ACCENT) passent tout de suite sur SimTheme (FROST, FROST_3, FROST_2, FROST) — mécanique, évite un mélange de styles — la tâche 13 n'a plus qu'à supprimer le fichier.
- Tâche 3 : pas de BackBufferCopy — la texture d'écran est copiée une fois par image avant le premier lecteur, les panneaux ne se recouvrent pas — si deux panneaux se chevauchaient, le second flouterait l'image sans le premier (invisible).
- Tâche 4 : « monde chargé » sans avertissement donne aussi un succès, et les problèmes de contenu au démarrage deviennent deux messages (erreur / avertissement) avec la liste en détails — spec « Ce qui donne un message » — aucun.
- Tâche 4 : l'horloge et la cloche sont rangées dans une ligne centrée (HBox) — la cloche suit la largeur de l'horloge sans calcul — aucun.
- Tâche 4 : les notices de session (fusion refusée…) restent dans la barre d'état — la spec ne les liste pas parmi les messages — un message important pourrait passer inaperçu.
- Tâche 5 : PaperDialog est top_level (couvre tout l'écran où qu'il soit dans l'arbre, y compris dans l'éditeur des races) — aucun.
- Tâche 5 : la liste « Charger » lit la date de world.json (heure du fichier) et le nom du dossier ; WorldSession.worlds_root() ajouté (l'ancienne liste lisait toujours le dossier par défaut) — un monde copié à la main prend la date de copie.
- Tâche 5 : options de debug --dialog=nouveau|charger et --notice=<texte> dans main.gd, pour les captures — aucun.
- Tâche 6 : hauteur commune ClockChip.HEIGHT = 36 px pour la pastille et la cloche — « même hauteur » sans dépendre du tri des conteneurs — aucun.
- Tâche 7 : un monde neuf compte comme modifié (comportement existant de la session) : point or et « Modifié … » dès sa création ; sans modification ni sauvegarde, la ligne dit « Aucune modification » — la spec ne donne que deux exemples — aucun.
- Tâche 7 : nom coupé à 220 px pour que le bloc tienne dans 360 px — test du plan — aucun.
- Tâche 7 : le bloc du monde reste dans la barre du haut jusqu'à la tâche 8 (qui retire la barre) — ordre du plan — aucun.
- Tâche 8 : la barre du haut disparaît dès cette tâche : TOOL_PANEL_TOP passe de 56 à 12 et le bloc du monde est posé en haut à droite — sinon le monde n'avait plus de place — aucun.
- Tâche 8 : Échap en vue Joueurs sans fiche ramène à la vue Carte (spec « La vue Joueurs ») fait ici plutôt qu'en tâche 12 — même code que la touche J — aucun.
- Tâche 8 : open_sheet() passe en vue Joueurs (la démo --demo-adventurers montre donc la vue Joueurs avec la fiche du premier connecté) — la vue Carte n'a plus de fiche — la démo ne montre plus la carte seule.
- Tâche 8 : la vue Races garde pour l'instant l'horloge et la barre des chiffres cachées ; la tâche 11 (test_haut_et_dock_restent_visibles) les remet — ordre du plan — aucun.
- Tâche 9 : la barre des chiffres (HUD) passe au-dessus du rail, en haut à gauche ; la fiche et les calques commencent sous le bloc du monde et s'arrêtent au-dessus du dock — la spec place le rail sous les chiffres — coût si faux : un repositionnement.
- Tâche 9 : TileChoice remplace OptionButton pour les sols (tuiles colorées, « Aucun sol » en tuile vide, cachée pour le Remplissage) — coût si faux : faible.
- Tâche 10 : Dupliquer et Fusionner vers le bas en icônes seules (nom en bulle), Supprimer en toutes lettres rouge brique ; icônes plus, folder-plus, copy, layers-merge, bin (layers-plus n'existe pas dans le jeu choisi) — coût si faux : faible.
- Tâche 11 : le bouton s'appelle « Aléatoire » mais la race créée garde le nom « Race surprise » (code du modèle et ses tests inchangés) — coût si faux : renommer une chaîne dans world_session.
- Tâche 11 : « Montrer le repère » et la légende de la scène sont gardés dans la barre (la spec ne les cite pas mais ne les retire pas) ; fond nuit = fond NIGHT + vignette radiale sur la scène, comme la maquette — coût si faux : faible.
- Tâche 11 : les pastilles de couleur (races, décors) reçoivent un style propre (SimTheme.style_swatch) : avec le thème unique, les marges des boutons les réduisaient à un trait — coût si faux : nul.
- Tâche 12 : F9 suit dev_mode (mode dev) au lieu de OS.is_debug_build(), comme le bouton Debug — coût si faux : nul en build de debug.
- Tâche 12 : Échap dans la vue Joueurs revient à la vue précédente (Races si on venait de Races), comme le plan ; la spec dit « ramène à la vue Carte », ce qui reste vrai depuis la Carte — coût si faux : une ligne.
- Tâche 12 : la barre d'état n'existe que dans la vue Carte ; les messages passagers de la session s'y écrivent devant les coordonnées — coût si faux : un message passager hors Carte n'est pas vu.
- Tâche 13 : le panneau de debug se place au-dessus du dock (il le chevauchait en 1 280 × 720).
