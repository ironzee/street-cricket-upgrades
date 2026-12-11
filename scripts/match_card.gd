extends RefCounted

var names: Array
var bowl_names: Array
var bat: Array[Dictionary] = []
var figures: Array[Dictionary] = []
var striker := 0
var partner := 1
var next_index := 2
var retired: Array[int] = []
var delivery_striker := 0
var next_over := 6
var solo := false
var shots: Array = []
var extras := {"B":0,"LB":0,"W":0,"NB":0}

func _init(bat_names: Array, field_names: Array):
	names = bat_names.duplicate()
	bowl_names = field_names.duplicate()
	for i in names.size():
		bat.append({"r":0,"b":0,"four":0,"six":0,"out":false,"retired":false,"appeared":i < 2,"retired_once":false})
	for i in bowl_names.size():
		figures.append({"b":0,"r":0,"w":0})

func swap():
	if solo: return
	var prev := striker
	striker = partner
	partner = prev

func ordered_bowler(legal_before: int) -> int:
	return posmod(floori(legal_before / 6.0), figures.size())

func record_bat(id: int, r: int, faced: bool, boundary: int):
	if id < 0 or id >= bat.size(): return
	var line := bat[id]
	line.appeared = true
	if faced: line.b += 1
	line.r += r
	line.four += int(boundary == 4)
	line.six += int(boundary == 6)

func record_bowl(id: int, charged: int, legal: bool, wicket: bool):
	var line := figures[id]
	line.b += int(legal)
	line.r += charged
	line.w += int(wicket)

func replace_out(end_id: int, permit_solo := false):
	bat[end_id].out = true
	var incoming := -1
	if next_index < bat.size():
		incoming = next_index
		next_index += 1
	elif not retired.is_empty():
		incoming = retired.pop_front()
		bat[incoming].retired = false
	if incoming < 0:
		if permit_solo and not solo:
			striker = partner if end_id == striker else striker
			partner = -1
			solo = true
		return
	bat[incoming].appeared = true
	if end_id == striker: striker = incoming
	elif end_id == partner: partner = incoming

func try_retire(id: int, limit: int) -> bool:
	if solo or limit <= 0 or next_index >= bat.size() or id not in [striker,partner]: return false
	var row := bat[id]
	if int(row.r) < limit or row.retired_once or row.out: return false
	row.retired = true
	row.retired_once = true
	retired.append(id)
	if id == striker: striker = next_index
	else: partner = next_index
	bat[next_index].appeared = true
	next_index += 1
	return true

func bats_text() -> String:
	var out := "BATTER              R   B  4s 6s     SR"
	for i in bat.size():
		var p := bat[i]
		if not p.appeared: continue
		var status := " RET" if p.retired else (" *" if not p.out else "")
		var sr := 100.0 * float(p.r) / maxi(1,int(p.b))
		out += "\n%-17s %3d %3d  %2d %2d %6.1f" % [names[i] + status,p.r,p.b,p.four,p.six,sr]
	if extras.B + extras.LB + extras.W + extras.NB > 0:
		out += "\nEXTRAS: %d B · %d LB · %d W · %d NB" % [extras.B,extras.LB,extras.W,extras.NB]
	return out

func bowling_text() -> String:
	var out := "BOWLER           O    R   W"
	for i in figures.size():
		var row := figures[i]
		if row.b == 0 and row.r == 0 and row.w == 0: continue
		out += "\n%-13s %3s %4d %3d" % [bowl_names[i], "%d.%d" % [floori(row.b / 6.0),row.b % 6],row.r,row.w]
	return out

func highlights() -> String:
	var top := 0
	for i in bat.size():
		if bat[i].r > bat[top].r: top = i
	var best := 0
	for i in figures.size():
		var a := figures[i]
		var b := figures[best]
		if a.w > b.w or (a.w == b.w and a.b > 0 and (b.b == 0 or a.r < b.r)): best = i
	return "TOP BAT: %s %d (%d)\nBEST BOWL: %s %d/%d" % [names[top],bat[top].r,bat[top].b,bowl_names[best],figures[best].w,figures[best].r]
