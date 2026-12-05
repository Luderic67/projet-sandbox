class_name MannequinPanel
extends VBoxContainer
## Settings of the mannequin tool (spec « Le mannequin sur la carte »): the race of the next mannequins, « Un » or
## « Foule », and « Tout retirer ». The race list follows the world's races; the chosen race is kept while it exists.

var _session: WorldSession
var _world: WorldData
var _races: OptionButton
var _one: Button
var _crowd: Button
var _clear: Button


func setup(session: WorldSession) -> void:
	_session = session
	add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Mannequin"
	add_child(title)
	_races = OptionButton.new()
	_races.fit_to_longest_item = false
	add_child(_races)
	var modes := HBoxContainer.new()
	add_child(modes)
	var group := ButtonGroup.new()
	_one = _toggle("Un", group, true)
	_crowd = _toggle("Foule", group, false)
	modes.add_child(_one)
	modes.add_child(_crowd)
	_clear = Button.new()
	_clear.text = "Tout retirer"
	add_child(_clear)
	_session.world_replaced.connect(func(_w): _bind_world())
	_bind_world()


## The id of the chosen race, or -1 when there is none.
func race_id() -> int:
	return _races.get_selected_id() if _races.selected >= 0 else -1


func crowd() -> bool:
	return _crowd.button_pressed


func race_list() -> OptionButton:
	return _races


func crowd_button() -> Button:
	return _crowd


func clear_button() -> Button:
	return _clear


func _bind_world() -> void:
	if _world != null and _world.races_changed.is_connected(_refresh):
		_world.races_changed.disconnect(_refresh)
	_world = _session.world
	if _world == null:
		return
	_world.races_changed.connect(_refresh)
	_races.clear()
	_refresh()


func _refresh() -> void:
	var keep := race_id()
	_races.clear()
	for r in _world.races:
		_races.add_item(r.name, r.id)
	var at := _races.get_item_index(keep) if keep >= 0 else -1
	_races.select(at if at >= 0 else (0 if _races.item_count > 0 else -1))


func _toggle(text: String, group: ButtonGroup, pressed: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = pressed
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b
