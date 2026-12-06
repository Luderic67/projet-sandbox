extends TestCase
## Speech, thought and emote bubbles over the adventurers (ADR-0017 §5).

const MID := Vector2(8.5, 8.5) * 1024.0

var _s: WorldSession
var _advs: AdventurersView
var _cam: Camera2D
var _layer: BubbleLayer


func before_each():
	_s = WorldSession.new(tmp_dir())
	_s.new_world("m", "1", WorldSession.Template.VIERGE)
	_s.world.sim.settings.opening_count = 8
	_advs = AdventurersView.new()
	_advs.bind(_s, null)
	_cam = Camera2D.new()
	_cam.position = MID
	_layer = BubbleLayer.new()
	_layer.size = Vector2(1280, 720)
	_layer.bind(_s, _advs, _cam)


func after_each():
	for n in [_layer, _cam, _advs]:
		n.free()


## Brings n adventurers online, then lines them up east of the camera, 40 units apart.
func _online(n: int) -> Array:
	_s.step_simulation(0.016)
	for i in 400:
		if _s.world.sim.online().size() >= n:
			break
		_s.step_simulation(0.5)
	var out := _s.world.sim.online().slice(0, n)
	assert_eq(out.size(), n)
	for i in out.size():
		out[i].pos = MID + Vector2(i * 40.0, 0.0)
	return out


func _say(a: Adventurer, kind: String, text: String) -> void:
	_s.simulation.bubble.emit(a.id, kind, text)


func _ids() -> Array:
	return _layer.visible_bubbles().map(func(b): return b["id"])


func test_huit_paroles_n_en_montrent_que_cinq_dont_la_selection():
	var advs := _online(8)
	for a in advs:
		_say(a, "parole", "Bonjour")
	_advs.selected = advs[7].id # the furthest from the centre
	var ids := _ids()
	assert_eq(ids.size(), 5)
	assert_true(advs[7].id in ids, "la sélection fait toujours partie des bulles")
	for i in 4:
		assert_true(advs[i].id in ids, "puis les plus proches du centre")


func test_seuils_de_zoom():
	var advs := _online(2)
	_say(advs[0], "parole", "Bonjour")
	_say(advs[1], "emote", "content")
	_cam.zoom = Vector2(0.5, 0.5)
	assert_eq(_ids(), [advs[1].id], "au zoom 0,5 : l'émote seule")
	_cam.zoom = Vector2(0.3, 0.3)
	assert_eq(_ids(), [], "au zoom 0,3 : rien")
	_cam.zoom = Vector2(1, 1)
	assert_eq(_ids().size(), 2)


func test_duree_d_une_phrase_et_pause():
	var a: Adventurer = _online(1)[0]
	_say(a, "parole", "12345678901234567890") # 20 characters: 1.6 + 0.06 × 20 = 2.8 s
	_s.world.sim.clock.paused = true
	_layer.advance(10.0)
	assert_eq(_ids(), [a.id], "figée en pause")
	_s.world.sim.clock.paused = false
	_layer.advance(2.5)
	assert_eq(_ids(), [a.id], "encore là à 2,5 s")
	_layer.advance(0.6)
	assert_eq(_ids(), [], "partie à 3,1 s")


func test_une_seconde_bulle_remplace_la_premiere():
	var a: Adventurer = _online(1)[0]
	_say(a, "parole", "Premier")
	_layer.advance(1.0)
	_say(a, "pensee", "Second")
	var b := _layer.visible_bubbles()
	assert_eq(b.size(), 1)
	assert_eq(b[0]["text"], "Second")
	assert_eq(b[0]["kind"], "pensee")


func test_toutes_les_icones_existent():
	for id in ["sprout", "pin", "flag", "meet", "sword", "clock", "mood", "cal", "star", "coin", "camera", "close",
			"search", "sliders", "chev", "up", "down", "logout", "sun", "moon", "pause", "play", "people",
			"content", "surpris", "perdu", "ennui", "fache", "reflechit"]:
		assert_true(LineIcons.has(id), id)
	assert_false(LineIcons.has("inconnu"))


func test_deux_bulles_voisines_ne_se_chevauchent_pas():
	var advs := _online(2)
	advs[1].pos = advs[0].pos + Vector2(30, 0)
	_say(advs[0], "parole", "Quelqu'un pour farmer les loups ?")
	_say(advs[1], "pensee", "Encore rien à récolter par ici…")
	var b := _layer.visible_bubbles()
	assert_eq(b.size(), 2)
	assert_false(b[0]["rect"].intersects(b[1]["rect"]), "la seconde est remontée au-dessus de la première")
