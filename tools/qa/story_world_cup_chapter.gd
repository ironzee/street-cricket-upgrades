extends SceneTree
## Isolated profile; use --fixed-fps 60 for headless settlement tests.
const T20 := "t20-world-cup"
const TOUR := "us-tour"
const SEATTLE := "exhibition-wa-seattle"
const IDS := ["nep-sa-2024-kingstown", "sa-ind-2024-bridgetown-final", "wi-eng-2016-kolkata-final"]
const DATA := [[108, 116, "dusk", "Gulsan", "Sompal", "Ottneil", "114/7"], [161, 177, "night", "David", "Keshav", "Hardik", "169/8"], [137, 156, "golden", "Carlos", "Marlon", "Ben", "161/6"]]
var m: Node
var map: Control
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, label: String) -> void:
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

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	var campaign = map._campaign
	var visual := "--visual-only" in OS.get_cmdline_user_args()
	ck(map._tabs.keys().slice(0, 2) == [TOUR, T20] and map._atlas.visible and map._pins.keys().slice(0, 7) == ["usa-pak-2024-dallas", "lakr-seo-2024-morrisville", "miny-tsk-2025-oakland", "ban-sa-2024-nassau", "wi-pak-2025-lauderhill", "wf-miny-2025-grand-prairie-final", SEATTLE], "U.S. Tour and T20 tabs remain first, and the original seven stops remain in order")
	await shot("story-t20-tour-tab-844")
	map._tabs[T20].pressed.emit()
	ck(not map._atlas.visible and map._stage_panel.visible and map._stage_buttons.keys().slice(0, 3) == IDS, "Atlas is U.S.-only and the list keeps ordered Levels 08–10 before later T20 finishes")
	ck(map._tabs[T20].button_pressed and not map._tabs[TOUR].button_pressed, "Only the current tab is selected")
	for id in IDS:
		map._stage_buttons[id].pressed.emit()
		ck(map._current == id and map._action.disabled and "VERIFIED MATCH" in map._kicker.text, "Locked preview selectable without Play: " + id)
	map._stage_buttons[IDS[0]].pressed.emit()
	await shot("story-t20-chapter-locked-844")
	map._shop_button.pressed.emit()
	ck(map._shop.visible and map._tabs[T20].focus_mode == Control.FOCUS_NONE, "Shop is shared and moves focus off the chapter")
	map.close_shop()
	ck(map._chapter == T20 and map._stage_panel.visible, "Closing Shop preserves the chapter")
	for stop in campaign.chapter_levels(TOUR).slice(0,6):
		ck(campaign.record_result({"scenario_id":stop.id,"outcome":"win"}), "Prerequisite preserved: " + stop.id)
	ck(not campaign.is_unlocked(IDS[0]), "Level 06 alone does not unlock T20")
	ck(campaign.record_result({"scenario_id":SEATTLE,"outcome":"win"}) and campaign.is_unlocked(IDS[0]) and not campaign.is_unlocked(IDS[1]), "Seattle alone opens Level 08")
	m.ui.open_story_map({"scenario_id":SEATTLE,"outcome":"win"}, true)
	ck(map._chapter == TOUR and map._current == SEATTLE and map._atlas.visible, "Seattle result returns to U.S. Tour and its selected card")
	map._tabs[T20].pressed.emit()
	ck(map._current == IDS[0] and not map._action.disabled, "Switch to World Cup recalls Level 08 and unlocks its CTA")
	await shot("story-t20-chapter-unlocked-844")
	var total := 965
	for i in IDS.size():
		var id: String = IDS[i]
		var data: Array = DATA[i]
		map._stage_buttons[id].pressed.emit()
		ck(not map._action.disabled and map._current == id, "Level %d can now Play" % (i + 8))
		map._action.pressed.emit()
		ck(m.story.level.get("id") == id and press("PLAY"), "Verified fixture starts through its list row and CTA")
		await process_frame
		ck(m.runs == data[0] and m.wickets == 6 and m.balls == 114 and m.flow.chase_target == data[1] and m.tod_name == data[2] and m.story.active_participants() == {"striker":data[3],"partner":data[4],"bowler":data[5]}, "Exact starting checkpoint, roles and light: " + id)
		await shot("story-t20-roof-level-%d-844" % (i + 8))
		if visual:
			m.story.abort()
			campaign.record_result({"scenario_id":id,"outcome":"win"})
			m.ui.open_story_map({"scenario_id":id,"outcome":"win"}, true)
		else:
			if i == 0:
				await finish(int(data[1]) - 1, 0)
				ck(m.story.result_saved and not campaign.is_unlocked(IDS[1]) and campaign.coin_balance() == total and press("RETRY"), "A Kingstown tie saves but pays nothing and leaves Level 09 locked")
				await process_frame
			await finish(int(data[1]) - 1, 1)
			total += [161,166,176][i]
			ck(m.story.result_saved and campaign.coin_balance() == total and data[6] in m.story.card_body.text and press("MAP"), "Winner gets the exact coins and real finish remains distinct: " + id)
		ck(map._chapter == T20 and map._current == id and map._stage_panel.visible and not map._atlas.visible, "Result returns to its World Cup chapter and card")
	map._tabs[TOUR].pressed.emit()
	ck(map._current == SEATTLE and map._event.text == "Fictional exhibition" and map._atlas.visible, "Return to the atlas preserves the prior tour card")
	print("WORLD CUP CHAPTER: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
