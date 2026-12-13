extends SceneTree

const PRIOR := ["usa-pak-2024-dallas", "lakr-seo-2024-morrisville", "miny-tsk-2025-oakland"]
const NY := "ban-sa-2024-nassau"
const FL := "wi-pak-2025-lauderhill"
var m: Node
var map: Control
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
			for _i in range(2): await RenderingServer.frame_post_draw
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

func play() -> void:
	map._action.pressed.emit()
	m.story.btn_row.get_child(0).pressed.emit()
	await process_frame

func returns() -> void:
	m.story.btn_row.get_child(1).pressed.emit()
	await process_frame

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.seed_arg = 123  # Stable QA framing; the harness does not benchmark adaptive effects.
	m.meta.stats.matches = 1
	await process_frame
	m.set_time_of_day("day")
	m.ambient_cycle = true
	m.ui.open_story_map()
	map = m.ui.story_map
	var c = map._campaign
	if map._pins.keys().slice(0, 5) != PRIOR + [NY, FL]:
		check(false, "Five canonical state stops appear in their exact order")
		quit(1)
		return
	check(c.first_clear_coins(NY) == 142 and c.first_clear_coins(FL) == 147, "The fourth and fifth stops earn exactly 142 and 147")
	map._pins[NY].pressed.emit()
	check(map._action.disabled and map._lighting.text == "Rooftop lighting: Golden hour", "Nassau is visible, golden, and starts locked")
	for id in PRIOR:
		check(c.record_result({"scenario_id": id, "outcome": "win"}), "Register prerequisite " + id)
	m.ui.open_story_map()
	map._pins[NY].pressed.emit()
	check(not map._action.disabled and map._matchup.text == "Bangladesh vs South Africa", "Oakland clear unlocks exact Nassau fixture")
	await shot("nassau-map-844")
	await play()
	check(m.runs == 96 and m.wickets == 5 and m.balls == 108 and m.flow.chase_target == 114 and m.ui.s_team.text == "BAN", "Bangladesh launches at 96/5 chasing 114, 18 off 12")
	check(m.story.active_participants() == {"striker":"Mahmudullah", "partner":"Jaker", "bowler":"Ottneil"} and m.tod_name == "golden", "Nassau starts exact verified participants under Golden hour")
	await shot("nassau-golden-844")
	m.balls = 114
	check(m.story.active_participants().bowler == "Keshav", "Nassau switches to the verified final-over bowler")
	await finish(113, 0)
	check(m.story.last_result.get("outcome") == "tie" and not c.is_unlocked(FL) and c.coin_balance() == 360, "Nassau tie earns nothing and leaves Florida locked")
	m.story.btn_row.get_child(0).pressed.emit()
	await finish(113, 1)
	check(m.story.result_saved and c.coin_balance() == 502 and c.is_unlocked(FL) and "109/7" in m.story.card_body.text, "Nassau win awards 142 at settlement, unlocks Florida and preserves actual result")
	await returns()
	map._pins[FL].pressed.emit()
	check(not map._action.disabled and map._lighting.text == "Rooftop lighting: Dusk", "Florida pin and Dusk label lead to the available chase")
	await shot("lauderhill-map-844")
	await play()
	check(m.runs == 126 and m.wickets == 7 and m.balls == 114 and m.flow.chase_target == 134 and m.ui.s_team.text == "WI", "West Indies launch at 126/7 chasing 134, eight off six")
	check(m.story.active_participants() == {"striker":"Jason", "partner":"Romario", "bowler":"Shaheen"} and m.tod_name == "dusk", "Florida starts exact verified participants under Dusk")
	await shot("lauderhill-dusk-844")
	await finish(133, 1)
	check(m.story.result_saved and c.coin_balance() == 649 and c.is_cleared(FL) and "135/8" in m.story.card_body.text, "Florida win settles 147 and keeps the actual final-ball match result")
	await returns()
	check(m.tod_name == "day" and m.ambient_cycle, "Returning restores the pre-Story lighting and ambient cycle")
	print("STORY EAST COAST: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
