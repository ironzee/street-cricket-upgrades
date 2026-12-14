extends SceneTree
const Credits = preload("res://scripts/story/story_credits.gd")
const DALLAS := "usa-pak-2024-dallas"
const FINAL := "ind-sl-2011-mumbai-final"
var checks := 0
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL " + label)
func run() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.open_story_map()
	var map: Node = m.ui.story_map
	ck(map._credit_links.size() == 2 and map._credit_links[0].uri == Credits.DATA_SOURCE and map._credit_links[1].uri == Credits.DATA_LICENSE, "map still credits data source and license")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/manifest.json"))
	var history_count := 0
	var fictional := ""
	for chapter in manifest.chapters:
		for level in chapter.levels:
			if not level.historical:
				fictional = level.id
				continue
			history_count += 1
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(m.story.level_path(level.id)))
			ck(Credits.match_url(data.sources.scorecard) == data.sources.scorecard and Credits.match_url(data.sources.ball_by_ball) == data.sources.ball_by_ball, "two stored match citations: " + level.id)
	ck(history_count == 155 and not fictional.is_empty(), "all historical fixtures audited, found fictional case")
	for url in [null, 10, "http://www.espn.com/game", "https://www.espn.com.evil.test/game", "https://www.espn.com@evil.test/game", "https://www.espn.com:80/game", "https://www.espn.com/game\nfoo", "https://www.espn.com/", "https://www.espn.com\\@evil.test/game", "javascript:alert(1)"]:
		ck(Credits.match_url(url).is_empty(), "reject unsupported citation")
	ck(m.story.start(DALLAS) and m.story.credit_row.visible and m.story.credit_row.get_child_count() == 4, "Dallas historical intro shows four credit links")
	ck(m.story.credit_row.get_child(0).uri == m.story.level.sources.scorecard and m.story.credit_row.get_child(1).uri == m.story.level.sources.ball_by_ball, "visible links target the stored fixture citations")
	ck("Real chase finish: 159/3 (20.0 ov)." in m.story.card_body.text and "Target: 160." in m.story.card_body.text, "real finish and player goal are distinct")
	await shot("rxi-credits-dallas")
	ck(m.story.start(FINAL) and m.story.credit_row.get_child(0).uri == m.story.level.sources.scorecard and "50th over is simulated" in m.story.card_body.text, "switching historical matches replaces the links and preserves finale disclosure")
	await shot("rxi-credits-mumbai")
	ck(m.story.start(fictional) and not m.story.credit_row.visible and m.story.credit_row.get_child_count() == 0 and not "Real chase finish" in m.story.card_body.text, "fictional intro inherits no citations or historical recap")
	await shot("rxi-credits-fictional")
	print("STORY MATCH CREDITS: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)
func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(12): await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))
