extends SceneTree

const Campaign = preload("res://scripts/story/campaign_progress.gd")
const DALLAS := "usa-pak-2024-dallas"
const SECOND := "lakr-seo-2024-morrisville"
const TEST_SAVE := "user://qa_story_legacy.cfg"
var m: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func stats(tries: int, wins: int, retries: int) -> Dictionary:
	return {"attempts": tries, "wins": wins, "retries": retries}

func press(label: String) -> bool:
	for child in m.story.btn_row.get_children():
		if child.text == label:
			child.pressed.emit()
			return true
	return false

func finish(score: int, balls: int, added: int) -> void:
	m.balls = balls
	m.runs = score
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.end_ball(added, false, "dot" if added == 0 else "runs")
	for _i in range(160):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0: m.story.settle_t = 1.61
		await process_frame

func run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Campaign.MANIFEST_PATH))
	manifest.chapters[0].levels[0]["star_margins"] = {"two": 2, "three": 4} # QA values only
	var legacy := ConfigFile.new()
	legacy.set_value("passed", DALLAS, true)
	legacy.set_value("outcomes", DALLAS, "loss")
	legacy.set_value("coins", "balance", 321)
	legacy.set_value("coin_clear_paid", DALLAS, true)
	legacy.set_value("third_party_section", "value", "keep")
	check(legacy.save(TEST_SAVE) == OK, "Legacy test file created")
	var c := Campaign.new(manifest, TEST_SAVE)
	check(c.best_stars(DALLAS) == 1 and c.level_stats(DALLAS) == stats(0,0,0) and c.coin_balance() == 321 and c.is_unlocked(SECOND), "Legacy clear reads as one star without guessed stats, a new payout or a changed unlock")
	check(c.star_result({"scenario_id":DALLAS,"outcome":"tie","legal_balls_spare":10}).stars == 1, "Qualifying tie receives only the clear star")
	check(c.star_result({"scenario_id":SECOND,"outcome":"tie"}).stars == 0, "Non-clearing tie receives no star")
	for margin in [0,1,2,3,4,5]:
		var grade: Dictionary = c.star_result({"scenario_id":DALLAS,"outcome":"win","legal_balls_spare":margin})
		check(grade.stars == (3 if margin >= 4 else 2 if margin >= 2 else 1), "Synthetic margin boundary: %d" % margin)
	check(c.record_result({"scenario_id":DALLAS,"outcome":"win","legal_balls_spare":4,"completed_attempt":true,"attempt_pending":true,"retry":true}), "Pending attempt, retry, win and star commit together")
	check(c.record_result({"scenario_id":DALLAS,"outcome":"loss"}), "Later loss records without downgrade")
	var reread := Campaign.new(manifest, TEST_SAVE)
	check(reread.best_stars(DALLAS) == 3 and reread.level_stats(DALLAS) == stats(1,1,1) and reread.coin_balance() == 321, "Best stars, counters and balance survive reload and a later loss")
	check(reread._save.get_value("third_party_section", "value", "") == "keep", "Unrelated save fields survive")

	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.open_story_map()
	var live = m.ui.story_map._campaign
	var path: String = live._save_path
	check(m.story.start(DALLAS) and live.level_stats(DALLAS) == stats(0,0,0), "Opening intro is not a start")
	check(press("PLAY") and live.level_stats(DALLAS) == stats(1,0,0), "First Play counts")
	m.story.abort()
	check(Campaign.open_default().level_stats(DALLAS) == stats(1,0,0) and not live.is_cleared(DALLAS), "Abandon counts the start, not a win or clear")
	m.ui.open_story_map()
	check(m.story.start(DALLAS) and "Recorded attempts: 1" in m.story.card_body.text and press("PLAY"), "Reopening from the map shows counters; Play is not Retry")
	await finish(158,119,0)
	check(live.level_stats(DALLAS) == stats(2,0,0) and "0 stars" in m.story.card_body.text and not live.is_cleared(DALLAS), "A saved loss does not earn a win, star, coin or unlock")
	check(press("RETRY") and live.level_stats(DALLAS) == stats(3,0,1), "Playable Retry is one attempt and one retry")
	live._save_path = "user://qa_missing_parent/blocked.cfg"
	await finish(159,119,1)
	check(not m.story.result_saved and live.level_stats(DALLAS) == stats(3,0,1) and live.coin_balance() == 0, "Failed result writes no partial win, star or coins")
	check(press("RETRY SAVE") and live.level_stats(DALLAS) == stats(3,0,1), "Retry Save is neither a retry nor a new attempt")
	live._save_path = path
	check(press("RETRY SAVE") and live.level_stats(DALLAS) == stats(3,1,1) and live.best_stars(DALLAS) == 1 and "1 star: Chase won." in m.story.card_body.text, "Retry Save commits the same win and explanatory star")
	var first_reward: int = live.first_clear_coins(DALLAS)
	m.story._save_result()
	check(live.coin_balance() == first_reward and live.level_stats(DALLAS) == stats(3,1,1), "Stale settlement callback cannot double count")
	check(press("MAP") and m.ui.story_map._status.text == "Last result: Win" and m.ui.story_map._best_stars.visible and m.ui.story_map._best_stars.text == "Best: 1 star", "Map keeps the existing outcome and shows saved best star in its own label")
	live._save_path = "user://qa_missing_parent/blocked.cfg"
	check(m.story.start(DALLAS) and press("PLAY") and live.level_stats(DALLAS) == stats(3,1,1), "Play remains available when attempt storage fails")
	live._save_path = path
	await finish(159,119,1)
	check(m.story.result_saved and Campaign.open_default().level_stats(DALLAS) == stats(4,2,1) and live.coin_balance() == first_reward, "Successful settlement recovers pending attempt and records replay win without a second reward")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			for _i in range(3): await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join("rxi-story-star-result.png"))
			if press("MAP"):
				for _i in range(3): await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join("rxi-story-star-map.png"))
	print("STORY STARS AND STATS: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
