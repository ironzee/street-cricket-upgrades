extends SceneTree
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const DHAR := "nz-aus-2023-dharamsala"
const PERTH := "pak-zim-2022-perth"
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

func run() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	var map: Control = m.ui.story_map
	for chapter in [ODI, T20]:
		map._tabs[chapter].pressed.emit()
		await process_frame
		var rows: Dictionary = map._cup_rows[chapter]
		check(not rows.is_empty(), "Tournament list contains rows: " + chapter)
		for id in rows:
			var row: Button = rows[id]
			var badge: Label = row.get_child(4)
			var status: Label = map._stage_states[id]
			for name in ["Matchup", "Venue", "Round"]:
				var line: Label = row.get_node(name)
				check(line.position.x + line.size.x + 8 <= minf(badge.position.x, status.position.x) and line.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "%s %s is bounded before the badges" % [id, name])
			check(badge.position.x + 70 <= row.size.x and status.position.x + 70 <= row.size.x, "Badge text has room inside the row: " + id)
		var target := DHAR if chapter == ODI else (PERTH if rows.has(PERTH) else "nam-uae-2022-geelong")
		var selected: Button = rows[target]
		selected.pressed.emit()
		var scroll: ScrollContainer = map._cup_panels[chapter].get_node("StageScroll")
		scroll.ensure_control_visible(selected)
		await process_frame
		check(map._matchup.text == map._levels[target].matchup and map._venue.text == map._levels[target].venue and map._venue.text in selected.tooltip_text and map._matchup.text in selected.tooltip_text, "Full wording remains in the detail card and tooltip: " + target)
		await shot("story-compact-rows-odi-844" if chapter == ODI else "story-compact-rows-t20-844")
	quit(failures)
