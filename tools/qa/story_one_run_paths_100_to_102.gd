extends SceneTree
## Cross-format route for Levels 100-102. Run on a fresh save at fixed FPS.
const TOUR := "us-tour"
const T20 := "t20-world-cup"
const ODI := "odi-world-cup"
const BAN := "ban-ind-2016-bangalore-one-run"
const OVA := "sa-ban-2019-london-oval"
const DEL := "sl-eng-2016-delhi"
const UAE := "uae-can-2026-delhi"
const Campaign = preload("res://scripts/story/campaign_progress.gd")
var m: Node
var map: Control
var campaign: RefCounted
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

func deliver(runs: int, extra := "", wicket := false, dismissal := "wicket") -> void:
	m.cur_wide = extra == "W"
	m.running_extra = extra
	m.cur_noball = extra == "NB"
	m.trial_live = false
	m.contacted = runs in [4,6] and extra.is_empty()
	m.runs_started = runs in [1, 2, 3] # Exercise the normal completed-run branch without animating contact.
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, wicket, dismissal if wicket else ("runs" if runs else "dot"))
	m.running_extra = ""

func settle() -> void:
	for i in range(180):
		if m.story.settled: return
		if m.state == m.RESULT and m.story.settle_t > 0.0:
			m.story.settle_t = 1.61 # Skip waiting on the result card animation in automation.
		await process_frame

func select_level(chapter: String, id: String) -> void:
	map._tabs[chapter].pressed.emit()
	var rows: Dictionary = map._cup_rows.get(chapter, {})
	ck(rows.has(id), "Chapter row exists: " + id)
	if rows.has(id): rows[id].pressed.emit()

func start_level(chapter: String, id: String) -> void:
	select_level(chapter, id)
	ck(map._current == id and not map._action.disabled, "Unlocked cross-format challenge: " + id)
	map._action.pressed.emit()
	ck(m.story.level.get("id") == id, "Fixture intro loaded: " + id)

func over(sequence: Array) -> void:
	for runs in sequence: deliver(runs)
	m.next_ball()

func finish(id: String, result: String, score: int, wickets: int, balls: int, coins: int, history: String) -> void:
	await settle()
	var saved := Campaign.open_default()
	ck(m.story.result_saved and saved.last_outcome(id) == result and saved.is_cleared(id) == (result == "win") and m.runs == score and m.wickets == wickets and m.balls == balls and saved.coin_balance() == coins and not m.flow.super_over, "Saved exact %s and wallet after reload: %s" % [result, id])
	ck(history in m.story.card_body.text, "Historical finish kept separate: " + id)

