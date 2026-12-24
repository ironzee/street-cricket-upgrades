extends SceneTree
var m
var checks := 0
var failures := 0
func _initialize(): call_deferred("go")
func ck(ok: bool, label: String):
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)
func go():
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	var meta = m.meta
	var sound = meta.ambient
	ck(not meta.music_enabled and not sound.playing and m.ui.amb_btn.text == "AMBIENT: OFF", "Fresh title starts without music")
	ck(sound.stream.get_length() > 18.0 and sound.stream.loop, "Music is the new 19-second licensed loop")
	var tod: String = m.tod_name
	m.ui.amb_btn.pressed.emit()
	ck(meta.music_enabled and sound.playing and m.ui.amb_btn.text == "AMBIENT: ON", "Title AMBIENT starts the music")
	ck(m.tod_name == tod and not m.ambient_cycle, "Ambient does not alter lighting")
	var saved := ConfigFile.new()
	saved.load(meta.PATH)
	ck(saved.get_value("settings", "music_enabled", false) == true, "Ambient choice is saved")
	m.ui.amb_btn.pressed.emit()
	meta.on_innings_start()
	ck(not sound.playing and m.ui.amb_btn.text == "AMBIENT: OFF", "OFF stops the loop and stays off at innings start")
	var middle: float = m.SFX["bat_crack"].get_length()
	var ordinary: float = m.SFX["bat_thwack"].get_length()
	var block: float = m.SFX["bat_thud"].get_length()
	var edge: float = m.SFX["edge_tick"].get_length()
	ck(middle > 0.4 and middle < 0.5 and middle > ordinary and ordinary > block and block > edge, "Middled contact has the longest echo, diminishing toward the edge")
	ck(m.SFX["bounce"].get_length() < 0.11, "Pitch bounce keeps its dry short recording")
	print("AUDIO REFRESH %d/%d" % [checks-failures, checks])
	quit(1 if failures else 0)
