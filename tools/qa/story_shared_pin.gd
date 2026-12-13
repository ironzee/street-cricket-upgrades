extends SceneTree
## Exercise the actual shared pin, both cards, both chases, and their settle paths.
const DALLAS := "usa-pak-2024-dallas"
const FINAL := "wf-miny-2025-grand-prairie-final"
const SEATTLE := "exhibition-wa-seattle"
var m: Node
var map: Control
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func press(text: String) -> bool:
	for node in m.story.btn_row.get_children():
		if node.text == text and not node.is_queued_for_deletion():
			node.pressed.emit()
			return true
	return false

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(2): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))

func finish(score: int, added: int) -> void:
	m.runs = score
	m.balls = 119
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "single" if added else "dot")
	for i in range(150):
		if m.story.settled: return
		await process_frame

func row(id: String) -> Button:
	return map._chooser.find_child(id, true, false)

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	var campaign = map._campaign
	var visual_only := "--visual-only" in OS.get_cmdline_user_args()
	check(map._pins.size() == 7 and map._marker_buttons().size() == 6 and map._pins[FINAL] == map._pins[DALLAS], "Seven stops, six markers; the two Dallas fixtures share one pin")
	check(map._pins[DALLAS].position + Vector2(25, 23) == map._marker_center([479.34, 441.18]), "The shared pin remains on Grand Prairie Stadium")
	check(not campaign.is_unlocked(SEATTLE) and campaign.first_clear_coins(FINAL) == 157 and campaign.first_clear_coins(SEATTLE) == 159, "Seattle is gated after the final and rewards rise 147, 157, 159")
	map._pin.pressed.emit()
	check(not row(DALLAS).disabled and row(FINAL).disabled, "First visit shows Dallas selectable and Final visibly locked")
	await shot("story-shared-pin-locked-844")
	row(FINAL).pressed.emit()
	check(map.venue_chooser_is_open(), "A locked Final row cannot select or launch")
	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	map._chooser.gui_input.emit(outside)
	check(not map.venue_chooser_is_open() and map._pin.has_focus(), "Outside click dismisses the chooser and restores map focus")
	map._pin.pressed.emit()
	row(DALLAS).pressed.emit()
	map._action.pressed.emit()
	check(m.story.level.get("id") == DALLAS and press("PLAY"), "Level 01 still launches from the shared pin")
	if visual_only:
		m.story.abort()
		campaign.record_result({"scenario_id":DALLAS,"outcome":"tie"})
	else:
		await finish(159, 0)
		check(m.story.result_saved and campaign.coin_balance() == 100 and press("MAP"), "Dallas tie still clears and earns 100")
	for stop in campaign.chapter_levels("us-tour").slice(1,5):
		check(campaign.record_result({"scenario_id":stop.id,"outcome":"win"}), "Prerequisite clear: " + stop.id)
	m.ui.open_story_map()
	map._pin.pressed.emit()
	check(not row(FINAL).disabled and not row(DALLAS).disabled, "Level 05 clears the Final; both Dallas rows are independently selectable")
	await shot("story-shared-pin-unlocked-844")
	row(FINAL).pressed.emit()
	check(map._current == FINAL and map._event.text == "2025 Major League Cricket Final" and not map._action.disabled, "The Final card shows its verified event and start action")
	await shot("story-grand-prairie-final-card-844")
	map._action.pressed.emit()
	check(m.story.level.get("id") == FINAL and press("PLAY"), "The Final launches through the map CTA")
	await process_frame
	check(m.runs == 169 and m.wickets == 4 and m.balls == 114 and m.flow.chase_target == 181 and m.tod_name == "night" and m.story.active_participants() == {"striker":"Maxi","partner":"Glenn","bowler":"Rushil"}, "Final starts on the Night roof at 169/4, target 181, with verified roles")
	await shot("story-grand-prairie-final-roof-844")
	if visual_only:
		m.story.abort()
		campaign.record_result({"scenario_id":FINAL,"outcome":"win"})
		m.ui.open_story_map()
	else:
		await finish(180,0)
		check(m.story.result_saved and not campaign.is_unlocked(SEATTLE) and campaign.coin_balance() == 649, "Final tie earns nothing and keeps Seattle locked")
		check(press("RETRY"), "Retry is available after a tie")
		await process_frame
		await finish(180,1)
		check(m.story.result_saved and "175/5" in m.story.card_body.text and campaign.is_unlocked(SEATTLE) and campaign.coin_balance() == 806 and press("MAP"), "Final win pays 157 and unlocks Seattle, keeping the real finish separate")
	map._pins[SEATTLE].pressed.emit()
	check(not map._action.disabled and map._event.text == "Fictional exhibition" and map._venue.text.is_empty() and map._matchup.text == "Sound Lanterns vs Cloud Kestrels", "Seattle card shows fictional type and invented matchup without a venue claim")
	await shot("story-seattle-exhibition-card-844")
	map._action.pressed.emit()
	check(m.story.level.get("id") == SEATTLE and "Fictional exhibition" in m.story.card_sub.text and "Sound Lanterns vs Cloud Kestrels" in m.story.card_sub.text, "Exhibition opens from its pin with fictional label and team names on the intro")
	await shot("story-seattle-exhibition-intro-844")
	check(press("PLAY"), "Seattle Play is connected")
	await process_frame
	check(m.runs == 146 and m.wickets == 5 and m.balls == 114 and m.flow.chase_target == 156 and m.tod_name == "day" and m.ui.s_team.text == "SND" and m.story.active_participants() == {"striker":"Ryxel","partner":"Mavren","bowler":"Zyrel"}, "Exhibition starts at 146/5, target 156, with invented players")
	await shot("story-seattle-exhibition-roof-844")
	if not visual_only:
		await finish(155,1)
		check(m.story.result_saved and campaign.coin_balance() == 965 and "Your finish" in m.story.card_body.text and "What really happened" not in m.story.card_body.text, "Exhibition win pays 159 and has no invented historical result")
	print("SHARED PIN AND EXHIBITION: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
