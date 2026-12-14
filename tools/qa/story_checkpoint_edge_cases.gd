extends SceneTree
## Synthetic checkpoint edge cases ahead of sourced fixtures.
var m: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func deliver(runs: int, wicket := false) -> void:
	m.cur_wide = false
	m.cur_noball = false
	m.trial_live = false
	m.contacted = false
	m.match_card.delivery_striker = m.match_card.striker
	m.end_ball(runs, wicket, "wicket" if wicket else ("runs" if runs else "dot"))

func names() -> Array:
	return ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Last"]

func out_rows(count: int) -> Array:
	var rows := []
	for i in range(count):
		rows.append({"name": names()[i], "runs": i + 3, "balls": i + 4})
	return rows

func synthetic_level(wickets: int, striker_runs: int) -> Dictionary:
	var xi := names()
	var striker := wickets
	var partner := wickets + 1
	return {
		"id": "qa-synthetic-checkpoint",
		"title": "Synthetic checkpoint",
		"hud_team": "XI",
		"start": {
			"score": 120,
			"wickets": wickets,
			"overs_completed": 19,
			"target": 150,
			"batters": [
				{"name": xi[striker], "runs": striker_runs, "balls": 40, "on_strike": true},
				{"name": xi[partner], "runs": 12, "balls": 10, "on_strike": false},
			],
		},
		"rules": {"mode": "chase", "need_to_win": 30, "need_to_tie": 29, "legal_balls": 6},
		"batting_card": {"xi": xi, "striker_index": striker, "partner_index": partner, "out": out_rows(wickets)},
		"remaining_bowlers": [{"over": 20, "name": "Bowler"}],
		"historical": {"detail": ""},
	}

func load_synthetic(wickets: int, striker_runs: int) -> void:
	m.story.level = synthetic_level(wickets, striker_runs)
	m.story.entry = {"id":"qa-synthetic-checkpoint", "historical":false, "stop":"Synthetic", "presentation":{"time_of_day":"day"}, "tie_clears":false}
	m.story.historical = false
	m.ui.banner.text = ""
	m.story._play()

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.meta.stats.matches = 1
	await process_frame

	load_synthetic(0, 102)
	ck(m.match_card.bat[0].r == 102 and not ("One · 100" in m.ui.banner.text), "A carried century loads without firing a new milestone")
	deliver(1)
	ck(m.match_card.bat[0].r == 103 and not ("One · 100" in m.ui.banner.text), "The next run after a carried century does not replay the hundred callout")
	m.story.abort()

	load_synthetic(8, 24)
	ck(m.wickets == 8 and m.TOTAL_WICKETS == 10 and m.story.active_participants() == {"striker":"Nine", "partner":"Ten", "bowler":"Bowler"}, "Synthetic checkpoint starts with two wickets in hand")
	deliver(0, true)
	ck(m.wickets == 9 and not m.flow.innings_done() and m.story.active_participants() == {"striker":"Last", "partner":"Ten", "bowler":"Bowler"}, "The ninth wicket brings in the last batter instead of ending the chase")
	deliver(0)
	ck(m.balls == 116 and m.wickets == 9 and not m.flow.innings_done(), "The last pair can continue the chase")
	m.story.abort()
	print("STORY CHECKPOINT EDGE CASES: ", "PASS" if failures == 0 else "%d FAILURES" % failures)
	quit(failures)
