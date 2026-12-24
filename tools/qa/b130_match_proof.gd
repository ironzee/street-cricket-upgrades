extends SceneTree
## Native visual proof for a normal match, with optional screenshot output.
## --seed=20 gives two dots, then a real bowled wicket if the striker leaves the ball.
var match_node: Node
var output := ""
var mirror := false

func _initialize(): call_deferred("run")

func capture(name: String) -> void:
	print("CAPTURE ", name, " [runs, wickets, balls]=", [match_node.runs, match_node.wickets, match_node.balls])
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	RenderingServer.force_draw(true)
	var image := root.get_texture().get_image()
	if image.save_png(output.path_join(name + ".png")) != OK:
		push_error("Could not save proof frame " + name)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof-dir="): output = arg.trim_prefix("--proof-dir=")
		if arg == "--mirror": mirror = true
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled = false
	match_node = load("res://scenes/main.tscn").instantiate()
	root.add_child(match_node)
	await process_frame
	match_node.meta.hints_seen = true
	match_node.meta.trial_ball = false
	match_node.force_calm_weather = true
	match_node.ui.set_lefty(mirror)
	match_node.qa_log = true
	match_node.flow.force_defaults()
	match_node.flow.launch_match()
	var first_ball := false
	for frame_index in 2600:
		await process_frame
		if match_node.state != match_node.FLIGHT or not match_node.ball_live or match_node.ball_pos.z < 4.0 or match_node.ball_pos.z > 6.4:
			continue
		if not first_ball and match_node.balls == 0:
			first_ball = true
			capture("ball-1")
		if first_ball and match_node.wickets == 1:
			capture("after-wicket")
			match_node._on_pause()
			await process_frame
			capture("paused")
			match_node.queue_free()
			await process_frame
			quit()
			return
	push_error("No opening and post-wicket proof in the same innings")
	quit(1)
