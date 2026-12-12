# Guide de reprise du projet

Ce fichier dit à une IA (ou à un développeur) tout ce qu'il faut savoir pour continuer le projet : ce qu'est le jeu, comment le lancer et le tester, comment le travail est organisé, où il en est et ce qui vient ensuite. Il est à jour au **2026-12-12** (palier eau et îles en vérification sur `palier-eau-iles` ; tout le reste est dans `main`).

## Le jeu

Un **jeu de gestion sandbox pour Steam** où le joueur conçoit son propre MMO et le fait vivre. Le monde est peuplé d'**aventuriers simulés**, pas de vrais joueurs. Le joueur est un **spectateur** : il crée le monde, les races (et plus tard les stats, classes, objets, quêtes), puis regarde les aventuriers vivre, lit ce qu'ils pensent et ajuste son monde pour garder ses abonnés. Inspirations : MMOS (MMO Simulator), RimWorld, Dofus.

- Vision complète : [`docs/specs/vision/README.md`](docs/specs/vision/README.md)
- Contexte produit et marque : [`PRODUCT.md`](PRODUCT.md)
- Feuille de route : [`docs/specs/roadmap/README.md`](docs/specs/roadmap/README.md)

## Prérequis

- **Windows** (le projet est développé sous Windows 11).
- **Godot 4.7.2 stable, version standard** (pas la version .NET), en **GDScript** uniquement (ADR-0001). Moteur de rendu **Compatibility** (OpenGL).
  - Emplacement attendu : un dossier `Godot 4.7.2` **à côté** du dossier du projet, avec `Godot_v4.7.2-stable_win64.exe` (fenêtre) et `Godot_v4.7.2-stable_win64_console.exe` (console, pour les tests).
  - Sinon, définir la variable d'environnement `GODOT` vers l'exécutable.
- **Git Bash** (fourni avec Git pour Windows) pour lancer `run_tests.sh`.
- Rien d'autre : pas de dépendance externe, pas de gestionnaire de paquets.

## Lancer le jeu

- **Double-clic sur `Lancer le jeu.bat`** à la racine. Il importe les ressources nouvelles (utile après un clone ou un `git pull`), puis ouvre le jeu.
- Depuis un terminal, les options de debug se passent après `--` :

  ```
  "Lancer le jeu.bat" -- --demo-adventurers
  ```

- Pour l'éditeur Godot : ouvrir Godot 4.7.2, « Importer », choisir `project.godot`.

Options de debug (builds de debug seulement, décrites en tête de [`src/main.gd`](src/main.gd)) :

