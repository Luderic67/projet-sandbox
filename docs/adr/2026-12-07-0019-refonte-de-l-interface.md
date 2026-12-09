# ADR-0019 (2026-12-07) — Refonte de l'interface : un seul thème, icônes Keyline, messages sans fenêtre

*Fichier : `2026-12-07-0019-refonte-de-l-interface.md`*

- **Statut :** Proposé le 2026-12-07
- **Décidé le :** 2026-12-07
- **Spec liée :** [interface](../specs/interface/README.md)

## Contexte

Deux styles cohabitent. L'éditeur (`EditorUI`, `RaceEditor`, `LayersPanel`, dialogues Godot `ConfirmationDialog` / `AcceptDialog`) suit `EditorTheme`, un thème brun hérité de la maquette v2. Les écrans des aventuriers (horloge, barre des chiffres, fiche, registre, panneau de debug) suivent `SimTheme` : verre nuit, cartes blanc cassé, icônes au trait dessinées en code par `LineIcons`. Le calque utilise encore quatre SVG à part (`assets/icons/ui/`).

La spec du palier Interface demande un seul style, une nouvelle disposition (rail d'outils à gauche, réglages à côté, calques à droite, dock des menus en bas, monde en haut à droite), des messages qui ne bloquent plus (pile sous l'horloge, cloche), des fenêtres en cartes blanc cassé, et des icônes prises dans le jeu **Keyline** (keylineicons.com), choisi par l'utilisateur le 2026-12-07.

Contraintes : GDScript, moteur de rendu Compatibility (ADR-0006), données et affichage séparés (ADR-0002), tests en headless (ADR-0009), aucune dépendance externe.

## Décision

### 1. Un seul thème

- `SimTheme` devient **le thème de tout le jeu** : il garde sa palette, sa police et ses boîtes (`glass_box`, `paper_box`), et gagne `build() -> Theme`, qui habille les contrôles Godot utilisés par l'éditeur : boutons (normal, survol, givré quand actif, pâli quand désactivé), `CheckBox` dessinées en puces, `CheckButton` en interrupteurs verts, `HSlider` à poignée ronde blanche, barres de défilement fines, bulles d'aide, menus. Les **segments** sont une petite classe `Segments` (une rangée de boutons d'un même `ButtonGroup`) qui remplace les `OptionButton` à deux, trois ou quatre choix.
- `EditorTheme` est supprimé à la fin du palier ; aucun nœud ne doit plus le lire (vérifié par un test qui cherche le nom dans `src/`).
- **Le flou derrière le verre** : la tâche 1 du plan le prototype avec un `BackBufferCopy` et un shader de canevas qui échantillonne l'écran en quelques points autour de chaque pixel (sans mipmaps, que Compatibility ne garantit pas), sous chaque panneau de verre. S'il coûte plus d'une milliseconde par image sur la machine de référence (ADR-0006), on garde le verre sans flou et on monte son opacité à 0,88 pour que le texte reste lisible ; la décision et la mesure sont notées ici en mise à jour.

### 2. Icônes Keyline

- **Fichiers** : les icônes utilisées, et seulement elles, sont copiées depuis le dépôt `keyline-icons/keyline-icons` (dossier `icons/stroke/`, version du 2026-12-07) dans `assets/icons/keyline/<nom>.svg`, avec le texte de la licence MIT dans `assets/icons/keyline/LICENSE`. Une seule retouche : `stroke="currentColor"` et `fill="currentColor"` deviennent `#ffffff`, car le rastériseur SVG de Godot ne connaît pas `currentColor`. Les noms de fichiers restent ceux de Keyline.
- **Import** : ces SVG sont importés en mode « garder le fichier » (`importer="keep"`) pour être exportés tels quels, et lus en texte.
- **Affichage** : une classe `Icons` (`src/view/ui/icons.gd`) rend `texture(nom, côté_px)` : elle rastérise le SVG avec `Image.load_svg_from_string(texte, échelle)` à la taille exacte d'affichage (multipliée par l'échelle de l'écran), une fois, puis la garde en cache. La couleur vient de `self_modulate` sur les traits blancs (givré, encre, sombre sur un bouton actif, pâli). Le cache est vidé à la fermeture du jeu, comme les polices de `SimTheme`, pour ne laisser fuir aucun RID.
- `SimIcon` garde son interface (`SimIcon.make(id, couleur, côté)`) mais dessine la texture Keyline ; ses identifiants deviennent les noms Keyline (`sprout`, `swords`, `map-pin`, `users`…). `LineIcons` ne garde que les **émotes** des bulles, qui ne sont pas des boutons. Les quatre SVG de `assets/icons/ui/` sont supprimés.
- **Correspondance** retenue (bouton → icône) : celle de la toile « Refonte de l'interface · icônes Keyline » (pense-bête « Icônes Keyline »), plus `sliders-horizontal` (réglages des joueurs dans l'horloge), `pause`, `sun`, `bug` (Debug). Elle est écrite une fois, en constantes, dans `Icons`.
- **Mentions** : la licence MIT demande de joindre son texte aux copies. Le fichier `LICENSE` est dans le dépôt et dans le `.pck` ; l'export Steam ajoutera un `MENTIONS-TIERS.txt` à côté de l'exécutable, et l'écran de crédits du futur menu principal citera Keyline.

### 3. Disposition

