# Palier Aventuriers : plan d'implémentation

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou superpowers:executing-plans, tâche par tâche. Les étapes utilisent des cases à cocher (`- [ ]`).

**Objectif :** une poignée d'aventuriers simulés (8 par défaut) vit sur la carte. Chacun a sa personnalité, ses heures et ses envies. Ils contournent le décor et passent derrière lui. Ils parlent, pensent, se lient, se lassent, partent et reviennent. Le joueur suit tout par des bulles, une barre de chiffres, une horloge avec pause, une fiche (aperçu, journal, relations) et un registre. Tout est sauvegardé avec le monde.

**Architecture :**
- **Cœur** (`src/core/sim/`, sans nœud) :
  - `SimState`, porté par `WorldData`, et ses `Adventurer` ;
  - `GameClock` ;
  - `NavGrid`, sur `AStarGrid2D`, avec cordeau ;
  - les tirages (`AdventurerRoller`), le journal, les relations, les phrases (`Phrasebook`) et les lieux (`PlaceNamer`, `DecorSense`) ;
  - `Simulation.step(real_delta)`, possédée par `WorldSession` ;
  - le format 6.
- **Affichage** (`src/view/adventurers/`, `src/view/ui/sim/`) :
  - `AdventurersView`, qui donne des `CharacterGroup` à `CharacterView` ;
  - `OcclusionPlanner`, qui intercale les occultants de décor entre des tronçons de personnages ;
  - `BubbleLayer`, `HudBar`, `ClockChip`, `SimSettingsPanel`, `AdventurerSheet`, `PlayerRegistry` et `PortraitCache`.

**Technologies :** Godot 4.7.2 standard, GDScript, moteur de rendu Compatibility.

**Spec :**
- [docs/specs/aventuriers/README.md](../specs/aventuriers/README.md) ;
- [ADR-0017](../adr/2026-12-06-0017-aventuriers-simules.md), qui fixe les données, l'horloge, la navigation, le comportement, l'affichage, le format 6 et la mesure ;
- ADR 0003, 0004, 0005, 0015 et 0016 ;
- maquettes :
  - `docs/maquettes/aventuriers-fiche.html` : fiche, radar, journal, relations ;
  - `docs/maquettes/aventuriers-registre.html` : registre, panneau de tri, filtres multiples ;
  - `docs/maquettes/aventuriers-bulles.html` : variante « Carte blanche, la phrase seule » ;
  - `docs/maquettes/bordure-brume.html` : les émotes.

