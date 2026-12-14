extends SceneTree
const Main := preload("res://scenes/main.tscn")
const Record := preload("res://scripts/story/world_cup_2011_record.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL " + label)
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			for i in range(6): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))
func run() -> void:
	var winners := {}
	var chronology := []
	var links := {}
	for f in Record.FIXTURES:
		ck(f.winner in f.teams and not winners.has(f.id), f.id + " distinct event and real winner in match")
		if not f.from.is_empty():
			ck(f.teams == [winners.get(f.from[0]), winners.get(f.from[1])], f.id + " contains actual preceding winners")
		chronology.append(f.id)
		winners[f.id] = f.winner
		if f.has("story_id"): links[f.story_id] = f.story_level
	ck(chronology == ["C","E","F","D","SF1","SF2","FNL"] and winners.FNL == "India", "official chronology and champion")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/manifest.json"))
	var official_links := {}
	for ch in manifest.chapters:
		for level in ch.levels:
			if level.id in links: official_links[level.id] = int(level.campaign_level)
	ck(links == official_links and links.size() == 2, "only the two existing Story levels are annotated")
	var m := Main.instantiate()
	root.add_child(m)
	m.fast = true
	await process_frame
	m.ui.open_tournament()
	m.ui.tourn_primary.pressed.emit()
	var cup: Dictionary = m.meta.tournament_preview()
	var saves := {}
	for file in DirAccess.get_files_at("user://"):
		saves[file] = FileAccess.get_sha256("user://" + file)
	await shot("rxi-history-cup-entry")
	m.ui.tourn_history.pressed.emit()
	await process_frame
	ck(m.ui.cur_screen == "tournament_history" and m.ui.screens["tournament_history"].visible and not m.ui.screens["tournament"].visible, "historical record opens separately from active Cup")
	var scroll: ScrollContainer = m.ui.screens["tournament_history"].get_node("stage/OfficialFixtures")
	var rows := scroll.get_child(0)
	var titles := 0
	var level_200 := false
	for child in rows.get_children():
		if child is HSeparator: titles += 1
		if child is Label and "Level 200" in child.text: level_200 = true
	ck(titles == 7 and scroll.get_v_scroll_bar().visible and scroll.has_focus(), "all seven rows built with reachable overflow")
	await shot("rxi-history-quarterfinals")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await process_frame
	await shot("rxi-history-final")
	ck(scroll.scroll_vertical > 0 and level_200, "final and Story Level 200 label are reachable")
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	m.ui._unhandled_key_input(e)
	ck(m.ui.cur_screen == "tournament" and m.ui.tourn_history.has_focus(), "Escape returns keyboard focus to Cup history button")
	ck(cup == m.meta.tournament_preview(), "opening, scrolling and leaving history keeps live Cup state")
	var after := {}
	for file in DirAccess.get_files_at("user://"):
		after[file] = FileAccess.get_sha256("user://" + file)
	ck(after == saves, "history writes no save, reward or progression")
	print("2011 KNOCKOUT RECORD: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)
