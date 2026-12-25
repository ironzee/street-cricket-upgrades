extends SceneTree
## Benchmarks the CPU cost of simulated render frames containing a real swipe,
## live physics ticks, and the pose subsequently drawn for the striker. Headless
## timings exclude the GPU and are not a measurement of mobile browser FPS.
var all_frames: Array[int] = []
var contact_frames: Array[int] = []
var hits := 0
var accepted := 0

func _initialize() -> void: call_deferred("run")

func run() -> void:
	RenderingServer.render_loop_enabled=false
	for seed in [4,15,37,42]:
		for trigger_z in [3.35,3.78,5.43]:
			await delivery(seed,trigger_z,30 if seed%2==0 else 60)
	print("SUMMARY %d hits, %d accepted, %d frames" % [hits,accepted,all_frames.size()])
	stats("batting frames",all_frames)
	if not contact_frames.is_empty(): stats("impact frames",contact_frames)
	quit(0 if hits>0 and accepted==12 else 1)

func delivery(seed: int, trigger_z: float, fps: int) -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for node in [game,game.flow,game.story,game.cam_rig,game.head_look,game.bowl,game.ui]: node.set_process(false)
	for tween in get_processed_tweens(): tween.kill()
	game.auto_play=false
	game.flow.mode="match"
	game.meta.trial_ball=false
	game.meta.hints_seen=true
	game.flow.force_defaults(true)
	game.flow.user_bats_first=true
	game.rng.seed=seed
	game.flow.launch_match()
	game.next_ball()
	game.deliver()
	var view: Node3D = game.batter.get_meta("integrated_batter")
	view.set_process(false)
	view.address(0)
	var out := root.get_visible_rect().size
	var down := InputEventScreenTouch.new()
	down.index=17
	down.position=out*Vector2(.74,.75)
	down.pressed=true
	var drag := InputEventScreenDrag.new()
	drag.index=17
	drag.position=down.position-Vector2(52,18)
	var dt := 1.0/fps
	var swiped := false
	var impact := "no hit"
	var frames_after_swipe := 0
	for frame in range(fps*7):
		if game.state not in [game.FLIGHT,game.HITBALL]: break
		var start := Time.get_ticks_usec()
		if not swiped and game.ball_pos.z>=trigger_z and game.state==game.FLIGHT:
			game._begin_bat_event(down)
			game._owned_bat_event(drag)
			swiped=true
			if game.shot_accepted: accepted+=1
		var just_hit: bool = game.contacted
		game.advance_live_clock(dt)
		just_hit=not just_hit and game.contacted
		# Use the same render path on b137 for an apples-to-apples comparison.
		view._process(dt)
		var elapsed := Time.get_ticks_usec()-start
		if swiped and frames_after_swipe < fps*.65:
			frames_after_swipe+=1
			all_frames.append(elapsed)
		if just_hit:
			hits+=1
			contact_frames.append(elapsed)
			impact="%s position:%s velocity:%s" % [game.shot_name,game.ball_pos,game.ball_vel]
	print("CASE seed:%d trigger:%.2f fps:%d swipe:%s %s settlement:%d:%d:%d state:%d" % [seed,trigger_z,fps,swiped,impact,game.runs,game.wickets,game.balls,game.state])
	game.queue_free()
	await process_frame

func stats(label: String, ticks: Array[int]) -> void:
	ticks.sort()
	var end := ticks.size()-1
	print("BENCH %s p50=%d p95=%d max=%d us n=%d" % [label,ticks[end/2],ticks[floori(end*.95)],ticks[end],ticks.size()])
