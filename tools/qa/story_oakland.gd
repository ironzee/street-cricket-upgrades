extends SceneTree

const DALLAS := "usa-pak-2024-dallas"
const NC := "lakr-seo-2024-morrisville"
const OAKLAND := "miny-tsk-2025-oakland"
var m: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			for _i in range(3): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(title + ".png"))

func finish(score: int, added: int) -> void:
	m.balls = 119
	m.runs = score
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "single" if added else "dot")
	for _i in range(150):
		if m.story.settled: return
		await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.set_time_of_day("day")
	m.ambient_cycle = true
	m.ui.open_story_map()
	var map = m.ui.story_map
	if not map._pins.has(OAKLAND):
		check(false, "Level 3 must be authored in the manifest and rendered on the map")
		quit(1)
		return
	var campaign = map._campaign
	map._pins[OAKLAND].pressed.emit()
	check(map._action.disabled and map._lighting.text == "Rooftop lighting: Night", "Oakland is visible but locked and authored Night")
	check(campaign.record_result({"scenario_id": DALLAS, "outcome": "tie"}), "Historical Dallas clear registers")
	check(campaign.record_result({"scenario_id": NC, "outcome": "tie"}) and not campaign.is_unlocked(OAKLAND), "Morrisville tie cannot unlock Oakland")
	check(campaign.record_result({"scenario_id": NC, "outcome": "win"}) and campaign.is_unlocked(OAKLAND), "Morrisville win unlocks Oakland")
	m.ui.open_story_map()
	map._pins[OAKLAND].pressed.emit()
	check(not map._action.disabled and map._city.text == "Oakland", "Map exposes the exact next challenge")
	await shot("oakland-map-844")
	map._action.pressed.emit()
	await shot("oakland-intro-844")
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame
	check(m.runs == 177 and m.wickets == 8 and m.balls == 114 and m.flow.chase_target == 186 and m.TOTAL_WICKETS == 10, "177/8 at 19 overs, need 9 off 6, two wickets in hand")
	check(m.story.active_participants() == {"striker": "Tajinder", "partner": "Naveen", "bowler": "Daryl"} and m.ui.s_team.text == "NY", "Three current players and NY HUD: " + str(m.story.active_participants()) + " / " + m.ui.s_team.text)
	var batting = m.match_card
	check(batting.bat[batting.striker].r == 10 and batting.bat[batting.striker].b == 7 and batting.bat[batting.partner].r == 1 and batting.bat[batting.partner].b == 1 and batting.next_index == 10, "Real on-crease figures and only one remaining batter")
	check(m.tod_name == "night" and not m.ambient_cycle, "Night palette holds through the chase")
	await shot("oakland-night-844")
	await finish(182, 0)
	check(m.story.last_result.get("outcome") == "loss" and "182/8" in m.story.card_body.text and "three runs" in m.story.card_body.text, "Historical outcome copy is separate from the player's result")
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame
	check(m.runs == 177 and m.tod_name == "night", "Retry restores the Oakland checkpoint and Night palette")
	await finish(185, 1)
	check(m.story.last_result.get("outcome") == "win" and "Texas won by three runs" in m.story.card_body.text, "A rewrite win leaves the actual finish unchanged")
	m.story.btn_row.get_child(1).pressed.emit()
	check(campaign.is_cleared(OAKLAND) and m.tod_name == "day" and m.ambient_cycle, "Oakland clear persists and exits to the previous lighting")
	print("STORY OAKLAND: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
