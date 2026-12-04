extends TestCase


func test_annuler_et_retablir_un_deblocage():
	var w := WorldData.create_new("m", 1)
	var h := CommandHistory.new()
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0)))
	assert_true(w.is_unlocked(Vector2i(0, 0)))
	assert_true(h.undo())
	assert_false(w.is_unlocked(Vector2i(0, 0)))
	assert_true(h.redo())
	assert_true(w.is_unlocked(Vector2i(0, 0)))


func test_libelle_de_la_commande():
	var w := WorldData.create_new("m", 1)
	assert_eq(UnlockChunkCommand.new(w, Vector2i(2, 3)).label(), "Débloquer le bloc (2, 3)")


func test_piles_vides():
	var h := CommandHistory.new()
	assert_false(h.undo())
	assert_false(h.redo())
	assert_false(h.can_undo())
	assert_false(h.can_redo())


func test_nouvelle_commande_vide_retablir():
	var w := WorldData.create_new("m", 1)
	var h := CommandHistory.new()
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0)))
	h.undo()
	assert_true(h.can_redo())
	h.execute(UnlockChunkCommand.new(w, Vector2i(1, 0)))
	assert_false(h.can_redo())


func test_au_moins_50_etapes_et_limite_a_100():
	var w := WorldData.create_new("m", 1)
	var h := CommandHistory.new()
	var n := 0
	for y in 16:
		for x in 16:
			if w.can_unlock(Vector2i(x, y)) and n < 120:
				h.execute(UnlockChunkCommand.new(w, Vector2i(x, y)))
				n += 1
	var undone := 0
	while h.undo():
		undone += 1
	assert_eq(undone, CommandHistory.MAX_STEPS)
	assert_true(CommandHistory.MAX_STEPS >= 50)


func test_changed_est_emis():
	var w := WorldData.create_new("m", 1)
	var h := CommandHistory.new()
	var count := [0]
	h.changed.connect(func(): count[0] += 1)
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0)))
	h.undo()
	h.redo()
	h.undo()
	h.undo() # pile vide : rien n'est émis
	assert_eq(count[0], 4)


func test_clear_vide_les_deux_piles():
	var w := WorldData.create_new("m", 1)
	var h := CommandHistory.new()
	h.execute(UnlockChunkCommand.new(w, Vector2i(0, 0)))
	h.execute(UnlockChunkCommand.new(w, Vector2i(1, 0)))
	h.undo()
	h.clear()
	assert_false(h.can_undo())
	assert_false(h.can_redo())


func test_tout_debloquer_sannule_dun_coup():
	var w := WorldData.create_new("m", 1)
	var h := CommandHistory.new()
	h.execute(UnlockAllCommand.new(w))
	assert_eq(w.unlocked_coords().size(), 256)
	assert_eq(UnlockAllCommand.new(w).label(), "Débloquer tous les blocs")
	assert_true(h.undo())
	assert_eq(w.unlocked_coords().size(), 16)
	assert_false(h.can_undo())
	assert_true(h.redo())
	assert_eq(w.unlocked_coords().size(), 256)


class FakeHeavyCommand extends EditCommand:
	var cost := 0

	func _init(p_cost: int) -> void:
		cost = p_cost

	func apply() -> void:
		pass

	func revert() -> void:
		pass

	func memory_cost() -> int:
		return cost


func test_plafond_memoire_retire_les_plus_anciennes():
	var h := CommandHistory.new()
	for i in 5:
		h.execute(FakeHeavyCommand.new(CommandHistory.MAX_MEMORY / 2))
	var n := 0
	while h.undo():
		n += 1
	assert_eq(n, 2)


func test_plafond_garde_au_moins_une_commande():
	var h := CommandHistory.new()
	h.execute(FakeHeavyCommand.new(CommandHistory.MAX_MEMORY * 2))
	assert_true(h.can_undo())


func test_push_applied_napplique_pas_et_vide_retablir():
	var h := CommandHistory.new()
	var applied := [0]
	h.execute(FakeHeavyCommand.new(0))
	h.undo()
	assert_true(h.can_redo())
	var n := [0]
	h.changed.connect(func(): n[0] += 1)
	var cmd := CountingCommand.new(applied)
	h.push_applied(cmd)
	assert_eq(applied[0], 0)
	assert_false(h.can_redo())
	assert_true(h.can_undo())
	assert_eq(n[0], 1)


class CountingCommand extends EditCommand:
	var counter: Array

	func _init(p_counter: Array) -> void:
		counter = p_counter

	func apply() -> void:
		counter[0] += 1

	func revert() -> void:
		pass
