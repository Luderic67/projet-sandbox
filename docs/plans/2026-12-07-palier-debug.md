# Plan — Outils de debug (2026-12-07)

Spec : [`docs/specs/debug/README.md`](../specs/debug/README.md). ADR : [ADR-0018](../adr/2026-12-07-0018-outils-de-debug.md). Branche `palier-debug`, tirée de `palier-aventuriers`.

### Task 1: Connecter des joueurs au hasard (cœur)

- Tests (`tests/core/test_sim_debug.gd`) : un joueur se connecte ; N demandés et N connectés ; plus demandés que disponibles ; ni les partis ni les déjà en ligne ; rien avant l'ouverture ; le journal note la connexion ; le générateur de la simulation n'est pas touché.
- Code : `Simulation.debug_connect_random(count) -> Array[int]`.

### Task 2: Le panneau de debug

- Tests (`tests/view/test_debug_panel.gd`) : une action par ligne avec nom et aide ; le bouton lance l'action et affiche son résultat ; l'action à nombre passe la valeur choisie.
- Code : `src/view/ui/debug/debug_panel.gd`.

### Task 3: Les actions et le bouton Debug

- Tests : `DebugActions.register` déclare les deux actions de la spec et leurs phrases de résultat ; en mode dev, le bouton Debug ouvre et ferme le panneau, l'onglet Races le cache ; hors mode dev, ni bouton ni panneau.
- Code : `src/view/ui/debug/debug_actions.gd`, `EditorUI` (bouton, panneau, `dev_mode`).

### Task 4: Vérification et documents

- Capture `--screenshot` avec le panneau ouvert ; suite verte ; feuille de route, index des specs et de l'ADR, `AGENTS.md`.
