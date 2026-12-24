extends SceneTree
## Run with --headless --path . -s res://tools/qa/bat_contact_audio.gd
var failures := 0
var checks := 0
var game: Node

func _initialize() -> void:
	call_deferred("verify")

func ck(ok: bool, text: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", text)

func hear(kind: String, grade: float, shot := "", player := true) -> AudioStreamPlayer:
	for voice in game.sfx_pool:
		voice.stop()
		voice.stream = null
	game.meta.play_contact(kind, grade, shot, player)
	return game.sfx_pool[0]

func verify() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.rain_on = false
	game.meta.sfx_vol = 1.0
	var v := hear("hit", 1.0, "COVER DRIVE")
	ck(v.stream == game.SFX["bat_crack"] and v.pitch_scale >= 0.985 and v.pitch_scale <= 1.015, "Middled drive uses near-unpitched willow crack")
	var crack_gain := v.volume_db
	v = hear("hit", 0.70, "COVER DRIVE")
	ck(v.stream == game.SFX["bat_thwack"] and v.volume_db < crack_gain, "Ordinary hit is quieter and uses a different sound")
	v = hear("hit", 1.0, "FORWARD DEFENCE")
	ck(v.stream == game.SFX["bat_thud"] and v.volume_db < crack_gain, "Soft defence does not make the drive crack")
	v = hear("hit", 0.35)
	ck(v.stream == game.SFX["bat_thud"], "Poor-quality contact uses the soft knock")
	v = hear("edge", 0.99)
	ck(v.stream == game.SFX["edge_tick"] and v.volume_db < crack_gain, "A nick never gets the loud middle sample")
	v = hear("pad", 0.0)
	ck(v.stream == game.SFX["pad_thump"] and is_equal_approx(v.volume_db, -4.5), "Pad sound and gain are unchanged")
	ck(hear("miss", 0.0).stream == null, "A miss makes no contact sound")
	var seeded: int = game.rng.state
	v = hear("hit", 0.95, "COVER DRIVE", false)
	ck(v.stream == game.SFX["bat_crack"] and game.rng.state == seeded, "Bot uses the same grades without changing gameplay RNG")
	game.rng.randf()
	var after_one_draw: int = game.rng.state
	game.rng.state = seeded
	hear("hit", 0.95, "COVER DRIVE")
	ck(game.rng.state == after_one_draw, "Player contact leaves the seeded game RNG one draw ahead, as before")
	game.meta.sfx_vol = 0.0
	ck(hear("hit", 1.0, "COVER DRIVE").stream == null, "SFX mute still suppresses contact")
	print("BAT CONTACT AUDIO %d/%d" % [checks-failures, checks])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