- `EditorUI` reste le chef d'orchestre (outils, raccourcis, session) mais délègue chaque zone à un nœud à elle, chacun testable seul : `ToolRail` (rail d'outils, familles séparées), `ToolSettings` (le panneau des réglages, nom et phrase d'aide de l'outil, repli), `MenuDock` (Carte, Races, Joueurs, menus grisés, Debug en mode dev), `WorldMenu` (annuler, rétablir, nom du monde, menu blanc cassé, ligne d'état de la sauvegarde), `StatusLine` (texte nu avec ombre). `ClockChip` gagne le bouton Réglages dans sa pastille ; `LayersPanel` et `RaceEditor` gardent leur logique et changent de mise en page.
- `EditorUI.Tab` devient `View { CARTE, RACES, JOUEURS }`. La vue Joueurs remplace l'ouverture du registre par-dessus la carte : le rail, les réglages et les calques sont cachés, la carte est assombrie (`REGISTRY_DIM`).
- **Échap** suit un ordre fixe, dans `EditorUI._unhandled_input` : fenêtre ouverte, puis menu du monde ou liste des messages, puis fiche, puis vue Joueurs (retour à la vue précédente), puis sélection de décors.
- **R** : avec des décors sélectionnés dans la vue Carte, tourne la sélection (Maj+R dans l'autre sens) ; sinon, ouvre la vue Races. **C** ouvre la vue Carte.

### 4. Messages sans fenêtre

- Un petit modèle d'affichage `Notices` (`src/view/ui/notices.gd`, sans nœud) tient la liste des messages : genre (succès, avertissement, erreur), texte, détails éventuels, heure réelle, vu ou non. Il garde les **20 derniers** ; `clear()` sert à « Tout effacer ».
- `NoticeStack` (la pile sous l'horloge) et `BellChip` (la cloche et son nombre) l'affichent. `EditorUI._show_message()` et l'`AcceptDialog` disparaissent : sauvegarde, chargement et problèmes de contenu au démarrage passent par `Notices.push()`.
- Les messages ne sont pas sauvegardés avec le monde : ce sont des messages de l'éditeur, pas du jeu.

### 5. Fenêtres

- Une classe `PaperDialog` (un `Control` plein écran : fond assombri, carte blanc cassé centrée, titre, croix, contenu, boutons à droite) remplace les `ConfirmationDialog` et `AcceptDialog`. Elle capture la souris et le clavier tant qu'elle est ouverte ; **Entrée** valide l'action principale, **Échap** annule. Les boutons ont trois genres : au trait (Annuler), plein foncé (principal), plein rouge brique (qui détruit).
- Pas de fenêtres Godot (`Window`) : elles s'ouvrent dans leur propre viewport, ce qui complique le thème, l'assombrissement et les tests en headless.
- Le travail long (remplissage) garde son mécanisme actuel et s'affiche dans une petite carte de verre au centre.

### 6. Tests

Chaque nouveau nœud a ses tests dans `tests/view/` (données, pas pixels) : outils du rail et leurs bulles, repli des réglages, dock et touches C, R, J, ordre d'Échap, pile et cloche (non vus, vus, effacés), fenêtres (Entrée, Échap, genres de boutons), présence de chaque icône Keyline utilisée et du fichier `LICENSE`. Les rendus se vérifient par des captures (`--screenshot`).

## Options considérées

- **Option retenue — SVG Keyline rastérisés à la taille d'affichage :** les dessins restent exactement ceux de Keyline, nets à chaque taille, et ajouter une icône revient à copier un fichier.
- **Option écartée — redessiner les icônes Keyline en code (comme `LineIcons`) :** il faudrait traduire à la main des chemins faits de courbes de Bézier ; long, et fidèle seulement à peu près.
- **Option écartée — importer les SVG comme textures Godot classiques :** une seule taille d'import par fichier, donc des icônes floues ou crénelées aux autres tailles (14, 16, 18, 20 px).
- **Option écartée — `OptionButton` et dialogues Godot habillés par le thème :** leurs menus et fenêtres s'ouvrent dans des fenêtres à part, qui suivent mal le verre et l'assombrissement de la charte.
- **Option écartée — garder `EditorTheme` pour les écrans pas encore refaits :** c'est précisément le mélange de styles que la spec fait échouer.

## Conséquences

- Plus qu'un thème à faire évoluer ; tout nouvel écran (économie, quêtes, menu principal) s'y range d'office.
- `EditorUI` maigrit : la disposition sort dans des nœuds à elle. Le palier touche beaucoup de fichiers de `src/view/ui/` ; le plan le découpe zone par zone pour que la suite reste verte à chaque tâche.
- Une icône manquante se voit au test, pas à l'écran.
- À surveiller : le coût du flou (§ 1), la netteté des icônes sur un écran à échelle 125 % ou 150 %, et la taille du cache d'icônes (une entrée par nom et par taille, quelques dizaines au total).
- Le fondu de brume en bordure de carte reste un palier à part et ne dépend pas de celui-ci.

*Mise à jour (2026-12-09, tâche 3)* : mesure du flou (`--bench-interface`, 12 aventuriers, cinq panneaux de verre : rail, réglages, calques, dock, horloge ; 1920 × 1080, deux passages). Temps de rendu GPU par image : carte seule 1,35 ms ; verre sans flou 1,38 à 1,39 ms ; verre avec flou 1,44 à 1,45 ms. Le flou coûte donc environ **+0,07 ms** par rapport au verre sans flou (+0,1 ms par rapport à la carte seule), bien sous le seuil de +1 ms : **le flou est gardé** (`GlassPanel.blur_enabled = true`, verre à 0,80 d'opacité). Pas de `BackBufferCopy` : la texture d'écran est copiée automatiquement une fois par image avant le premier panneau qui la lit, et les panneaux ne se recouvrent pas, une copie suffit.