| Option | Effet |
|---|---|
| `--screenshot=<chemin.png>` | enregistre une capture 3 s après le démarrage, puis quitte (sert à vérifier un rendu sans regarder l'écran) |
| `--advance-sim=<n>` | fait avancer les aventuriers avant la capture (n × 2 pas de 0,5 s ; environ n minutes de jeu) |
| `--focus=x,y,zoom` | place la caméra (unités du monde, facteur de zoom) |
| `--demo-adventurers` | forêt autour du point d'arrivée, 12 aventuriers à 18:00, la caméra suit le premier |
| `--demo-brume` | une lisière de forêt au bord du terrain, 8 aventuriers, la caméra sur un coin : pour la bordure du monde (brume, points, nuages) |
| `--demo-iles` | la carte par défaut (îles, mer, lac, marais, rivières) avec 8 aventuriers à 18:00 ; `--pick-water=x,y` y choisit une eau avec l'outil Eau |
| `--bench-iles` | mesures de l'ADR-0022 §10 (eau animée, pinceau de hauteur, étendues), puis quitte |
| `--bench-brume` | mesures de l'ADR-0021 §7 (bordure avec et sans, 16 puis 256 blocs, dézoom maximum), puis quitte |
| `--bench-adventurers` | mesures de l'ADR-0017 §7 (12 puis 300 aventuriers), puis quitte |
| `--demo-water` | une rivière, un lac, une route et un sentier avec leurs ponts, des arbres ; avec `--tool=11` la rivière est choisie et ses poignées visibles |
| `--demo-trails` | prairie, quatre lieux, 12 aventuriers : avec `--advance-sim=<n>` pour voir l'usure ; `--wear-heat` la montre en couleurs |
| `--bench-traces` | mesures de l'ADR-0020 (glisser un point parmi 50 tracés, A*, 300 aventuriers), puis quitte |
| `--demo-*`, `--bench-*` | démos et mesures des paliers précédents (sols, calques, détails, décor, races) |
| `--tab=races`, `--tool=<n>` | ouvre sur l'éditeur de races, ou sur un outil (numéro dans `EditorUI.Tool` : 11 Rivière, 12 Eau, 13 Chemin) |
| `--unlock-all` | débloque tous les blocs (comme F9) |
| `--debug-panel` | ouvre le panneau de debug (bouton « Debug », mode dev seulement ; spec `docs/specs/debug/`) |

## Tester

```
./run_tests.sh                       # toute la suite (environ 3 min, environ 850 tests au 2026-12-12)
TEST_FILTER=player_registry ./run_tests.sh   # seulement les fichiers dont le nom contient ce texte
```

- Lanceur maison (ADR-0009) : [`tests/run_tests.gd`](tests/run_tests.gd), classe de base [`tests/test_case.gd`](tests/test_case.gd) (`assert_eq`, `assert_true`, `assert_false`, `assert_null`, `assert_not_null`, `assert_almost_eq`, `tmp_dir()`, `before_each`, `after_each`).
- **Une erreur de script fait échouer la suite**, même si les assertions passent. La sortie doit rester propre : pas de « RID leaked » à la fermeture (un nœud orphelin ou une ressource statique non libérée).
- `tests/core/` teste les données sans affichage ; `tests/view/` teste l'interface et l'affichage en headless (les données, pas les pixels). Les noms des tests sont en français.
- Les rendus se vérifient par des captures (`--screenshot`) qu'on regarde.

## Architecture

- **Données et affichage séparés** (ADR-0002) :
  - `src/core/` : le modèle, sans nœud d'affichage, testable en headless. La façade est [`WorldSession`](src/core/world_session.gd) (monde, historique d'annulation, sauvegarde, simulation). La simulation des aventuriers est dans `src/core/sim/`.
  - `src/view/` : l'affichage et l'interface. L'interface d'édition est [`EditorUI`](src/view/ui/editor_ui.gd) ; celle des aventuriers est dans `src/view/ui/sim/`.
  - [`src/main.gd`](src/main.gd) assemble le tout (scène `scenes/main.tscn`).
- **Contenu défini par données** (ADR-0005) : `data/*.json` (sols, détails, décors, races d'exemple, pièces de personnages, noms, phrases, génération).
- **Sauvegarde lisible** (ADR-0004), **annulation par commandes** (ADR-0007), **carte libre par blocs** débloqués au fil du jeu (ADR-0003).
- `prototypes/` : essais techniques isolés. `assets/icons/` : icônes.

## Documentation et conventions

- **Tout est en français** : documents, messages de commit, réponses à l'utilisateur. Le code et ses commentaires sont en anglais ; les textes affichés au joueur en français.
- [`docs/specs/<domaine>/README.md`](docs/specs/README.md) : **fonctionnel uniquement** (ce que le joueur voit et fait, les règles du jeu). Jamais de code, de format de fichier, de nœud ou de chiffre de performance.
- [`docs/adr/`](docs/adr/README.md) : **toutes les décisions techniques, datées** (`AAAA-MM-JJ-NNNN-titre.md`, modèle `0000-modele.md`, index dans le README). On ne réécrit **jamais** un ADR accepté : on ajoute une note « *Mise à jour (date, tâche N)* » ou on le remplace par un nouvel ADR. Toute décision technique nouvelle a son ADR dans le même changement que le code.
- `docs/plans/` : un plan d'implémentation par palier, en français, découpé en « ### Task N: ».
- `docs/maquettes/` : les maquettes HTML validées par l'utilisateur, qui font référence pour l'aspect. Ouvrir dans un navigateur. Exception : `docs/maquettes/refonte-interface/` contient les **sources** d'une toile publiée comme artefact Claude (voir son README) ; elles ne s'ouvrent pas seules.
- Commits : en français, préfixés (`feat:`, `fix:`, `docs:`, `chore:`). Ajouter les fichiers un par un (pas de `git add -A`).
- **Une branche par palier**, chacune partant de la précédente (voir « État actuel »).

## Façon de travailler avec l'utilisateur

L'utilisateur est développeur ; il construit le jeu avec une IA, sans compétences en graphisme (les visuels sont produits par le code). Projet long, sans échéance.

1. **On avance par petits paliers**, chacun testable de lui-même. On ne passe au suivant que lorsque le précédent tient.
2. **Conception d'abord** : on discute le palier (skill `grill-me` ou `grill-with-docs`, voir « Skills »), on montre des **maquettes HTML** dans le navigateur, l'utilisateur choisit visuellement. Les choix tranchés sont écrits dans la spec : **ne pas les redemander**.
   - Depuis la refonte de l'interface, les maquettes sont publiées comme **artefact Claude** (une toile), pour que l'utilisateur les voie et les commente depuis un autre ordinateur avec son compte Claude. Il y laisse parfois des **commentaires** : les lire avant de continuer.
   - Pour toute maquette d'interface, utiliser le skill **impeccable** afin de garder la direction artistique fixée (demande de l'utilisateur).
