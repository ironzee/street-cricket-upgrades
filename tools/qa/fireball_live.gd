extends SceneTree

var m
var out := "user://fxlive/"
var t := 0.0
var phase := 0

func _initialize():
	call_deferred("go")

func _process(delta: float) -> bool:
	t += delta
	if phase == 0 and t > 1.5:
		phase = 1
		m.demo_fireball_six()
	elif phase == 1 and t > 2.15:
		shot("fx-six")
		phase = 2
	elif phase == 2 and t > 5.0:
		phase = 3
		m.bowled_test = true
	elif phase == 3 and t > 5.8:
		shot("fx-bowled-fire")
		phase = 4
	elif phase == 4 and t > 7.6:
		shot("fx-bowled-crumble")
		phase = 5
		print("FX QA DONE")
		quit(0)
	return false

func shot(name: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name + ".png")
	print("saved ", name)

func go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fx-out="):
			out = arg.trim_prefix("--fx-out=").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	m.fast = true
	m.flow.mode = "match"
	m.ex.set_difficulty("NORMAL")
	m.meta.stats.matches = 1
	m.ui.goto("")
	m.begin_innings()
	m.ball_live = false
	m.ui.banner.hide()
	m.ui.toss_banner.hide()
