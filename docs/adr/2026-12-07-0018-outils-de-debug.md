# ADR-0018 (2026-12-07) — Outils de debug en mode dev

*Fichier : `2026-12-07-0018-outils-de-debug.md`*

- **Statut :** Proposé le 2026-12-07
- **Décidé le :** 2026-12-07
- **Spec liée :** [debug](../specs/debug/README.md)

## Contexte

Pour tester les aventuriers, il faut aujourd'hui attendre leur créneau de la journée, ou relancer le jeu avec `--demo-adventurers`. L'utilisateur veut un onglet de debug, visible seulement en mode dev, pour faire se connecter des aventuriers (un au hasard ou un nombre choisi), et pouvoir y ajouter d'autres actions plus tard.

## Décision

1. **Mode dev = `OS.is_debug_build()`**, la même porte que F9 et les options `--demo-*` / `--bench-*` de `main.gd`. `EditorUI.dev_mode` en garde la valeur, lue à `setup()` ; les tests peuvent la mettre à `false` avant `setup()` pour vérifier qu'aucun outil n'est construit.
2. **Le cœur** : `Simulation.debug_connect_random(count) -> Array[int]` connecte au plus `count` joueurs ni en ligne ni partis, tirés au hasard, chacun pour `now + duree` (sa durée de session habituelle), par le même `_connect()` que le planning (journal, signaux `connected` et `progressed`, donc monde marqué modifié). Il rend les identifiants connectés. Le **choix des joueurs** utilise un **`RandomNumberGenerator` à part, initialisé au hasard**, pour ne pas consommer le générateur de la simulation (graine du monde, sauvé dans `rng_state`) ; la connexion elle-même y tire la place d'arrivée d'un premier venu, comme toute connexion. Avant l'ouverture du serveur, il ne fait rien.
3. **L'affichage** : `DebugPanel` (`src/view/ui/debug/debug_panel.gd`), un panneau de verre (`SimTheme.glass_box`) qui ne sait rien du jeu : il offre `add_action(titre, aide, bouton, run)` et `add_count_action(titre, aide, bouton, min, max, défaut, run)`, où `run` rend la phrase de résultat affichée sous la liste. Les actions elles-mêmes sont déclarées dans **un seul fichier**, `DebugActions.register(panel, session)` (`src/view/ui/debug/debug_actions.gd`) : ajouter une action, c'est ajouter un appel là.
4. **Placement** : bouton à bascule « Debug » dans la barre du haut après « Joueurs » ; panneau ancré en bas, juste à gauche de la colonne de droite (calques, fiche), au-dessus de la barre d'état ; caché hors de l'onglet Carte.
5. Pas de commande d'annulation : la simulation n'est pas dans l'historique (ADR-0017).

## Options considérées

- **Option retenue — panneau générique + fichier d'actions :** une action = un appel, sans toucher au panneau ni à `EditorUI`.
- **Option écartée — un onglet de plus dans `Tab` (vue plein écran) :** on ne verrait plus la carte, alors que le but est de voir l'effet en direct.
- **Option écartée — choisir avec le générateur de la simulation :** chaque choix de debug décalerait en plus la suite des décisions de la partie ; seule la connexion la décale, comme une connexion normale.
- **Option écartée — réutiliser `debug_connect_all()` :** il connecte tout le monde pour 600 min ; il reste pour les mesures (`--bench-adventurers`, `--demo-adventurers`).

## Conséquences

- Les prochaines actions de debug (faire avancer l'heure, faire partir un joueur…) s'ajoutent dans `debug_actions.gd`, avec leur test.
- Avec la refonte de l'interface (palier Interface, branche empilée au-dessus), le bouton passe dans le dock des menus ; le panneau ne change pas. L'ADR de la refonte prend le numéro suivant (0019).
- Un export de debug (pas « release ») montrerait aussi ces outils : la version Steam doit être exportée en release.
