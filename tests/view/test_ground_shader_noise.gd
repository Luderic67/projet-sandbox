extends TestCase
## The value noise of the ground shader (ground.gdshader). Its corners must be whole numbers: with a
## fractional seed offset (about 15 000), two neighbouring cells could round the same corner differently in
## 32-bit floats, and the chaotic hash turned that into a visible seam on every cell edge (rectangles in the
## ridged sand). The shader cannot be rendered headless, so the source is checked.

const PATH := "res://src/view/shaders/ground.gdshader"


func _vnoise_source() -> String:
	var src := FileAccess.get_file_as_string(PATH)
	var from := src.find("float vnoise(")
	return src.substr(from, src.find("\n}", from) - from)


func test_bruit_de_valeur_decale_par_un_entier():
	var body := _vnoise_source()
	assert_true(body.contains("floor(vec2(s * 17.13, s * 31.71))"), body)
