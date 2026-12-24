extends SceneTree
## Play real deliveries without a swipe, tap, keyboard swing, or Run call.
## Team extras are valid; score attributed to the striker is not.
var m: Node
var failures := 0
var samples := 0
var totals := {"dots": 0, "wickets": 0, "W": 0, "NB": 0, "B": 0, "LB": 0}

func _initialize() -> void:
	call_deferred("run")

func play_delivery() -> bool:
	var before_team: int = m.runs
	var before_wickets: int = m.wickets
	var before_extras: Dictionary = m.match_card.extras.duplicate()
	var before_bat: int = batting_total()
	m.next_ball()
	m.deliver()
	for tick in range(1600):
		if m.state not in [m.FLIGHT, m.HITBALL]: break
		m.advance_live_clock(m.LIVE_TICK)
	var kinds := []
	var extra_runs := 0
	for kind in ["W", "NB", "B", "LB"]:
		var score: int = m.match_card.extras[kind] - before_extras[kind]
		extra_runs += score
		totals[kind] += score
		if score > 0: kinds.append(kind)
	var delta_team: int = m.runs - before_team
	var delta_bat: int = batting_total() - before_bat
	if m.wickets > before_wickets: totals.wickets += 1
	elif delta_team == 0: totals.dots += 1
	if m.state != m.BETWEEN or m.contacted or not m.locked_shot.is_empty() or delta_bat != 0 or delta_team != extra_runs:
		print("FAIL no-input delivery #", samples, ": state=", m.state, " contact=", m.contacted, " batter runs=", delta_bat, " team runs=", delta_team, " extras=", kinds)
		failures += 1
		return false
	return true

func batting_total() -> int:
	var total := 0
	for batter in m.match_card.bat: total += int(batter.r)
	return total

func run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.ui.set_process(false)
	m.bowl.set_process(false)
	m.head_look.set_process(false)
	m.auto_play = false
	m.fast = true
	m.meta.hints_seen = true
	m.meta.trial_ball = false
	m.force_calm_weather = true
	m.qa_log = false
	m.flow.force_defaults()
	for rules in range(3):
		m.meta.rules_preset = rules
		for input_seed in range(40):
			seed(input_seed)
			m.rng.seed = input_seed
			m.ball_kind = input_seed % 3
			m.flow.launch_match()
			m.TOTAL_BALLS = 60
			for delivery in range(12):
				if m.wickets >= m.TOTAL_WICKETS: break
				samples += 1
				if not play_delivery(): break
			await process_frame
	print("NO INPUT SCORING deliveries=", samples, " totals=", totals, " failures=", failures)
	m.queue_free()
	await process_frame
	quit(1 if failures or samples == 0 or totals.W == 0 or totals.NB == 0 else 0)
