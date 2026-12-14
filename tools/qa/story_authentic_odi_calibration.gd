extends SceneTree
## Real swing/delivery simulation, fixed FPS, seeded, Normal difficulty; not human testing.
var m: Node
var id := ""
var seed_no := 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="): id = arg.get_slice("=",1)
		if arg.begins_with("--seed="): seed_no = int(arg.get_slice("=",1))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.fast = true
	m.auto_play = true
	m.bot_mode = "human"
	m.rng.seed = seed_no
	m.meta.stats.matches = 1
	m.ex.set_difficulty("NORMAL")
	m.ui.open_tournament_history()
	if not m.story.start_authentic_replay(id):
		print("CALIBRATION failed launch ",id)
		quit(2)
		return
	m.story._play()
	for frame in range(39000):
		if m.story.settled:
			print("CALIBRATION|%s|%d|%s|%d|%d|%d|%d" % [id, seed_no, m.story.last_result.outcome, m.TOTAL_BALLS - m.balls, m.runs, m.balls, m.wickets])
			quit(0)
			return
		await process_frame
	print("CALIBRATION timeout ",id,": ",m.runs,"/",m.wickets," off ",m.balls," state ",m.state)
	quit(3)
