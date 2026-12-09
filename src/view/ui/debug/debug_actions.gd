class_name DebugActions
extends RefCounted
## The dev-only actions of the debug panel (ADR-0018 §3, spec « Les outils de debug »).
## To add an action: one call in register(), and its test.

const MAX_CONNECT := 50
const DEFAULT_CONNECT := 5


## view: the world view, for the display switches (none in the tests of the session actions).
static func register(panel: DebugPanel, session: WorldSession, view: WorldView = null) -> void:
	panel.add_action("Connecter un joueur au hasard",
		"Un joueur hors ligne, pris au hasard, se connecte tout de suite.", "Connecter",
		func(): return connect_players(session, 1))
	panel.add_count_action("Connecter plusieurs joueurs",
		"Ce nombre de joueurs hors ligne, pris au hasard, se connectent tout de suite.", "Connecter",
		1, MAX_CONNECT, DEFAULT_CONNECT, func(n: int): return connect_players(session, n))
	if view != null and view.wear != null:
		panel.add_action("Montrer l'usure",
			"Colore l'usure du sol laissée par les pas des aventuriers (les sentiers naturels).", "Basculer",
			func(): return toggle_wear(view))


## Shows or hides the wear in colours; returns the sentence the panel shows.
static func toggle_wear(view: WorldView) -> String:
	view.wear.show_heat = not view.wear.show_heat
	return "L'usure du sol est affichée en couleurs." if view.wear.show_heat else "L'usure du sol n'est plus affichée."


## Connects `n` offline players picked at random; returns the sentence the panel shows.
static func connect_players(session: WorldSession, n: int) -> String:
	var ids := session.simulation.debug_connect_random(n)
	if ids.is_empty():
		return "Personne à connecter : tous les joueurs sont en ligne ou partis."
	if ids.size() == 1:
		return "%s s'est connecté." % session.world.sim.by_id(ids[0]).nom
	return "%d joueurs se sont connectés." % ids.size()