func bangalore_to_two_off_three() -> void:
	deliver(0)
	for r in [4,1,1]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.story.active_participants().striker == "Mushfiqur", "Mushfiqur enters for Soumya")
	# Apply the recorded crossed-batter ends after the catch, then score the ball.
	m.swap_strike()
	over([4])
	ck(m.runs == 130 and m.balls == 108 and m.story.active_participants().bowler == "Jasprit", "Jasprit takes the 19th at 130")
	over([1,1,1,1,1,1])
	ck(m.runs == 136 and m.balls == 114 and m.story.active_participants() == {"striker":"Mahmudullah","partner":"Mushfiqur","bowler":"Hardik"}, "Hardik takes the last over at 136")
	for r in [1,4,4]: deliver(r)
	ck(m.runs == 145 and m.wickets == 6 and m.balls == 117 and "NEED 2 OFF 3" in m.flow.target_lbl.text and m.story.active_participants().striker == "Mushfiqur", "The real pressure point is two needed off three")

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame
	m.ui.story_entry.pressed.emit()
	map = m.ui.story_map
	campaign = map._campaign
	ck(campaign.route_length() >= 102 and campaign.level_number(BAN) == 100 and campaign.level_number(OVA) == 101 and campaign.level_number(DEL) == 102, "Fixtures append with stable numbers")
	var t20_total: int = campaign.chapter_progress(T20).total
	var odi_total: int = campaign.chapter_progress(ODI).total
	ck(campaign.chapter_progress(TOUR).total == 51 and t20_total >= 31 and odi_total >= 20 and (campaign.route_length() != 102 or (t20_total == 31 and odi_total == 20)), "Level 102 chapter totals are 51, 31 and 20")
	for id in [BAN, OVA, DEL]:
		select_level(ODI if id == OVA else T20, id)
		ck(map._current == id and map._action.disabled and not map._reward.visible, "Locked preview hides payout: " + id)
	for n in range(1,100):
		var next: Dictionary = campaign.next_level()
		if next.get("campaign_level") != n or not campaign.record_result({"scenario_id":next.id,"outcome":"win"}):
			quit(1)
			return
	map.show_tour(true)
	ck(campaign.coin_balance() == 31329 and not campaign.is_unlocked(OVA), "Level 99 progression opens only milestone 100")
	select_level(ODI,"ire-eng-2011-bangalore")
	ck(map._city.text == "Bangalore, India" and map._matchup.text == "Ireland vs England", "Earlier Bangalore ODI remains its own fixture")
	select_level(ODI,"eng-ind-2011-bangalore")
	ck(map._city.text == "Bangalore, India" and map._matchup.text == "England vs India", "Second Bangalore ODI remains its own fixture")

	start_level(T20,BAN)
	ck(map._city.text == "Bangalore, India" and map._venue.text == "M Chinnaswamy Stadium" and map._matchup.text == "Bangladesh vs India" and ("T20 29/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +510 coins", "Level 100 is the distinct T20 and shows its first-clear reward")
	ck(press("PLAY"), "Bangalore launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 120 and m.wickets == 5 and m.balls == 102 and m.flow.chase_target == 147 and m.story.active_participants() == {"striker":"Soumya","partner":"Mahmudullah","bowler":"Ashish"}, "Bangalore has the exact T20 checkpoint")
	bangalore_to_two_off_three()
	await shot("story-100-bangalore-two-off-three-844")
	deliver(0,"",true,"caught")
	ck(m.story.active_participants().striker == "Shuvagata", "Shuvagata enters after the first catch of the last over")
	m.swap_strike() # The batters had crossed before the catch in the 2016 match.
	deliver(0,"",true,"caught")
	ck(m.wickets == 8 and m.story.active_participants() == {"striker":"Mustafizur","partner":"Shuvagata","bowler":"Hardik"}, "Mustafizur enters at eight down")
	m.swap_strike() # Recorded ends for the final delivery.
	# Feed the real non-striker run-out into normal field-return settlement.
	# This checks the scoring and dismissal, not the animation of Dhoni's sprint.
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.running_extra = ""
	m.match_card.delivery_striker = m.match_card.striker
	m.pickup = {"completed":0,"end":1.0}
	m.finish_field_return(true,"run out (wicket broken)")
	ck(m.match_card.bat[9].out and not m.match_card.bat[8].out and m.match_card.figures[2].w == 2, "Non-striker Mustafizur is run out; Hardik is credited only with the two catches")
	await finish(BAN,"loss",145,9,120,31329,"India won by one run after three wickets in the last three balls")
	await shot("story-100-bangalore-loss-844")
	ck(not campaign.is_unlocked(OVA) and press("RETRY"), "Bangalore loss does not pay or open The Oval")
	bangalore_to_two_off_three()
	deliver(2)
	await finish(BAN,"win",147,6,118,31839,"India won by one run after three wickets in the last three balls")
	await shot("story-100-bangalore-alternate-win-844")
	ck(campaign.is_unlocked(OVA) and not campaign.is_unlocked(DEL) and press("MAP") and map._chapter == T20 and map._current == BAN and not map._reward.visible and m.TOTAL_BALLS != 120, "Bangalore pays 510 and opens only The Oval")

	start_level(ODI,OVA)
	ck(map._venue.text == "The Oval" and map._matchup.text == "South Africa vs Bangladesh" and ("ODI 19/%d" % odi_total) in map._progress.text and map._reward.text == "First clear: +515 coins", "The Oval is not the Lord's final and shows the correct reward")
	ck(press("PLAY"), "The Oval launches")
	ck(m.TOTAL_BALLS == 300 and m.runs == 287 and m.wickets == 7 and m.balls == 282 and m.flow.chase_target == 331 and m.story.active_participants() == {"striker":"JP","partner":"Kagiso","bowler":"Mustafizur"}, "The Oval has the exact ODI checkpoint")
	deliver(0,"",true,"bowled")
	ck(m.story.active_participants().striker == "Imran" and m.wickets == 8 and m.match_card.bat[5].out, "JP is bowled first ball and Imran enters")
	over([0,0,0,2,2])
	ck(m.runs == 291 and m.balls == 288 and m.story.active_participants().bowler == "Mohammad", "Mohammad takes the 49th at 291")
	over([1,1,2,1,1,1])
	ck(m.runs == 298 and m.balls == 294 and m.story.active_participants() == {"striker":"Kagiso","partner":"Imran","bowler":"Mustafizur"}, "Kagiso faces Mustafizur at the start of the 50th")
	deliver(6)
	ck(m.runs == 304 and m.balls == 295, "Kagiso hits six off the first ball of the 50th")
	for r in [0,1,0,2,2]: deliver(r)
	await finish(OVA,"loss",309,8,300,31839,"Bangladesh won by 21 runs")
	await shot("story-101-oval-loss-844")
	ck(not campaign.is_unlocked(DEL) and press("RETRY"), "The Oval loss does not pay or open Delhi")
	over([6,6,6,0,0,0])
	over([6,6,6,0,0,0])
	for r in [6,2]: deliver(r)
	await finish(OVA,"win",331,7,296,32354,"Bangladesh won by 21 runs")
	ck(campaign.is_unlocked(DEL) and press("MAP") and map._chapter == ODI and map._current == OVA and not map._reward.visible and m.TOTAL_BALLS != 300, "The Oval pays 515 and opens Delhi")

	select_level(T20,UAE)
	ck(map._venue.text == "Arun Jaitley Stadium", "Level 97 retains Arun Jaitley's venue name")
	start_level(T20,DEL)
	ck(map._venue.text == "Feroz Shah Kotla" and map._lighting.text == "Rooftop lighting: Night" and ("T20 30/%d" % t20_total) in map._progress.text and map._reward.text == "First clear: +520 coins", "Level 102 keeps the 2016 venue name and night setting")
	ck(press("PLAY"), "Delhi launches")
	ck(m.TOTAL_BALLS == 120 and m.runs == 138 and m.wickets == 6 and m.balls == 102 and m.flow.chase_target == 172 and m.match_card.bat[4].r == 66 and m.story.active_participants() == {"striker":"Dasun","partner":"Angelo","bowler":"David"}, "Delhi starts Angelo on 66 and restores T20 rules")
	over([0,1,1,6,0,4])
	ck(m.runs == 150 and m.balls == 108 and m.story.active_participants().bowler == "Chris", "Chris takes the 19th at 150")
	for r in [1,4]: deliver(r)
	deliver(0,"",true,"caught")
	ck(m.story.active_participants().striker == "Rangana", "Rangana enters for Dasun")
	for r in [1,1]: deliver(r)
	deliver(0,"",true,"bowled")
	ck(m.story.active_participants().striker == "Jeffrey", "Jeffrey enters at eight down")
	m.next_ball()
	ck(m.runs == 157 and m.balls == 114 and m.story.active_participants() == {"striker":"Angelo","partner":"Jeffrey","bowler":"Ben"}, "Angelo faces Ben at the start of the 20th")
	for r in [0,2,2,0,0,0]: deliver(r)
	await finish(DEL,"loss",161,8,120,32354,"England won by 10 runs. Angelo finished unbeaten on 73.")
	await shot("story-102-delhi-loss-844")
	ck(m.match_card.bat[4].r == 73 and press("RETRY"), "Angelo finished on 73, then retry resets the checkpoint")
	over([6,6,6,0,0,0])
	for r in [6,6,4]: deliver(r)
	await finish(DEL,"win",172,6,111,32874,"England won by 10 runs. Angelo finished unbeaten on 73.")
	await shot("story-102-delhi-win-844")
	ck(press("MAP") and map._chapter == T20 and map._current == DEL and ("T20 31/%d" % t20_total) in map._progress.text and not map._reward.visible and m.TOTAL_BALLS != 120, "Delhi pays 520, hides paid reward and restores ordinary rules")
	print("ONE RUN PATHS 100-102: ","PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
