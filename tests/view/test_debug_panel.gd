extends TestCase
## The debug panel (spec « Les outils de debug »): a list of actions, each with its help, its button and its result.

var _p: DebugPanel


func before_each():
	_p = DebugPanel.new()


func after_each():
	_p.free()


func test_une_ligne_par_action_avec_son_aide():
	_p.add_action("Faire A", "Fait A tout de suite.", "Faire", func(): return "A fait.")
	_p.add_count_action("Faire B", "Fait B plusieurs fois.", "Faire", 1, 50, 5, func(_n): return "")
	assert_eq(_p.action_titles(), ["Faire A", "Faire B"])
	assert_eq(_p.action_help(0), "Fait A tout de suite.")
	assert_eq(_p.action_button(1).text, "Faire")
	assert_null(_p.action_count(0))
	assert_eq(int(_p.action_count(1).value), 5)
	assert_eq(_p.result_text(), "")
	assert_false(_p._result.visible)


func test_le_bouton_lance_laction_et_montre_son_resultat():
	var runs := [0]
	_p.add_action("Faire A", "", "Faire", func():
		runs[0] += 1
		return "A fait.")
	_p.action_button(0).pressed.emit()
	assert_eq(runs[0], 1)
	assert_eq(_p.result_text(), "A fait.")
	assert_true(_p._result.visible)


func test_laction_a_nombre_recoit_la_valeur_choisie():
	var got := [0]
	_p.add_count_action("Faire B", "", "Faire", 1, 50, 5, func(n: int):
		got[0] = n
		return "%d fois." % n)
	_p.action_count(0).value = 12
	_p.action_button(0).pressed.emit()
	assert_eq(got[0], 12)
	assert_eq(_p.result_text(), "12 fois.")
	_p.action_count(0).value = 80
	assert_eq(int(_p.action_count(0).value), 50)
