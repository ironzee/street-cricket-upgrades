extends SceneTree
## Isolated fixture/profile only. Actual delivery resolution with injected final ball.
const FIRST := "usa-pak-2024-dallas"
const SECOND := "lakr-seo-2024-morrisville"
const THIRD := "miny-tsk-2025-oakland"
var failures := 0
var m: Node

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func result(id: String, outcome: String) -> Dictionary:
	return {"scenario_id": id, "outcome": outcome}

func select_pin(id: String) -> void:
	m.ui.story_map._pins[id].pressed.emit()
	await process_frame

func press(text: String) -> bool:
	for child in m.story.btn_row.get_children():
		if child.text == text and not child.is_queued_for_deletion():
			child.pressed.emit()
			return true
	return false

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			for _i in range(2): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(label + ".png"))

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	var map: Control = m.ui.story_map
	if FileAccess.file_exists(map.SAVE_PATH):
		push_error("Use a fresh isolated profile")
		quit(1)
		return
	m.ui.story_entry.pressed.emit()
	check(map._pins.keys().slice(0, 3) == [FIRST, SECOND, THIRD], "The first three campaign markers appear in order")
	await select_pin(THIRD)
	check(map._action.disabled and "Clear Level 2" in map._status.text, "Oakland starts locked")
	check(map._kicker.text == "LEVEL 3 / CALIFORNIA" and map._city.text == "Oakland" and map._matchup.text == "New York vs Texas" and map._venue.text == "Oakland Coliseum" and map._lighting.text == "Rooftop lighting: Night", "Authored Oakland identity and night label")
	m.ui.open_story_map(result(FIRST, "tie"))
	m.ui.open_story_map(result(SECOND, "tie"))
	await select_pin(THIRD)
	check(map._action.disabled, "Morrisville tie does not unlock Level 3")
	m.ui.open_story_map(result(SECOND, "win"))
	await select_pin(THIRD)
	check(not map._action.disabled and "9 off 6" in map._status.text and "2 wickets in hand" in map._status.text, "Morrisville win opens Oakland")
	await shot("oakland-level3-map")
	map._action.pressed.emit()
	check(press("PLAY"), "Real Oakland pin and CTA launch exact scene checkpoint")
	await process_frame
	check(m.runs == 177 and m.wickets == 8 and m.balls == 114 and m.flow.chase_target == 186 and m.TOTAL_WICKETS == 10, "Oakland exact historical score, wickets, overs and target")
	check(m.story.active_participants() == {"striker":"Tajinder", "partner":"Naveen", "bowler":"Daryl"} and m.tod_name == "night", "Verified roles and runtime night palette")
	await shot("oakland-night-checkpoint")
	m.runs = 185
	m.balls = 119
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(0, false, "dot")
	for _i in range(150):
		if m.story.settled: break
		await process_frame
	check(m.story.last_result.get("outcome") == "tie" and not m.flow.super_over and "Win the chase" in m.story.card_body.text, "Oakland regulation tie does not clear")
	check(press("MAP") and map._city.text == "Oakland" and "AVAILABLE" in map._progress.text, "Return retains Oakland selection without a clear")
	print("STORY OAKLAND MAP: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
