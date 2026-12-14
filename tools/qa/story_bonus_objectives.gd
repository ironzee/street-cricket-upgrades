extends SceneTree
var m: Node
var checks := 0
var failures := 0
func _initialize(): run.call_deferred()
func ck(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL " + label)
func press(label: String) -> bool:
	for b in m.story.btn_row.get_children():
		if b.text == label:
			b.pressed.emit()
			return true
	return false
func bowl(kind: String, runs := 0):
	m.bowl.outcome = kind
	m.bowl.out_runs = runs
	m.bowl.no_ball = false
	m.bowl.trial_now = false
	m.bowl.ball_result()
	m.bowl.next_ball_or_end()
func bat(runs: int, wicket := false, extra := ""):
	m.cur_wide = extra == "W"
	m.running_extra = extra
	m.cur_noball = extra == "NB"
	m.trial_live = false
	m.contacted = runs >= 4
	m.end_ball(runs, wicket, "BOWLED" if wicket else "runs")
	m.running_extra = ""
	m.next_ball()
func settle():
	for i in range(160):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0: m.story.settle_t = 1.61
		await process_frame
func shot(name: String):
	if DisplayServer.get_name() == "headless": return
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--out="): continue
		for i in range(8): await RenderingServer.frame_post_draw
		if m.ui.banner != null: m.ui.banner.hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join(name + ".png"))
func assert_finished(score: String, overs: String, title: String) -> void:
	await process_frame
	ck(m.ui.s_score.text == score and m.ui.s_ov.text == overs, title + " terminal HUD retains actual score and legal overs")
	ck(not m.ui.s_live.visible and not m.ui.s_target.visible and not m.ui.need_lbl.visible and not m.chase_ticker.visible, title + " has no stale LIVE, target or ticker")
	ck(not m.ui.hud_c.visible and not m.ui.hud_l.visible and not m.ui.hud_r.visible and not m.ui.get_node("top_r").visible, title + " hides live controls behind result card")

