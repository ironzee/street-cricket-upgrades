extends SceneTree
## Run with an isolated profile; exercise the authored chapter count and stored clears.
const MapUI = preload("res://scripts/story/us_tour_map.gd")
const Campaign = preload("res://scripts/story/campaign_progress.gd")
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const DALLAS := "usa-pak-2024-dallas"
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

func check_line(map: Control, expected: String) -> void:
	var label: Label = map._progress
	var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var credits: Label = map.get_node("MatchDataAttribution")
	check(label.text == expected and label.position.x + width < credits.position.x and width <= label.size.x, "Footer renders without colliding with attribution: " + expected)

func run() -> void:
	if FileAccess.file_exists(MapUI.SAVE_PATH):
		push_error("Run with a fresh Story Play save.")
		quit(1)
		return
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	var map: Control = m.ui.story_map
	var c: RefCounted = map._campaign
	var tour_total: int = c.chapter_levels(TOUR).size()
	var t20_total: int = c.chapter_levels(T20).size()
	var odi_total: int = c.chapter_levels(ODI).size()
	check_line(map, "LEVEL 1  •  AVAILABLE  •  TOUR 0/%d" % tour_total)
	check(c.chapter_progress("not-a-chapter") == {"cleared":0,"total":0}, "Unknown chapters don't count any levels")
	map.show_tour(true, {"scenario_id":DALLAS,"outcome":"tie"})
	check_line(map, "LEVEL 1  •  CLEARED  •  TOUR 1/%d" % tour_total)
	map.show_tour(true, {"scenario_id":DALLAS,"outcome":"loss"})
	check_line(map, "LEVEL 1  •  CLEARED  •  TOUR 1/%d" % tour_total)
	check(c.last_outcome(DALLAS) == "loss" and c.coin_balance() == 100, "A replay loss changes last result, not the clear or coins")
	for i in range(2, 57):
		var next: Dictionary = c.next_level()
		if next.is_empty() or not c.record_result({"scenario_id":next.id,"outcome":"win"}):
			check(false, "Could not establish the partial save for Level %d" % i)
			quit(1)
			return
	var reread := Campaign.open_default()
	check(reread.chapter_progress(TOUR) == {"cleared":51,"total":tour_total} and reread.chapter_progress(T20) == {"cleared":3,"total":t20_total} and reread.chapter_progress(ODI) == {"cleared":2,"total":odi_total}, "Reload counts saved clears independently across interleaved chapters")
	map.show_tour(true)
	map._tabs[T20].pressed.emit()
	check_line(map, "LEVEL 8  •  CLEARED  •  T20 3/%d" % t20_total)
	await shot("story-chapter-progress-t20-844")
	map._tabs[ODI].pressed.emit()
	map._cup_rows[ODI]["eng-nz-2019-lords"].pressed.emit()
	check_line(map, "LEVEL 57  •  AVAILABLE  •  ODI 2/%d" % odi_total)
	await shot("story-chapter-progress-odi-844")
	map._tabs[TOUR].pressed.emit()
	check_line(map, "LEVEL 1  •  CLEARED  •  TOUR 51/%d" % tour_total)
	await shot("story-chapter-progress-tour-844")
	quit(failures)
