class_name GlassPanel
extends PanelContainer
## A night glass panel (SimTheme.glass_box). With the blur on, the map behind it is blurred by a shader under the
## panel; without, the glass is more opaque so text stays readable over any ground (ADR-0019 §1, measured in task 3).

const BLUR_SHADER := preload("res://src/view/ui/glass_blur.gdshader")
const ALPHA_WITH_BLUR := 0.80
const ALPHA_WITHOUT_BLUR := 0.88

## Decided by the measure of ADR-0019 §1 (task 3): see the ADR's update note.
static var blur_enabled := true

var _radius := 16
var _blur: ColorRect


func _init(radius := 16) -> void:
	_radius = radius
	var box := SimTheme.glass_box(radius)
	box.bg_color.a = ALPHA_WITH_BLUR if blur_enabled else ALPHA_WITHOUT_BLUR
	add_theme_stylebox_override("panel", box)
	if blur_enabled:
		_blur = ColorRect.new()
		_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blur.show_behind_parent = true
		var m := ShaderMaterial.new()
		m.shader = BLUR_SHADER
		m.set_shader_parameter("radius", float(radius))
		_blur.material = m
		add_child(_blur, false, Node.INTERNAL_MODE_FRONT)
		resized.connect(_fit_blur)


## The blurred backdrop, or null when the blur is off.
func blur_rect() -> ColorRect:
	return _blur


func _fit_blur() -> void:
	_blur.position = Vector2.ZERO
	_blur.size = size
	(_blur.material as ShaderMaterial).set_shader_parameter("size", size)