**Branche :** `palier-aventuriers`, créée depuis `palier-races` (qui n'est pas encore fusionnée), car ce palier en dépend.

## Contraintes globales

- Godot **4.7.2**, GDScript uniquement, moteur **Compatibility**. Aucune logique de simulation dans `src/view/`.
- **Horloge :**
  - 1 s réelle = 1 minute de jeu ;
  - l'ouverture est à `1080.0` (Jour 1, 18:00) ;
  - `day = int(minutes / 1440) + 1` ;
  - le texte de l'horloge est `"Jour %d · %02d:%02d"`.
- **Population :** `opening_count` vaut 8 par défaut, de 1 à 12. Personne n'arrive après l'ouverture.
- **Envies**, dans cet ordre partout (`Adventurer.WISHES`) : `metiers` « Métiers », `exploration` « Exploration », `quetes` « Quêtes », `social` « Social », `combat` « Combat ».
- **Couleurs :**
  - envies : métiers `#8aa676`, exploration `#6fa3a0`, quêtes `#cfa24a`, social `#7b98ae`, combat `#c4775a` ;
  - fond nuit `#0b0f14`, verre `rgba(16,21,28,.80)`, papier `#fbfaf6`, givre `#e9eef3`, `#a9b4bf` et `#7d8893` ;
  - ok `#8cc49a`, alerte `#d88a6f`, retour `#8fb3d9`, or `#d9b25c`.
- **Statuts :** `EN_LIGNE` « En ligne », `HORS_LIGNE` « Hors ligne », `PARTI` « Parti », `REVENU` « Revenu ».
- **Plaintes** (clé → texte) :
  - `recolte` → `rien à récolter` ;
  - `monstres` → `aucun monstre` ;
  - `quetes` → `aucune quête` ;
  - `personne` → `personne avec qui jouer` ;
  - `tour` → `j'ai fait le tour` ;
  - `race` → `sa race a été supprimée`.

  Envie déçue → plainte : métiers → `recolte`, combat → `monstres`, quêtes → `quetes`, social → `personne`, exploration → `tour`.
- **`SimTuning`** (constantes, à reprendre telles quelles) :

  | Constante | Valeur |
  |---|---|
  | `WALK_SPEED`, `RUN_SPEED` | `36.0`, `72.0` unités par seconde réelle |
  | `THINK_EVERY` | `1.0` minute de jeu, avec un décalage de départ `fnv(graine|think) % 60 / 60` |
  | `MAX_THINKS_PER_STEP` | `4` |
  | `MOOD_START` | `70`, `+8` si enjoué, `−8` si ronchon |
  | Gains d'humeur | découverte `+3` (au plus `+15` par session), bonne discussion `+4`, ami croisé `+5`, joli coin `+2` |
  | Pertes d'humeur | renoncement `−8`, ennui `−4`, rencontre qui froisse `−5`, coin vide `−1` |
  | `MOOD_EARLY_LOGOFF` | `25` |
  | `MOOD_OFFLINE_RECOVERY` | `+2` par heure de jeu hors ligne, sans dépasser `70` |
  | `PATIENCE_BASE` | `30` minutes de jeu × `(0.5 + patience)` × réglage |
  | Réglage de patience | `[2.0, 1.4, 1.0, 0.7, 0.5]`, de « Très patients » à « Très exigeants » ; défaut `1.0` (index 2) |
  | `RETURNED_PATIENCE` | `0.6` |
  | Départ (à la déconnexion) | `p = clamp((40 − humeur) / 40, 0, 1) × (0.25 + 0.25 × mauvaises_sessions_de_suite)`, × 2 pour un joueur revenu |
  | Mauvaise session | humeur de fin `< 40`, ou au moins un renoncement |
  | Retour | vérifié chaque jour à 12:00 pour les partis (hors `race`), seulement si `jours ≥ 3` et `retours < 2` ; `p = min(0.6, 0.03 × (jours − 2) + 0.02 × changements_depuis)`, × 0.5 au second retour |
  | Affinité | Ami `≥ 0.45`, Le froisse `< −0.2` ; variation par rencontre décrite à la tâche 10 |
  | `PLACE_CELL` | `256.0` |
  | `MEET_DISTANCE` | `48.0` |
  | `GREET_DISTANCE` | `40.0` |
  | `TALK_LINE_EVERY` | `3.0` minutes de jeu |
  | `THOUGHT_CHANCE` | `0.04 + 0.08 × bavardage` par réflexion |

- **Habitudes :**
  - profils `matin` (7–9 h, poids 10), `midi` (12–13 h, 10), `apres_midi` (14–17 h, 15), `soir` (18–21 h, 50), `nuit` (22–1 h, 15). L'heure de début est tirée dans la plage du profil ;
  - durée tirée de 30 à 240 minutes, médiane vers 120 ;
  - fréquence : `quotidien` (50), `un_sur_deux` (30), `parfois` (20, joue un jour avec une chance de 0,35).
- **Navigation :** case `16.0`, `AGENT_RADIUS = 5.0`, spirale d'au plus 12 cases.
- **Valeurs de `pied`** (rayon d'obstacle à la taille 1) :
  - chêne `8`, bouleau `6`, saule `9`, sapin `7`, pin `7`, épicéa enneigé `7`, arbre mort `7` ;
  - buisson `9`, buisson à baies `9`, ronces `11`, fougères `0`, roseaux `0`, hautes herbes `0`, champignons `0` ;
  - rocher `10`, gros rocher moussu `17`, éboulis `15`, pierre dressée `8`, souche `8`, tronc couché `14`.
- **Bulles :**
  - au plus 5 bulles de texte à l'écran ;
  - texte à partir d'un zoom de `0.75`, émotes seules à partir de `0.35` ;
  - une bulle dure `1.6 + 0.06 × nb_caractères` secondes et s'efface en `0.25` s ;
  - émotes : `content`, `surpris`, `perdu`, `ennui`, `fache`, `reflechit`.
- **Messages au joueur, exactement :**
  - `%d joueurs jouent cette race : ils quitteront le jeu.` (et `1 joueur joue cette race : il quittera le jeu.`) ;
  - `Encore rien à récolter par ici…`. C'est un exemple de phrase ; le reste vient de `data/phrases.json`.
- **Format de sauvegarde :** `6`, objet `simulation` (ADR-0017 §6).
- **Touches :** `Espace` met en pause et relance, `J` ouvre et ferme le registre, `Échap` ferme la fiche.
- **Tests :** `timeout 170 ./run_tests.sh` reste vert à la fin de chaque tâche.
- Ne jamais ajouter `project.godot` à un commit.

## Review Focus

1. **Poser un arbre sur un aventurier qui marche, puis annuler :** il est poussé hors de l'arbre, son chemin est recalculé, et après l'annulation il repasse là où était l'arbre. Aucune case ne reste pleine. Test à la tâche 3.
2. **Sauvegarder pendant une conversation, puis recharger :** les deux aventuriers sont en ligne au même endroit et repartent sur une nouvelle décision. Pas de conversation fantôme ni d'id d'interlocuteur orphelin. Test à la tâche 12.
3. **Supprimer une race dont un aventurier est sélectionné ou suivi sur la carte :** il passe « Parti ». Sa fiche reste ouverte, avec le bouton localiser grisé. La caméra arrête de le suivre, sans erreur. Test à la tâche 17.
4. **Débloquer un bloc pendant qu'un aventurier explore :** la grille est recréée sans perdre les obstacles, le chemin en cours reste valide ou est recalculé, et le nouveau bloc devient une case à découvrir. Test à la tâche 8.
5. **Un monde où personne n'est jamais en ligne en même temps** (un seul joueur, ou des horaires disjoints) : le social retombe sur « personne avec qui jouer », sans boucle de recherche infinie ni réflexion à chaque image. Test à la tâche 10.

---

### Task 1: Decor footprints and plural names

**Files :**
- Modify : `data/decor_types.json`, `src/core/decor/decor_type_def.gd`, `src/core/decor/decor_type_registry.gd`
- Test : `tests/core/test_decor_types.gd`

**Interfaces :**
- Produit : `DecorTypeDef.pied: float` (≥ 0) et `DecorTypeDef.pluriel: String`, lus depuis le JSON. Les valeurs de `pied` sont celles des contraintes. Pour `pluriel` : « chênes », « bouleaux », « saules pleureurs », « sapins », « pins », « épicéas enneigés », « arbres morts », « buissons », « buissons à baies », « ronces », « fougères », « roseaux », « hautes herbes », « champignons », « rochers », « gros rochers moussus », « éboulis », « pierres dressées », « souches », « troncs couchés ».
- Un `pied` absent vaut `0`, un `pied` négatif est une erreur. Un `pluriel` absent devient le `name` en minuscules.

- [ ] Tests :
  - `get_def("chene").pied == 8` et `pluriel == "chênes"` ;
  - `get_def("fougeres").pied == 0` ;
  - un type sans `pied` vaut 0 ;
  - `"pied": -1` donne une erreur ;
  - un type sans `pluriel` prend le nom en minuscules.
- [ ] Échec, implémentation, succès. Suite verte. Commit `feat: pied et pluriel des types de décor (ADR-0017)`.

### Task 2: Game clock, settings and tuning

**Files :**
- Create : `src/core/sim/game_clock.gd`, `src/core/sim/sim_settings.gd`, `src/core/sim/sim_tuning.gd`
- Test : `tests/core/test_game_clock.gd`

**Interfaces :**
- Produit : `GameClock`, avec :
  - `minutes := 0.0` et `paused := false` ;
  - `const OPENING := 1080.0` ;
  - `advance(real_seconds: float) -> float`, qui rend les minutes avancées (0 en pause) ;
  - `day() -> int` ;
  - `minute_of_day() -> int` ;
  - `hour() -> int` ;
  - `label() -> String` ;
  - `static fmt_hm(m: float) -> String`, qui donne `"21:40"`.
- Produit : `SimSettings`, avec :
  - `opening_count := 8`, borné de 1 à 12 par un setter ;
  - `patience_index := 2`, borné de 0 à 4 ;
  - `patience_factor() -> float`, qui suit le tableau des contraintes ;
  - `const PATIENCE_LABELS := ["Très patients", "Patients", "Normal", "Exigeants", "Très exigeants"]` ;
  - `to_dict()` et `static from_dict(d) -> SimSettings`.
- Produit : `SimTuning`, toutes les constantes des contraintes, plus `static patience_minutes(patience: float, settings: SimSettings, returned: bool) -> float`.

- [ ] Tests :
  - `advance(60)` à 1 080 donne `Jour 1 · 19:00` ;
  - 1 440 minutes plus tard, on est au `Jour 2` ;
  - en pause, `advance` rend 0 ;
  - `opening_count = 40` devient 12 ;
  - `patience_factor()` vaut 1.0 par défaut et 0.5 à l'index 4 ;
  - `patience_minutes(1.0, défaut, false) == 45`, et `× 0.6` pour un joueur revenu ;
  - aller-retour `to_dict` → `from_dict`.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 3: Navigation grid

**Files :**
- Create : `src/core/sim/nav_grid.gd`
- Test : `tests/core/test_nav_grid.gd`

**Interfaces :**
- Consomme : `WorldData` (blocs débloqués, `layers`, signaux `layer_decor_changed`, `layers_changed`, `chunk_unlocked`), `DecorTypeRegistry` (`pied`).
- Produit : `NavGrid`, avec :
  - `const CELL := 16.0` et `const AGENT_RADIUS := 5.0` ;
  - `revision: int` ;
  - `bind(world: WorldData, registry: DecorTypeRegistry) -> void`, qui construit la grille et se branche sur les signaux ;
  - `is_free(p: Vector2) -> bool` ;
  - `nearest_free(p: Vector2) -> Vector2`, le centre de la case libre la plus proche (spirale d'au plus 12) ou `p` si aucune ;
  - `find_path(from: Vector2, to: Vector2) -> PackedVector2Array`, sans `from`, terminé par la cible ramenée sur une case libre ; vide si inatteignable ;
  - `segment_clear(a: Vector2, b: Vector2) -> bool`, faux si une case touchée par le segment est pleine.
- Règles : ADR-0017 §3. Une case est pleine dans un bloc verrouillé, ou si son centre est à moins de `pied × taille + 5` d'un pied de décor, tous calques confondus, cachés compris. On garde l'index `id → Rect2i` des cases que chaque élément remplit, pour les libérer quand il bouge.

- [ ] Tests (un monde de test de 2 × 2 blocs débloqués) :
  - un chemin en ligne droite sur un terrain vide n'a qu'un seul point ;
  - un chêne (`pied 8`) entre `from` et `to` : le chemin a au moins 2 points, et chaque segment vérifie `segment_clear` ;
  - une cible dans un bloc verrouillé est ramenée sur une case libre ;
  - un mur de rochers complet rend le chemin vide ;
  - des fougères (`pied 0`) ne bloquent rien ;
  - le décor d'un calque caché bloque ;
  - après un `place_decor` sur la session, `is_free` au pied de l'élément devient faux et `revision` augmente. Après `undo`, `is_free` redevient vrai *(Review Focus 1)* ;
  - après un déplacement d'élément (`begin_move` / `preview_move` / `end_move`), l'ancienne place est libre et la nouvelle pleine ;
  - `nearest_free` d'un point au pied d'un rocher rend un point libre à moins de `pied + 5 + 16` ;
  - après un déblocage, la grille couvre le nouveau bloc et l'arbre posé avant bloque toujours *(Review Focus 4)*.
- [ ] Échec, implémentation, succès. Suite verte. Commit `feat: grille de navigation cachée (ADR-0017 §3)`.

### Task 4: Adventurers and their personality

**Files :**
- Create : `data/adventurer_names.json`, `src/core/sim/adventurer.gd`, `src/core/sim/adventurer_roller.gd`
- Test : `tests/core/test_adventurer_roller.gd`

**Interfaces :**
- Produit : `data/adventurer_names.json`, avec :
  - `{"humains": [...], "orcs": [...], "elfes": [...], "lapinins": [...], "commune": [...]}` ;
  - au moins 30 noms par liste ;
  - les noms de la spec : Aldric, Tomas, Nessa, Ysolde (humains) ; Brakka, Mork, Thrag (orcs) ; Liora, Eldrin, Selwyn (elfes) ; Gundra et Bolgar dans `commune`.

  Les races d'exemple sont reconnues par leur nom, `Humains`, `Orcs`, `Elfes` et `Lapinins` (celui de `example_races.json`). Si leur nom change, elles passent sur la liste commune.
- Produit : `Adventurer` (RefCounted), avec :
  - `enum Status { EN_LIGNE, HORS_LIGNE, PARTI, REVENU }` et `enum Caractere { ENJOUE, NEUTRE, RONCHON }` ;
  - `const WISHES := ["metiers", "exploration", "quetes", "social", "combat"]` et `const WISH_NAMES` ;
  - identité : `id`, `nom`, `race_id`, `graine`, `inscrit: float` ;
  - personnalité : `penchants: PackedFloat32Array` (5), `patience`, `bavardage` (0..1), `caractere` ;
  - habitudes : `profil`, `debut: int` (minute du jour), `duree: int`, `frequence` ;
  - état : `status`, `online: bool` (vrai pour `EN_LIGNE` et pour un `REVENU` connecté), `humeur: float`, `pos: Vector2`, `temps_de_jeu: float`, `derniere_presence: float` ;
  - plaintes et départs : `plaintes: Dictionary` (clé → minutes de jeu des dernières plaintes), `mauvaises_sessions: int`, `depart: Dictionary` (`{t, raison, changes}`), `retours: int`, `race_snapshot: Dictionary` ;
  - lieux : `visites: Dictionary` (case de lieu → minute), `coins: Dictionary` (case → score) ;
  - `journal: Array[JournalEntry]` et `relations: Dictionary` (id → `Relation`) ;
  - session en cours, non sauvegardée : `activity`, `path`, `target`, `next_think`, `patience_left`, `seek_wish`, `talk_with`, `session_start`, `session_end`, `session_mood_gain`, `session_renounced`, `dir`, `moving` ;
  - `main_wish() -> String` (le plus grand penchant) et `wish_index(w) -> int` ;
  - `to_dict()` et `static from_dict(d) -> Adventurer` (sans l'état de session).
- Produit : `AdventurerRoller.roll(id: int, graine: int, race: RaceDef, names: Dictionary, taken: Dictionary, inscrit: float) -> Adventurer`. Tout est tiré par `RaceRoller.fnv1a("%d|%s" % [graine, trait])`, selon les contraintes :
  - 1 ou 2 envies fortes, entre 0,6 et 1 ; les autres entre 0,05 et 0,45 ;
  - caractère enjoué 30 %, neutre 45 %, ronchon 25 % ;
  - habitudes selon les contraintes ;
  - un nom pris dans la liste de la race, sans doublon dans `taken`. Si la liste est épuisée, la liste commune ; puis un nom de la liste commune suivi de ` 2`, ` 3`, etc. ;
  - humeur `MOOD_START` ± caractère.
- Produit : `AdventurerRoller.load_names(path := "res://data/adventurer_names.json") -> Dictionary`.

- [ ] Tests :
  - la même graine donne le même aventurier ;
  - sur 400 graines : toujours 1 ou 2 penchants ≥ 0,6 et les autres ≤ 0,45 ; les trois caractères à ± 6 points de leur part ; le profil `soir` entre 44 et 56 % ;
  - `debut` est toujours dans la plage de son profil, et `duree` entre 30 et 240 ;
  - un orc reçoit un nom de la liste `orcs`, et une race « Sylvains » un nom de la liste commune ;
  - 40 tirages dans une liste de 30 ne donnent aucun doublon ;
  - `from_dict(to_dict())` garde tous les champs sauvegardés.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 5: Journal and relations

**Files :**
- Create : `src/core/sim/journal_entry.gd`, `src/core/sim/relation.gd`, `src/core/sim/journal_format.gd`
- Test : `tests/core/test_journal.gd`

**Interfaces :**
- Produit : `JournalEntry`, avec :
  - `t: float`, `k: String`, `txt: String`, `who := -1`, `n := 0` ;
  - `const KINDS := ["connexion", "deconnexion", "pense", "dit", "repond", "rencontre", "decouvre", "cherche", "renonce", "depart", "retour"]` ;
  - `const FILTERS := {"pensees": ["pense"], "paroles": ["dit", "repond"], "rencontres": ["rencontre"], "connexions": ["connexion", "deconnexion", "depart", "retour"], "decouvertes": ["decouvre"]}` ;
  - `const FUTURE_FILTERS := [["combats", "Combats", "les combats"], ["butin", "Butin", "les objets"], ["echanges", "Échanges", "l'hôtel des ventes"], ["quetes", "Quêtes", "les quêtes"], ["metiers", "Métiers", "les métiers"]]` ;
  - `to_dict()` et `from_dict()`.
- Produit : `Relation`, avec :
  - `other: int`, `affinite: float` (−1..1), `rencontres: int`, `derniere: float` ;
  - `label() -> String`, qui rend « Ami », « Le froisse » ou « Connaissance » selon les seuils ;
  - `to_dict()` et `from_dict()`.
- Produit : `JournalFormat` (statique), avec :
  - `sessions(journal: Array[JournalEntry], now: float) -> Array[Dictionary]`, sous la forme `{title, range, entries}`, la session la plus récente en premier et les entrées de chaque session de la plus récente à la plus ancienne ;
    - `title` vaut « Ce soir » (aujourd'hui, début ≥ 17:00), « Aujourd'hui », « Hier » ou « Jour N » ;
    - `range` vaut `"20:58 – maintenant"` si la session est en cours, ou `"21:05 – 23:10"` ;
    - un départ ou un retour hors session forme sa propre session ;
  - `line(e: JournalEntry, names: Callable) -> Dictionary`, sous la forme `{verb, text, who_name}` : `"pense"` → verbe « pense » ; `"repond"` → verbe « répond », avec le nom de l'auteur ; `"rencontre"` → « Retrouve Brakka, 5ᵉ fois » (« Rencontre Brakka » la première fois) ; etc. ;
  - `since(t: float, now: float) -> String` : `"42 min"`, `"1 h 12"`, `"hier"`, `"3 jours"` ;
  - `seen(a: Adventurer, now: float) -> String` : `"maintenant"`, `"il y a 5 h"`, `"il y a 3 j"`.

- [ ] Tests :
  - un journal de deux sessions (hier 21:05–23:10, ce soir 20:58 en cours) donne 2 sessions « Ce soir 20:58 – maintenant » puis « Hier 21:05 – 23:10 », les entrées dans l'ordre inverse ;
  - `label()` aux bornes : 0,45 → Ami, 0,44 → Connaissance, −0,2 → Connaissance, −0,21 → Le froisse ;
  - `line` d'une rencontre `n = 5` donne « Retrouve Brakka, 5ᵉ fois » ;
  - `since(0, 42)` vaut `"42 min"` et `since(0, 72)` vaut `"1 h 12"` ;
  - aller-retour des dictionnaires.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 6: Phrasebook

**Files :**
- Create : `data/phrases.json`, `src/core/sim/phrasebook.gd`
- Test : `tests/core/test_phrasebook.gd`

**Interfaces :**
- Produit : `data/phrases.json`, sous la forme `{"<sujet>": {"enjoue": [...], "neutre": [...], "ronchon": [...]}}`.
  - Sujets : `salut`, `au_revoir`, `plainte_recolte`, `plainte_monstres`, `plainte_quetes`, `plainte_personne`, `plainte_tour`, `question_recolte`, `question_monstres`, `question_quetes`, `reponse_oui`, `reponse_non`, `decor_dense`, `decor_vide`, `decor_vegetation`, `decor_rochers`, `repere_ressource`, `nouveau_bloc`, `decouverte`, `humeur_bonne`, `humeur_mauvaise`, `menace_depart`, `retour`.
  - Au moins **8 tournures par sujet et par caractère**, courtes, ton chat de MMO, en français.
  - Des repères `{decor}` (pluriel du type), `{lieu}` et `{nom}`.
  - Elles doivent contenir les phrases de la spec et de la maquette :
    - « Quelqu'un sait où on trouve du minerai ? » ;
    - « Aucune idée, j'ai rien vu non plus. » ;
    - « Joli coin, ces {decor}. » ;
    - « C'est vide par ici. » ;
    - « Plein de {decor} ici… dommage qu'on ne puisse rien en faire. » ;
    - « Encore rien à récolter par ici… » ;
    - « Si demain c'est pareil, j'arrête. » ;
    - « J'ai fait le tour. » ;
    - « Il n'y a rien à récolter ici… ».
- Produit : `Phrasebook`, avec :
  - `load_from_file(path := "res://data/phrases.json") -> PackedStringArray`, qui rend les erreurs. Un sujet de la liste ci-dessus qui manque, ou qui a moins de 8 tournures pour un caractère, est une erreur ;
  - `pick(topic: String, caractere: int, rng: RandomNumberGenerator, vars := {}, avoid := PackedStringArray()) -> String` : une tournure qui n'est ni la dernière de cet aventurier ni dans `avoid` (les phrases dites à moins de 300 unités dans les 2 dernières minutes de jeu, que `Simulation` fournit), avec ses repères remplacés.

- [ ] Tests :
  - le fichier livré se charge sans erreur ;
  - un sujet à 7 tournures donne une erreur ;
  - 50 tirages de suite ne rendent jamais deux fois la même phrase de suite, avec `avoid` = la précédente ;
  - `{decor}` est remplacé par `"chênes"` ;
  - aucune phrase rendue ne contient `{`.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 7: Places and decor sense

**Files :**
- Create : `src/core/sim/place_namer.gd`, `src/core/sim/decor_sense.gd`
- Test : `tests/core/test_places.gd`

**Interfaces :**
- Produit : `PlaceNamer` (statique), avec :
  - `cell_of(p: Vector2) -> Vector2i`, en cases de `PLACE_CELL` ;
  - `cell_center(c: Vector2i) -> Vector2` ;
  - `name_of(p: Vector2, arrival: Vector2, world: WorldData, registry: DecorTypeRegistry) -> String`. À moins de 400 de l'arrivée, il rend « près de l'arrivée ». Sinon, le lieu de la famille dominante dans un rayon de 300 (`arbres` → « la forêt », `roches` → « les rochers », `vegetation` → « les buissons », `bois` → « les vieux bois », rien → « la plaine »), suivi de la direction depuis l'arrivée en 8 secteurs. Le nord est en haut, donc `y` négatif. On obtient « au nord », « au nord-est », « à l'est », « au sud-est », « au sud », « au sud-ouest », « à l'ouest » ou « au nord-ouest », par exemple « la forêt au nord ».
- Produit : `DecorSense.around(p: Vector2, radius: float, world: WorldData, registry: DecorTypeRegistry) -> Dictionary`, qui rend `{count, dominant_type, dominant_family, by_family}`, tous calques confondus.

- [ ] Tests :
  - à 200 de l'arrivée : « près de l'arrivée » ;
  - 10 chênes à 1 000 au-dessus de l'arrivée : « la forêt au nord » ;
  - 3 rochers à 900 à droite : « les rochers à l'est » ;
  - rien autour, 1 000 en bas à gauche : « la plaine au sud-ouest » ;
  - `around` compte 10 chênes et rend `dominant_type == "chene"`.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 8: Simulation core: opening, schedule, movement

**Files :**
- Create : `src/core/sim/sim_state.gd`, `src/core/sim/simulation.gd`
- Modify : `src/core/world_data.gd` (`var sim := SimState.new()`), `src/core/world_session.gd`
- Test : `tests/core/test_simulation_core.gd`

**Interfaces :**
- Consomme : tâches 2 à 7.
- Produit : `SimState`, avec :
  - `clock: GameClock`, `settings: SimSettings` ;
  - `arrival := Vector2.INF`, `opened := false` ;
  - `world_changes := 0` et `place_changed: Dictionary` (case de lieu → minute) ;
  - `next_id := 1`, `rng_state := 0` ;
  - `adventurers: Array[Adventurer]` ;
  - `by_id(id) -> Adventurer` et `online() -> Array[Adventurer]`.
- Produit : `Simulation` (RefCounted), avec :
  - les signaux `bubble(adventurer_id: int, kind: String, text: String)` (`kind` vaut `parole`, `pensee` ou `emote` ; le texte d'une émote est son id), `connected(id)`, `disconnected(id)`, `status_changed(id)` et `progressed` ;
  - `setup(world: WorldData, decor_registry: DecorTypeRegistry, race_parts: RacePartRegistry) -> void`, qui crée `NavGrid`, charge les noms et les phrases, et se branche sur les signaux du monde pour compter les changements (`world_changes += 1` et `place_changed` de la case touchée) ;
  - `step(real_delta: float) -> void` : il ouvre le serveur si `not opened`, avance l'horloge, fait les connexions et déconnexions prévues, fait réfléchir au plus 4 aventuriers dus, puis avance les déplacements ;
  - `force_think(id)` et `place_of(p) -> String`, pour les tests et l'affichage ;
  - `on_race_removing(race: RaceDef) -> void` (tâche 11) et `nav() -> NavGrid`.
- **Ouverture :**
  - l'horloge passe à `GameClock.OPENING` si elle est avant, ce qui couvre aussi un monde plus ancien ;
  - `arrival` vaut `nearest_free(centre des blocs de départ)` ;
  - on tire `opening_count` aventuriers, sur des races choisies à chances égales par `rng` ;
  - chacun a `inscrit = 1080` et une connexion du soir de l'ouverture entre 18:00 et 21:00 ;
  - la première connexion se fait à `nearest_free(arrival + petit décalage)`, ce qui couvre du décor posé sur le point d'arrivée ; les suivantes se font à `pos`, et aussi par `nearest_free`.
- **Journée :** à chaque passage de minuit, et à l'ouverture pour le Jour 1, chaque aventurier non parti reçoit son créneau du jour (contraintes et ADR-0017 §4). `connexion` et `deconnexion` sont notées au journal ; `temps_de_jeu` et `derniere_presence` se tiennent à jour.
- **Déplacement :**
  - avancer le long de `path` à `WALK_SPEED × real_delta` ;
  - `dir` suit le mouvement : `FACE` vers le bas, `DOS` vers le haut, `PROFIL` ou `PROFIL_G` quand `|dx| > |dy|` ;
  - si `NavGrid.revision` change, vérifier le reste du chemin et le recalculer au besoin, et pousser par `nearest_free` un pied tombé dans une case pleine.
- **`WorldSession` :**
  - `var simulation: Simulation`, recréée dans `_set_world` ;
  - `step_simulation(real_delta)` ;
  - `toggle_pause()` ;
  - le signal `progressed` appelle `_set_dirty(true)`.
- Dans cette tâche, la réflexion se limite à `IDLE` puis à une balade vers un point libre au hasard à moins de 600. Les vraies activités viennent à la tâche 9.

- [ ] Tests (monde de test de 4 × 4 blocs, `opening_count = 8`) :
  - la première image ouvre le serveur : 8 aventuriers inscrits, aucun doublon de nom ;
  - après 180 minutes de jeu, chacun s'est connecté au moins une fois, la première fois à moins de 32 de `arrival` ;
  - un aventurier connecté se déconnecte à `session_end` et son journal contient `connexion` puis `deconnexion` ;
  - le Jour 2, un `quotidien` se connecte à ± 30 min de `debut` ;
  - un aventurier en marche ne traverse jamais une case pleine : on vérifie `is_free` à chaque image sur 2 000 images, dans une forêt ;
  - un chêne posé sur son chemin le fait repartir sur un chemin libre, et un chêne posé sur son pied le pousse sur une case libre *(Review Focus 1)* ;
  - un bloc débloqué pendant une balade ajoute ses cases de lieu à `place_changed` *(Review Focus 4)* ;
  - deux simulations de la même graine, avancées pas à pas de la même façon, ont les mêmes positions.
- [ ] Échec, implémentation, succès. Suite verte. Commit `feat: simulation des aventuriers, ouverture et journée (ADR-0017)`.

### Task 9: Activities, mood, patience and thoughts

**Files :**
- Modify : `src/core/sim/simulation.gd`
- Create : `src/core/sim/activities.gd`, qui garde `Simulation` lisible : les fonctions statiques de choix et de déroulé de chaque activité
- Test : `tests/core/test_activities.gd`

**Interfaces :**
- Produit : `Activities` (statique), avec :
  - `choose(a: Adventurer, ctx: Dictionary, rng) -> String`. Le résultat vaut `exploration`, `social` ou un `seek:<envie>`, avec les poids de l'ADR-0017 §4. `ctx` vaut `{nothing_to_explore: bool, others_online: int, recent_failures: Dictionary}` ;
  - `explore_target(a, sim_state, nav, rng) -> Vector2`, une case non visitée ou changée depuis la visite, tirée parmi les 3 plus proches ; `Vector2.INF` s'il n'y en a pas ;
  - `seek_target(a, nav, rng) -> Vector2`, un point libre entre 300 et 900.
- **Règles :**
  - **Explorer :** à l'arrivée dans une case de lieu nouvelle, on note `decouvre` (« découvre {lieu} »), l'humeur gagne `+3` (au plus `+15` par session), on enregistre la visite et le coin gagne `+3`. Sans cible, on note `pense « J'ai fait le tour. »`, on ajoute la plainte `tour` et l'humeur perd `−4`.
  - **Chercher** (métiers, combat ou quêtes) : le début d'une recherche note `cherche` (« Cherche un coin à récolter », « Cherche des monstres », « Cherche une quête »). `patience_left` démarre à `SimTuning.patience_minutes` et baisse de 1 par minute de jeu. Une plainte est dite à voix haute environ toutes les 8 minutes : `plainte_<x>` ou `question_<x>`. Pour les métiers, si `DecorSense.around(pos, 120)` compte des arbres ou des rochers, la phrase vient de `repere_ressource` avec `{decor}`. À zéro, on note `renonce` (« Renonce à chercher … »), on ajoute la plainte, l'humeur perd `−8` et l'activité change.
  - **Pensées :** à chaque réflexion, avec une chance `THOUGHT_CHANCE`, une pensée tirée du contexte :
    - `nouveau_bloc` en entrant dans une case de lieu d'un bloc débloqué depuis moins de 2 jours de jeu, avec l'émote `surpris` ;
    - `decor_dense` si au moins 5 éléments à moins de 160 (humeur `+2`, coin `+2`) ; `decor_rochers` à la place si la famille dominante est `roches`, et `decor_vegetation` si c'est `vegetation` ;
    - `decor_vide` si aucun à moins de 250 (humeur `−1`) ;
    - `humeur_mauvaise` ou `menace_depart` sous 35 ;
    - `humeur_bonne` au-dessus de 75.

    La pensée est notée `pense` et émise en bulle `pensee`.
  - **Émotes :** `content` après une découverte, `perdu` en cherchant à mi-patience, `fache` au renoncement, `ennui` quand il n'y a plus rien à explorer, `reflechit` quand il change d'activité, `surpris` en voyant un bloc tout neuf.
  - **Fin de session anticipée :** sous `MOOD_EARLY_LOGOFF`, la déconnexion est immédiate. Le journal note « Part fâché, une heure plus tôt que d'habitude » : l'écart réel est arrondi à l'heure, ou en minutes sous une heure.
  - **Hors ligne :** l'humeur remonte de `+2` par heure de jeu, sans dépasser 70.

- [ ] Tests :
  - avec des penchants `[1, 0, 0, 0, 0]`, `choose` rend toujours `seek:metiers` ;
  - avec `[0, 1, 0, 0, 0]` et `nothing_to_explore`, le poids de l'exploration est × 0,2 ;
  - un explorateur seul sur 4 × 4 blocs finit par noter `decouvre`, puis « J'ai fait le tour. » quand tout est visité ;
  - un chercheur de métiers renonce après `patience_minutes` (± 1 minute), avec la plainte `recolte` et l'humeur `−8` ;
  - près de 3 chênes, une de ses phrases contient « chênes » ;
  - une humeur forcée à 20 provoque une déconnexion avant `session_end`, avec « Part fâché » au journal ;
  - 3 heures hors ligne font remonter l'humeur de 40 à 46.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 10: Encounters, conversations and relations

**Files :**
- Modify : `src/core/sim/simulation.gd`, `src/core/sim/activities.gd`
- Test : `tests/core/test_social.gd`

**Interfaces :**
- **Social :** la cible est d'abord un ami en ligne (affinité ≥ 0,45), qu'il rejoint en courant (`RUN_SPEED`). Sinon, l'aventurier en ligne le plus proche qui ne le froisse pas. Personne en ligne : la recherche se fait en patience comme un `seek`, avec la plainte `personne` *(Review Focus 5 : la réflexion reste à une par minute de jeu)*.
- **Conversation :** quand deux aventuriers libres sont à moins de `MEET_DISTANCE`, et que l'un des deux cherche le social (ou qu'un bavard tente sa chance, avec une chance de `bavardage × 0.3`) :
  - les deux passent en `TALK`, face à face ;
  - ils échangent de 2 à 6 répliques, une toutes les 3 minutes de jeu, chacun à son tour : `salut` ; une question liée à leur plainte ou un mot sur le décor ; `reponse_oui` ou `reponse_non` ; et `au_revoir` à la fin ;
  - chaque réplique est notée `dit` chez celui qui parle, `repond` (`who` = celui qui parle) chez l'autre, et émise en bulle `parole`.
- **Salut en passant :** un aventurier qui ne cherche pas le social et en croise un autre à moins de `GREET_DISTANCE` dit une seule réplique `salut`, avec une chance de `bavardage × 0.5`. Ça compte comme une rencontre.
- **Rencontre :** chaque côté met à jour sa `Relation` (`rencontres += 1`, `derniere`) et note `rencontre` (`n` = rencontres).
- **Affinité** (pour chaque sens) :
  - `+0.08 × (similitude des penchants − 0.3)`, avec la similitude cosinus des 5 penchants ;
  - `+0.10` si les deux ont la même plainte la plus récente ;
  - selon les caractères : enjoué–enjoué `+0.05`, ronchon–ronchon `+0.03`, ronchon face à enjoué `−0.06` (du côté du ronchon) et `−0.03` (du côté de l'enjoué) ;
  - plus un bruit de ±0,03 tiré par `rng`.

  Effet sur l'humeur : bonne discussion (variation > 0) `+4`, ami croisé `+5`, rencontre qui le froisse `−5`.
- **Évitement :** un aventurier évite ceux qui le froissent. Il ne les prend jamais pour cible et ne lance pas de conversation avec eux.

- [ ] Tests :
  - deux sociables posés à 200 l'un de l'autre se rejoignent et échangent de 2 à 6 répliques en alternance. Le journal de A contient `dit` et `repond` avec `who = B` ;
  - deux penchants identiques et des caractères enjoués font monter l'affinité dans les deux sens ;
  - un ronchon face à un enjoué fait baisser l'affinité du ronchon davantage ;
  - après assez de rencontres pour passer 0,45, `label() == "Ami"`, et le prochain social le rejoint en courant ;
  - un sociable seul en ligne note la plainte `personne` après sa patience, sans réfléchir plus d'une fois par minute de jeu sur 600 minutes *(Review Focus 5)* ;
  - un aventurier que B froisse ne cible jamais B ;
  - **une soirée à 8 aventuriers** (18:00 à 23:00) : aucune paire n'a la même suite d'activités, et aucune phrase n'est dite deux fois à moins de 300 unités en moins de 2 minutes de jeu (spec, « Ce qui ferait échouer le palier »).
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 11: Departures, returns and race edits

**Files :**
- Modify : `src/core/sim/simulation.gd`, `src/core/world_session.gd`
- Test : `tests/core/test_departures.gd`

**Interfaces :**
- **Départ :** à chaque déconnexion, on met à jour `mauvaises_sessions` : `+1` après une mauvaise session, remise à 0 sinon. On tire ensuite `p` selon les contraintes.
  - Si le départ est tiré :
    - `status = PARTI`, `depart = {t, raison, changes: world_changes}` ;
    - la raison est la plainte la plus fréquente des 3 derniers jours de jeu, ou `tour` s'il n'y en a pas ;
    - le journal note `depart` (« Quitte le jeu : rien à récolter ») ;
    - on émet `status_changed`.
- **Retour :** chaque jour à 12:00, selon les contraintes. Un retour donne `status = REVENU`, `retours += 1`, et le journal note `retour` (« Revient voir si le jeu a changé, après 6 jours »). Le joueur reprend des créneaux dès ce jour-là.
  - Sa patience est × 0,6.
  - Une nouvelle mauvaise session lui fait redoubler `p`, et le journal note « Repart : toujours <raison> ».
- **Modifier une race :** rien côté simulation, l'apparence suit `revision`.
- **Supprimer une race :** chaque aventurier de cette race, quel que soit son statut sauf déjà `PARTI` pour la raison `race`, est déconnecté s'il était en ligne. Il passe `PARTI`, avec la raison `race`, et `race_snapshot = race.to_dict()` est pris **avant** la suppression. Il ne revient jamais.
- **`WorldSession` :**
  - `race_player_count(id: int) -> int`, qui compte les joueurs non partis de la race ;
  - `remove_race` appelle `simulation.on_race_removing(race)` avant d'effacer la race.
- **Changements du monde :** `world_changes` augmente à chaque bloc débloqué, à chaque élément de décor posé, déplacé ou retiré, et à chaque bloc de sol peint (au plus 1 par bloc et par minute de jeu).

- [ ] Tests :
  - une humeur de fin à 10 avec 3 mauvaises sessions donne un départ dans au moins 90 % de 200 tirages. Une humeur de 60 n'en donne jamais ;
  - la raison du départ est la plainte la plus fréquente ;
  - aucun retour avant 3 jours ; après 10 jours et 20 changements, le retour arrive dans les 10 jours suivants pour au moins 80 % de 100 graines ;
  - un joueur revenu et déçu repart, et le journal contient « Repart : toujours » ;
  - supprimer les Orcs avec 2 orcs, dont un en ligne : les deux passent `PARTI`/`race`, avec un `race_snapshot` non vide, et `race_player_count` valait 2 avant ;
  - un aventurier `race` n'est jamais tiré au retour.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 12: Save format 6

**Files :**
- Modify : `src/core/world_serializer.gd`, `src/core/sim/sim_state.gd`
- Test : `tests/core/test_world_serializer.gd`

**Interfaces :**
- `FORMAT_VERSION := 6`. `world.json` gagne `"simulation": SimState.to_dict()` :
  - `{minutes, paused, settings, arrival: [x, y], opened, world_changes, place_changed, next_id, rng_state, adventurers: [...]}` ;
  - `place_changed` est une liste de `[cx, cy, minute]`.
- Chaque aventurier est écrit par `Adventurer.to_dict()`, journal et relations compris.
- Le `rng_state` est sauvegardé en chaîne, comme la graine du monde.
- **Format 5 et avant :** `SimState` neuf, `opened = false`.
- **Au rechargement :**
  - les aventuriers en ligne le restent, à leur `pos`, avec une nouvelle décision à la première réflexion et une fin de session recalculée à partir de leur créneau du jour ;
  - un `talk_with` n'est jamais sauvegardé *(Review Focus 2)*.
- Un `race_id` inconnu chez un aventurier non parti le fait partir avec la raison `race`, sans `race_snapshot` (portrait neutre).

- [ ] Tests :
  - aller-retour d'un monde après 300 minutes de simulation : mêmes aventuriers, statuts, humeurs, positions, journaux, relations, horloge, réglages et état du tirage. Les 100 minutes suivantes donnent les mêmes positions que sans sauvegarde ;
  - sauvegarder pendant une conversation, puis recharger : les deux sont en ligne, sans `talk_with`, et repartent sur une nouvelle activité *(Review Focus 2)* ;
  - un monde de format 5 s'ouvre avec `opened == false` et s'ouvre à la première image ;
  - un `race_id` inconnu donne un départ `race`.
- [ ] Échec, implémentation, succès. Suite verte. Commit `feat: format de sauvegarde 6, la simulation (ADR-0017 §6)`.

### Task 13: Adventurers on the map, behind the decor

**Files :**
- Create : `src/view/adventurers/adventurers_view.gd`, `src/view/adventurers/occlusion_planner.gd`
- Modify : `src/view/characters/character_view.gd`, `src/view/world_view.gd`, `src/main.gd` (appel de `session.step_simulation(delta)` dans `_process`)
- Test : `tests/view/test_adventurers_view.gd`

**Interfaces :**
- Produit : `AdventurersView` (Node2D), avec :
  - `bind(session: WorldSession, characters: CharacterView)` ;
  - à chaque image, la conversion des aventuriers en ligne en `CharacterGroup` d'un membre `(race_id, graine)`. L'id du groupe vaut `100000 + adventurer.id`. L'animation est `MARCHE`, ou `COURSE` vers un ami, ou `REPOS` (à l'arrêt, en conversation, ou en pause) ;
  - `pick(world_pos: Vector2, min_radius: float) -> int`, l'id de l'aventurier sous le curseur, ou −1 ;
  - `selected` et `hovered`. Le sélectionné reçoit un anneau, en passant par un `CharacterGroup` dont l'anneau est forcé (ajouter `CharacterGroup.ring_forced := false`, dessiné par `CharacterView._add_ring` même pour un membre seul) ;
  - le nom au survol, dessiné par un `_draw` au-dessus de `head_anchor` ;
  - le **point d'arrivée** : un petit repère discret au sol (deux anneaux clairs de 10 et 16 unités, opacité 0,35), sous les personnages.
- `CharacterView` passe des mannequins seuls à mannequins + aventuriers : `set_groups` reçoit l'union, construite dans `WorldView`.
- Produit : `OcclusionPlanner.plan(bodies: Array[Dictionary], decor_view: DecorView, world: WorldData) -> Array[Dictionary]`. Les `bodies` sont les individus dans l'ordre de dessin, `{key_y, rect}`. Le résultat est une suite de tronçons `{kind: "corps", from, to}` ou `{kind: "decor", items: [{layer_id, id}]}`.
  - Un élément d'un calque visible est un occultant si sa boîte (la transformation de son instance appliquée au quad de la case) recoupe la boîte d'au moins un individu **et** si son pied est plus bas que le pied de cet individu.
  - Les occultants et les individus sont fusionnés et triés par `y` du pied.
- `CharacterView` dessine les tronçons :
  - un `MultiMeshInstance2D` de corps par tronçon `corps` ;
  - un `MultiMeshInstance2D` au matériau du décor par tronçon `decor`, avec les instances de `DecorView.item_instance` et l'opacité du calque.

  Les instances sont tirées d'une réserve et réutilisées. Sans décor qui recouvre, il n'y a qu'un tronçon : le comportement de l'ADR-0016 est inchangé.
- Produit : `CharacterView.segments() -> Array[Dictionary]`, pour les tests.
- **Pause :** tous les aventuriers sont en `REPOS`.

- [ ] Tests :
  - 3 aventuriers en ligne donnent 3 groupes d'id `100000 + id` ;
  - un aventurier dont le pied est juste au-dessus d'un chêne qui le recouvre donne les tronçons `[corps, decor(chêne)]` ;
  - un aventurier sous le chêne donne `[corps]` seul ;
  - deux aventuriers de part et d'autre du chêne donnent `[corps(A), decor, corps(B)]` ;
  - le décor d'un calque caché n'occulte pas ;
  - `pick` trouve l'aventurier à son pied et rend −1 à 30 unités ;
  - en pause, tous les groupes sont en `REPOS` ;
  - les tests existants de `CharacterView` et des mannequins restent verts.
- [ ] Échec, implémentation, succès. Suite verte. Commit `feat: aventuriers sur la carte, derrière le décor (ADR-0017 §5)`.

### Task 14: Speech, thought and emote bubbles

**Files :**
- Create : `src/view/ui/sim/sim_theme.gd`, `src/view/ui/sim/bubble_layer.gd`, `src/view/ui/sim/line_icons.gd`
- Modify : `src/view/ui/editor_ui.gd` (ajout du `BubbleLayer` sous les panneaux)
- Test : `tests/view/test_bubble_layer.gd`

**Interfaces :**
- Produit : `SimTheme` (statique) : les couleurs des contraintes, `font()` (un `SystemFont` « Segoe UI Variable Text », puis « Segoe UI »), `glass_box()`, `paper_box()` et `wish_color(w: String) -> Color`.
- Produit : `LineIcons.draw(canvas: CanvasItem, id: String, rect: Rect2, color: Color, width := 1.6)`.
  - Il trace au trait les icônes des maquettes : `sprout`, `pin`, `flag`, `meet`, `sword`, `clock`, `mood`, `cal`, `star`, `coin`, `camera`, `close`, `search`, `sliders`, `chev`, `up`, `down`, `logout`, `sun`, `moon`, `pause`, `play`, `people`, plus les émotes `content`, `surpris`, `perdu`, `ennui`, `fache` et `reflechit`.
  - Un id inconnu ne dessine rien.
- Produit : `BubbleLayer` (Control, plein écran, `mouse_filter = IGNORE`), avec :
  - `bind(session: WorldSession, adventurers: AdventurersView, camera: Camera2D)` ;
  - l'écoute de `Simulation.bubble` ;
  - `visible_bubbles() -> Array[Dictionary]`, sous la forme `{id, kind, text, screen_pos}`.
- **Règles :**
  - parole : carte papier, texte encre `#24262b`, rayon de 10 ;
  - pensée : contour blanc de 1,5 px, sans fond plein, texte blanc, avec deux points de 4 et 2,5 px vers la tête ;
  - émote : rond blanc de 26 px avec l'icône ;
  - la bulle est ancrée au-dessus de `head_anchor` et suit l'aventurier ;
  - au plus 5 bulles de texte : le sélectionné et le suivi d'abord, puis la distance au centre de l'écran ;
  - une bulle de plus pour le même aventurier remplace la précédente ;
  - les seuils de zoom, la durée et le fondu suivent les contraintes ;
  - en pause, les bulles restent figées.

- [ ] Tests :
  - 8 paroles en même temps n'en montrent que 5, et la sélectionnée en fait toujours partie ;
  - au zoom 0,5, une parole n'est pas visible et une émote l'est ; au zoom 0,3, rien ;
  - une phrase de 20 caractères disparaît après 2,8 s ± 0,3 de temps réel, et pas pendant une pause ;
  - une seconde bulle du même aventurier remplace la première.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 15: Figures bar, clock, pause and simulation settings

**Files :**
- Create : `src/view/ui/sim/hud_bar.gd`, `src/view/ui/sim/clock_chip.gd`, `src/view/ui/sim/sim_settings_panel.gd`, `src/core/sim/sim_stats.gd`
- Modify : `src/view/ui/editor_ui.gd` (placement et touche Espace)
- Test : `tests/core/test_sim_stats.gd`, `tests/view/test_sim_hud.gd`

**Interfaces :**
- Produit : `SimStats` (cœur, statique), avec :
  - `online_count(state) -> int` ;
  - `online_delta(state) -> int`, l'écart avec il y a 60 minutes de jeu. `Simulation` garde un relevé par heure de jeu (`state.hourly: Array`, non sauvegardé, vide au chargement : l'écart vaut alors 0) ;
  - `mood_avg(state) -> int` et `mood_delta(state) -> int` ;
  - `top_complaint(state) -> Dictionary`, sous la forme `{key, text, share}`. On compte, parmi les aventuriers en ligne, ceux qui ont émis cette plainte dans les 3 dernières heures de jeu, et `share` est la part en % des aventuriers en ligne. Le résultat est vide s'il n'y en a pas ;
  - `today(state) -> Dictionary`, sous la forme `{partis, revenus}`, pour le jour en cours.
- Produit : `HudBar`, une barre en verre en haut à gauche, en trois cases :
  - « En ligne » `6` `+2` (`+` en ok, `−` en alerte) ;
  - « Humeur » `62 %` `−3` ;
  - « On se plaint » `rien à récolter` ; sans plainte, « personne ».
- Produit : `ClockChip`, une pastille en haut au centre : icône soleil (6 h–20 h) ou lune, et `clock.label()`.
  - Un clic ou `Espace` met en pause : l'icône `pause` s'ajoute et la pastille passe en papier.
  - Un petit bouton à droite (icône `sliders`) ouvre `SimSettingsPanel`, qui contient « Joueurs à l'ouverture » (1–12, grisé si `opened`) et « Patience générale » (5 crans, avec ses noms).
- La barre du haut actuelle d'`EditorUI` (titre, nouveau, charger, sauvegarder, annuler, onglets) reste à sa place. La barre des chiffres et l'horloge se placent juste dessous, à gauche et au centre, et seulement dans l'onglet Carte.

- [ ] Tests :
  - `top_complaint` avec 3 en ligne, dont 2 qui se sont plaints de `recolte` dans les 3 h, donne `{recolte, "rien à récolter", 67}` ;
  - une plainte d'il y a 4 h ne compte pas ;
  - `mood_avg` arrondit ;
  - `today` compte un départ du jour et ignore un départ de la veille ;
  - `Espace` met en pause et relance (`clock.paused`) ;
  - le libellé de l'horloge suit l'heure ;
  - le panneau désactive « Joueurs à l'ouverture » quand `opened`, et modifie `settings.patience_index`.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 16: Adventurer sheet

**Files :**
- Create : `src/view/ui/sim/adventurer_sheet.gd`, `src/view/ui/sim/radar_chart.gd`, `src/view/ui/sim/journal_list.gd`, `src/view/ui/sim/portrait_cache.gd`
- Modify : `src/view/ui/editor_ui.gd` (clic sur la carte, `Échap`), `src/view/camera_controller.gd` (suivi)
- Test : `tests/view/test_adventurer_sheet.gd`

**Interfaces :**
- Produit : `CameraController.follow(target: Callable)`, où `target` rend un `Vector2` ou `Vector2.INF` pour arrêter, et `stop_follow()`. Le suivi s'arrête de lui-même dès un déplacement de caméra à la main (glisser, bords, flèches). Le zoom ne l'arrête pas.
- Produit : `PortraitCache.portrait(a: Adventurer, races: Dictionary, parts, atlas) -> Texture2D`.
  - C'est un rendu de face, à l'échelle 3, dans un `SubViewport` partagé, gardé par `(id, revision de la race)`.
  - Avec `race_snapshot`, la race est reconstruite par `RaceDef.from_dict`. Sans race, on rend un portrait neutre.
  - En headless, on rend une texture vide de 54 × 54.
- Produit : `RadarChart` (Control), avec `set_values(v: PackedFloat32Array, avg: PackedFloat32Array, color: Color)`.
  - Il a 5 branches, aux angles `[-90, -18, 54, 126, 198]` degrés, avec 3 anneaux de repère.
  - La moyenne de la race est tracée en pointillé.
  - Les étiquettes des envies sont autour, et les légendes en dessous, comme dans la maquette.
- Produit : `JournalList` (Control), avec :
  - `set_journal(a: Adventurer, now: float, names: Callable)` ;
  - le signal `name_clicked(id)` ;
  - `set_filter(key: String)` ;
  - une frise verticale par session, d'après `JournalFormat`.
- Produit : `AdventurerSheet` (PanelContainer, colonne de droite de 400 px), avec :
  - `open(id: int)`, `close()` et `current() -> int` ;
  - le signal `locate_pressed(id)` ;
  - un historique de navigation, avec le bouton « ← Retour à <nom> ».
- **Contenu :**
  - **En-tête** : portrait, nom, « <Race> · <statut> » (`JournalFormat.since`), bouton rond `camera` (grisé hors ligne, blanc plein quand on suit) et bouton `close`.
  - **Rail vertical** : Aperçu (`pin`), Journal (`cal`), Relations (`meet`) ; puis, grisés avec une bulle d'aide « Arrive avec … » : Sac, Équipement, Stats, Métiers.
  - **Aperçu :**
    - la carte papier de l'envie en cours : la tuile de la couleur de l'envie, avec son icône, le titre (« Cherche un coin à récolter », « Explore la carte », « Discute avec Brakka », « Hors ligne », « A quitté le jeu : <raison> »), le sous-titre (« depuis 25 min, sans succès », « revient en général vers 20 h », « Il pourra revenir voir si le jeu a changé. ») et la jauge de patience ;
    - « Ses envies » : le radar, avec la moyenne des aventuriers de la même race en pointillé ;
    - « Ses habitudes » : une grille 2 × 2 (« Joue le soir, 19 h – 23 h », « Sessions environ 2 h », « Coin préféré : la forêt au nord » ou « pas encore », « Humeur 48 %, frustré » ; le mot vaut « ravi » à partir de 75, « content » à partir de 55, « mitigé » à partir de 35, « frustré » en dessous) ;
    - « Dernièrement » : les 5 dernières entrées, puis le bouton « Tout son journal ».
  - **Journal :** les filtres Tout, Pensées, Paroles, Rencontres, Connexions et Découvertes, puis les filtres grisés de `FUTURE_FILTERS`, avec une bulle d'aide « Arrive avec <x> ».
  - **Relations :** le filtre Tous / Amis / Connaissances avec leur nombre, puis la liste (portrait, nom, « Orc · croisé 5 fois · il y a 10 min », étiquette et jauge d'affinité), triée par affinité.
- **Navigation :** un clic sur un nom (journal, relations) ouvre l'autre fiche et empile la précédente.
- **Clic sur la carte** (outil Navigation, onglet Carte) : `AdventurersView.pick` sélectionne et ouvre la fiche. Un clic dans le vide ne ferme pas la fiche. `Échap` ferme et désélectionne.
- **Localiser :** `camera.follow(func(): return pos de l'aventurier s'il est en ligne, sinon Vector2.INF)`.
- **Mise à jour :** la fiche se rafraîchit au plus 4 fois par seconde réelle et sur `status_changed`.

- [ ] Tests :
  - `open` d'un aventurier en ligne : le titre de l'en-tête est son nom, le bouton localiser est actif et l'onglet est Aperçu ;
  - « Dernièrement » montre 5 lignes ;
  - un clic sur un nom dans les relations ouvre l'autre fiche, montre « ← Retour à <premier> », et le retour revient à la première ;
  - un parti : le bouton localiser est grisé et la carte dit « A quitté le jeu : … » ;
  - le filtre Paroles ne garde que `dit` et `repond`, et les filtres futurs sont désactivés ;
  - `RadarChart` place la valeur 1 de la première branche à 62 px au-dessus du centre (rayon 62) ;
  - suivre puis supprimer la race de l'aventurier : le suivi s'arrête, la fiche reste ouverte avec le bouton grisé, sans erreur *(Review Focus 3, avec la tâche 17)*.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 17: Player registry and race deletion

**Files :**
- Create : `src/view/ui/sim/player_registry.gd`
- Modify : `src/view/ui/editor_ui.gd` (bouton « Joueurs » dans la barre d'outils actuelle, touche `J`), `src/view/ui/race_editor.gd` (confirmation)
- Test : `tests/view/test_player_registry.gd`, `tests/view/test_race_editor.gd`

**Interfaces :**
- Produit : `PlayerRegistry` (PanelContainer, à gauche, haut à 86 px, largeur `min(980, écran − 460)`, bas à 20 px), avec :
  - `toggle()` ;
  - `rows() -> Array[Dictionary]`, sous la forme `{id, rank, name}`, pour les tests ;
  - le signal `row_clicked(id)`.
- **Contenu** (maquette `aventuriers-registre.html`) :
  - **En-tête :** « Joueurs », « N inscrits depuis l'ouverture », et les partis et revenus du jour (`SimStats.today`).
  - **Outils :**
    - la recherche (sous-chaîne du nom, sans tenir compte de la casse) ;
    - le segment de statut avec ses nombres ;
    - le bouton « Trier : <clé> ↓ », avec une pastille qui compte les choix de filtres cochés. Il déplie le panneau Trier par / Ordre / Race / Envie principale / Humeur, puis « Tout réinitialiser ».
  - **Clés de tri :**
    - actives : `time` (Temps de jeu, par défaut), `mood` (Humeur), `since` (Ancienneté : inscrit le plus tôt d'abord en ordre décroissant), `friends` (Amis) ;
    - désactivées, avec une bulle d'aide : Niveau, Argent, Monstres tués, Récoltes, Quêtes finies.
  - **Filtres à choix multiples :** « Toutes » est coché au départ. Cliquer un autre choix décoche « Toutes » ; cliquer un choix coché le retire ; un ensemble vide revient à « Toutes ».
    - Humeur : Contents `≥ 55`, Mitigés `30–54`, Mécontents `< 30`.
  - **Tableau :** rang (or, argent, bronze pour les trois premiers), visage (`PortraitCache`), nom, « <Race> · inscrit il y a N j », pastille de statut et raison sous « Parti », envie principale avec sa pastille de couleur, jauge d'humeur, temps de jeu en heures et `JournalFormat.seen`.
  - **Pied :** « N joueurs affichés » et « Un clic ouvre la fiche ».
- Un clic sur une ligne ouvre `AdventurerSheet` et surligne la ligne. La carte derrière est assombrie de 35 %.
- `J`, le bouton et la croix de l'en-tête ouvrent et ferment le registre. Le registre se rafraîchit au plus 2 fois par seconde réelle.
- **`RaceEditor` :** si `session.race_player_count(id) > 0`, la suppression demande une confirmation avec le message des contraintes, puis appelle `remove_race`. Sinon, la suppression se fait comme avant.

- [ ] Tests :
  - le tri par défaut suit le temps de jeu, du plus grand au plus petit ;
  - le tri par humeur croissante met le plus mécontent premier ;
  - les filtres Race Orc + Nain ne gardent que ces races ; décocher les deux revient à tous ; la pastille compte 2 puis 0 ;
  - le statut « Partis » ne garde que les partis, avec la raison affichée ;
  - la recherche « bra » trouve Brakka ;
  - un clic sur une ligne émet `row_clicked` ;
  - `J` ouvre puis ferme ;
  - dans `RaceEditor`, supprimer une race jouée affiche la confirmation `2 joueurs jouent cette race : ils quitteront le jeu.`. Annuler ne supprime rien ; confirmer supprime la race, et ses joueurs sont `PARTI` *(Review Focus 3)*.
- [ ] Échec, implémentation, succès. Suite verte. Commit.

### Task 18: Measure, demo and documentation

**Files :**
- Modify : `src/main.gd` (`--bench-adventurers` et `--demo-adventurers`), `src/core/sim/sim_settings.gd` (`debug_override_count`), `docs/adr/2026-12-06-0017-aventuriers-simules.md` (mise à jour datée), `docs/specs/roadmap/README.md`, `docs/specs/README.md`

**Interfaces :**
- **`--demo-adventurers` (debug) :**
  - un monde exemple avec une forêt autour du point d'arrivée, 12 aventuriers ;
  - la caméra suit le premier ;
  - l'horloge démarre à 18:00.
- **`--bench-adventurers` (debug) :** les deux cas de l'ADR-0017 §7.
  - On affiche les images par seconde à 100 % et dézoomé (pire image comprise), et les millisecondes par image de `step_simulation`, de `CharacterView._flush` et d'`OcclusionPlanner.plan`.
  - Le cas à 300 force `opening_count` au-delà de la borne par une porte de debug (`SimSettings.debug_override_count`) et connecte tout le monde.
- **Documentation :**
  - les mesures vont dans une « Mise à jour (date, tâche 18) » de l'ADR-0017 ;
  - la feuille de route passe Aventuriers à **En vérification**, et l'index des specs aussi ;
  - l'index des ADR porte déjà l'ADR-0017 (ajouté avec le plan).

- [ ] Lancer `--bench-adventurers` et noter les chiffres. Le cas à 12 doit tenir 60 images par seconde (ADR-0006) ; sinon, le corriger avant de continuer.
- [ ] Lancer `--demo-adventurers` et regarder une soirée : bulles, passage derrière les arbres, fiche, registre, pause. Corriger les défauts visibles.
- [ ] Suite verte. Commit `docs: mesures des aventuriers, palier en vérification`.
