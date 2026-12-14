extends SceneTree
## Run against an isolated profile: XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/story_map_smoke.gd

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var ui = scene.ui
	var map = ui.story_map
	var expected := "usa-pak-2024-dallas"
	# This is a map component test. Detach a real runtime, if present, so we can
	# exercise the unconnected state and emit into a test-only listener.
	for connection in ui.story_launch.get_connections():
		ui.story_launch.disconnect(connection.callable)
	_check(ui.cur_screen == "title", "Title is still the initial route")
	ui.story_entry.pressed.emit()
	_check(ui.cur_screen == "story_map", "Title control opens Story Play")
	map._pin.pressed.emit()
	if map.venue_chooser_is_open():
		map._chooser.find_child(expected, true, false).pressed.emit()
	_check(map._action.disabled, "Dallas cannot start when runtime is unconnected")
	map._back.pressed.emit()
	_check(ui.cur_screen == "title", "Back returns to title")
	await process_frame
	_check(ui.story_entry.has_focus(), "Back restores focus to the title button")

	var launches: Array[String] = []
	ui.story_launch.connect(func(id: String) -> void: launches.push_back(id))
	ui.open_story_map()
	_check(not map._action.disabled, "Dallas is enabled with a connected runtime")
	map._action.pressed.emit()
	_check(launches == [expected], "One CTA activation emits one exact ID")

	if not FileAccess.file_exists(map.SAVE_PATH):
		ui.open_story_map({"scenario_id": "wrong-id", "outcome": "win"})
		ui.open_story_map({"scenario_id": expected, "outcome": "abandon"})
		ui.open_story_map({})
		_check(not FileAccess.file_exists(map.SAVE_PATH), "Invalid and abandoned attempts do not write")
	var saves := ConfigFile.new()
	ui.open_story_map({"scenario_id": expected, "outcome": "tie"})
	_check(saves.load(map.SAVE_PATH) == OK, "A completed attempt is persisted")
	_check(saves.get_value("passed", expected, false) == true, "A tie clears Dallas")
	_check(map._status.text == "Last result: Tie", "Outcome is reflected on return")
	ui.open_story_map({"scenario_id": expected, "outcome": "loss"})
	ui.open_story_map({})
	var restarted: Control = load("res://scripts/story/us_tour_map.gd").new()
	root.add_child(restarted)
	restarted.show_tour(false)
	_check(restarted._status.text == "Last result: Loss", "Last loss survives a reload and a subsequent quit")
	_check("CLEARED" in restarted._progress.text, "A later loss does not remove earlier clear")
	restarted.queue_free()
	scene.queue_free()
	await process_frame
	print("Story map smoke: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	quit(failures)
