extends SceneTree
const MapUI = preload("res://scripts/story/us_tour_map.gd")
const DALLAS := "usa-pak-2024-dallas"
const NC := "lakr-seo-2024-morrisville"
const ODI := "odi-world-cup"
const DHAR := "nz-aus-2023-dharamsala"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(2): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))

func fits(label: Label) -> bool:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x

func run() -> void:
	if FileAccess.file_exists(MapUI.SAVE_PATH):
		quit(1)
		return
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	var map: Control = m.ui.story_map
	check(map._reward.visible and map._reward.text == "First clear: +100 coins", "Dallas advertises its exact first-clear award")
	map._pins[NC].pressed.emit()
	check(not map._reward.visible and map._reward.text.is_empty() and map._action.disabled, "Locked levels advertise no payout")
	await shot("story-reward-locked-844")
	map.show_tour(true, {"scenario_id":DALLAS, "outcome":"tie"})
	check(not map._reward.visible and map._campaign.coin_balance() == 100, "A clearing tie pays once and removes the preview")
	map.show_tour(true, {"scenario_id":DALLAS, "outcome":"loss"})
	check(not map._reward.visible and map._campaign.coin_balance() == 100, "A later replay loss does not restore the payout preview")
	map._pins[NC].pressed.emit()
	check(map._reward.visible and map._reward.text == "First clear: +120 coins" and fits(map._reward) and fits(map._kicker), "The next unlock shows its exact award and both labels fit")
	await shot("story-reward-available-844")
	map.show_tour(true, {"scenario_id":NC, "outcome":"tie"})
	check(map._reward.visible and map._campaign.coin_balance() == 100, "Non-clearing ties leave the reward available")
	var reloaded := MapUI.new()
	root.add_child(reloaded)
	reloaded.show_tour(true)
	check(not reloaded._reward.visible, "A freshly loaded map still hides the paid reward")
	reloaded.queue_free()
	map._campaign._economy_configured = false
	map._pins[NC].pressed.emit()
	check(not map._reward.visible, "The disabled economy shows no reward preview")
	map._campaign._economy_configured = true
	for i in range(2, 65):
		var next: Dictionary = map._campaign.next_level()
		if next.get("campaign_level") != i or not map._campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	map._tabs[ODI].pressed.emit()
	map._cup_rows[ODI][DHAR].pressed.emit()
	check(map._reward.visible and map._reward.text == "First clear: +371 coins" and fits(map._reward) and fits(map._kicker), "Long venue card preserves the reward and the level label")
	await shot("story-reward-odi-844")
	quit(failures)
