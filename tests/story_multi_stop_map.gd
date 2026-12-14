extends SceneTree
## Run with an isolated XDG_DATA_HOME. Uses the production combined manifest.
const MapUI = preload("res://scripts/story/us_tour_map.gd")
const LEVEL_ONE := "usa-pak-2024-dallas"
const LEVEL_TWO := "lakr-seo-2024-morrisville"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func snapshot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	if output.is_empty(): return
	for _i in range(2): await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))

func result(id: String, outcome: String) -> Dictionary:
	return {"scenario_id": id, "outcome": outcome}

func run() -> void:
	if FileAccess.file_exists(MapUI.SAVE_PATH):
		push_error("Use an isolated profile; this test requires no existing Story save.")
		quit(1)
		return
	var tour := MapUI.new()
	root.add_child(tour)
	if tour._pins.keys().slice(0, 2) != [LEVEL_ONE, LEVEL_TWO]:
		check(false, "The first two ordered canonical markers exist (not ship-ready without authored pins)")
		quit(1)
		return
	var launches: Array[String] = []
	tour.launch_requested.connect(func(id: String) -> void: launches.append(id))
	tour.show_tour(true)
	check(tour._city.text == "Dallas" and tour._pins[LEVEL_ONE].text == "01", "Dallas stays Level 1")
	check(tour._lighting.text == "Rooftop lighting: Daylight", "Dallas displays authored rooftop daylight")
	var locked: Button = tour._pins[LEVEL_TWO]
	locked.pressed.emit()
	check(locked.text == "02" and tour._kicker.text == "LEVEL 2 / NORTH CAROLINA" and "LOCKED" in tour._progress.text, "Morrisville Level 2 is visible and starts locked")
	check(tour._city.text == "Morrisville" and tour._matchup.text == "Los Angeles vs Seattle" and tour._event.text == "2024 Major League Cricket" and tour._venue.text == "Church Street Park", "Card uses authored matchup, event and venue")
	check(tour._lighting.text == "Rooftop lighting: Evening", "Morrisville displays authored rooftop evening")
	check(tour._action.disabled, "Locked challenge cannot start")
	tour._action.pressed.emit()
	check(launches.is_empty(), "Defensive action guard prevents launching locked ID")
	await snapshot("morrisville-lighting-map-locked")
	tour.show_tour(true, result(LEVEL_TWO, "win"))
	check(not FileAccess.file_exists(MapUI.SAVE_PATH), "Ignore a result from an unearned stop")
	tour.show_tour(true, result(LEVEL_ONE, "loss"))
	locked.pressed.emit()
	check(tour._action.disabled, "A Dallas loss does not unlock Level 2")
	tour.show_tour(true, result(LEVEL_ONE, "tie"))
	locked.pressed.emit()
	check(not tour._action.disabled and "AVAILABLE" in tour._progress.text and "Win to clear" in tour._status.text, "A Dallas tie unlocks Morrisville with authored objective")
	await snapshot("morrisville-lighting-map-available")
	tour._action.pressed.emit()
	check(launches == [LEVEL_TWO], "Launch emits only the exact unblocked Morrisville ID")
	tour.show_tour(true, result(LEVEL_TWO, "tie"))
	check(tour._city.text == "Morrisville" and tour._status.text == "Last result: Tie" and "AVAILABLE" in tour._progress.text, "A Morrisville tie keeps Level 2 uncleared and selected")
	var old := ConfigFile.new()
	old.load(MapUI.SAVE_PATH)
	check(old.get_value("passed", LEVEL_ONE, false) and old.get_value("outcomes", LEVEL_ONE, "") == "tie" and not old.get_value("passed", LEVEL_TWO, false), "Original v1 Dallas clear and outcome preserved")
	old.set_value("unrelated", "compatibility_check", 731)
	old.save(MapUI.SAVE_PATH)
	tour.queue_free()
	await process_frame
	tour = MapUI.new()
	root.add_child(tour)
	tour.show_tour(true)
	tour._pins[LEVEL_TWO].pressed.emit()
	check("AVAILABLE" in tour._progress.text and tour._status.text == "Last result: Tie", "Fresh map reload restores Level 2 unlock and last result")
	tour.show_tour(true, result(LEVEL_TWO, "win"))
	check("CLEARED" in tour._progress.text, "Morrisville win clears Level 2")
	old.clear()
	old.load(MapUI.SAVE_PATH)
	check(old.get_value("unrelated", "compatibility_check", 0) == 731 and old.get_value("passed", LEVEL_ONE, false) and old.get_value("outcomes", LEVEL_ONE, "") == "tie" and old.get_value("passed", LEVEL_TWO, false), "Saves keep unrelated and Dallas keys after Morrisville win")
	print("STORY MULTI-STOP MAP: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
