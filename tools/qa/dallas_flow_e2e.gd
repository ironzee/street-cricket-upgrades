extends SceneTree

var failures := 0
var m: Node

# Run on a combined branch with map and runtime, using a fresh profile and fixed FPS.
# Injects regulation outcomes at the real delivery resolver, not the Story summary.
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	failures += int(not ok)

func pick(parent: Node, texts: Array[String]) -> Node:
	for child in parent.find_children("*", "Control", true, false):
		if "text" in child and child.text in texts and child.has_signal("pressed") and not child.is_queued_for_deletion() and child.is_visible_in_tree():
			return child
	return null

func settle() -> void:
	for i in range(120):
		if m.story.get("last_result") is Dictionary and m.story.last_result.has("outcome") and m.story.layer.visible:
			return
		if m.flow.super_over:
			return
		await process_frame

func press(parent: Node, texts: Array[String]) -> bool:
	var b := pick(parent, texts)
	if b:
		b.pressed.emit()
		await process_frame
	return b != null

func open_and_play() -> bool:
	if m.ui.cur_screen != "story_map":
		m.ui.open_story_map()
	m.ui.story_map._pin.pressed.emit()
	if m.ui.story_map.venue_chooser_is_open():
		m.ui.story_map._chooser.find_child("usa-pak-2024-dallas", true, false).pressed.emit()
	m.ui.story_map._action.pressed.emit()
	await process_frame
	return await press(m.story.btn_row, ["PLAY", "Play", "PLAY CHASE", "Play chase"])

func final_ball(runs_before: int, added: int) -> void:
	m.balls = 119
	m.runs = runs_before
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "final shot" if added else "dot")
	await settle()

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	m.meta.pick_rules(1, false)
	m.ball_kind = 2
	m.daily_on = true
	m.walls_on = true
	await process_frame
	m.ui.story_entry.pressed.emit()
	check(m.ui.cur_screen == "story_map", "Title Story Play opens map")
	check(await open_and_play(), "Dallas map enters intro and Play accepts")
	check(m.runs == 139 and m.wickets == 3 and m.balls == 108 and m.TOTAL_WICKETS == 10 and m.flow.chase_target == 160, "Dallas real state loaded")
	check(m.story.active_participants() == {"striker":"Aaron", "partner":"Nitish", "bowler":"Mohammad"}, "Verified opening identities shown by first name")
	m.balls = 114
	check(m.story.active_participants().bowler == "Haris", "Haris assigned to twentieth over")
	m.balls = 108
	check(m.meta.rules_preset == 2 and m.meta.retire_limit == 0 and m.meta.bounce_rule == 0 and not m.meta.trial_ball and not m.trial_pending and m.ball_kind == 0 and not m.daily_on and not m.walls_on, "House and Daily settings neutralized")
	m._on_pause()
	check(await press(m.pause_panel, ["MENU", "MAP", "BACK TO MAP", "RETURN TO MAP", "Return to map"]), "Pause shows exit action")
	check(m.ui.cur_screen == "story_map" and not m.story.active and not m.flow.chasing and m.TOTAL_WICKETS == 5, "Pause exit restores Story map and standard limits")
	var paused_save := ConfigFile.new()
	var save_loaded := paused_save.load(m.ui.story_map.SAVE_PATH) == OK
	check(save_loaded and paused_save.get_sections() == PackedStringArray(["story_attempts"]) and paused_save.get_section_keys("story_attempts") == PackedStringArray(["usa-pak-2024-dallas"]) and paused_save.get_value("story_attempts", "usa-pak-2024-dallas", 0) == 1, "Pause exit persists only the attempt started at Play, with no win, outcome, clear, star or coins")
	if m.story.active:
		m.story._return({}) # Continue independent assertions even if abort regresses.
	check(await open_and_play(), "Can return from quit and reopen Dallas")
	await final_ball(157, 0)
	check(m.story.last_result.get("outcome") == "loss", "Actual final legal ball below par gives loss")
	check(await press(m.story.btn_row, ["RETRY", "Retry"]), "Loss offers retry action")
	check(m.runs == 139 and m.wickets == 3 and m.balls == 108, "Retry resets full historical checkpoint")
	await final_ball(159, 0)
	var ties_ok: bool = m.story.last_result.get("outcome") == "tie" and not m.flow.super_over
	check(ties_ok, "Actual regulation tie clears without starting a Super Over")
	if ties_ok:
		check(await press(m.story.btn_row, ["MAP", "Map", "BACK TO MAP", "Return to map"]), "Tie Map action returns to map")
		check(m.ui.cur_screen == "story_map" and "CLEARED" in m.ui.story_map._progress.text, "Dallas visibly marked cleared")
	else:
		m.flow.super_over = false
		m.story._return({})
	check(m.meta.rules_preset == 1 and m.meta.retire_limit == 25 and m.meta.bounce_rule == 1 and m.meta.trial_ball and m.ball_kind == 2 and m.daily_on and m.walls_on, "Original settings restored after retry and result return")
	check(await open_and_play(), "Can replay Dallas")
	await final_ball(159, 1)
	check(m.story.last_result.get("outcome") == "win", "Actual final legal ball reaching target wins")
	check(await press(m.story.btn_row, ["MAP", "Map", "BACK TO MAP", "Return to map"]), "Win Map action returns")
	m.flow.force_defaults(true)
	m.flow.launch_match()
	check(m.runs == 0 and m.wickets == 0 and m.match_card.names.size() == 6, "Normal small-sided match starts clean")
	check(not m.story.active and not m.flow.chasing and m.TOTAL_WICKETS == m.flow.wkts + int(m.meta.last_man_allowed()), "Normal limits re-apply after story")
	print("DALLAS END TO END: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