func run():
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	await process_frame
	m.meta.start_tournament(false)
	var before: Dictionary = m.meta.tournament_preview()
	var balance: int = m.ui.story_map._campaign.coin_balance()
	var normal_balls: int = m.TOTAL_BALLS
	m.ui.pick_team("mon")
	m.set_team_kits("monsoon", "kites")
	m.ui.open_tournament()
	ck(m.story.start_bonus("defend") and "Fictional" in m.story.card_sub.text and press("PLAY"), "fictional defend starts through Story card")
	ck(m.bowl.active and m.bowl.target == 11 and m.TOTAL_BALLS == 6, "uses interactive bowling, six legal balls")
	await process_frame
	ck(m.ui.hint_ov == null and not m.story.active_participants().is_empty(), "bowling drill has a named card and no batting-only first-match overlay")
	await shot("rxi-defend-bowling")
	m._on_pause()
	await process_frame
	m.ui.show_match_card()
	ck("Zyrel" in m.ui.card_batting.text and "Kelvan" in m.ui.card_batting.text and "Tavin (You)" in m.ui.card_bowling.text and "DEFEND 10" in m.ui.card_bowling.text and not m.ui.story_other_innings.visible, "paused defense card shows only the active fictional players and objective")
	ck("SUNNY" not in m.bowl.card.bats_text() and m.bowl.card.names == m.story.BONUS_BATTERS and m.bowl.card.bowl_names == [m.story.BONUS_BOWLER], "actual delivery card has no ordinary lineup aliases")
	await shot("rxi-defend-pause-card")
	m.ui.card_overlay.hide()
	m._on_pause()
	bowl("bowled")
	m.ui.fill_match_card()
	ck(m.bowl.r_wkts == 1 and m.story.active_participants().get("striker") == "Melzor" and "Melzor" in m.ui.card_batting.text and "Zyrel" not in m.ui.card_batting.text, "real wicket settlement replaces the fictional striker in the visible card")
	bowl("wide")
	ck(m.bowl.r_runs == 1 and m.bowl.r_balls == 1 and m.bowl.active, "wide costs a run without using a ball")
	for _i in range(5): bowl("dot")
	await settle()
	ck(m.story.last_result.get("outcome") == "win" and m.story.card_title.text == "TOTAL DEFENDED", "win after six legal balls below the target")
	await assert_finished("1/1", "1.0 OV", "Defend win")
	ck(press("RETRY") and m.bowl.r_balls == 0 and m.bowl.r_runs == 0, "retry restores exact defense start")
	bowl("six",6)
	bowl("four",4)
	bowl("wide")
	await settle()
	ck(m.story.last_result.get("outcome") == "loss" and m.bowl.r_balls == 2, "winning extra ends opposition chase immediately")
	await assert_finished("11/0", "0.2 OV", "Defend loss")
	await shot("rxi-defend-result-fixed")
	ck(press("RETRY"), "defend replay")
	bowl("six",6)
	bowl("four",4)
	for _i in range(4): bowl("dot")
	await settle()
	ck(m.story.last_result.get("outcome") == "tie" and press("CHALLENGES") and m.TOTAL_BALLS == normal_balls, "tie returns to challenge selection and restores limits")
	ck(m.story.start_bonus("survive") and press("PLAY") and m.wickets == m.TOTAL_WICKETS - 1 and not m.flow.innings_done(), "survival begins one wicket short of all out, not a zero-target win")
	await shot("rxi-survive-batting")
	ck(not m.ui.s_live.visible and m.ui.need_lbl.visible and "SURVIVE" in m.ui.need_lbl.text, "active survival shows its objective instead of a generic LIVE flag")
	m._on_pause()
	await process_frame
	m.ui.show_match_card()
	ck("SURVIVE" in m.ui.card_bowling.text and "TARGET" not in m.ui.card_bowling.text and "Fictional" in m.ui.card_note.text and not m.ui.story_other_innings.visible, "paused survival owns its own scorecard objective")
	m.ui.card_overlay.hide()
	m._on_pause()
	var survival_score: int = m.runs
	var survival_balls: int = m.TOTAL_BALLS
	for _i in range(6): bat(0)
	await settle()
	ck(m.story.last_result.get("outcome") == "win" and m.story.card_title.text == "OVER SURVIVED", "six legal balls while not all out wins survival without scoring")
	await assert_finished("%d/%d" % [survival_score, m.TOTAL_WICKETS - 1], "%d.0 OV" % (survival_balls / 6), "Survival win")
	ck(press("RETRY"), "survival replay")
	for _i in range(5): bat(0)
	bat(0,true)
	await settle()
	ck(m.story.last_result.get("outcome") == "loss" and m.story.card_title.text == "ALL OUT", "last-ball dismissal loses survival")
	await assert_finished("%d/%d" % [survival_score, m.TOTAL_WICKETS], "%d.0 OV" % (survival_balls / 6), "Survival loss")
	await shot("rxi-survive-result-fixed")
	ck(press("CHALLENGES") and m.story.start_bonus("defend") and press("PLAY"), "return permits next objective")
	m._on_pause()
	m.ui._exit_pause_menu()
	ck(not m.bowl.active and not m.story.is_active() and m.ui.cur_screen == "tournament" and m.TOTAL_BALLS == normal_balls, "pause leave cleans interactive bowl and restores menus")
	ck(m.meta.tournament_preview() == before and m.ui.story_map._campaign.coin_balance() == balance and not m.ui.story_map._campaign.is_cleared("exhibition-wa-seattle"), "neither bonus changes cup, campaign, or wallet")
	m.flow.force_defaults(true)
	m.flow.launch_match()
	await process_frame
	for _i in range(3): await process_frame
	m.ui.sync_scoreboard(true)
	ck(m.ui.s_team.text == "MON" and m.ui.shield_s.kind == "mon" and m.ui.shield_s.visible and m.bat_team == "monsoon" and m.field_team == "kites", "ordinary friendly restores selected team, badge and kits after drills")
	m.bowl.start(12, "chase")
	m.ui.fill_match_card()
	ck(m.bowl.card.names == m.SQUAD_OPP and m.bowl.card.bowl_names == [m.SQUAD_YOU[0]] and "SUNNY" in m.ui.card_batting.text and m.ui.story_other_innings.visible, "ordinary bowling uses ordinary scorecard, not drill participants")
	print("STORY BONUS OBJECTIVES: %d/%d passed" % [checks-failures,checks])
	quit(1 if failures else 0)
