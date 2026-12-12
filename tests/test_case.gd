class_name TestCase
extends RefCounted
## Base class for headless tests. Methods named `test_*` are run by tests/run_tests.gd.

var _worlds: Array[WorldData] = []
var failures: PackedStringArray = []
var _tmp_dir := ""


func assert_eq(actual, expected, msg := "") -> void:
	if typeof(actual) != typeof(expected) and not (_is_number(actual) and _is_number(expected)):
		_fail("attendu %s (%s), obtenu %s (%s)" % [str(expected), type_string(typeof(expected)), str(actual), type_string(typeof(actual))], msg)
	elif actual != expected:
		_fail("attendu %s, obtenu %s" % [str(expected), str(actual)], msg)


func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		_fail("attendu vrai", msg)


func assert_false(cond: bool, msg := "") -> void:
	if cond:
		_fail("attendu faux", msg)


func assert_null(v, msg := "") -> void:
	if v != null:
		_fail("attendu null, obtenu %s" % str(v), msg)


func assert_not_null(v, msg := "") -> void:
	if v == null:
		_fail("attendu non null", msg)


func fail(msg: String) -> void:
	_fail(msg, "")


## A new world (4 × 4 chunks unlocked at the centre) with one empty layer "A" on its stack (ADR-0013).
func layer_world() -> LayerData:
	var w := WorldData.create_new("m", 1)
	var l := LayerData.new(w, w.new_layer_id(), "A")
	w.set_stack([l] as Array[LayerData], [] as Array[LayerFolder])
	_worlds.append(w) # a layer only holds a weak reference to its world
	return l


## A unique temporary directory under user://test_tmp, created on demand and removed after the test.
## Digs through the points with the water tool, a second on each: deep water, whatever the speed of the machine.
func dig(s: WorldSession, points: Array, size: float, seconds := 1.0) -> void:
	s.begin_dig(size, 2)
	for i in points.size():
		var from: Vector2 = points[maxi(i - 1, 0)]
		var steps := maxi(1, ceili(from.distance_to(points[i]) / (size * 0.3)))
		for k in range(1, steps + 1):
			s.dig_to(from.lerp(points[i], float(k) / steps))
			for n in roundi(seconds * 10.0):
				s.hold_stroke(0.1)
	s.end_dig()


func tmp_dir() -> String:
	if _tmp_dir.is_empty():
		_tmp_dir = "user://test_tmp/%d_%d" % [Time.get_ticks_usec(), randi()]
		DirAccess.make_dir_recursive_absolute(_tmp_dir)
	return _tmp_dir


func _cleanup_tmp() -> void:
	if not _tmp_dir.is_empty():
		_remove_recursive(_tmp_dir)
		_tmp_dir = ""


func _remove_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_recursive(path.path_join(sub))
	for f in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _fail(detail: String, msg: String) -> void:
	failures.append(detail if msg.is_empty() else "%s — %s" % [msg, detail])


static func _is_number(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func assert_almost_eq(actual: float, expected: float, msg := "", eps := 1e-4) -> void:
	if absf(actual - expected) > eps:
		_fail("attendu %s, obtenu %s" % [str(expected), str(actual)], msg)