3. Puis la **spec** (fonctionnel) et l'**ADR** (technique), puis le **plan** (format ci-dessous, « Plans »), que l'utilisateur relit.
4. **Implémentation en TDD** : un test qui échoue, le code, la suite verte, un commit par tâche. Les écarts au plan sont notés comme décisions et rapportés à la fin.
5. Captures d'écran pour vérifier l'aspect ; le palier passe « **En vérification** » dans la feuille de route et l'index des specs. L'utilisateur le teste et le valide.
6. **Ne jamais pousser, fusionner ni supprimer une branche sans l'accord explicite de l'utilisateur.**
7. **Tenir à jour le kanban des paliers** dans Notion : base « Paliers » de la page [Projet Sandbox](https://app.notion.com/p/Projet-Sandbox-431431e6d5da80d2ab53fbb656cfd177) (une carte par palier ou fonctionnalité, avec Statut, Phase, Spec ou lien, Branche, Notes). C'est là que l'utilisateur ajoute ses idées et qu'on choisit les prochains développements.
   - Dès qu'on travaille sur un palier ou une fonctionnalité, **mettre à jour le statut de sa carte** à chaque étape (Idée, À spécifier, En conception, En cours, En vérification, Fait, Reporté), ainsi que sa branche, son lien de spec et ses notes.
   - Une fonctionnalité ou un palier qui **n'a pas encore de carte** en reçoit une, créée au moment où on commence à en parler. Une idée écartée en route devient une carte « Reporté ».
   - Si Notion n'est pas accessible depuis la session, le dire à l'utilisateur et lister les changements de cartes à faire.

Direction artistique :
- **Monde** : 2D peinte, couleurs sourdes et terreuses, vue de dessus façon RimWorld (maquette `docs/maquettes/direction-artistique-v2.html`). Icônes d'objets en pixel art 16 px.
- **Interface** : épurée, moderne, simple. Références : **Tiny Glade** (icônes au trait blanc, poignées rondes, tuiles aux couleurs sourdes, panneaux translucides), **WareTrack** (cartes blanc cassé, ombres douces, typo sans empattement nette, pastilles de statut), **Northgard** (bord de carte en fondu au noir et brume froide).
- **Rejeté** comme « cheap » : parchemin, ornements fantasy, polices à empattement, bulles de BD classiques, texte flottant, lavis d'encre.

## Skills

Les skills du projet sont versionnés dans [`.claude/skills/`](.claude/skills/README.md) (le README y dit d'où ils viennent). **superpowers n'est plus utilisé** depuis le 2026-12-11 : ne pas le réinstaller ni suivre ses skills (les anciens plans y renvoient encore, c'est historique).

- `/grill-me` : se faire interroger sur un plan ou une idée jusqu'à ce que tout soit tranché. `/grill-with-docs` : pareil, en tenant à jour `GLOSSAIRE.md` et les ADR.
- `diagnosing-bugs` : pour tout bug ou test qui échoue, d'abord une boucle qui reproduit le bug, puis les hypothèses.
- `/handoff` : résumer la session pour la reprendre ailleurs.
- `visual-companion` : page locale pour montrer des maquettes rapides et cliquer un choix (Node.js requis). Les maquettes de référence d'un palier restent des artefacts Claude.

## Plans

Un plan par palier dans `docs/plans/AAAA-MM-JJ-<palier>.md`, en français :

- En tête : **Objectif** (ce que le joueur verra), **Architecture** (en quelques phrases), **Technologies**, **Spec** (liens vers la spec, l'ADR et les maquettes), **Branche**, puis « Contraintes globales » (couleurs, tailles, textes, règles de test reprises de la spec et des maquettes).
- Puis les tâches, chacune sous un titre `### Task N: <titre>`, avec les **fichiers** touchés et des étapes à cocher (`- [ ]`) : le test qui échoue (avec son code), le lancer et le voir échouer, le code, la suite verte, le commit (message prévu).
- Chaque tâche laisse la suite verte et se termine par un commit. Pas de tâche « à préciser » : un plan se suit sans deviner.
- Exécution : tâche par tâche, dans l'ordre, en cochant les étapes. Un écart au plan est noté comme décision dans le plan et rapporté à la fin.

## GodotPrompter

- Le plugin GodotPrompter (skills `godot-prompter:*`, Godot 4.x) est installé sur le PC de développement. Avant de construire un **nouveau** système Godot (navigation, génération procédurale, shaders, optimisation, multithreading, interface…), consulter le skill correspondant. Pour modifier ou étendre un système existant, suivre le code du projet.
- Les conventions du projet passent avant les skills : séparation `src/core` / `src/view` (ADR-0002), GDScript uniquement, lanceur de tests maison (ADR-0009, pas de GUT ni de gdUnit4), toute décision technique dans un ADR, tout en français, ne pas redemander les choix déjà écrits dans les specs.
- Désactivés dans `.claude/settings.json` car contraires à ces conventions : `godot-testing`, `godot-grill`, `godot-brainstorming`, `csharp-godot`, `csharp-signals`. `godot-grill` et `godot-brainstorming` doublonneraient `grilling` : les laisser désactivés.
- Le plugin n'existe que dans Claude Code sur ce PC ; les sessions dans le cloud ne l'ont pas.

## État actuel (2026-12-12)

Les branches de palier étaient **empilées** (chacune part de la précédente). **`main` contient aujourd'hui tous les paliers** du tableau ci-dessous, plus la bordure du monde (`palier-brume`) : c'est de `main` qu'on part pour le palier suivant. Les statuts « En vérification » restent à faire valider par l'utilisateur.

| Branche | Contenu | Statut |
|---|---|---|
| `main` | palier 0 · socle | Fait |
| `palier-1-terrain` | 1 · terrain et terraforming | En vérification |
| `palier-1b-calques` | 1b · calques et détails | En vérification |
| `palier-1c-sols` | 1c · sols et détails enrichis | En vérification |
| `palier-3-decor` | 3 · décor | En vérification |
| `palier-races` | races · apparence | En vérification |
| `palier-aventuriers` | aventuriers (phase B) | En vérification |
| `palier-debug` | outils de debug (mode dev : bouton « Debug », connecter des aventuriers au hasard) | En vérification |
| `palier-interface` | interface · charte et refonte (icônes Keyline, rail d'outils, dock des menus, fenêtres blanc cassé, messages sous l'horloge) | En vérification |
| `palier-2-eau-chemins` | 2 · eau et chemins (rivières, lacs, routes, sentiers, ponts, sentiers naturels nés du passage) | Validé, fusionné le 2026-12-10 |
| `palier-brume` | bordure du monde (brume, points du vide, ombres de nuages) | Validé, fusionné le 2026-12-10 |
| `palier-eau-iles` | eau et îles (océan, terre qui monte, mer, lac, marais, couleurs, nouvelle carte par défaut) | En vérification, pas encore dans `main` ni poussé |

Toutes ces branches sont poussées sur `origin` (GitHub `Luderic67/projet-sandbox`). Une correction d'un palier se fait sur sa branche, puis les branches au-dessus sont rebasées dessus (avec l'accord de l'utilisateur pour pousser). L'ADR de la refonte de l'interface prend le numéro **0019** (0018 est pris par les outils de debug).

ADR à faire évoluer :
- **ADR-0014, 0016, 0017, 0018, 0019, 0022** sont « Proposé ». Ils passent « Accepté » (changement de statut daté) quand l'utilisateur valide le palier correspondant (sols enrichis, races, aventuriers, outils de debug, interface, eau et îles). ADR-0020 et 0021 sont acceptés.

## Ce qui vient ensuite

- **Faire valider le palier Aventuriers** par l'utilisateur (`--demo-adventurers` est fait pour ça), puis corriger ses retours.
- **Faire valider les outils de debug** (`--demo-adventurers --debug-panel`). Pour ajouter une action de debug : un appel dans `src/view/ui/debug/debug_actions.gd`, et son test.
- Points mineurs connus du palier Aventuriers, non traités :
  - sous environ 1 350 px de large, le tableau du registre des joueurs déborde sous la colonne de la fiche ;
  - un aventurier suivi peut disparaître entièrement derrière la couronne d'un arbre (une silhouette visible à travers le décor aiderait) ;
  - ~~Échap ferme la fiche mais pas le registre~~ : réglé par la refonte de l'interface (Échap quitte la vue Joueurs).
- **Palier Interface · charte et refonte** (branche `palier-interface`) :
  - **Fait** : maquettes validées par l'utilisateur le 2026-12-06 ([toile](https://claude.ai/artifact/VVkRAkhC4n3gNL4aa9CPqM), sources dans `docs/maquettes/refonte-interface/`) et **spec** [`docs/specs/interface/README.md`](docs/specs/interface/README.md).
  - **Décisions de l'utilisateur** (ne pas les redemander) : disposition **B** (rail d'outils vertical à gauche, réglages de l'outil à côté, calques dans un panneau à droite, dock des menus Carte/Races/Joueurs en bas au centre) ; **pas de fiche d'aventurier dans la vue Carte** ; dans l'éditeur des races, « Race surprise » devient **« Aléatoire »** ; messages succès/erreur en **pile sous l'horloge** avec une **cloche** à droite de l'horloge (même hauteur, même verre, nombre de non-vus à côté de la cloche).
  - **Implémenté** le 2026-12-09 en TDD (ADR-0019, plan `docs/plans/2026-12-07-palier-interface.md`). **À faire** : faire **valider** le palier par l'utilisateur (`--demo-adventurers`, `--tab=races`, `--dialog=nouveau|charger`, `--menu=monde`, `--notice=<texte>`), puis corriger ses retours.
  - Où est le code : [`src/view/ui/editor_ui.gd`](src/view/ui/editor_ui.gd) assemble les vues (`set_view` : Carte, Races, Joueurs) ; rail `tool_rail.gd`, réglages `tool_settings.gd`, tuiles `tile_choice.gd`, segments `segments.gd`, dock `menu_dock.gd`, menu du monde `world_menu.gd`, fenêtres `paper_dialog.gd`, messages `notices.gd` / `notice_stack.gd` / `bell_chip.gd`, barre d'état `status_line.gd`, verre flouté `glass_panel.gd`, icônes `icons.gd` (Keyline, `assets/icons/keyline/`). Un seul thème : `SimTheme.build()`.
  - Point mineur connu : sous environ 1 350 px de large, le registre des joueurs passe sous le panneau de debug quand les deux sont ouverts.
- **Palier 2 · eau et chemins** : **validé** par l'utilisateur et fusionné dans `main` le 2026-12-10 (ADR-0020 accepté).
  - Maquettes ([toile](https://claude.ai/artifact/DZrvwmPgPpuqA7hsScSH2P), sources dans `docs/maquettes/eau-chemins/`), spec dans [`docs/specs/world/README.md`](docs/specs/world/README.md#eau-et-chemins-palier-2), plan `docs/plans/2026-12-09-palier-2-eau-chemins.md`.
  - **Décisions de l'utilisateur** (ne pas les redemander) : l'eau arrête les aventuriers, qui passent par les ponts ; les sentiers naturels attirent les marcheurs, mais **sans file indienne** et sans que tout le monde marche au milieu (chacun garde un écart, les marcheurs s'écartent les uns des autres).
  - Où est le code : données dans `src/core/traces/` (`Trace`, `TraceSet`, `TraceSpace`, `WaterChunk`, `WaterBrush`, `WearMap`), navigation `src/core/sim/nav_grid.gd`, marche `simulation.gd` ; affichage dans `src/view/traces/` et les shaders `water`, `path`, `wear` ; outils `src/view/ui/trace_panel.gd` et `trace_handles.gd`.
  - Suites connues : glisser une longue rivière redessine l'eau lentement (environ 80 ms par pas, ADR-0020) ; les sentiers naturels se voient peu tant que les aventuriers n'ont pas de lieux où revenir (buts d'exploration au hasard) ; petits points de la relecture notés dans le registre (un point de tracé peut être ajouté sur un bloc verrouillé).
- **Palier Bordure du monde (fondu de brume)** : **validé** et fusionné dans `main` le 2026-12-10 (ADR-0021 accepté).
  - Maquettes ([toile](https://claude.ai/artifact/4StjARsMgcjeE72u1KQvds), sources dans `docs/maquettes/brume/`), spec [`docs/specs/bordure/README.md`](docs/specs/bordure/README.md), plan `docs/plans/2026-12-09-palier-brume.md`.
  - **Décisions de l'utilisateur** (ne pas les redemander) : brume sombre ; des points pâles partout dans le vide à la place de la grille ; sans survol, quelques points proches du terrain s'allument très discrètement ; ombres de nuages, anneau du pinceau assorti, aventuriers et décor qui se fondent dans la brume (les aventuriers ne quittent jamais les blocs débloqués).
  - Où est le code : `src/view/border/` (`BorderMask`, `BorderLayer`, `EdgeFog`, `CloudShadows`, `UnlockHover`), shaders `border_void`, `border_fog`, `cloud_shadows` et `border_common.gdshaderinc` ; branchés dans `WorldView` (`set_pointer`, `set_border_enabled`).
- **Palier Eau et îles** (branche `palier-eau-iles`) : **implémenté** le 2026-12-12, à faire **valider** par l'utilisateur (le jeu s'ouvre sur la nouvelle carte ; `--demo-iles`).
  - Maquettes ([toile](https://claude.ai/artifact/WNyn6cimyf9EWhGwi4EskB), sources dans `docs/maquettes/eau-iles/`), spec [`docs/specs/world/README.md`](docs/specs/world/README.md#eau-et-îles), ADR-0022, plan `docs/plans/2026-12-10-palier-eau-iles.md` (écarts à la fin).
  - **Décisions de l'utilisateur** (ne pas les redemander) : l'océan remplace l'ardoise ; un seul outil Eau pour la forme, le type et la couleur se choisissent après, par un clic sur une eau entière ; effets des quatre types validés ; carte par défaut naturelle validée (`carte-par-defaut.png`).
  - Où est le code : hauteur `src/core/ground/` (`HeightMath`, `HeightBrush`, `Coast`, `Island`), eaux `src/core/water/` (`WaterBodies`, `WaterChoice`, `WaterCatalog`, `LegacyWater` pour les anciens mondes), affichage `src/view/water/` et shaders `water` et `ground`, interface `water_panel.gd`, `water_colour_list.gd`, `rise_steps.gd`.
  - Carte par défaut : `node tools/example_map.js` l'écrit dans `data/example_map/` ; `ExampleTemplate` la charge. Dans les tests, `WorldSession.Template.TERRE` donne de la terre ferme sans calque.
- Puis la suite de la feuille de route et, un jour, les **versions des cartes** (idée de l'utilisateur : faire des versions d'une carte, les revoir, les publier).

## Fichiers locaux non versionnés

- `.superpowers/` : anciens brouillons de maquettes et registres d'exécution des plans, du temps de superpowers. Tout ce qui fait référence en a été copié dans `docs/` ; on peut le supprimer.
- `.visual-companion/` : écrans du compagnon visuel ; jetables.
- `.godot/` : cache d'import de Godot, recréé automatiquement.
