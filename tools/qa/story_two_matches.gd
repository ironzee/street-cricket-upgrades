extends SceneTree

var m: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	failures += int(not ok)

func play(id: String) -> void:
	if m.ui.cur_screen != "story_map":
		m.ui.open_story_map()
	var map = m.ui.story_map
	map._pins[id].pressed.emit()
	if map.venue_chooser_is_open():
		map._chooser.find_child(id, true, false).pressed.emit()
	check(not map._action.disabled, "Map enables " + id)
	map._action.pressed.emit()
	if not m.story.layer.visible or m.story.level.get("id") != id:
		check(false, "Map did not launch " + id)
		quit(1)
		return
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame


func final_ball(score: int, added: int) -> void:
	m.balls = 119
	m.runs = score
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "dot" if added == 0 else "single")
	for i in range(150):
		if m.story.settled: return
		await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.set_time_of_day("night")
	m.ambient_cycle = true
	await play("usa-pak-2024-dallas")
	check(m.tod_name == "day" and not m.ambient_cycle, "Dallas uses its authored daylight palette and freezes cycling")
	check(m.runs == 139 and m.wickets == 3 and m.flow.chase_target == 160, "Dallas retains its exact checkpoint")
	await final_ball(159, 0)
	check(m.story.last_result.get("outcome") == "tie" and "Level cleared" in m.story.card_body.text, "Dallas tie clears and reports the historical finish")
	m.story.btn_row.get_child(1).pressed.emit()
	await process_frame
	check(m.ui.story_map._campaign.is_unlocked("lakr-seo-2024-morrisville"), "Dallas clears unlock the second canonical route entry")
	check(m.tod_name == "night" and m.ambient_cycle, "Dallas return restores original lighting and cycling")
	await play("lakr-seo-2024-morrisville")
	check(m.tod_name == "sunset" and not m.ambient_cycle, "Morrisville uses its authored evening palette")
	check(m.runs == 130 and m.wickets == 5 and m.balls == 108 and m.TOTAL_WICKETS == 10 and m.flow.chase_target == 143, "Morrisville loads 130/5, target 143, with 12 balls and five wickets left")
	check(m.story.active_participants() == {"striker":"Andre", "partner":"Saif", "bowler":"Cameron"}, "Morrisville uses the same three-role interface with verified identities")
	check(m.ui.s_team.text == "LA" and m.fielders.size() == 4, "LA scoreboard and unchanged compact field")
	m.balls = 114
	check(m.story.active_participants().bowler == "Lungi", "Lungi replaces Cameron at the final-over boundary")
	await final_ball(142, 0)
	check(m.story.last_result.get("outcome") == "tie" and "Win the chase" in m.story.card_body.text and not m.flow.super_over, "Morrisville tie does not clear or start a Super Over")
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame
	check(m.runs == 130 and m.story.active_participants().striker == "Andre", "Morrisville retry restores its own historical start")
	await final_ball(142, 1)
	check(m.story.last_result.get("outcome") == "win" and "143/6 in 19.1" in m.story.card_body.text, "Player win and actual historical finish remain distinct")
	m.story.btn_row.get_child(1).pressed.emit()
	await process_frame
	check(m.ui.story_map._campaign.is_cleared("lakr-seo-2024-morrisville"), "Morrisville win persists independently of Dallas")
	check(m.tod_name == "night" and m.ambient_cycle, "Retry and result return restore original lighting")
	m.story.start("lakr-seo-2024-morrisville")
	m.story.btn_row.get_child(0).pressed.emit()
	m.story.abort()
	check(m.tod_name == "night" and m.ambient_cycle, "Abort restores original lighting")
	print("TWO SCENARIOS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
