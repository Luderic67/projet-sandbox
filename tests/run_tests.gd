extends SceneTree
## Headless test runner (ADR-0009).
## Usage: godot --headless --path . -s res://tests/run_tests.gd

const TESTS_ROOT := "res://tests"


func _initialize() -> void:
	await process_frame # let the root window enter the tree so UI tests can add nodes
	var files := _find_test_files(TESTS_ROOT)
	files.sort()
	var passed := 0
	var failed := 0
	var only := OS.get_environment("TEST_FILTER") # optional: only the test files whose path contains it
	for path in files:
		if not only.is_empty() and not path.contains(only):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			print("FAIL %s — script illisible" % path.get_file())
			failed += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var tc = script.new()
			if not (tc is TestCase):
				print("FAIL %s::%s — le script doit hériter de TestCase" % [path.get_file(), name])
				failed += 1
				continue
			if tc.has_method("before_each"):
				tc.before_each()
			tc.call(name)
			if tc.has_method("after_each"):
				tc.after_each()
			tc._cleanup_tmp()
			if tc.failures.is_empty():
				print("PASS %s::%s" % [path.get_file(), name])
				passed += 1
			else:
				for f in tc.failures:
					print("FAIL %s::%s — %s" % [path.get_file(), name, f])
				failed += 1
	print("%d réussis, %d échoués" % [passed, failed])
	SimTheme.release()
	quit(1 if failed > 0 else 0)


func _find_test_files(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_find_test_files(dir_path.path_join(sub)))
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	return out
