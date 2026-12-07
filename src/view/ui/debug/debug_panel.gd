class_name DebugPanel
extends PanelContainer
## The debug panel (ADR-0018 §3): a glass panel listing dev-only actions, each with its name, one line of help and its
## button (and a number to choose for some), then the result of the last action. It knows nothing of the game: the
## actions are declared by DebugActions.

const WIDTH := 300.0

var _list := VBoxContainer.new()
var _result: Label
var _result_line: HSeparator
var _titles: Array[String] = []
var _helps: Array[String] = []
var _buttons: Array[Button] = []
var _counts: Array = [] # SpinBox or null, one per action


func _init() -> void:
	add_theme_stylebox_override("panel", SimTheme.glass_box(12))
	custom_minimum_size = Vector2(WIDTH, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	col.add_child(HudBar._label("DEBUG", 10, SimTheme.FROST_3, true))
	_list.add_theme_constant_override("separation", 12)
	col.add_child(_list)
	_result_line = HSeparator.new()
	_result_line.add_theme_stylebox_override("separator", _line_box())
	_result_line.visible = false
	col.add_child(_result_line)
	_result = HudBar._label("", 12, SimTheme.FROST_2)
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.visible = false
	col.add_child(_result)


## An action without argument behind a button labelled `button`; `run()` returns the sentence shown as its result.
func add_action(title: String, help: String, button: String, run: Callable) -> void:
	_add(title, help, button, null, func(): _show(run.call()))


## An action on a number chosen between `min_value` and `max_value`; `run(n)` returns the sentence shown.
func add_count_action(title: String, help: String, button: String, min_value: int, max_value: int, default: int,
		run: Callable) -> void:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.rounded = true
	spin.value = default
	spin.custom_minimum_size = Vector2(84, 0)
	_add(title, help, button, spin, func(): _show(run.call(int(spin.value))))


func _add(title: String, help: String, button: String, spin: SpinBox, on_pressed: Callable) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(HudBar._label(title, 13, SimTheme.FROST, true))
	if help != "":
		var h := HudBar._label(help, 11, SimTheme.FROST_3)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(h)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	if spin != null:
		actions.add_child(spin)
	var b := Button.new()
	b.text = button
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", SimTheme.font(true))
	b.add_theme_font_size_override("font_size", 12)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, _button_box(state))
	b.add_theme_color_override("font_color", SimTheme.INK)
	b.add_theme_color_override("font_hover_color", SimTheme.INK)
	b.add_theme_color_override("font_pressed_color", SimTheme.INK)
	b.pressed.connect(on_pressed)
	actions.add_child(b)
	row.add_child(actions)
	_list.add_child(row)
	_titles.append(title)
	_helps.append(help)
	_buttons.append(b)
	_counts.append(spin)


func _show(text: Variant) -> void:
	_result.text = str(text) if text != null else ""
	_result.visible = _result.text != ""
	_result_line.visible = _result.visible


func action_titles() -> Array[String]:
	return _titles


func action_help(i: int) -> String:
	return _helps[i]


func action_button(i: int) -> Button:
	return _buttons[i]


func action_count(i: int) -> SpinBox:
	return _counts[i]


func result_text() -> String:
	return _result.text


static func _button_box(state: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = SimTheme.PAPER if state == "normal" else (SimTheme.FROST if state == "hover" else SimTheme.FROST_2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	return box


static func _line_box() -> StyleBoxLine:
	var box := StyleBoxLine.new()
	box.color = SimTheme.LINE
	return box
