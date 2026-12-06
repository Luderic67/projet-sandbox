extends TestCase


func test_horloge_avance_et_libelle():
	var c := GameClock.new()
	c.minutes = GameClock.OPENING
	assert_eq(c.label(), "Jour 1 · 18:00")
	assert_eq(c.advance(60.0), 60.0)
	assert_eq(c.label(), "Jour 1 · 19:00")
	assert_eq(c.hour(), 19)
	c.advance(1440.0)
	assert_eq(c.day(), 2)
	assert_eq(c.minute_of_day(), 19 * 60)
	assert_eq(GameClock.fmt_hm(21 * 60 + 40), "21:40")
	assert_eq(GameClock.fmt_hm(1440 + 65), "01:05")


func test_pause():
	var c := GameClock.new()
	c.paused = true
	assert_eq(c.advance(10.0), 0.0)
	assert_eq(c.minutes, 0.0)


func test_reglages_bornes_et_patience():
	var s := SimSettings.new()
	assert_eq(s.opening_count, 8)
	s.opening_count = 40
	assert_eq(s.opening_count, 12)
	s.opening_count = 0
	assert_eq(s.opening_count, 1)
	assert_eq(s.patience_factor(), 1.0)
	s.patience_index = 4
	assert_eq(s.patience_factor(), 0.5)
	s.patience_index = 9
	assert_eq(s.patience_index, 4)
	assert_eq(SimSettings.PATIENCE_LABELS.size(), 5)


func test_minutes_de_patience():
	var s := SimSettings.new()
	assert_true(is_equal_approx(SimTuning.patience_minutes(1.0, s, false), 45.0))
	assert_true(is_equal_approx(SimTuning.patience_minutes(1.0, s, true), 27.0))
	assert_true(is_equal_approx(SimTuning.patience_minutes(0.0, s, false), 15.0))


func test_reglages_aller_retour():
	var s := SimSettings.new()
	s.opening_count = 5
	s.patience_index = 1
	var t := SimSettings.from_dict(s.to_dict())
	assert_eq(t.opening_count, 5)
	assert_eq(t.patience_index, 1)
	assert_eq(SimSettings.from_dict({}).opening_count, 8)
