extends SceneTree
const FRAMES := 360
const P95_MS := 16.7
const MAX_MS := 100.0
var m: Node
func _initialize(): call_deferred("go")
func go():
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.cam_rig.reduce_motion = true
	m.auto_play = true
	m.fast = false
	m.bot_mode = "human"
	m.flow.mode = "practice"
	m.flow.begin_practice()
	m.between_t = 1.1
	for i in 35: await process_frame
	var samples: Array[float] = []
	var begin := Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		var ending := Time.get_ticks_usec()
		samples.append((ending-begin)/1000.0)
		begin = ending
	samples.sort()
	var p95: float = samples[floori(FRAMES*.95)-1]
	var peak: float = samples[-1]
	var progressed: bool = m.balls > 0 or m.flow.prac_shots > 0
	print("PACING native headless %d frames: p95=%.2f ms (<= %.2f), peak=%.2f ms (<= %.2f), delivery scored=%s" % [FRAMES,p95,P95_MS,peak,MAX_MS,progressed])
	quit(0 if p95 <= P95_MS and peak <= MAX_MS and progressed else 1)
