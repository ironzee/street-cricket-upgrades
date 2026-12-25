extends Control

signal story_launch(scenario_id: String)

const StoryMap = preload("res://scripts/story/us_tour_map.gd")
const WorldCup2011Record = preload("res://scripts/story/world_cup_2011_record.gd")
var story_map: Control
var story_entry: StoryTitleBtn
var story_pause_exit: Btn
var story_ball_switch: Btn
var story_pause_settings: RoundBtn
var story_other_innings: Btn
var story_pause_rules: Label
var _story_squad_visible := false

# Web release cache tag, never displayed in-game.
const BUILD_TAG := "batch-141-grip-review"

const Chars = preload("res://scripts/chars.gd")
const TITLE_TIPS := [
	"swipe early to drive straight",
	"loft it over the parapet for six",
	"timing beats power",
	"watch the timing bar and tap in the middle",
	"walls and tanks rebound - house rules",
	"perfect hits freeze time for a beat",
]

# Rooftop XI UI skin (branch ui-mockup). Everything visual in the menus and HUD lives here,
# so gameplay edits in main.gd do not collide with it. main.gd only calls setup() and show_banner().
# Layout is drawn for an 854x480 stage that is centered; corner controls anchor to the screen corners.

const TEAL_D = Color(0.06, 0.27, 0.29)
const TEAL = Color(0.10, 0.42, 0.42)
const TEAL_L = Color(0.20, 0.58, 0.55)
const CREAM = Color(0.99, 0.94, 0.82)
const CREAM_D = Color(0.92, 0.84, 0.66)
const GOLD = Color(0.97, 0.74, 0.22)
const ORANGE = Color(0.95, 0.48, 0.09)
const RED = Color(0.82, 0.20, 0.12)
const PURPLE = Color(0.31, 0.16, 0.42)
const PURPLE_L = Color(0.45, 0.28, 0.58)
const GREEN = Color(0.16, 0.66, 0.30)
const INK = Color(0.09, 0.16, 0.20)

const U = preload("res://scripts/ui_util.gd")

# ------------------------------------------------------------------ icons
class Icons:
	static func draw(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color):
		match kind:
			"bat":
				ci.draw_set_transform(c, 0.75, Vector2.ONE)
				ci.draw_rect(Rect2(-s * 0.12, -s * 0.95, s * 0.24, s * 0.55), col)  # handle
				ci.draw_rect(Rect2(-s * 0.34, -s * 0.42, s * 0.68, s * 1.5), col)  # blade
				ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			"ball":
				ci.draw_circle(c, s * 0.8, col)
				ci.draw_arc(c + Vector2(-s * 0.9, 0), s * 0.8, -0.8, 0.8, 12, Color(0.1, 0.2, 0.2, 0.55), s * 0.09)
				ci.draw_arc(c + Vector2(s * 0.9, 0), s * 0.8, PI - 0.8, PI + 0.8, 12, Color(0.1, 0.2, 0.2, 0.55), s * 0.09)
			"check":
				ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.7, 0.0), c + Vector2(-s * 0.2, s * 0.5), c + Vector2(s * 0.8, -s * 0.55)]), col, s * 0.32, true)
			"x":
				ci.draw_line(c + Vector2(-s * 0.6, -s * 0.6), c + Vector2(s * 0.6, s * 0.6), col, s * 0.32, true)
				ci.draw_line(c + Vector2(s * 0.6, -s * 0.6), c + Vector2(-s * 0.6, s * 0.6), col, s * 0.32, true)
			"people":
				for i in range(3):
					var dx = (i - 1) * s * 0.75
					var sc = 1.0 if i == 1 else 0.82
					ci.draw_circle(c + Vector2(dx, -s * 0.35 * sc), s * 0.28 * sc, col)
					ci.draw_circle(c + Vector2(dx, s * 0.5 * sc), s * 0.42 * sc, col)
			"person":
				ci.draw_circle(c + Vector2(0, -s * 0.38), s * 0.3, col)
				ci.draw_circle(c + Vector2(0, s * 0.55), s * 0.5, col)
			"clock":
				ci.draw_arc(c, s * 0.8, 0, TAU, 28, col, s * 0.18, true)
				ci.draw_line(c, c + Vector2(0, -s * 0.5), col, s * 0.16, true)
				ci.draw_line(c, c + Vector2(s * 0.36, s * 0.1), col, s * 0.16, true)
			"gear":
				ci.draw_circle(c, s * 0.55, col)
				for i in range(8):
					var a = i * TAU / 8.0
					ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.5, c + Vector2(cos(a), sin(a)) * s * 0.9, col, s * 0.3)
				ci.draw_circle(c, s * 0.22, TEAL_D)
			"back":
				ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.7, 0), c + Vector2(-s * 0.7, 0), c + Vector2(-s * 0.1, -s * 0.6)]), col, s * 0.3, true)
				ci.draw_line(c + Vector2(-s * 0.7, 0), c + Vector2(-s * 0.1, s * 0.6), col, s * 0.3, true)
			"pause":
				ci.draw_rect(Rect2(c.x - s * 0.5, c.y - s * 0.6, s * 0.32, s * 1.2), col)
				ci.draw_rect(Rect2(c.x + s * 0.18, c.y - s * 0.6, s * 0.32, s * 1.2), col)
			"crown":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 0.6), c + Vector2(-s, -s * 0.4), c + Vector2(-s * 0.5, s * 0.1), c + Vector2(0, -s * 0.7), c + Vector2(s * 0.5, s * 0.1), c + Vector2(s, -s * 0.4), c + Vector2(s, s * 0.6)]), col)
			"hand":
				ci.draw_circle(c + Vector2(0, s * 0.4), s * 0.55, col)
				ci.draw_rect(Rect2(c.x - s * 0.16, c.y - s * 0.9, s * 0.32, s * 1.3), col)
				ci.draw_rect(Rect2(c.x - s * 0.16, c.y - s * 0.9, s * 0.32, s * 1.3), Color(0.2, 0.2, 0.2, 0.0))
				for i in range(3):
					ci.draw_circle(c + Vector2(s * (0.2 + i * 0.22), s * 0.0), s * 0.12, col)

# ------------------------------------------------------------------ decorative base
# #177: speaker glyph whose waves follow the volume level (0 = muted slash)
class SoundIcon extends Control:
	var level := 3
	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var c = Color(1, 1, 1, 0.92)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 16), Vector2(15, 16), Vector2(23, 8), Vector2(23, 32), Vector2(15, 24), Vector2(8, 24)]), c)
		if level <= 0:
			draw_line(Vector2(8, 8), Vector2(34, 34), Color(1, 0.35, 0.3, 0.95), 3.0)
			return
		for i in range(level):
			draw_arc(Vector2(23, 20), 8.0 + i * 6.0, -0.75, 0.75, 10, c, 2.4)

class Deco extends Control:
	func _init():
		mouse_filter = Control.MOUSE_FILTER_IGNORE

# brush stroke banner with sparkle ticks
class Brush extends Deco:
	var text = ""
	var fill = Color(0.31, 0.16, 0.42)
	var tcol = Color(0.99, 0.94, 0.82)
	var ray = Color(0.97, 0.74, 0.22)
	var fsize = 34
	var rays = true
	var seed_v = 7
	func _draw():
		var w = size.x
		var h = size.y
		var r = RandomNumberGenerator.new()
		r.seed = seed_v
		var top = PackedVector2Array()
		var bot = PackedVector2Array()
		var n = 16
		for i in range(n + 1):
			var x = w * (0.02 + 0.96 * i / float(n))
			var edge = 0.0
			if i < 2 or i > n - 2:
				edge = h * 0.12
			top.append(Vector2(x, h * 0.06 + edge + r.randf() * h * 0.08))
			bot.append(Vector2(x, h * 0.94 - edge - r.randf() * h * 0.08))
		var pts = PackedVector2Array()
		pts.append(Vector2(0, h * 0.5))
		for p in top:
			pts.append(p)
		pts.append(Vector2(w, h * 0.46))
		for i in range(bot.size() - 1, -1, -1):
			pts.append(bot[i])
		var shadow = PackedVector2Array()
		for p in pts:
			shadow.append(p + Vector2(0, 4))
		# starburst backing behind the brush, painterly pop
		var cx = w * 0.5
		var cy = h * 0.5
		var burst = PackedVector2Array()
		for i in range(25):
			var a2 = i * TAU / 24.0
			var rad = (h * 1.05 if i % 2 == 0 else h * 0.62) * (1.0 + 0.12 * sin(i * 2.7))
			burst.append(Vector2(cx + cos(a2) * rad * 2.6, cy + sin(a2) * rad))
		draw_colored_polygon(burst, Color(ray.r, ray.g, ray.b, 0.22))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.30))
		draw_colored_polygon(pts, fill)
		# bristle streaks
		for i in range(7):
			var y = h * (0.2 + 0.1 * i)
			draw_line(Vector2(w * (0.06 + r.randf() * 0.1), y), Vector2(w * (0.7 + r.randf() * 0.25), y + r.randf() * 4 - 2), Color(1, 1, 1, 0.06), 2.0)
		draw_polyline(top, Color(1, 1, 1, 0.12), 2.0)
		if rays:
			# tapered motion strokes fanning off both ends, plus sparkle diamonds
			for side in [-1.0, 1.0]:
				var ox = 0.0 if side < 0 else w
				for k in range(5):
					var a = -0.9 + k * 0.45
					if side < 0:
						a = PI + 0.9 - k * 0.45
					var d = Vector2(cos(a), sin(a))
					var ln = h * (0.5 + 0.28 * ((k * 37) % 3) / 2.0)
					var o = Vector2(ox + side * -h * 0.05, cy)
					var tip = o + d * ln
					draw_line(o + d * h * 0.18, tip, ray, 5.0 - k % 3, true)
					draw_circle(tip, 2.0, ray)
			for k in range(4):
				var sp = Vector2(w * (0.12 + 0.25 * k), h * (0.02 if k % 2 == 0 else 0.9))
				var s2 = 3.0 + (k % 2) * 2.0
				draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -s2), sp + Vector2(s2, 0), sp + Vector2(0, s2), sp + Vector2(-s2, 0)]), Color(1, 1, 1, 0.7))
		var f = U.F_HEAD
		U.ctext(self, f, text, Rect2(w * 0.04, 0, w * 0.92, h), fsize, tcol, Color(0.05, 0.03, 0.10, 0.85), 5, 2.0)

# ribbon wordmark "ROOFTOP XI"
class Tab extends Deco:
	var text = "ROOFTOP XI"
	func _draw():
		var w = size.x
		var h = size.y
		var sk = h * 0.18
		var pts = PackedVector2Array([Vector2(sk, 0), Vector2(w, 0), Vector2(w - sk, h), Vector2(0, h)])
		draw_colored_polygon(PackedVector2Array([Vector2(sk, 3), Vector2(w, 3), Vector2(w - sk, h + 3), Vector2(0, h + 3)]), Color(0, 0, 0, 0.3))
		draw_colored_polygon(pts, TEAL_D)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), CREAM, 2.5, true)
		U.ctext(self, U.F_HEAD, text, Rect2(sk * 0.5, 0, w - sk, h), int(h * 0.58), CREAM, Color(0.02, 0.1, 0.12), 3)

# shield team badge
class Badge extends Deco:
	var kind = "sun"
	func _pt(u: Vector2, sc: float) -> Vector2:
		return Vector2(size.x * (0.5 + (u.x - 0.5) * sc), size.y * (0.5 + (u.y - 0.5) * sc))
	func _shape(sc: float) -> PackedVector2Array:
		var base = [Vector2(0.5, 0.03), Vector2(0.72, 0.07), Vector2(0.93, 0.11), Vector2(0.95, 0.4), Vector2(0.90, 0.62), Vector2(0.75, 0.80), Vector2(0.5, 0.99), Vector2(0.25, 0.80), Vector2(0.10, 0.62), Vector2(0.05, 0.4), Vector2(0.07, 0.11), Vector2(0.28, 0.07)]
		var out = PackedVector2Array()
		for u in base:
			out.append(_pt(u, sc))
		return out
	func _draw():
		var w = size.x
		var h = size.y
		draw_colored_polygon(_shape(1.04), Color(0, 0, 0, 0.35))
		draw_colored_polygon(_shape(1.0), Color(0.05, 0.22, 0.24))
		draw_colored_polygon(_shape(0.93), GOLD)
		draw_colored_polygon(_shape(0.80), Color(0.99, 0.88, 0.5))
		var inner = Color(0.12, 0.5, 0.5)
		if kind == "six": inner = Color(0.42, 0.22, 0.52)
		elif kind == "mon": inner = Color(0.10, 0.18, 0.45)
		elif kind == "kite": inner = Color(0.34, 0.18, 0.46)
		draw_colored_polygon(_shape(0.74), inner)
		var c = Vector2(w * 0.5, h * 0.48)
		draw_polyline(_shape(0.93) + PackedVector2Array([_shape(0.93)[0]]), Color(0.65, 0.42, 0.05), 2.0, true)
		if kind == "sun":
			draw_circle(Vector2(w * 0.5, h * 0.5), w * 0.2, GOLD)
			for i in range(9):
				var a = PI + i * PI / 8.0
				draw_line(Vector2(w * 0.5, h * 0.5) + Vector2(cos(a), sin(a)) * w * 0.25, Vector2(w * 0.5, h * 0.5) + Vector2(cos(a), sin(a)) * w * 0.33, GOLD, 2.5)
			draw_rect(Rect2(w * 0.22, h * 0.5, w * 0.56, h * 0.2), inner)
			draw_line(Vector2(w * 0.25, h * 0.55), Vector2(w * 0.75, h * 0.55), CREAM, 2.0)
			draw_line(Vector2(w * 0.3, h * 0.63), Vector2(w * 0.7, h * 0.63), CREAM, 2.0)
		elif kind == "six":
			draw_circle(c + Vector2(0, h * 0.06), w * 0.2, Color(1.0, 0.55, 0.2))
			draw_rect(Rect2(w * 0.22, h * 0.52, w * 0.56, h * 0.16), inner)
			draw_line(Vector2(w * 0.25, h * 0.58), Vector2(w * 0.75, h * 0.58), Color(1.0, 0.7, 0.5), 2.0)
		elif kind == "mon":
			var b = PackedVector2Array([Vector2(0.56, 0.18), Vector2(0.34, 0.54), Vector2(0.48, 0.54), Vector2(0.40, 0.80), Vector2(0.68, 0.42), Vector2(0.54, 0.42), Vector2(0.62, 0.18)])
			var pp = PackedVector2Array()
			for u in b:
				pp.append(Vector2(u.x * w, u.y * h))
			draw_colored_polygon(pp, Color(1.0, 0.84, 0.2))
		elif kind == "kite":
			var d = PackedVector2Array([c + Vector2(0, -h * 0.26), c + Vector2(w * 0.2, 0), c + Vector2(0, h * 0.2), c + Vector2(-w * 0.2, 0)])
			draw_colored_polygon(d, Color(0.66, 0.9, 0.8))
			draw_line(d[0], d[2], PURPLE, 2.0)
			draw_line(d[1], d[3], PURPLE, 2.0)
			draw_polyline(PackedVector2Array([c + Vector2(0, h * 0.2), c + Vector2(w * 0.1, h * 0.3), c + Vector2(-w * 0.05, h * 0.38)]), Color(0.66, 0.9, 0.8), 2.0)
		var sh = PackedVector2Array([Vector2(w * 0.2, h * 0.14), Vector2(w * 0.5, h * 0.09), Vector2(w * 0.8, h * 0.14), Vector2(w * 0.84, h * 0.3), Vector2(w * 0.5, h * 0.24), Vector2(w * 0.16, h * 0.3)])
		draw_colored_polygon(sh, Color(1, 1, 1, 0.16))

# cartoon kid avatar card
class Avatar extends Deco:
	var skin = Color(0.78, 0.55, 0.38)
	var hair = Color(0.10, 0.07, 0.06)
	var shirt = Color(0.12, 0.48, 0.46)
	var style = "curly"
	var bgc = Color(0.62, 0.80, 0.92)
	var empty = false
	func _draw():
		var w = size.x
		var h = size.y
		var bg = sbox_local(bgc if not empty else Color(0.75, 0.76, 0.80))
		draw_style_box(bg, Rect2(0, 0, w, h))
		if empty:
			Icons.draw(self, "person", Vector2(w * 0.5, h * 0.48), w * 0.34, Color(0.28, 0.30, 0.36))
			return
		# shoulders
		var cx = w * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.08, h), Vector2(w * 0.14, h * 0.78), Vector2(w * 0.36, h * 0.70), Vector2(w * 0.64, h * 0.70), Vector2(w * 0.86, h * 0.78), Vector2(w * 0.92, h)]), shirt)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.40, h * 0.70), Vector2(cx, h * 0.84), Vector2(w * 0.60, h * 0.70)]), CREAM)
		draw_rect(Rect2(w * 0.43, h * 0.58, w * 0.14, h * 0.14), skin.darkened(0.1))
		var hc = Vector2(cx, h * 0.42)
		var hr = w * 0.27
		if style == "braid":
			draw_circle(hc + Vector2(-hr * 0.9, hr * 0.7), hr * 0.3, hair)
			draw_circle(hc + Vector2(-hr * 0.95, hr * 1.15), hr * 0.26, hair)
		for sx in [-1, 1]:
			draw_circle(hc + Vector2(sx * hr * 0.98, hr * 0.12), hr * 0.17, skin.darkened(0.06))
		if style == "curly":
			for i in range(7):
				var a = PI + i * PI / 6.0
				draw_circle(hc + Vector2(cos(a), sin(a)) * hr * 0.88, hr * 0.38, hair)
		draw_circle(hc, hr, skin)
		if style == "curly":
			draw_circle(hc + Vector2(0, -hr * 0.55), hr * 0.5, hair)
			draw_circle(hc + Vector2(-hr * 0.6, -hr * 0.35), hr * 0.35, hair)
			draw_circle(hc + Vector2(hr * 0.6, -hr * 0.35), hr * 0.35, hair)
			draw_arc(hc + Vector2(0, -hr * 0.1), hr * 0.8, PI + 0.5, PI + 1.3, 8, hair.lightened(0.25), 3.0, true)
		elif style == "braid":
			draw_circle(hc + Vector2(0, -hr * 0.45), hr * 0.78, hair)
			draw_circle(hc + Vector2(0, -hr * 0.05), hr * 0.72, skin)
		elif style == "cap":
			draw_circle(hc + Vector2(0, -hr * 0.3), hr * 1.0, shirt.darkened(0.2))
			draw_circle(hc + Vector2(0, hr * 0.02), hr * 0.84, skin)
			draw_rect(Rect2(hc.x - hr * 1.0, hc.y - hr * 0.35, hr * 2.0, hr * 0.22), shirt.darkened(0.2))
		elif style == "long":
			draw_circle(hc + Vector2(-hr * 0.82, hr * 0.5), hr * 0.38, hair)
			draw_circle(hc + Vector2(hr * 0.82, hr * 0.5), hr * 0.38, hair)
			draw_circle(hc + Vector2(0, -hr * 0.4), hr * 0.85, hair)
			draw_circle(hc + Vector2(0, 0), hr * 0.8, skin)
		elif style == "glasses":
			draw_circle(hc + Vector2(0, -hr * 0.5), hr * 0.55, hair)
			draw_circle(hc + Vector2(-hr * 0.6, -hr * 0.3), hr * 0.3, hair)
			draw_circle(hc + Vector2(hr * 0.6, -hr * 0.3), hr * 0.3, hair)
		var ex = hr * 0.40
		for sx in [-1, 1]:
			var e = hc + Vector2(sx * ex, hr * 0.02)
			draw_circle(e, hr * 0.2, Color.WHITE)
			draw_circle(e + Vector2(0, hr * 0.02), hr * 0.14, Color(0.22, 0.12, 0.07))
			draw_circle(e + Vector2(-hr * 0.04, -hr * 0.03), hr * 0.05, Color.WHITE)
			draw_arc(e + Vector2(0, -hr * 0.1), hr * 0.26, PI + 0.5, TAU - 0.5, 8, Color(0.12, 0.08, 0.06), 2.5, true)
			draw_circle(hc + Vector2(sx * hr * 0.66, hr * 0.42), hr * 0.15, Color(0.95, 0.45, 0.38, 0.38))
		if style == "glasses":
			for sx in [-1, 1]:
				draw_arc(hc + Vector2(sx * ex, hr * 0.02), hr * 0.3, 0, TAU, 18, Color(0.08, 0.06, 0.06), 2.5)
			draw_line(hc + Vector2(-ex * 0.3, hr * 0.02), hc + Vector2(ex * 0.3, hr * 0.02), Color(0.08, 0.06, 0.06), 2.5)
		# open smile with teeth
		var mp = PackedVector2Array()
		for i in range(11):
			var a = 0.15 + (PI - 0.3) * i / 10.0
			mp.append(hc + Vector2(cos(a) * hr * 0.36, hr * 0.26 + sin(a) * hr * 0.30))
		draw_colored_polygon(mp, Color(0.55, 0.12, 0.10))
		var tp = PackedVector2Array()
		for i in range(11):
			var a = 0.25 + (PI - 0.5) * i / 10.0
			tp.append(hc + Vector2(cos(a) * hr * 0.32, hr * 0.27 + sin(a) * hr * 0.12))
		tp.append(hc + Vector2(-hr * 0.30, hr * 0.27))
		draw_colored_polygon(tp, Color.WHITE)
		# team emblem on the shirt
		draw_circle(Vector2(cx - w * 0.2, h * 0.9), w * 0.07, Color(1.0, 0.82, 0.25))
		draw_arc(Vector2(cx - w * 0.2, h * 0.9), w * 0.1, PI, TAU, 8, Color(1.0, 0.82, 0.25), 1.5)
	func sbox_local(c: Color) -> StyleBoxFlat:
		var s = StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(10)
		s.border_color = Color(1, 1, 1, 0.55)
		s.set_border_width_all(2)
		return s

# night rooftop preview card
class Venue extends Deco:
	func _draw():
		var w = size.x
		var h = size.y
		var s = StyleBoxFlat.new()
		s.bg_color = Color(0.07, 0.11, 0.30)
		s.set_corner_radius_all(10)
		s.border_color = CREAM
		s.set_border_width_all(3)
		draw_style_box(s, Rect2(0, 0, w, h))
		draw_rect(Rect2(4, h * 0.60, w - 8, h * 0.36), Color(0.38, 0.38, 0.46))
		draw_rect(Rect2(4, h * 0.50, w - 8, h * 0.10), Color(0.2, 0.22, 0.38))
		draw_circle(Vector2(w * 0.5, h * 0.22), w * 0.1, Color(0.92, 0.94, 1.0))
		for i in range(5):
			draw_circle(Vector2(w * (0.12 + i * 0.19), h * 0.40 + sin(i * 1.7) * 2), 2.2, Color(1.0, 0.85, 0.4))
		for sx in [0.14, 0.86]:
			draw_rect(Rect2(w * sx - 9, h * 0.24, 18, 12), Color(1.0, 0.95, 0.7))
			draw_line(Vector2(w * sx, h * 0.34), Vector2(w * sx, h * 0.55), Color(0.5, 0.5, 0.55), 2.0)
		for i in range(3):
			draw_rect(Rect2(w * 0.5 - 7 + i * 6, h * 0.55, 2.5, 18), Color(0.95, 0.85, 0.6))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.35, h * 0.96), Vector2(w * 0.65, h * 0.96), Vector2(w * 0.55, h * 0.64), Vector2(w * 0.45, h * 0.64)]), Color(0.6, 0.6, 0.64, 0.55))

# general button
class Btn extends Control:
	signal pressed
	var text = ""
	var kind = "teal"
	var icon = ""
	var fsize = 24
	var down = false
	var _t0 = 0
	func _init():
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(e):
		var is_m = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
		var is_t = e is InputEventScreenTouch
		if not (is_m or is_t):
			return
		if e.pressed:
			if U.recent("btn", 300):
				accept_event()
				return
			if not down:
				down = true
				_t0 = Time.get_ticks_msec()
				queue_redraw()
			accept_event()
		elif down:
			down = false
			queue_redraw()
			if U.tap_ok("btn", 250):
				pressed.emit()
			accept_event()
	func _draw():
		var w = size.x
		var h = size.y
		var bg = TEAL
		var bd = Color(0.97, 0.84, 0.55)
		var tc = CREAM
		if kind == "orange":
			bg = ORANGE
		elif kind == "red":
			bg = RED
		elif kind == "cream":
			bg = CREAM
			bd = TEAL
			tc = TEAL_D
		elif kind == "teal_d":
			bg = TEAL_D
		if down:
			bg = bg.darkened(0.2)
		var r = int(h * 0.5)
		draw_style_box(U.sbox(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), r, 0), Rect2(0, 4, w, h))
		draw_style_box(U.sbox(bg, bd, r, 3), Rect2(0, 0, w, h))
		draw_style_box(U.sbox(Color(1, 1, 1, 0.16), Color(0, 0, 0, 0), r, 0), Rect2(6, 4, w - 12, h * 0.42))
		var ix = 0.0
		var tw = U.F_HEAD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		if icon != "":
			ix = fsize * 0.9
		var startx = (w - (tw + ix)) * 0.5
		if icon != "":
			Icons.draw(self, icon, Vector2(startx + fsize * 0.45, h * 0.5), fsize * 0.62, tc)
		var tcol = tc
		U.ctext(self, U.F_HEAD, text, Rect2(startx + ix, 0, tw + 6, h), fsize, tcol, Color(0, 0, 0, 0.35) if kind != "cream" else Color(0, 0, 0, 0), 3 if kind != "cream" else 0)

# round buttons: back, gear, pause
class StoryTitleBtn extends Btn:
	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept", false):
			accept_event()
			pressed.emit()
			return
		super._gui_input(event)
	func _draw() -> void:
		super._draw()
		if has_focus():
			var ring = U.sbox(Color.TRANSPARENT, CREAM, 25, 2)
			ring.draw_center = false
			draw_style_box(ring, Rect2(-4, -4, size.x + 8, size.y + 8))

class RoundBtn extends Btn:
	func _draw():
		var c = size * 0.5
		var r = min(size.x, size.y) * 0.5 - 2
		draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.35))
		draw_circle(c, r, TEAL_D if not down else TEAL)
		draw_arc(c, r - 1, 0, TAU, 32, Color(0.97, 0.84, 0.55), 3.0, true)
		Icons.draw(self, icon, c, r * 0.5, CREAM)

# analog stick
class Stick extends Control:
	var main_node = null
	var pid = -99
	var vec = Vector2.ZERO
	var _last_touch = -9999
	func _init():
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _process(_d):
		if pid == -99 and vec.length() > 0.001:
			vec = vec.move_toward(Vector2.ZERO, 0.25)
			queue_redraw()
	func _upd(pos: Vector2):
		var R = size.x * 0.5
		var v = (pos - size * 0.5) / (R * 0.8)
		if v.length() > 1.0:
			v = v.normalized()
		vec = v
		queue_redraw()
		if main_node != null:
			main_node.stick_aim(v)
	func _gui_input(e):
		if e is InputEventScreenTouch:
			_last_touch = Time.get_ticks_msec()
			if e.pressed and pid == -99:
				pid = e.index
				_upd(e.position)
				accept_event()
			elif not e.pressed and e.index == pid:
				pid = -99
				accept_event()
		elif e is InputEventScreenDrag:
			_last_touch = Time.get_ticks_msec()
			if e.index == pid:
				_upd(e.position)
				accept_event()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if Time.get_ticks_msec() - _last_touch < 400:
				return
			if e.pressed:
				pid = -1
				_upd(e.position)
			elif pid == -1:
				pid = -99
			accept_event()
		elif e is InputEventMouseMotion and pid == -1:
			if Time.get_ticks_msec() - _last_touch < 400:
				return
			_upd(e.position)
			accept_event()
	func _draw():
		var c = size * 0.5
		var R = size.x * 0.5 - 2
		draw_circle(c + Vector2(0, 3), R, Color(0, 0, 0, 0.25))
		draw_circle(c, R, Color(0.48, 0.52, 0.56, 0.62))
		draw_arc(c, R, 0, TAU, 40, Color(0.88, 0.90, 0.92, 0.85), 3.0, true)
		draw_circle(c, R * 0.92, Color(0.58, 0.62, 0.66, 0.35))
		for i in range(4):
			var a = i * PI * 0.5
			var d = Vector2(cos(a), sin(a))
			var p = d.rotated(PI * 0.5)
			var tip = c + d * R * 0.84
			draw_colored_polygon(PackedVector2Array([tip, tip - d * R * 0.2 + p * R * 0.14, tip - d * R * 0.2 - p * R * 0.14]), Color(0.92, 0.94, 0.96, 0.85))
		draw_circle(c + vec * R * 0.36, R * 0.38, Color(0.80, 0.83, 0.86, 0.96))
		draw_arc(c + vec * R * 0.36, R * 0.38, 0, TAU, 32, Color(0.35, 0.38, 0.42, 0.8), 2.0, true)

# bat hit button (round teal, cream ring, white bat)
class BatBtn extends Control:
	var main_node = null
	var glow = false
	var down = false
	var _last = -9999
	var _t = 0.0
	func _init():
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _process(d):
		if glow:
			_t += d
			queue_redraw()
	func _fire():
		var n = Time.get_ticks_msec()
		if n - _last < 140:
			return
		_last = n
		if main_node != null:
			main_node.bat_swing()
	func _gui_input(e):
		var press = null
		if e is InputEventScreenTouch:
			press = e.pressed
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			press = e.pressed
		if press == null:
			return
		down = press
		if press:
			_fire()
		queue_redraw()
		accept_event()
	func _draw():
		var c = size * 0.5
		var R = size.x * 0.5 - 4
		if glow:
			var pulse = 0.5 + 0.5 * sin(_t * 5.0)
			draw_circle(c, R + 12 + pulse * 6, Color(1.0, 0.8, 0.2, 0.25))
			draw_arc(c, R + 8, 0, TAU, 40, Color(1.0, 0.85, 0.3, 0.9), 4.0, true)
		draw_circle(c + Vector2(0, 4), R, Color(0, 0, 0, 0.35))
		draw_circle(c, R, TEAL if not down else TEAL_D)
		draw_arc(c, R - 2, 0, TAU, 40, Color(0.93, 0.98, 0.95), 5.0, true)
		draw_circle(c + Vector2(0, -R * 0.35), R * 0.5, Color(1, 1, 1, 0.12))
		Icons.draw(self, "bat", c + Vector2(R * 0.02, R * 0.02), R * 0.62, Color.WHITE)

# gradient timing bar with marker
class TimingBar extends Deco:
	var marker = 0.0
	var marker_a = 0.4
	func _draw():
		var w = size.x
		var h = size.y
		draw_style_box(U.sbox(Color(0.05, 0.2, 0.22), Color(0.97, 0.84, 0.55), 12, 3), Rect2(0, 10, w, h - 10))
		var x0 = 8.0
		var x1 = w - 8.0
		var y0 = 10 + 6.0
		var hh = h - 10 - 12.0
		var stops = [Color(0.88, 0.18, 0.14), Color(0.97, 0.80, 0.15), Color(0.25, 0.75, 0.30), Color(0.97, 0.80, 0.15), Color(0.88, 0.18, 0.14)]
		var n = 80
		for i in range(n):
			var t = (i + 0.5) / n
			var seg = clamp(int(t * 4.0), 0, 3)
			var col = stops[seg].lerp(stops[seg + 1], t * 4.0 - seg)
			draw_rect(Rect2(x0 + (x1 - x0) * i / float(n), y0, (x1 - x0) / n + 1, hh), col)
		draw_rect(Rect2(x0, y0, x1 - x0, hh * 0.35), Color(1, 1, 1, 0.14))
		var mx = w * 0.5 + marker * (w * 0.5 - 14.0)
		var a = marker_a
		draw_colored_polygon(PackedVector2Array([Vector2(mx - 10, 0), Vector2(mx + 10, 0), Vector2(mx, 15)]), Color(0, 0, 0, 0.35 * a))
		draw_colored_polygon(PackedVector2Array([Vector2(mx - 9, -1), Vector2(mx + 9, -1), Vector2(mx, 14)]), Color(1, 1, 1, a))
		draw_rect(Rect2(mx - 2, y0, 4, hh), Color(1, 1, 1, a * 0.9))

# power meter segments
class PowerBar extends Deco:
	var level = 0.5
	func _draw():
		var n = 8
		var w = size.x / n
		for i in range(n):
			var t = i / float(n - 1)
			var col = Color(0.2, 0.78, 0.3).lerp(Color(0.97, 0.80, 0.15), clamp(t * 2.0, 0, 1)).lerp(Color(0.88, 0.2, 0.12), clamp(t * 2.0 - 1.0, 0, 1))
			if (i + 0.5) / n > level:
				col = Color(0.18, 0.28, 0.28)
			draw_rect(Rect2(i * w + 2, 2, w - 4, size.y - 4), col)

# bowling direction slider
class DirSlider extends Deco:
	var pos = 0.0
	var risky := false
	func _draw():
		var w = size.x
		var h = size.y
		draw_style_box(U.sbox(Color(0.07, 0.25, 0.27), CREAM_D, int(h * 0.5), 2), Rect2(0, 0, w, h))
		draw_line(Vector2(h * 0.9, h * 0.5), Vector2(w - h * 0.9, h * 0.5), Color(0.3, 0.45, 0.45), 4.0, true)
		Icons.draw(self, "back", Vector2(h * 0.5, h * 0.5), h * 0.28, CREAM)
		Icons.draw(self, "back", Vector2(w - h * 0.5, h * 0.5), h * 0.28, CREAM)
		# flip right arrow
		var kx = w * 0.5 + pos * (w * 0.5 - h * 1.1)
		draw_circle(Vector2(kx, h * 0.5), h * 0.36, GOLD if risky else CREAM)
		draw_arc(Vector2(kx, h * 0.5), h * 0.36, 0, TAU, 20, RED if risky else TEAL, 2.5, true)


# live shot wheel under the finger while swiping (#129)
class ShotWheel extends Control:
	var ang := 0.0
	var loft := false
	func _draw():
		var c = size / 2
		var r = min(size.x, size.y) * 0.44
		var cream = Color(0.95, 0.89, 0.78)
		draw_arc(c, r, 0, TAU, 48, Color(cream, 0.45), 2.0)
		draw_arc(c, r * 0.45, 0, TAU, 36, Color(cream, 0.2), 1.0)
		for a in [-1.45, -0.7, -0.2, 0.2, 0.7, 1.45]:
			var d = Vector2(sin(a), -cos(a))
			draw_line(c + d * r * 0.45, c + d * r, Color(cream, 0.3), 1.5)
		var a0 := -1.45
		for b in [-0.7, -0.2, 0.2, 0.7, 1.45]:
			if ang >= a0 and ang < b:
				draw_arc(c, r * 0.94, PI * -0.5 + a0, PI * -0.5 + b, 16, Color(0.20, 0.80, 0.78, 0.85), 6.0)
			a0 = b
		if loft:
			draw_arc(c, r + 4.0, 0, TAU, 48, Color(0.98, 0.78, 0.30, 0.9), 3.0)
		var pd = Vector2(sin(ang), -cos(ang))
		draw_line(c, c + pd * r * 0.9, Color(0.98, 0.78, 0.30), 4.0, true)
		draw_circle(c, 4.0, cream)

# speech bubble
class Bubble extends Deco:
	var text = ""
	func _draw():
		var w = size.x
		var h = size.y
		draw_style_box(U.sbox(CREAM, Color(0.82, 0.62, 0.30), 14, 3), Rect2(0, 0, w, h - 10))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 - 12, h - 12), Vector2(w * 0.5 + 12, h - 12), Vector2(w * 0.5, h)]), Color(0.82, 0.62, 0.30))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 - 9, h - 13), Vector2(w * 0.5 + 9, h - 13), Vector2(w * 0.5, h - 3)]), CREAM)
		var lines := text.split("\n",false)
		if lines.size() > 1:
			for i in range(mini(2,lines.size())):
				U.ctext(self,U.F_BODY,lines[i],Rect2(10,4.0+20.0*i,w-20,20),16 if i == 0 else 13,Color(.15,.2,.22))
		else:
			U.ctext(self, U.F_BODY, text, Rect2(10, 0, w - 20, h - 10), 18, Color(0.15, 0.2, 0.22))

# cream panel with teal border
class Panel2 extends Deco:
	var bg = Color(0.98, 0.93, 0.82)
	var bd = TEAL
	var rad = 18
	func _draw():
		draw_style_box(U.sbox(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), rad, 0), Rect2(0, 5, size.x, size.y))
		draw_style_box(U.sbox(bg, bd, rad, 4), Rect2(0, 0, size.x, size.y))
		draw_style_box(U.sbox(Color(0, 0, 0, 0), Color(1, 1, 1, 0.5), rad - 4, 2), Rect2(6, 6, size.x - 12, size.y - 12))

# pill label (generic text pill)
class Pill extends Deco:
	var text = ""
	var bg = TEAL_D
	var bd = Color(0.97, 0.84, 0.55)
	var tc = CREAM
	var fsize = 18
	var head = true
	var bw = 2
	func _draw():
		draw_style_box(U.sbox(bg, bd, int(size.y * 0.5), bw), Rect2(0, 0, size.x, size.y))
		U.ctext(self, U.F_HEAD if head else U.F_BODY, text, Rect2(8, 0, size.x - 16, size.y), fsize, tc)

# coin
class Coin extends Deco:
	var t = 0.0
	var spinning = true
	var speed = 1.0
	var face = "heads"
	func _process(d):
		if spinning:
			t += d * speed
		queue_redraw()
	func _draw():
		var c = size * 0.5
		var R = size.x * 0.46
		var sx = abs(cos(t * 3.0)) if spinning else 1.0
		sx = max(sx, 0.18)
		var gold_d = Color(0.85, 0.6, 0.12)
		draw_set_transform(c, 0, Vector2(sx, 1.0))
		draw_circle(Vector2(0, 5), R, Color(0, 0, 0, 0.3))
		draw_circle(Vector2.ZERO, R, gold_d)
		draw_circle(Vector2.ZERO, R * 0.92, Color(1.0, 0.82, 0.28))
		draw_arc(Vector2.ZERO, R * 0.74, 0, TAU, 40, gold_d, 3.0, true)
		var up = spinning and cos(t * 3.0) > 0.0 or (not spinning and face == "heads")
		if up:
			draw_circle(Vector2(0, R * 0.12), R * 0.26, gold_d)
			for i in range(11):
				var a = PI + (i + 0.5) * PI / 11.0
				draw_line(Vector2(cos(a), sin(a)) * R * 0.34 + Vector2(0, R * 0.12), Vector2(cos(a), sin(a)) * R * 0.62 + Vector2(0, R * 0.12), gold_d, 4.0)
			draw_rect(Rect2(-R * 0.55, R * 0.18, R * 1.1, R * 0.14), gold_d)
		else:
			Icons.draw(self, "bat", Vector2(0, R * 0.1), R * 0.3, gold_d)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# ------------------------------------------------------------------ main module
var m = null
var stage: Control        # 854x480 centered
var hud_c: Control        # centered HUD parts
var hud_l: Control
var hud_r: Control
var screens := {}
var cur_screen = ""
var preview = ""
var use_art = false
var team_pick = null
var team_chips := {}
var pp_chip: Pill = null
var wheel = null
var shot_wheel: ShotWheel
var pitch_map: PitchMap
var assist_btn: Btn
var walls_btn: Btn
var music_btn: Btn
var sfx_btn: Btn
var _wheel_was := false
var art_btn: Btn
var wk_pill: Pill
var pill_back: Pill
var tut_bubble: Bubble
var need_lbl: Label
var fh_pill: Pill
var bnd_pill: Pill = null  # #161
var bnd_t := 0.0  # #161
var oc_pill: Pill = null  # #165
var oc_t := 0.0  # #165
var u_t := 0.0  # #172
var score_pop := 0.0  # #159
var wkt_flash := 0.0  # #160
var vig: TextureRect = null  # #157
var info_head: Brush
var info_body: Label
var info_summary: Label
var info_wheel: WagonWheel
var card_overlay: Control
var card_batting: Label
var card_bowling: Label
var card_note: Label
var info_go: Btn
var share_gold: Label  # #190: golden-hour nudge near SHARE on the result screen
var high_contrast := false  # #193: stronger outlines + shadow on the in-match HUD
var text_scale := 1.0       # #194: larger HUD text
var contrast_strip: ColorRect
var info_p1: Label
var info_arr: Label
var info_p2: Label
var daily_badge: Label  # #182
var toss_banner: Brush
var toss_sub: Pill
var toss_coin: Coin
var toss_btns := {}
var toss_called_heads = true
var toss_phase = "call"
var over_pill: Pill

var score_pill: Control
var score_sym: Label
var s_team: Label
var s_score: Label
var s_ov: Pill
var s_target: Pill
var s_live: Pill
var timing: TimingBar
var pause_btn: RoundBtn
var bat_btn: BatBtn
var stick: Stick
var lefty := false
var lefty_btn: Btn
var sens_btn: Btn
var mus_sl: HSlider
var sfx_sl: HSlider
var mus_lbl: Label
var sfx_lbl: Label
var mus_icon: SoundIcon
var sfx_icon: SoundIcon
var hint_ov: Control = null  # #173 first-match hints overlay
const SENS_NAMES = ["LOW", "NORMAL", "HIGH"]
const SENS_VALS = [0.8, 1.0, 1.25]
var sens_i := 1

# swipe sensitivity (#137)
# volume steps (#119): 100 / 75 / 50 / 25 percent
const VOL_STEPS = [1.0, 0.75, 0.5, 0.25]
func cycle_vol(music: bool):
	var cur = m.meta.music_vol if music else m.meta.sfx_vol
	var i = 0
	var best = 99.0
	for k in range(VOL_STEPS.size()):
		if abs(VOL_STEPS[k] - cur) < best:
			best = abs(VOL_STEPS[k] - cur)
			i = k
	i = (i + 1) % VOL_STEPS.size()
	if music:
		m.meta.music_vol = VOL_STEPS[i]
	else:
		m.meta.sfx_vol = VOL_STEPS[i]
	m.meta.apply_volumes()
	m.meta.save_all()
	sync_vol_btns()

# #173: one-time first-match how-to overlay, dismissed by a tap and never shown again
func build_hints():
	hint_ov = Control.new()
	hint_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.ui_root.add_child(hint_ov)
	var dim = ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.09, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_ov.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t = lab(hint_ov, "FIRST MATCH!", 34, Color(1.0, 0.85, 0.35), true)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.offset_left = 40
	t.offset_right = -40
	t.offset_top = 200
	t.offset_bottom = 250
	var l1 = lab(hint_ov, "SWIPE TO AIM AND HIT", 22, Color(1, 1, 1, 0.95), false)
	l1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l1.offset_left = 40
	l1.offset_right = -40
	l1.offset_top = 290
	l1.offset_bottom = 322
	var l2 = lab(hint_ov, "TIME IT IN THE GREEN FOR A PERFECT HIT", 22, Color(1, 1, 1, 0.95), false)
	l2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.offset_left = 40
	l2.offset_right = -40
	l2.offset_top = 338
	l2.offset_bottom = 370
	var l3 = lab(hint_ov, "CLEAR THE ROOF FOR SIX. EDGES ARE RISKY.", 22, Color(1, 1, 1, 0.95), false)
	l3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l3.offset_left = 40
	l3.offset_right = -40
	l3.offset_top = 386
	l3.offset_bottom = 418
	var tap = lab(hint_ov, "TAP ANYWHERE TO PLAY", 16, Color(1, 1, 1, 0.6), false)
	tap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap.offset_left = 40
	tap.offset_right = -40
	tap.offset_top = -64
	tap.offset_bottom = -36
	hint_ov.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			dismiss_hints())
	if preview != "hints":
		get_tree().create_timer(12.0).timeout.connect(func():
			if hint_ov != null and is_instance_valid(hint_ov):
				dismiss_hints())

func dismiss_hints():
	if hint_ov != null:
		hint_ov.queue_free()
		hint_ov = null
	if preview != "hints" and m != null and m.meta != null:
		m.meta.hints_seen = true
		m.meta.save_all()

func vol_level(v: float) -> int:
	if v <= 0.01:
		return 0
	if v < 0.45:
		return 1
	if v < 0.9:
		return 2
	return 3

# #176: drag sliders for music / sfx volume (replaces the 100/75/50/25 step buttons)
func mk_slider(par: Node, pos: Vector2, size: Vector2, music: bool) -> HSlider:
	var sl = HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 5.0
	var cur = 0.5
	if m.meta != null:
		cur = m.meta.music_vol if music else m.meta.sfx_vol
	sl.value = cur * 100.0
	mk(par, sl, pos, size)
	sl.value_changed.connect(func(v):
		if m.meta == null:
			return
		if music:
			m.meta.music_vol = v / 100.0
		else:
			m.meta.sfx_vol = v / 100.0
		m.meta.apply_volumes()
		sync_vol_btns())
	sl.drag_ended.connect(func(_changed):
		if m.meta != null:
			m.meta.save_all())
	return sl

func sync_vol_btns():
	if m == null or m.meta == null:
		return
	if music_btn != null:
		music_btn.text = "MUSIC: %d%%" % int(m.meta.music_vol * 100)
	if sfx_btn != null:
		sfx_btn.text = "SFX: %d%%" % int(m.meta.sfx_vol * 100)
	if mus_lbl != null:
		mus_lbl.text = "MUSIC: %d%%" % int(m.meta.music_vol * 100)
	if sfx_lbl != null:
		sfx_lbl.text = "SFX: %d%%" % int(m.meta.sfx_vol * 100)
	if mus_icon != null:
		mus_icon.level = vol_level(m.meta.music_vol)
		mus_icon.queue_redraw()
	if sfx_icon != null:
		sfx_icon.level = vol_level(m.meta.sfx_vol)
		sfx_icon.queue_redraw()

func toggle_walls():
	m.walls_on = not m.walls_on
	if walls_btn != null:
		walls_btn.text = "WALLS: ON" if m.walls_on else "WALLS: OFF"

func toggle_assist():
	m.ex.assist = not m.ex.assist
	if assist_btn != null:
		assist_btn.text = "ASSIST: ON" if m.ex.assist else "ASSIST: OFF"

func cycle_sens():
	sens_i = (sens_i + 1) % SENS_NAMES.size()
	m.sens_mult = SENS_VALS[sens_i]
	if sens_btn:
		sens_btn.text = "SENS: " + SENS_NAMES[sens_i]
var banner: Brush
var banner_tw: Tween
var shot_chip: Pill
var shot_chip_tw: Tween
var chip_rows := [Vector2(36, 62), Vector2(36, 108), Vector2(36, 154), Vector2(36, 200)]
var tut_group: Control
var tut_step: Pill
var tut_stats: Label
var practice_hud_key := Vector3i(-1,-1,-1)
var practice_guard := false
var trainer_index := 4
var trainer_pick: Label
var trainer_details: Label
var tutorial_header: Brush
var bat_hint_left: Pill
var bat_hint_right: Pill
var bat_hint_remaining := 0.0
var bat_hint_seen := false
var hint_card: Label
var hint_key: Array = []
var bowl_group: Control
var bowl_dir: DirSlider
var bowl_pow: PowerBar
var bowl_release: Control
var field_panel: Control
var batting_options: Control
var batting_menu_button: Btn
var challenge_pill: Pill
var field_map: FieldMap
var find_t = 0.0
var find_found = 2
var find_lbl_found: Pill
var find_lbl_time: Pill
var shield_s: Badge
var found_people: Control
signal bowl_released

func lab(parent: Node, text: String, size_px: int, col: Color, head := false, outline := 0) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", U.F_HEAD if head else U.F_BODY)
	l.set_meta("fs", size_px)
	l.set_meta("ol", outline)
	l.add_theme_font_size_override("font_size", int(round(size_px * text_scale)))
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.12))
		l.add_theme_constant_override("outline_size", outline + (4 if high_contrast else 0))
	if high_contrast:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func mk(parent: Node, c: Control, pos: Vector2, sz: Vector2) -> Control:
	c.position = pos
	c.size = sz
	parent.add_child(c)
	return c

func mk_brush(parent: Node, text: String, pos: Vector2, sz: Vector2, fsize: int, fill := PURPLE, tcol := CREAM) -> Brush:
	var b = Brush.new()
	b.text = text
	b.fsize = fsize
	b.fill = fill
	b.tcol = tcol
	mk(parent, b, pos, sz)
	return b

class WagonWheel extends Control:
	var shots: Array = []
	var dark := false
	func _draw():
		var c = size / 2
		var r = min(size.x, size.y) * 0.46
		var line := Color(.19,.31,.33) if dark else Color(.95,.89,.78)
		draw_arc(c, r, 0, TAU, 48, line, 2.0)
		draw_arc(c, r * 0.5, 0, TAU, 32, Color(line,0.35), 1.0)
		draw_circle(c, 3.0, line)
		for sh in shots:
			var dir = Vector2(sin(sh.a), -cos(sh.a))
			var col = line
			if sh.w: col = Color(0.85, 0.25, 0.22)
			elif sh.r >= 6: col = Color(0.98, 0.78, 0.30)
			elif sh.r >= 4: col = Color(0.20, 0.80, 0.78)
			draw_line(c, c + dir * r * sh.d, col, 3.0, true)


# pitch map of bounce spots on the result screen (#50)
class PitchMap extends Control:
	var spots: Array = []
	func _draw():
		var w = size.x
		var h = size.y
		draw_style_box(U.sbox(Color(0.93, 0.88, 0.72, 0.9), Color(0.82, 0.62, 0.30), 8, 2), Rect2(0, 0, w, h))
		# crease lines: stumps top, contact lower
		draw_line(Vector2(w*0.15, h*0.12), Vector2(w*0.85, h*0.12), Color(0.6, 0.5, 0.4), 2.0)
		draw_line(Vector2(w*0.15, h*0.88), Vector2(w*0.85, h*0.88), Color(0.6, 0.5, 0.4), 2.0)
		for p in spots:
			# world x in [-2.5, 2.5] -> width; world z in [8.0, 0.0] -> top..bottom
			var px = clamp((p.x + 2.5) / 5.0, 0.0, 1.0) * w
			var py = clamp((8.0 - p.y) / 8.0, 0.0, 1.0) * h
			draw_circle(Vector2(px, py), 4.0, Color(0.62, 0.20, 0.12, 0.85))

func mk_btn(parent: Node, text: String, kind: String, icon: String, pos: Vector2, sz: Vector2, fsize := 24) -> Btn:
	var b = Btn.new()
	b.text = text
	b.kind = kind
	b.icon = icon
	b.fsize = fsize
	mk(parent, b, pos, sz)
	return b

func mk_pill(parent: Node, text: String, pos: Vector2, sz: Vector2, bg: Color, fsize: int, tc := CREAM, bd := Color(0.97, 0.84, 0.55)) -> Pill:
	var p = Pill.new()
	p.text = text
	p.bg = bg
	p.fsize = fsize
	p.tc = tc
	p.bd = bd
	mk(parent, p, pos, sz)
	return p

func mk_badge(parent: Node, kind: String, pos: Vector2, sz: Vector2) -> Badge:
	var b = Badge.new()
	b.kind = kind
	mk(parent, b, pos, sz)
	return b

func mk_avatar(parent: Node, pos: Vector2, sz: Vector2, style: String, skin: Color, hair: Color, shirt: Color, bgc: Color, empty := false) -> Avatar:
	var a = Avatar.new()
	a.style = style
	a.skin = skin
	a.hair = hair
	a.shirt = shirt
	a.bgc = bgc
	a.empty = empty
	mk(parent, a, pos, sz)
	return a

func anchored(parent: Node, preset: int, sz: Vector2) -> Control:
	var c = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	c.set_anchors_preset(preset)
	c.custom_minimum_size = sz
	c.size = sz
	# anchor so that the control sits fully inside the corner
	match preset:
		Control.PRESET_TOP_LEFT:
			c.position = Vector2.ZERO
		Control.PRESET_TOP_RIGHT:
			c.offset_left = -sz.x
			c.offset_right = 0
			c.offset_top = 0
			c.offset_bottom = sz.y
		Control.PRESET_BOTTOM_LEFT:
			c.offset_left = 0
			c.offset_right = sz.x
			c.offset_top = -sz.y
			c.offset_bottom = 0
		Control.PRESET_BOTTOM_RIGHT:
			c.offset_left = -sz.x
			c.offset_right = 0
			c.offset_top = -sz.y
			c.offset_bottom = 0
		Control.PRESET_CENTER_TOP:
			c.offset_left = -sz.x * 0.5
			c.offset_right = sz.x * 0.5
			c.offset_top = 0
			c.offset_bottom = sz.y
		Control.PRESET_CENTER_BOTTOM:
			c.offset_left = -sz.x * 0.5
			c.offset_right = sz.x * 0.5
			c.offset_top = -sz.y
			c.offset_bottom = 0
	return c

# Preserve the exact original JPEGs without Godot's bigger lossless re-encode.
var _menu_art: Dictionary = {}

func _get_menu_art(path: String) -> Texture2D:
	if not _menu_art.has(path):
		var image := Image.new()
		if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			return null
		_menu_art[path] = ImageTexture.create_from_image(image)
	return _menu_art[path]

func new_screen(nm: String, scrim: Color) -> Control:
	var s = Control.new()
	s.name = nm
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(s)
	var bgc = ColorRect.new()
	bgc.color = scrim
	bgc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bt = TextureRect.new()
	bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bt.visible = use_art
	bt.name = "art"
	var tpath := "res://art/menu_bg_night.rjpg" if nm == "lobby" else "res://art/menu_bg_sunset.rjpg"
	bt.texture = _get_menu_art(tpath)
	s.add_child(bt)
	s.add_child(bgc)
	var st = Control.new()
	st.name = "stage"
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.set_anchors_preset(Control.PRESET_CENTER)
	st.offset_left = -427
	st.offset_right = 427
	st.offset_top = -240
	st.offset_bottom = 240
	s.add_child(st)
	s.visible = false
	screens[nm] = s
	return st

func header(st: Control, title_text: String, back_to: String, gear := false, bw := 340.0) -> Brush:
	var bk = RoundBtn.new()
	bk.icon = "back"
	mk(st, bk, Vector2(14, 12), Vector2(44, 44))
	if back_to != "":
		bk.pressed.connect(func(): goto(back_to))
	var tab = Tab.new()
	mk(st, tab, Vector2(68, 18), Vector2(132, 30))
	var br = mk_brush(st, title_text, Vector2(427 - bw * 0.5, 14), Vector2(bw, 60), 30)
	if gear:
		var g = RoundBtn.new()
		g.icon = "gear"
		g.pressed.connect(func(): m.meta.toggle_panel())
		mk(st, g, Vector2(796, 12), Vector2(44, 44))
	return br

func setup(main_node: Node, root: Control):
	m = main_node
	U.load_fonts()
	root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# #157: per-tod vignette, corners darken to seat the scene; sits behind the UI, over the 3D world
	vig = TextureRect.new()
	var g = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.95)])
	var gt = GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 512
	gt.height = 288
	vig.texture = gt
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.modulate = Color(0.10, 0.12, 0.22, 0.26)
	add_child(vig)
	move_child(vig, 0)
	set_vignette(m.tod_name)
	# hide the old placeholder HUD but keep the nodes: main.gd still writes to them
	var keep = [m.hud_callout, m.hud_timing, m.chase_ticker, m.swipe_line, m.field_bark]
	for ch in root.get_children():
		if ch == self or ch in keep:
			continue
		ch.visible = false
	m.hud_timing.position = Vector2(187, 406)
	m.hud_timing.add_theme_font_override("font", U.F_BODY)
	m.hud_timing.add_theme_font_size_override("font_size", 15)
	m.hud_callout.visible = false
	m.chase_ticker.add_theme_font_override("font", U.F_BODY)
	for a0 in OS.get_cmdline_user_args():
		if a0 == "--skin-art":
			use_art = true
	build_hud()
	build_title()
	build_tournament()
	build_tournament_history()
	build_story_map()
	build_trainer_picker()
	build_lobby()
	build_finding()
	build_toss()
	build_info()
	build_result_pause()
	var gl = CanvasLayer.new()
	gl.layer = 2
	grade_rect = ColorRect.new()
	grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_rect.color = Color(0, 0, 0, 0)
	gl.add_child(grade_rect)
	add_child(gl)
	set_team(team_kind())
	for a in OS.get_cmdline_user_args():
		if a == "--skin-art":
			use_art = true
		if a.begins_with("--skin="):
			preview = a.get_slice("=", 1)
	if preview != "":
		_apply_preview()
	elif m.state == 0:
		goto("title")

func _apply_preview():
	match preview:
		"title", "lobby", "finding", "toss":
			goto(preview)
		"teampick":
			goto("title")
			open_team_pick()
		"tutorial":
			pass
		"mon", "kite", "six":
			set_team(preview)
		"result":
			# dev preview with sample shots so the wagon wheel (#131) can be eyeballed
			goto("")
			m.result_title.text = "VICTORY!"
			m.result_lines.text = "Sun Chasers 36/1 (2.4)\nMidnight Kites 35/2 (3.0)\nWon by 5 wickets (2 balls left)"
			m.result_stats.text = "SIXES 3   FOURS 4   PERFECT 5   BEST HIT 41m\nPLAYER OF THE MATCH: AARAV (YOU)\nCAREER: 24 MATCHES   BEST 42   STRIKE RATE 118"
			m.ex.shots = [
				{"a": 0.0, "d": 1.0, "r": 6, "w": false},
				{"a": 0.6, "d": 0.7, "r": 4, "w": false},
				{"a": -0.9, "d": 0.5, "r": 2, "w": false},
				{"a": 2.2, "d": 1.0, "r": 6, "w": false},
				{"a": -2.6, "d": 0.4, "r": 1, "w": false},
				{"a": 0.2, "d": 0.6, "r": 0, "w": true},
			]
			m.result_panel.visible = true
			m.ex.over_tokens = [["1", "4", ".", "W", "2", "6"], ["6", ".", "4", "4", "1", "."]]
		"bowl":
			show_bowl_hud(true)
		"six", "four", "perfect", "runs", "out":
			var d = {"six": "SIX!", "four": "FOUR!", "perfect": "PERFECT!", "runs": "2 RUNS", "out": "BOWLED!"}
			get_tree().create_timer(1.2).timeout.connect(func():
				show_banner(d[preview], Color.WHITE)
				if preview in ["six", "four"]:
					boundary_pill(preview.to_upper())
				elif preview == "runs":
					score_pop = 1.0
				elif preview == "out":
					wkt_flash = 1.0)
		"pause":
			m.ex.over_tokens = [["1", "4", ".", "W", "2", "6"], [".", "4", "1"]]
			get_tree().create_timer(1.0).timeout.connect(func(): m._on_pause())
		"overcard":
			get_tree().create_timer(1.0).timeout.connect(func(): over_card(2, ["1", "4", ".", "W", "2", "6"]))
		"settings":
			goto("")
			m.pause_panel.visible = true
		"meta":
			goto("")
			get_tree().create_timer(0.5).timeout.connect(func(): m.meta.toggle_panel())
		"hints":
			goto("")
		"tossflow":
			goto("toss")
			get_tree().create_timer(0.8).timeout.connect(func(): _toss_call(true))
			get_tree().create_timer(3.0).timeout.connect(func():
				if toss_phase == "won":
					_toss_done(false)
				else:
					_toss_done(m.flow.user_bats_first))
		"info":
			info_head.text = "MIDNIGHT KITES 31/2"
			info_body.text = "TARGET 32 to win off 12 balls"
			style_info(true)
			goto("info")

# ---------------------------------------------------------------- HUD
func build_hud():
	hud_c = anchored(self, Control.PRESET_CENTER_TOP, Vector2(854, 480))
	hud_c.offset_bottom = 480
	hud_l = anchored(self, Control.PRESET_BOTTOM_LEFT, Vector2(150, 150))
	hud_r = anchored(self, Control.PRESET_BOTTOM_RIGHT, Vector2(150, 150))
	var top_l = anchored(self, Control.PRESET_TOP_LEFT, Vector2(240, 60))
	var top_r = anchored(self, Control.PRESET_TOP_RIGHT, Vector2(200, 60))
	top_l.name = "top_l"
	top_r.name = "top_r"
	hud_c.name = "hud_c"
	# wordmark top-left
	var tab = Tab.new()
	mk(top_l, tab, Vector2(12, 12), Vector2(134, 30))
	# score pill (center)
	var sp = Control.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_c.add_child(sp)
	sp.position = Vector2(205, 8)
	score_pill = sp
	var back = Pill.new()
	back.bg = Color(0.06, 0.29, 0.31)
	back.bd = CREAM
	back.bw = 2
	pill_back = back
	mk(sp, back, Vector2(26, 8), Vector2(262, 38))
	shield_s = mk_badge(sp, "sun", Vector2(0, -2), Vector2(46, 54))
	s_team = lab(sp, "SUN", 24, CREAM, true, 4)
	s_team.position = Vector2(60, 8)
	s_score = lab(sp, "0/0", 26, GOLD, true, 4)
	s_score.position = Vector2(142, 7)
	s_ov = mk_pill(sp, "0.0 OV", Vector2(240, 8), Vector2(92, 36), Color(0.98, 0.92, 0.74), 18, Color(0.35, 0.22, 0.05), Color(0.82, 0.62, 0.30))
	s_target = mk_pill(sp, "TARGET 0", Vector2(348, 8), Vector2(132, 36), PURPLE, 17, CREAM, Color(0.97, 0.84, 0.55))
	s_target.visible = false
	need_lbl = lab(sp, "", 15, CREAM, false, 4)
	need_lbl.position = Vector2(352, 50)
	need_lbl.visible = false
	fh_pill = mk_pill(sp, "FREE HIT", Vector2(126, 54), Vector2(104, 26), GOLD, 14, Color(0.3, 0.15, 0.0), Color(1, 1, 1, 0.8))
	fh_pill.visible = false
	# #161: boundary result rides on the score bar itself, never floats over the field
	bnd_pill = mk_pill(sp, "SIX", Vector2(240, 52), Vector2(76, 26), GOLD, 14, Color(0.3, 0.15, 0.0), Color(1, 1, 1, 0.8))
	bnd_pill.visible = false
	# #165: last-over card between overs, rides under the score bar
	oc_pill = mk_pill(sp, "", Vector2(240, 84), Vector2(240, 26), TEAL_D, 13, CREAM, Color(1, 1, 1, 0.6))
	oc_pill.visible = false
	s_live = mk_pill(sp, "LIVE", Vector2(348, 10), Vector2(76, 30), Color(0.78, 0.12, 0.10), 15, Color.WHITE, Color(1, 1, 1, 0.8))
	challenge_pill = mk_pill(hud_c, "", Vector2(190, 14), Vector2(474, 36), TEAL_D, 16, CREAM, CREAM_D)
	challenge_pill.hide()
	# players strip under the wordmark (mockup top-left)
	# 6-a-side lineup strip: one avatar per batter, striker ringed, out batters dimmed (squad_update)
	squad_ring = ColorRect.new()
	squad_ring.color = Color(0.98, 0.80, 0.25, 0.95)
	squad_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_l.add_child(squad_ring)
	squad_ring.size = Vector2(30, 32)
	squad_ring.position = Vector2(12, 44)
	var styles = ["curly", "glasses", "braid", "cap", "long", "curly"]
	var skins = [Color(0.80, 0.56, 0.40), Color(0.82, 0.60, 0.44), Color(0.76, 0.52, 0.36), Color(0.70, 0.48, 0.34), Color(0.84, 0.62, 0.46), Color(0.74, 0.50, 0.36)]
	for i in range(6):
		var av = mk_avatar(top_l, Vector2(14 + i * 29, 46), Vector2(26, 28), styles[i], skins[i], Color(0.1, 0.07, 0.06), Color(0.12, 0.48, 0.46), Color(0.08, 0.20, 0.30))
		squad_av.append(av)
	squad_name = lab(top_l, "AARAV (YOU)", 12, CREAM, true, 3)
	squad_name.position = Vector2(14, 78)

	# pause (top right)
	pause_btn = RoundBtn.new()
	pause_btn.icon = "pause"
	pause_btn.pressed.connect(func(): m._on_pause())
	mk(top_r, pause_btn, Vector2(200 - 12 - 44, 10), Vector2(44, 44))
	# timing bar (center bottom)
	timing = TimingBar.new()
	mk(hud_c, timing, Vector2(214, 436), Vector2(426, 34))
	timing.name = "timing"
	var st_lbl = lab(hud_c, "SHOT  TIMING", 10, Color(0.97, 0.92, 0.80, 0.9), false, 2)  # UI pass: label under the bar like the mockup
	st_lbl.position = Vector2(214, 466)
	st_lbl.size = Vector2(426, 12)
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# stick (bottom-left), bat button (bottom-right)
	stick = Stick.new()
	stick.main_node = m
	mk(hud_l, stick, Vector2(14, 56), Vector2(84, 84))
	stick.size = Vector2(84, 84)
	stick.position = Vector2(14, 150 - 84 - 14)
	stick.custom_minimum_size = Vector2(84, 84)
	stick.size = Vector2(84, 84)
	stick.hide()
	bat_btn = BatBtn.new()
	bat_btn.main_node = m
	mk(hud_r, bat_btn, Vector2(150 - 84 - 14, 150 - 84 - 14), Vector2(84, 84))
	bat_btn.hide()
	bat_hint_left = mk_pill(self, "Drag to move", Vector2.ZERO, Vector2(168,38), Color(0.05,0.20,0.21,0.94), 22)
	bat_hint_right = mk_pill(self, "Swipe to hit", Vector2.ZERO, Vector2(168,38), Color(0.05,0.20,0.21,0.94), 22)
	bat_hint_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bat_hint_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bat_hint_left.hide()
	bat_hint_right.hide()
	var tutorial_cfg := ConfigFile.new()
	if tutorial_cfg.load("user://batting-controls.cfg") == OK:
		bat_hint_seen = tutorial_cfg.get_value("batting", "two_thumb_hint", false)
	m.btn_run = mk_btn(hud_r, "RUN", "orange", "", Vector2(24, -5), Vector2(112, 48), 21)
	m.btn_run.hide()
	m.btn_run.pressed.connect(m._on_run_pressed)
	banner = mk_brush(hud_c, "", Vector2(400, 70), Vector2(330, 88), 44)
	banner.visible = false
	banner.pivot_offset = Vector2(165, 44)
	shot_chip = mk_pill(top_r, "", chip_rows[0], Vector2(148, 40), Color(0.14,0.10,0.24,0.97), 23, CREAM)
	shot_chip.hide()
	# batting options (#53), house rule (#7) and powerplay chip (#13)
	# UI pass: the option buttons live behind one MENU button so the field stays clean like the mockup
	var opts = Control.new()
	batting_options = opts
	opts.position = Vector2(0, 172)
	opts.visible = false
	top_l.add_child(opts)
	var menu_btn = mk_btn(top_l, "MENU", "teal_d", "", Vector2(14, 138), Vector2(80, 28), 13)
	batting_menu_button = menu_btn
	menu_btn.pressed.connect(func():
		opts.visible = not opts.visible
		menu_btn.text = "CLOSE" if opts.visible else "MENU"
		menu_btn.queue_redraw())
	var blk = mk_btn(opts, "BLOCK: OFF", "teal_d", "", Vector2(14, 0), Vector2(104, 30), 13)
	blk.pressed.connect(func():
		m.block_mode = not m.block_mode
		blk.text = "BLOCK: ON" if m.block_mode else "BLOCK: OFF"
		blk.queue_redraw())
	var lvb = mk_btn(opts, "LEAVE", "teal_d", "", Vector2(124, 0), Vector2(80, 30), 13)
	lvb.pressed.connect(func(): m.try_leave())
	pp_chip = mk_pill(top_l, "POWERPLAY", Vector2(104, 140), Vector2(96, 26), GOLD, 13, Color(0.3, 0.15, 0.0), Color(1, 1, 1, 0.8))
	pp_chip.visible = false
	var cb = mk_btn(opts, "BALL: RED", "teal_d", "", Vector2(14, 36), Vector2(120, 26), 12)
	story_ball_switch = cb
	# #100: emotes - celebrate, six pose, dejected
	var em = mk_btn(opts, "EMOTE", "teal_d", "", Vector2(14, 68), Vector2(120, 26), 12)
	var rv = mk_btn(opts, "REVIEW", "teal_d", "", Vector2(14, 100), Vector2(120, 26), 12)  # #9
	rv.pressed.connect(func(): m.start_review())
	em.pressed.connect(func(): cycle_emote())
	cb.pressed.connect(func():
		if _story_session() != null: return
		var bk = m.cycle_ball()
		cb.text = ["BALL: RED", "BALL: TENNIS", "BALL: TAPE"][bk]
		return
		pass  # ball text set by cycle_ball (#171)
		cb.queue_redraw())
	build_tutorial()
	build_bowl()
	load_lefty()

func set_lefty(v: bool):
	lefty = v
	if m and m.has_method("set_lefty"):
		m.set_lefty(v)
	if stick == null or bat_btn == null:
		return
	stick.get_parent().remove_child(stick)
	bat_btn.get_parent().remove_child(bat_btn)
	if lefty:
		hud_r.add_child(stick)
		stick.position = Vector2(150 - 84 - 14, 150 - 84 - 14)
		hud_l.add_child(bat_btn)
		bat_btn.position = Vector2(14, 150 - 84 - 14)
	else:
		hud_l.add_child(stick)
		stick.position = Vector2(14, 150 - 84 - 14)
		hud_r.add_child(bat_btn)
		bat_btn.position = Vector2(150 - 84 - 14, 150 - 84 - 14)
	if m.btn_run:
		m.btn_run.reparent(hud_l if lefty else hud_r, false)
		m.btn_run.position = Vector2(14 if lefty else 24, -5)
	if lefty_btn:
		lefty_btn.text = "LEFTY: ON" if lefty else "LEFTY: OFF"
	var cfg = ConfigFile.new()
	cfg.load("user://rooftop.cfg")
	cfg.set_value("ui", "lefty", lefty)
	cfg.save("user://rooftop.cfg")

var quality_btn: Btn
const QUALITY_NAMES = ["LOW", "MED", "HIGH"]
func cycle_quality():
	var q = (m.quality + 2) % 3
	m.apply_quality(q)
	var cfg = ConfigFile.new()
	cfg.load("user://rooftop.cfg")
	cfg.set_value("ui", "quality", q)
	cfg.save("user://rooftop.cfg")
	sync_quality_btn()

func sync_quality_btn():
	if quality_btn and m:
		quality_btn.text = "QUALITY: " + QUALITY_NAMES[clamp(m.quality, 0, 2)]

func load_lefty():
	var cfg = ConfigFile.new()
	cfg.load("user://rooftop.cfg")
	if cfg.get_value("ui", "lefty", false):
		set_lefty(true)
	var q = int(cfg.get_value("ui", "quality", 2))
	if q != 2:
		m.apply_quality(q)
	sync_quality_btn()

func build_tutorial():
	tut_group = Control.new()
	tut_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_c.add_child(tut_group)
	tutorial_header = mk_brush(tut_group, "PRACTICE TUTORIAL", Vector2(227, 12), Vector2(400, 58), 28, TEAL_D)
	tutorial_header.ray = ORANGE
	tut_step = mk_pill(tut_group, "STEP 1 OF 3", Vector2(704, 14), Vector2(134, 32), TEAL, 15)
	var box = Panel2.new()
	box.bg = TEAL_D
	box.bd = CREAM
	box.rad = 10
	mk(tut_group, box, Vector2(706, 62), Vector2(130, 74))
	var l1 = lab(tut_group, "PRACTICE", 15, CREAM, true)
	l1.position = Vector2(724, 66)
	tut_stats = lab(tut_group, "SHOTS 0/5\nBEST  -", 14, CREAM, false)
	tut_stats.position = Vector2(722, 88)
	var bub = Bubble.new()
	bub.text = "Swipe when the marker reaches green"
	mk(tut_group, bub, Vector2(300, 366), Vector2(320, 58))
	tut_bubble = bub
	hint_card = lab(hud_c,"",14,GOLD,true,2)
	hint_card.position = Vector2(20,298)
	hint_card.size = Vector2(370,36)
	hint_card.hide()
	var skip = mk_btn(tut_group, "SKIP", "teal_d", "", Vector2(14, 410), Vector2(86, 36), 15)
	skip.pressed.connect(func(): exit_practice())
	tut_group.visible = false

func build_bowl():
	bowl_group = Control.new()
	bowl_group.name = "bowl_group"
	bowl_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_c.add_child(bowl_group)
	var back = Pill.new()
	back.bg = Color(0.05, 0.22, 0.24)
	back.bd = CREAM
	mk(bowl_group, back, Vector2(80, 420), Vector2(560, 50))
	var l1 = lab(bowl_group, "BOWLING DIRECTION", 13, CREAM, false)
	l1.position = Vector2(110, 416)
	bowl_dir = DirSlider.new()
	mk(bowl_group, bowl_dir, Vector2(96, 440), Vector2(260, 26))
	var l2 = lab(bowl_group, "POWER", 13, CREAM, false)
	l2.position = Vector2(440, 416)
	bowl_pow = PowerBar.new()
	mk(bowl_group, bowl_pow, Vector2(400, 440), Vector2(220, 24))
	var rel = BowlRelease.new()
	mk(hud_r, rel, Vector2(150 - 100 - 8, 150 - 108), Vector2(100, 100))
	rel.owner_ui = self
	bowl_release = rel
	var fb = mk_btn(bowl_group, "FIELD", "teal", "", Vector2(656, 428), Vector2(74, 38), 15)
	fb.pressed.connect(func(): toggle_field_panel())
	bowl_group.visible = false
	rel.visible = false
	build_field_panel()

class BowlRelease extends Control:
	var owner_ui = null
	func _init():
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			if owner_ui != null and U.tap_ok("bowl_release", 300):
				owner_ui.bowl_released.emit()
			accept_event()
	func _draw():
		var c = size * 0.5
		var R = size.x * 0.46
		draw_circle(c + Vector2(0, 4), R, Color(0, 0, 0, 0.35))
		draw_circle(c, R, TEAL)
		draw_arc(c, R - 2, 0, TAU, 40, CREAM, 5.0, true)
		draw_circle(c + Vector2(0, -R * 0.18), R * 0.36, Color(0.82, 0.16, 0.12))
		draw_arc(c + Vector2(-R * 0.36, -R * 0.18), R * 0.34, -0.8, 0.8, 8, Color(1, 1, 1, 0.6), 2.0)
		U.ctext(self, U.F_HEAD, "RELEASE", Rect2(0, R * 0.9, size.x, R * 0.7), 15, CREAM, Color(0, 0, 0, 0.6), 3)


# shot wheel API (#129): shown under the finger during a swipe
func show_shot_wheel(at: Vector2):
	if shot_wheel == null:
		shot_wheel = ShotWheel.new()
		mk(self, shot_wheel, Vector2.ZERO, Vector2(260, 260))
	shot_wheel.position = at - shot_wheel.size * 0.5
	shot_wheel.visible = true
	shot_wheel.queue_redraw()
func aim_shot_wheel(a: float, l: bool):
	if shot_wheel == null or not shot_wheel.visible:
		return
	shot_wheel.ang = a
	shot_wheel.loft = l
	shot_wheel.queue_redraw()
func hide_shot_wheel():
	if shot_wheel != null:
		shot_wheel.visible = false

# public bowling HUD API for the gameplay agent
# #164: a one-line story for each of the four teams
const STORIES = {
	"sun": "SUN CHASERS - rooftop kings. Any target, any over: sunset is their hour.",
	"six": "SIXAPPEAL - every ball is meant for the street below.",
	"mon": "MONSOON STRIKERS - they learned cricket in the rain. Wet roofs are home.",
	"kite": "MIDNIGHT KITES - neon nights, kite strings, and teasing slow spin.",
}
const TEAM_ORDER = ["sun", "six", "mon", "kite"]

const TEAMS = {
	"sun": ["SUN", Color(0.06, 0.29, 0.31)],
	"six": ["SIX", Color(0.31, 0.16, 0.42)],
	"mon": ["MON", Color(0.10, 0.17, 0.42)],
	"kite": ["KITE", Color(0.30, 0.17, 0.42)],
}
func cycle_emote():
	# #100: play the next emote on the batter, then settle back
	if m == null or m.batter == null:
		return
	var clip = EMOTES[emote_i % EMOTES.size()]
	emote_i += 1
	Chars.play(m.batter, clip)
	m.sfx("tap", -10.0)
	await m.get_tree().create_timer(1.6).timeout
	if is_instance_valid(m.batter):
		Chars.play(m.batter, "idle")

func team_kind() -> String:
	return m.meta.team_kind if m and m.meta else "sun"

func match_team_name(away := false) -> String:
	if m == null or m.flow.cup_match.is_empty(): return "Monsoon Strikers" if away else "Sun Chasers"
	return _tournament_name(m.flow.cup_match.away if away else m.flow.cup_match.home)


func _refresh_tourn():
	# #165: bracket line on the title screen
	if tourn_lbl == null or m == null or m.meta == null:
		return
	var t = m.meta.tourn
	if t.get("on", false):
		tourn_lbl.text = ("SEMI" if t.round == 0 else "FINAL") + ": vs " + m.meta.kit_id(t.opp).to_upper()
	else:
		tourn_lbl.text = ""

func cycle_team():
	# #164: switch teams from the title screen, badge and all
	var i = (TEAM_ORDER.find(team_kind()) + 1) % TEAM_ORDER.size()
	if m and m.meta:
		m.meta.team_kind = TEAM_ORDER[i]
		m.meta.save_all()
	set_team(TEAM_ORDER[i])
	if team_btn:
		team_btn.text = "TEAM: " + STORIES[TEAM_ORDER[i]].get_slice(" -", 0)
	if team_story:
		team_story.text = STORIES[TEAM_ORDER[i]]
	if shield_s:
		var tw = create_tween()
		shield_s.scale = Vector2(1.15, 1.15)
		tw.tween_property(shield_s, "scale", Vector2.ONE, 0.18)
	m.sfx("tap", -10.0)

func set_team(kind: String):
	if not TEAMS.has(kind):
		return
	shield_s.kind = kind
	shield_s.queue_redraw()
	s_team.text = TEAMS[kind][0]
	pill_back.bg = TEAMS[kind][1]
	pill_back.queue_redraw()
	# #77: color grading follows the team kit (tod grading is separate, via env)
	if grade_rect:
		var gc2 = TEAMS[kind][1]
		grade_rect.color = Color(gc2.r, gc2.g, gc2.b, 0.025)

func show_bowl_hud(on: bool):
	bowl_group.visible = on
	bowl_release.visible = on
	if not on and field_panel:
		field_panel.visible = false
func set_bowl_dir(v: float):
	bowl_dir.pos = clamp(v, -1.0, 1.0)
	bowl_dir.risky = absf(m.ph.aimed_bowling_line(v)) >= m.ph.WIDE_LINE_X - m.ph.USER_BOWL_LINE_JITTER
	bowl_dir.queue_redraw()
func set_bowl_power(v: float):
	bowl_pow.level = clamp(v, 0.0, 1.0)
	bowl_pow.queue_redraw()

func exit_practice():
	if not m.flow.trainer_shot.is_empty():
		m.flow.trainer_shot = ""
		m.flow.hide_hud()
		m.result_panel.hide()
		m.state = m.FLOWMENU
		goto("trainer")
		return
	m.flow.hide_hud()
	m.result_panel.visible = false
	m.sfx("tap", -10.0)
	m.state = m.FLOWMENU
	m.flow.mode = "match"
	goto("lobby")

func protect_ball_view(point: Vector2):
	if not is_instance_valid(shot_chip) or not shot_chip.is_visible_in_tree(): return
	var parent_local: Vector2 = shot_chip.get_parent().get_global_transform_with_canvas().affine_inverse() * point
	if not Rect2(shot_chip.position, shot_chip.size).grow(16.0).has_point(parent_local): return
	# Dock only when necessary, then stay put until the next callout.
	for slot in chip_rows:
		if not Rect2(slot, shot_chip.size).grow(16.0).has_point(parent_local):
			shot_chip.position = slot
			return

func _show_shot_chip(text: String):
	if banner_tw != null and banner_tw.is_valid(): banner_tw.kill()
	banner.hide()
	if shot_chip_tw != null and shot_chip_tw.is_valid(): shot_chip_tw.kill()
	shot_chip.text = text
	shot_chip.bg = Color(0.06,0.25,0.24,0.98) if text.begins_with("FOUR") else Color(0.15,0.09,0.24,0.98)
	shot_chip.tc = Color(1.0,0.91,0.57) if text.begins_with("PERFECT") else CREAM
	shot_chip.position = chip_rows[0]
	shot_chip.modulate.a = 1.0
	shot_chip.show()
	shot_chip.queue_redraw()
	shot_chip_tw = create_tween()
	shot_chip_tw.tween_interval(1.06)
	shot_chip_tw.tween_property(shot_chip, "modulate:a", 0.0, 0.24)
	shot_chip_tw.tween_callback(shot_chip.hide)

func show_banner(text: String, _c: Color):
	if is_instance_valid(m.cam_rig) and m.cam_rig.uses_broadcast() and not m.fast and (text.begins_with("PERFECT") or text.begins_with("FOUR") or text.begins_with("SIX")):
		_show_shot_chip(text)
		return
	if is_instance_valid(shot_chip): shot_chip.hide()
	var fill = PURPLE
	var tcol = CREAM
	var ray = GOLD
	if text.ends_with("RUN") or text.ends_with("RUNS"):
		fill = TEAL_D
		ray = Color(0.55, 0.9, 0.8)
	elif text.begins_with("PERFECT"):
		tcol = Color(1.0, 0.88, 0.25)
	elif text.begins_with("BOWLED") or text.begins_with("CAUGHT") or text.begins_with("OUT"):
		fill = Color(0.62, 0.12, 0.10)
		ray = Color(1.0, 0.55, 0.3)
	banner.text = text
	banner.fill = fill
	banner.tcol = tcol
	banner.ray = ray
	banner.queue_redraw()
	banner.visible = true
	banner.modulate.a = 1.0
	banner.rotation = -0.07
	banner.scale = Vector2(0.3, 0.3)
	if banner_tw != null and banner_tw.is_valid():
		banner_tw.kill()
	banner_tw = create_tween()
	banner_tw.tween_property(banner, "scale", Vector2(1.08, 1.08), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	banner_tw.tween_property(banner, "scale", Vector2.ONE, 0.08)
	banner_tw.tween_interval(0.85)
	banner_tw.tween_property(banner, "modulate:a", 0.0, 0.25)
	banner_tw.tween_callback(func(): banner.visible = false)

# ---------------------------------------------------------------- menu screens
func set_art(on: bool):
	use_art = on
	for k in screens:
		var a = screens[k].get_node_or_null("art")
		if a != null:
			a.visible = on
	if art_btn != null:
		art_btn.text = "BACKDROP: ART" if on else "BACKDROP: 3D"
		art_btn.queue_redraw()

func goto(nm: String):
	if m.meta != null and m.meta.toast != null: m.meta.toast.visible = nm not in ["tournament", "tournament_history"]
	cur_screen = nm
	for k in screens:
		screens[k].visible = (k == nm)
	if nm == "finding":
		find_t = 0.0
		find_found = 2
	if nm == "title":
		_refresh_tourn()
	if nm == "toss":
		open_toss_screen()
	if nm != "":
		m.state = m.FLOWMENU if m.state == 0 else m.state

func build_story_map() -> void:
	var stage := new_screen("story_map", Color(0.05, 0.09, 0.15, 0.78))
	story_map = StoryMap.new()
	stage.add_child(story_map)
	story_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	story_map.back_requested.connect(_story_back)
	story_map.launch_requested.connect(func(id: String) -> void: story_launch.emit(id))

func equipped_story_cosmetics() -> Dictionary:
	return story_map._campaign.equipped_cosmetics() if story_map != null else {}

func record_story_attempt(id: String, retry: bool) -> bool:
	return story_map != null and story_map._campaign.record_attempt(id, retry)

func story_level_stats(id: String) -> Dictionary:
	return story_map._campaign.level_stats(id) if story_map != null else {}

func story_star_result(result: Dictionary) -> Dictionary:
	return story_map._campaign.star_result(result) if story_map != null else {}

func record_story_result(result: Dictionary) -> bool:
	return story_map != null and story_map.record_story_result(result)

func open_story_map(result: Dictionary = {}, already_settled := false) -> void:
	m.state = m.FLOWMENU
	goto("story_map")
	story_map.show_tour(not story_launch.get_connections().is_empty(), result, already_settled)

func _story_back() -> void:
	m.state = m.TITLE
	goto("title")
	story_entry.grab_focus.call_deferred()

func _unhandled_key_input(event: InputEvent) -> void:
	if cur_screen == "tournament_history" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		goto("tournament")
		tourn_history.grab_focus()
		return
	if cur_screen == "story_map" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if story_map.shop_is_open():
			story_map.close_shop()
		elif story_map.venue_chooser_is_open():
			story_map.close_venue_chooser()
		else:
			_story_back()

func refresh_rules():
	if not m.meta or not rules_button: return
	var n: int = m.meta.rules_preset
	rules_button.text = "RULES: " + m.meta.RULE_NAMES[n]
	rules_button.queue_redraw()
	rules_description.text = m.meta.RULE_DESCRIPTIONS[n]

func trainer_cycle(step: int):
	var names: Array = m.flow.TRAINER.keys()
	trainer_index = posmod(trainer_index+step,names.size())
	var wanted: String = names[trainer_index]
	var feed: Array = m.flow.TRAINER[wanted]
	trainer_pick.text = wanted
	trainer_details.text = "%d / %d    •    %s %s" % [trainer_index+1,names.size(),String(feed[1]).to_upper(),"PACE" if feed[0]=="fast" else "SPIN"]

func build_trainer_picker():
	var screen = new_screen("trainer",Color(.06,.09,.16,.55))
	mk_brush(screen,"SHOT TRAINER",Vector2(217,63),Vector2(420,70),38,TEAL_D)
	var card = Panel2.new()
	mk(screen,card,Vector2(152,161),Vector2(550,234))
	trainer_pick = lab(screen,"",22,Color(.11,.32,.34),true)
	trainer_pick.position = Vector2(235,209)
	trainer_pick.size = Vector2(384,45)
	trainer_pick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trainer_details = lab(screen,"",15,Color(.22,.26,.38),false)
	trainer_details.position = Vector2(254,262)
	trainer_details.size = Vector2(346,31)
	trainer_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mk_btn(screen,"<","teal","",Vector2(171,207),Vector2(62,47),24).pressed.connect(func():trainer_cycle(-1))
	mk_btn(screen,">","teal","",Vector2(621,207),Vector2(62,47),24).pressed.connect(func():trainer_cycle(1))
	mk_btn(screen,"START DRILL","orange","bat",Vector2(287,317),Vector2(280,53),21).pressed.connect(func():m.flow.open_trainer(m.flow.TRAINER.keys()[trainer_index]))
	mk_btn(screen,"BACK","teal_d","",Vector2(15,16),Vector2(108,36),15).pressed.connect(func():
		m.state = m.TITLE
		goto("title"))
	trainer_cycle(0)

func build_title():
	var st = new_screen("title", Color(0.05, 0.08, 0.16, 0.45))
	var s = screens["title"]
	var b = mk_badge(st, "sun", Vector2(377, 36), Vector2(100, 116))
	var br = mk_brush(st, "ROOFTOP XI", Vector2(187, 150), Vector2(480, 120), 62, TEAL_D)
	br.rays = false
	var sub = mk_brush(st, "STREET CRICKET ON THE ROOF", Vector2(257, 276), Vector2(340, 40), 17, PURPLE)
	sub.rays = false
	var credit = lab(st, "Made by Ironzee", 14, CREAM, true, 2)
	credit.position = Vector2(307, 311)
	credit.size = Vector2(240, 18)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var play = mk_btn(st, "TAP TO PLAY", "orange", "bat", Vector2(287, 330), Vector2(280, 66), 28)
	play.pressed.connect(func(): goto("lobby"))
	story_entry = StoryTitleBtn.new()
	story_entry.name = "StoryPlay"
	story_entry.text = "STORY PLAY"
	story_entry.fsize = 23
	mk(st, story_entry, Vector2(600, 282), Vector2(240, 48))
	story_entry.pressed.connect(func(): open_story_map())
	var prac = mk_btn(st, "PRACTICE", "teal", "bat", Vector2(327, 410), Vector2(200, 46), 18)
	var tb = mk_btn(st, "TOURNAMENT", "teal_d", "", Vector2(14, 288), Vector2(200, 34), 14)  # #165
	tb.pressed.connect(open_tournament)
	var bc = mk_btn(st, "BOWL: 3 STUMPS", "teal_d", "ball", Vector2(14, 330), Vector2(200, 36), 14)  # #169
	tourn_lbl = lab(st, "", 12, Color(1, 1, 1, 0.85), false)
	tourn_lbl.position = Vector2(14, 262)
	tourn_lbl.size = Vector2(260, 24)
	_refresh_tourn()
	bc.pressed.connect(func():
		goto("")
		m.start_bowl_challenge())
	prac.pressed.connect(func():
		m.flow.trainer_shot = ""
		goto("")
		m.flow._on_practice())
	var train = mk_btn(st,"SHOT TRAINER","teal_d","",Vector2(600, 432), Vector2(240, 32),15)
	train.pressed.connect(func(): goto("trainer"))
	art_btn = mk_btn(st, "BACKDROP: ART" if use_art else "BACKDROP: 3D", "teal_d", "", Vector2(690, 66), Vector2(150, 28), 12)
	art_btn.pressed.connect(func(): set_art(not use_art))
	rules_button = mk_btn(st,"RULES: STREET","teal_d","",Vector2(15,12),Vector2(221,38),13)
	rules_description = lab(st,"",13,CREAM,false,2)
	rules_description.position = Vector2(17,57)
	rules_description.size = Vector2(228,58)
	rules_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_button.pressed.connect(func():
		if m.meta: m.meta.pick_rules((m.meta.rules_preset+1)%3)
		refresh_rules()
		m.sfx("tap",-10.0))
	var tg = RoundBtn.new()
	tg.icon = "gear"
	tg.pressed.connect(func(): m.meta.toggle_panel())
	mk(st, tg, Vector2(796, 12), Vector2(44, 44))
	var tip = lab(st, "TIP: " + TITLE_TIPS[randi() % TITLE_TIPS.size()], 11, Color(1, 1, 1, 0.75))
	tip.position = Vector2(290, 462)
	tip.size = Vector2(330, 16)
	tip.clip_text = true  # never reach the right-column controls
	# #164: team stories, cycled from the title screen
	team_btn = mk_btn(st, "TEAM: " + STORIES[team_kind()].get_slice(" -", 0), "teal", "", Vector2(14, 378), Vector2(270, 38), 15)
	team_btn.pressed.connect(func(): open_team_pick())
	team_story = lab(st, STORIES[team_kind()], 11, Color(1, 1, 1, 0.8), false)
	team_story.position = Vector2(14, 420)
	team_story.size = Vector2(300, 40)
	team_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_team_pick(st)
	# #167: daily challenge toggle, same challenge for everyone on a given day
	daily_btn = mk_btn(st, "DAILY: OFF", "teal_d", "", Vector2(600, 372), Vector2(240, 32), 13)
	daily_btn.pressed.connect(func():
		m.daily_on = not m.daily_on
		daily_btn.text = ("DAILY: " + m.daily_challenge().name) if m.daily_on else "DAILY: OFF"
		sync_daily_badge())
	# #182: gold badge showing today's challenge, visible even when the mode is off
	daily_badge = lab(st, "", 11, Color(0.45, 0.32, 0.05), false)
	daily_badge.position = Vector2(600, 409)
	daily_badge.size = Vector2(240, 18)
	daily_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	daily_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	daily_badge.add_theme_stylebox_override("normal", U.sbox(Color(0.99, 0.80, 0.28), Color(0.99, 0.94, 0.82), 11, 2))
	sync_daily_badge()
	# Sound only: the chosen rooftop lighting does not change with the music.
	amb_btn = mk_btn(st, "AMBIENT: OFF", "teal_d", "", Vector2(600, 335), Vector2(240, 32), 12)
	amb_btn.pressed.connect(func():
		m.meta.toggle_ambient_music()
		sync_ambient_button())
	s.gui_input.connect(func(e):
		if ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)) and U.tap_ok("title_tap", 400):
			goto("lobby"))

func sync_ambient_button():
	if amb_btn == null or m.meta == null: return
	amb_btn.text = "AMBIENT: ON" if m.meta.music_enabled else "AMBIENT: OFF"
	amb_btn.queue_redraw()

func build_team_pick(st):
	# #choose-team: mockup-style picker, four team chips with a check on the current one
	var ov = Control.new()
	ov.visible = false
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st.add_child(ov)
	var dim = ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.10, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)
	dim.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			ov.visible = false)
	mk_brush(ov, "CHOOSE YOUR TEAM", Vector2(222, 92), Vector2(410, 58), 32)
	var pn = Panel2.new()
	mk(ov, pn, Vector2(192, 150), Vector2(470, 212))
	var hitp = Control.new()
	hitp.mouse_filter = Control.MOUSE_FILTER_STOP
	mk(ov, hitp, Vector2(192, 150), Vector2(470, 212))
	for i in TEAM_ORDER.size():
		var k = TEAM_ORDER[i]
		var pos = Vector2(222 + (i % 2) * 210, 178 + (i / 2) * 84)
		mk_pill(ov, STORIES[k].get_slice(" -", 0), pos, Vector2(190, 60), TEAMS[k][1], 14)
		var ck = CheckMark.new()
		mk(ov, ck, pos + Vector2(160, 8), Vector2(18, 18))
		ck.visible = (k == team_kind())
		team_chips[k] = ck
		var hit = Control.new()
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		mk(ov, hit, pos, Vector2(190, 60))
		hit.gui_input.connect(func(e):
			if ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)) and U.tap_ok("teamchip_" + k, 200):
				pick_team(k))
	team_pick = ov

func open_team_pick():
	if team_pick == null:
		return
	for j in team_chips:
		team_chips[j].visible = (j == team_kind())
	team_pick.visible = true
	m.sfx("tap", -12.0)

func pick_team(k):
	m.meta.team_kind = k
	set_team(k)
	team_btn.text = "TEAM: " + STORIES[k].get_slice(" -", 0)
	team_story.text = STORIES[k]
	for j in team_chips:
		team_chips[j].visible = (j == k)
	m.sfx("tap", -12.0)
	team_pick.visible = false

func build_tournament() -> void:
	var st := new_screen("tournament", Color(0.04, 0.08, 0.13, 0.94))
	header(st, "TOURNAMENT", "title", false)
	var subtitle := lab(st, "FICTIONAL ROOFTOP CUP  /  4 TEAMS", 18, CREAM)
	subtitle.position = Vector2(167, 101)
	for i in range(3):
		var row := lab(st, "", 23, CREAM)
		row.position = Vector2(168, 156 + 55 * i)
		row.size = Vector2(545, 34)
		tourn_rows.append(row)
	tourn_history = StoryTitleBtn.new()
	tourn_history.text = "2011 WORLD CUP"
	tourn_history.fsize = 17
	mk(st, tourn_history, Vector2(616, 386), Vector2(216, 55))
	tourn_history.pressed.connect(open_tournament_history)
	tourn_summary = lab(st, "", 16, CREAM)
	tourn_summary.position = Vector2(169, 330)
	tourn_primary = mk_btn(st, "START CUP", "orange", "", Vector2(301, 367), Vector2(265, 45), 19)
	mk_btn(st, "DEFEND 10", "teal_d", "", Vector2(164, 423), Vector2(242, 40), 16).pressed.connect(func(): m.story.start_bonus("defend"))
	mk_btn(st, "SURVIVE AN OVER", "teal_d", "", Vector2(446, 423), Vector2(242, 40), 16).pressed.connect(func(): m.story.start_bonus("survive"))
	tourn_primary.pressed.connect(func():
		if not m.meta.tournament_preview().running:
			m.meta.start_tournament(false)
			_refresh_tourn()
			refresh_tournament_bracket()
		else:
			goto("")
			m.flow.force_defaults(true)
			m.flow.launch_match(true))

func build_tournament_history() -> void:
	var st := new_screen("tournament_history", Color(0.04, 0.08, 0.13, 0.98))
	header(st, "2011 WORLD CUP", "tournament", false, 358)
	var intro := lab(st, "OFFICIAL RECORD  /  AUTHENTIC ODI REPLAYS", 18, CREAM)
	intro.position = Vector2(40, 85)
	var scroll := ScrollContainer.new()
	scroll.name = "OfficialFixtures"
	scroll.position = Vector2(40, 119)
	scroll.size = Vector2(780, 341)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.focus_mode = Control.FOCUS_ALL
	st.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	var round_names := {"C":"QF1", "E":"QF2", "F":"QF3", "D":"QF4", "SF1":"SF1", "SF2":"SF2", "FNL":"FINAL"}
	for fixture in WorldCup2011Record.FIXTURES:
		var from_rounds: Array = fixture.from
		var round_name: String = round_names[fixture.id]
		var title := lab(rows, "%s   %s vs %s" % [round_name, fixture.teams[0], fixture.teams[1]], 20, CREAM)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var note: String = "  |  Story Level %d" % fixture.story_level if fixture.has("story_level") else ""
		if not from_rounds.is_empty():
			note += "  |  %s + %s winners" % [round_names[from_rounds[0]], round_names[from_rounds[1]]]
		var detail := lab(rows, "%s, %s  |  %s won by %s%s" % [fixture.day, fixture.city, fixture.winner, fixture.margin, note], 16, CREAM)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not fixture.has("story_level"):
			var options := HBoxContainer.new()
			rows.add_child(options)
			var starts: Array = ["F-35", "F-41"] if fixture.id == "F" else [fixture.id]
			for key in starts:
				var play := Button.new()
				play.text = "Replay from over " + key.get_slice("-", 1) if fixture.id == "F" else "Replay authentic ODI chase"
				play.custom_minimum_size = Vector2(218, 44)
				options.add_child(play)
				play.pressed.connect(func(): m.story.start_authentic_replay(key))
		rows.add_child(HSeparator.new())

func open_tournament_history() -> void:
	m.state = m.FLOWMENU
	m.result_panel.visible = false
	m.pause_panel.visible = false
	goto("tournament_history")
	screens["tournament_history"].get_node("stage/OfficialFixtures").grab_focus()

func open_tournament() -> void:
	m.flow.leave_tournament_match()
	m.state = m.FLOWMENU
	m.result_panel.visible = false
	m.pause_panel.visible = false
	refresh_tournament_bracket()
	goto("tournament")

func refresh_tournament_bracket() -> void:
	if m.meta.toast != null: m.meta.toast.hide()
	var cup: Dictionary = m.meta.tournament_preview()
	var team: String = _tournament_name(cup.team)
	tourn_rows[0].text = "SEMI 1   %s vs %s" % [team, _tournament_name(cup.semi)]
	tourn_rows[1].text = "SEMI 2   %s vs %s" % [_tournament_name(cup.other), _tournament_name(cup.other2)]
	tourn_rows[2].text = "FINAL   %s" % (team + " vs " + _tournament_name(cup.final) if not cup.final.is_empty() else "Semifinal winners")
	tourn_summary.text = "Champion: " + team if cup.result == "champion" else ("Knocked out" if cup.result == "eliminated" else ("Your next match: " + ("Semifinal" if cup.round == 0 else "Final") if cup.running else "Start a cup to draw the bracket."))
	tourn_primary.text = "PLAY FINAL" if cup.running and cup.round == 1 else ("PLAY SEMIFINAL" if cup.running else "START CUP")
	tourn_primary.queue_redraw()

func _tournament_name(id: String) -> String:
	if id.is_empty(): return "TBD"
	return String(STORIES.get(id, id)).get_slice(" - ", 0)

func build_lobby():
	var st = new_screen("lobby", Color(0.05, 0.08, 0.20, 0.35))
	header(st, "ROOM A7K2", "title", true, 300)
	# team panels
	var lp = Panel2.new()
	mk(st, lp, Vector2(18, 92), Vector2(336, 214))
	var rp = Panel2.new()
	rp.bd = PURPLE
	mk(st, rp, Vector2(500, 92), Vector2(336, 214))
	mk_badge(st, "sun", Vector2(24, 70), Vector2(58, 68))
	mk_pill(st, "SUN CHASERS", Vector2(66, 82), Vector2(272, 36), TEAL_D, 20)
	mk_badge(st, "kite", Vector2(772, 70), Vector2(58, 68))
	mk_pill(st, "MIDNIGHT KITES", Vector2(516, 82), Vector2(272, 36), PURPLE, 20)
	var people = [
		[Vector2(30, 134), "AARAV", "curly", Color(0.80, 0.56, 0.40), Color(0.1, 0.07, 0.06), Color(0.12, 0.48, 0.46), false, true],
		[Vector2(130, 134), "REHAN", "braid", Color(0.76, 0.52, 0.36), Color(0.1, 0.07, 0.06), Color(0.12, 0.48, 0.46), false, false],
		[Vector2(230, 134), "KABIR", "glasses", Color(0.82, 0.60, 0.44), Color(0.1, 0.07, 0.06), Color(0.12, 0.48, 0.46), false, false],
		[Vector2(512, 134), "ZARA", "long", Color(0.76, 0.52, 0.36), Color(0.08, 0.05, 0.05), Color(0.33, 0.18, 0.46), false, false],
		[Vector2(612, 134), "VIVAAN", "cap", Color(0.80, 0.56, 0.40), Color(0.1, 0.07, 0.06), Color(0.33, 0.18, 0.46), false, false],
		[Vector2(712, 134), "WAITING...", "", Color.WHITE, Color.WHITE, Color.WHITE, true, false],
	]
	for p in people:
		var pos: Vector2 = p[0]
		mk_avatar(st, pos, Vector2(94, 108), p[2], p[3], p[4], p[5], Color(0.62, 0.80, 0.92), p[6])
		var nm = mk_pill(st, p[1], pos + Vector2(2, 92), Vector2(90, 22), Color(0.08, 0.20, 0.30), 12, CREAM, CREAM_D)
		nm.bw = 1
		if p[6]:
			var wt = Control.new()
			wt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nm.fsize = 11
		else:
			var rd = mk_pill(st, "READY", pos + Vector2(4, 120), Vector2(86, 22), GREEN, 12, Color.WHITE, Color(1, 1, 1, 0.8))
			rd.bw = 1
			var ck = CheckMark.new()
			mk(st, ck, pos + Vector2(10, 123), Vector2(16, 16))
		if p[7]:
			var cr = CrownIcon.new()
			mk(st, cr, pos + Vector2(70, -4), Vector2(30, 24))
	# venue card
	mk_pill(st, "MIDNIGHT LIGHTS", Vector2(364, 100), Vector2(124, 24), CREAM, 11, TEAL_D, CREAM_D).head = true
	var v = Venue.new()
	mk(st, v, Vector2(364, 128), Vector2(124, 120))
	m.flow.overs_i = 2
	over_pill = mk_pill(st, "3 OVERS", Vector2(372, 256), Vector2(108, 28), CREAM, 16, Color(0.35, 0.22, 0.05), Color(0.82, 0.62, 0.30))
	wk_pill = mk_pill(st, "%d WICKETS" % m.flow.wkts, Vector2(372, 290), Vector2(108, 26), CREAM, 13, Color(0.35, 0.22, 0.05), Color(0.82, 0.62, 0.30))
	var wc = Control.new()
	wc.mouse_filter = Control.MOUSE_FILTER_STOP
	mk(st, wc, Vector2(364, 286), Vector2(124, 34))
	wc.gui_input.connect(func(e):
		if ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)) and U.tap_ok("wk_pill", 300):
			m.flow.wkts = m.flow.wkts % 5 + 1
			m.sfx("tap", -12.0)
			wk_pill.text = "%d WICKET%s" % [m.flow.wkts, "" if m.flow.wkts == 1 else "S"]
			wk_pill.queue_redraw())
	var oc = Control.new()
	oc.mouse_filter = Control.MOUSE_FILTER_STOP
	mk(st, oc, Vector2(364, 100), Vector2(124, 184))
	oc.gui_input.connect(func(e):
		if ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)) and U.tap_ok("over_pill", 300):
			m.flow.overs_i = (m.flow.overs_i + 1) % m.flow.OVERS_CHOICES.size()
			m.sfx("tap", -12.0)
			over_pill.text = "%d OVER%s" % [m.flow.OVERS_CHOICES[m.flow.overs_i], "" if m.flow.OVERS_CHOICES[m.flow.overs_i] == 1 else "S"]
			over_pill.queue_redraw())
	var inv = mk_btn(st, "INVITE FRIENDS", "cream", "people", Vector2(140, 334), Vector2(280, 52), 20)
	var rdy = mk_btn(st, "READY", "orange", "check", Vector2(448, 330), Vector2(270, 58), 26)
	rdy.pressed.connect(func(): goto("finding"))
	# #174: two humans, one phone - same overs/wickets pickers, no fake online search
	var p2 = mk_btn(st, "2P PASS & PLAY", "teal", "people", Vector2(327, 394), Vector2(200, 44), 18)
	p2.pressed.connect(func():
		goto("")
		m.flow._on_two_p())

class CheckMark extends Deco:
	func _draw():
		Icons.draw(self, "check", size * 0.5, 5.0, Color.WHITE)

class CrownIcon extends Deco:
	func _draw():
		draw_circle(size * 0.5, 13, Color(0.07, 0.25, 0.27))
		Icons.draw(self, "crown", size * 0.5 + Vector2(0, 1), 7.0, Color(1.0, 0.84, 0.2))

func build_finding():
	var st = new_screen("finding", Color(0.12, 0.20, 0.40, 0.30))
	header(st, "FINDING PLAYERS", "lobby", false, 380)
	mk_badge(st, "sun", Vector2(160, 96), Vector2(104, 122))
	mk_badge(st, "kite", Vector2(590, 96), Vector2(104, 122))
	mk_pill(st, "SUN CHASERS", Vector2(100, 228), Vector2(224, 36), TEAL_D, 19)
	mk_pill(st, "MIDNIGHT KITES", Vector2(530, 228), Vector2(224, 36), PURPLE, 19)
	var ring = OrbitBall.new()
	mk(st, ring, Vector2(347, 70), Vector2(160, 90))
	var vs = lab(st, "VS", 54, Color(0.82, 0.56, 0.10), true, 5)
	vs.position = Vector2(392, 150)
	var bar = Panel2.new()
	bar.rad = 28
	bar.bd = Color(0.82, 0.62, 0.30)
	mk(st, bar, Vector2(130, 284), Vector2(594, 56))
	found_people = PeopleRow.new()
	mk(st, found_people, Vector2(150, 296), Vector2(150, 32))
	find_lbl_found = mk_pill(st, "2/6 PLAYERS FOUND", Vector2(310, 296), Vector2(230, 32), Color(0, 0, 0, 0), 18, Color(0.15, 0.25, 0.28), Color(0, 0, 0, 0))
	find_lbl_found.bw = 0
	var ck = ClockIcon.new()
	mk(st, ck, Vector2(566, 296), Vector2(30, 32))
	find_lbl_time = mk_pill(st, "00:00", Vector2(600, 296), Vector2(100, 32), Color(0, 0, 0, 0), 22, Color(0.15, 0.25, 0.28), Color(0, 0, 0, 0))
	find_lbl_time.bw = 0
	var cn = mk_btn(st, "CANCEL", "red", "x", Vector2(327, 362), Vector2(200, 50), 22)
	cn.pressed.connect(func(): goto("lobby"))

class OrbitBall extends Deco:
	func _draw():
		var c = size * 0.5
		draw_set_transform(c, -0.3, Vector2(1.0, 0.38))
		draw_arc(Vector2.ZERO, 70, 0, TAU, 40, Color(1.0, 0.92, 0.7, 0.85), 5.0, true)
		draw_arc(Vector2.ZERO, 58, 0.5, 4.5, 30, Color(1, 1, 1, 0.5), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		draw_circle(c + Vector2(0, 4), 24, Color(0, 0, 0, 0.3))
		draw_circle(c, 24, Color(0.82, 0.14, 0.12))
		draw_arc(c + Vector2(-22, 0), 20, -0.9, 0.9, 10, Color(1, 1, 1, 0.8), 2.0)
		draw_arc(c + Vector2(22, 0), 20, PI - 0.9, PI + 0.9, 10, Color(1, 1, 1, 0.8), 2.0)
		draw_circle(c + Vector2(-8, -9), 5, Color(1, 1, 1, 0.5))

class PeopleRow extends Deco:
	var n = 2
	func _draw():
		for i in range(6):
			var col = Color(0.12, 0.30, 0.32) if i < n else Color(0.6, 0.65, 0.65, 0.7)
			Icons.draw(self, "person", Vector2(14 + i * 24, 16), 12.0, col)

class ClockIcon extends Deco:
	func _draw():
		Icons.draw(self, "clock", size * 0.5, 11.0, Color(0.12, 0.30, 0.32))

# cartoon teen portrait for the toss/lobby screens: cap in team color, big smile
class Portrait extends Deco:
	var skin = Color(0.85, 0.62, 0.45)
	var hair = Color(0.16, 0.10, 0.08)
	var cap = Color(0.13, 0.62, 0.60)
	var shirt = Color(0.13, 0.62, 0.60)
	func _draw():
		var c = size * 0.5 + Vector2(0, -4)
		var r = min(size.x, size.y) * 0.30
		# shoulders
		draw_arc(c + Vector2(0, r * 2.4), r * 1.5, PI + 0.6, TAU - 0.6, 20, shirt, r * 1.1, true)
		# neck and face
		draw_rect(Rect2(c.x - r * 0.3, c.y + r * 0.7, r * 0.6, r * 0.7), skin)
		draw_circle(c, r, skin)
		# ears
		draw_circle(c + Vector2(-r, 0), r * 0.18, skin)
		draw_circle(c + Vector2(r, 0), r * 0.18, skin)
		# hair under cap
		draw_arc(c, r * 1.0, PI * 0.95, TAU * 1.02, 24, hair, r * 0.34, true)
		# cap: dome and brim
		draw_arc(c + Vector2(0, -r * 0.06), r * 1.02, PI * 0.98, TAU * 1.0, 24, cap, r * 0.42, true)
		draw_rect(Rect2(c.x - r * 0.85, c.y - r * 0.30, r * 1.7, r * 0.16), cap)
		draw_circle(c + Vector2(0, -r * 1.05), r * 0.12, cap)
		# eyes
		draw_circle(c + Vector2(-r * 0.36, -r * 0.02), r * 0.13, Color(1, 1, 1))
		draw_circle(c + Vector2(r * 0.36, -r * 0.02), r * 0.13, Color(1, 1, 1))
		draw_circle(c + Vector2(-r * 0.34, 0), r * 0.06, Color(0.10, 0.08, 0.12))
		draw_circle(c + Vector2(r * 0.38, 0), r * 0.06, Color(0.10, 0.08, 0.12))
		# brows
		draw_line(c + Vector2(-r * 0.5, -r * 0.3), c + Vector2(-r * 0.2, -r * 0.34), hair, r * 0.07, true)
		draw_line(c + Vector2(r * 0.2, -r * 0.34), c + Vector2(r * 0.5, -r * 0.3), hair, r * 0.07, true)
		# nose and big smile
		draw_arc(c + Vector2(0, r * 0.16), r * 0.12, 0.3, PI - 0.3, 8, skin.darkened(0.25), r * 0.05, true)
		draw_arc(c + Vector2(0, r * 0.28), r * 0.42, 0.4, PI - 0.4, 12, Color(0.35, 0.12, 0.12), r * 0.09, true)
		draw_arc(c + Vector2(0, r * 0.30), r * 0.30, 0.7, PI - 0.7, 10, Color(1, 1, 1), r * 0.10, true)

func build_toss():
	var st = new_screen("toss", Color(0.30, 0.12, 0.30, 0.25))
	toss_banner = header(st, "TOSS TIME", "lobby", false, 440)
	mk_badge(st, "sun", Vector2(150, 100), Vector2(110, 128))
	mk_badge(st, "kite", Vector2(594, 100), Vector2(110, 128))
	var pt1 = Portrait.new()
	pt1.cap = Color(0.96, 0.90, 0.78)
	pt1.shirt = TEAL
	mk(st, pt1, Vector2(66, 96), Vector2(84, 84))
	var pt2 = Portrait.new()
	pt2.skin = Color(0.72, 0.48, 0.34)
	pt2.cap = PURPLE
	pt2.shirt = PURPLE
	mk(st, pt2, Vector2(704, 96), Vector2(84, 84))
	mk_pill(st, "SUN CHASERS", Vector2(96, 242), Vector2(220, 36), TEAL_D, 18)
	mk_pill(st, "MIDNIGHT KITES", Vector2(538, 242), Vector2(220, 36), PURPLE, 18)
	toss_coin = Coin.new()
	mk(st, toss_coin, Vector2(327, 82), Vector2(200, 180))
	toss_sub = mk_pill(st, "Call it in the air", Vector2(177, 290), Vector2(500, 34), Color(0.05, 0.12, 0.2, 0.45), 20, CREAM, Color(0, 0, 0, 0))
	toss_sub.bw = 0
	toss_sub.head = false
	var defs = [["heads", "HEADS", "teal", "", Vector2(122, 340)], ["tails", "TAILS", "teal_d", "", Vector2(442, 340)], ["bat", "BAT FIRST", "teal", "bat", Vector2(122, 340)], ["bowl", "BOWL FIRST", "teal", "ball", Vector2(442, 340)], ["cont", "CONTINUE", "orange", "bat", Vector2(282, 340)]]
	for d in defs:
		var b = mk_btn(st, d[1], d[2], d[3], d[4], Vector2(290 if d[0] != "cont" else 290, 70), 26)
		toss_btns[d[0]] = b
	toss_btns["heads"].pressed.connect(func(): _toss_call(true))
	toss_btns["tails"].pressed.connect(func(): _toss_call(false))
	toss_btns["bat"].pressed.connect(func(): _toss_done(true))
	toss_btns["bowl"].pressed.connect(func(): _toss_done(false))
	toss_btns["cont"].pressed.connect(func(): _toss_done(m.flow.user_bats_first))

func open_toss_screen():
	toss_phase = "call"
	toss_banner.text = "TOSS TIME"
	toss_banner.queue_redraw()
	toss_sub.text = "Sun Chasers vs Midnight Kites. Call it!"
	toss_sub.queue_redraw()
	toss_coin.spinning = true
	toss_coin.speed = 0.6
	_toss_buttons(["heads", "tails"])

func _toss_buttons(on: Array):
	for k in toss_btns:
		toss_btns[k].visible = (k in on)

func _toss_call(heads_called: bool):
	if toss_phase != "call":
		return
	toss_phase = "flip"
	m.sfx("tap", -10.0)
	toss_sub.text = "You called %s..." % ("HEADS" if heads_called else "TAILS")
	toss_sub.queue_redraw()
	_toss_buttons([])
	toss_coin.speed = 3.0
	toss_coin.spinning = true
	var heads = m.rng.randf() < 0.5
	var won = (heads == heads_called)
	m.flow.mode = "match"
	m.flow.user_won_toss = won
	get_tree().create_timer(1.5).timeout.connect(func():
		toss_coin.spinning = false
		toss_coin.face = "heads" if heads else "tails"
		m.sfx("cheer" if won else "ooh", -10.0)
		if won:
			toss_phase = "won"
			toss_banner.text = "YOU WON THE TOSS"
			toss_sub.text = "It landed %s. Pick your innings." % ("HEADS" if heads else "TAILS")
			_toss_buttons(["bat", "bowl"])
		else:
			toss_phase = "lost"
			var ai_bats = m.rng.randf() < 0.5
			m.flow.user_bats_first = not ai_bats
			toss_banner.text = "MIDNIGHT KITES WON"
			toss_sub.text = "They chose to %s first, so you %s first." % ["bat" if ai_bats else "bowl", "bowl" if ai_bats else "bat"]
			_toss_buttons(["cont"])
		toss_banner.queue_redraw()
		toss_sub.queue_redraw())

func _toss_done(bat_first: bool):
	m.sfx("tap", -10.0)
	goto("")
	m.flow._choose(bat_first)

func build_info():
	var st = new_screen("info", Color(0.10, 0.08, 0.22, 0.45))
	header(st, "TARGET", "", false, 260)
	var pn = Panel2.new()
	mk(st, pn, Vector2(207, 100), Vector2(440, 230))
	info_head = mk_brush(st, "MIDNIGHT KITES", Vector2(227, 112), Vector2(400, 64), 30, PURPLE)
	info_body = lab(st, "", 18, Color(0.14, 0.2, 0.22), false)
	info_body.position = Vector2(227, 179)
	info_body.size = Vector2(400, 65)
	info_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	info_summary = lab(st,"",14,TEAL_D,true)
	info_summary.position = Vector2(237,246)
	info_summary.size = Vector2(285,66)
	info_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info_wheel = WagonWheel.new()
	mk(st,info_wheel,Vector2(540,232),Vector2(87,85))
	info_wheel.dark = true
	info_go = mk_btn(st, "START BATTING", "orange", "bat", Vector2(277, 340), Vector2(300, 60), 24)
	info_go.pressed.connect(func():
		goto("")
		m.flow._on_info_go())
	# #181: 2P handoff dressing, shown only on the pass-the-phone screen
	info_p1 = lab(st, "PLAYER 1", 18, TEAL_D, true)
	info_p1.position = Vector2(277, 276)
	info_p1.size = Vector2(120, 26)
	info_p1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_arr = lab(st, ">>", 22, Color(0.97, 0.74, 0.22), true)
	info_arr.position = Vector2(407, 274)
	info_arr.size = Vector2(40, 26)
	info_arr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_p2 = lab(st, "PLAYER 2", 18, ORANGE, true)
	info_p2.position = Vector2(457, 276)
	info_p2.size = Vector2(120, 26)
	info_p2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for c in [info_p1, info_arr, info_p2]:
		c.visible = false

# #193/#194: re-style the in-match HUD for contrast and text size
func apply_accessibility(contrast: bool, big: bool):
	high_contrast = contrast
	text_scale = 1.25 if big else 1.0
	if contrast and contrast_strip == null and hud_c != null:
		contrast_strip = ColorRect.new()
		contrast_strip.color = Color(0.02, 0.05, 0.10, 0.82)
		contrast_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contrast_strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
		contrast_strip.size.y = 100
		hud_c.get_parent().add_child(contrast_strip)
		hud_c.get_parent().move_child(contrast_strip, hud_c.get_index())
	if contrast_strip != null:
		contrast_strip.visible = contrast
	for root in [hud_c, hud_l, hud_r]:
		if root != null:
			_restyle_labels(root)

func _restyle_labels(n: Node):
	for c in n.get_children():
		_restyle_labels(c)
	if n is Label and n.has_meta("fs"):
		n.add_theme_font_size_override("font_size", int(round(int(n.get_meta("fs")) * text_scale)))
		var ol = int(n.get_meta("ol"))
		if ol > 0:
			n.add_theme_constant_override("outline_size", ol + (4 if high_contrast else 0))
		if high_contrast:
			n.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
			n.add_theme_constant_override("shadow_offset_x", 2)
			n.add_theme_constant_override("shadow_offset_y", 2)
		else:
			n.remove_theme_color_override("font_shadow_color")

# #181: gold brush + P1/P2 chips when the info screen is the 2P handoff
func style_info(handoff: bool):
	info_head.fill = Color(0.72, 0.52, 0.12) if handoff else PURPLE
	info_head.queue_redraw()
	for c in [info_p1, info_arr, info_p2]:
		c.visible = handoff
	var has_card: bool = m.flow.break_card != null and not handoff
	info_summary.visible = has_card
	info_wheel.visible = has_card
	if has_card:
		info_summary.text = m.flow.break_card.highlights()
		info_wheel.shots = m.flow.break_shots
		if info_wheel.shots.is_empty(): info_summary.text += "\nNo recorded shots"
		info_wheel.queue_redraw()
	if info_go != null:
		info_go.text = "TAP TO BAT" if handoff else ("START BOWLING" if m.flow.break_for_bowling else "START BATTING")

func sync_daily_badge():
	if daily_badge != null and m != null:
		daily_badge.text = (("ON: " if m.daily_on else "TODAY: ") + m.daily_challenge().name)

# ---------------------------------------------------------------- result / pause
func build_result_pause():
	# result
	var rs = Control.new()
	rs.visible = false
	rs.mouse_filter = Control.MOUSE_FILTER_STOP
	rs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rs)
	var sc = ColorRect.new()
	sc.color = Color(0.03, 0.06, 0.12, 0.55)
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rs.add_child(sc)
	var st = Control.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.set_anchors_preset(Control.PRESET_CENTER)
	st.offset_left = -427
	st.offset_right = 427
	st.offset_top = -240
	st.offset_bottom = 240
	rs.add_child(st)
	# The result and all analytics share this centered 854x480 safe area.
	var pn = Panel2.new()
	mk(st, pn, Vector2(214, 69), Vector2(426, 369))
	var rb = mk_brush(st, "VICTORY!", Vector2(237, 43), Vector2(380, 65), 36)
	m.result_title = Label.new()  # Main writes this proxy; the brush draws it.
	m.result_title.hide()
	st.add_child(m.result_title)
	m.result_lines = lab(st, "", 20, TEAL_D, false)
	place_result_label(m.result_lines, Vector2(232, 117), Vector2(390, 108))
	m.result_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.result_lines.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var stats_scroll := result_scroll(st, Vector2(235, 232), Vector2(384, 102))
	m.result_stats = lab(stats_scroll, "", 13, TEAL_D, false)
	m.result_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.result_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.result_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_primary = mk_btn(st, "REMATCH", "orange", "bat", Vector2(231, 350), Vector2(155, 54), 20)
	result_primary.pressed.connect(func(): m._on_rematch())
	var result_card_btn := mk_btn(st, "SCORECARD", "teal_d", "", Vector2(396, 350), Vector2(117, 54), 14)
	result_card_btn.pressed.connect(func(): show_match_card())
	var sh := mk_btn(st, "SHARE", "teal_d", "", Vector2(523, 350), Vector2(100, 54), 17)
	sh.pressed.connect(func(): m.share_card())
	share_gold = lab(st, "GOLDEN HOUR", 11, Color(0.45, 0.32, 0.05), false)
	place_result_label(share_gold, Vector2(523, 409), Vector2(100, 18))
	share_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	share_gold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	share_gold.add_theme_stylebox_override("normal", U.sbox(Color(0.99, 0.80, 0.28), Color(1.0, 0.95, 0.75), 9, 2))
	share_gold.hide()
	var rg := RoundBtn.new()
	rg.icon = "gear"
	rg.pressed.connect(func(): m.meta.toggle_panel())
	mk(st, rg, Vector2(594, 109), Vector2(31, 31))
	result_left = Control.new()
	mk(st, result_left, Vector2(12, 82), Vector2(190, 356))
	result_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_section(result_left, "WAGON WHEEL", Vector2.ZERO, Vector2(190, 193))
	wheel = WagonWheel.new()
	wheel.dark = true
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk(result_left, wheel, Vector2(12, 29), Vector2(166, 154))
	result_section(result_left, "PITCH MAP", Vector2(0, 205), Vector2(190, 151))
	pitch_map = PitchMap.new()
	pitch_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk(result_left, pitch_map, Vector2(11, 238), Vector2(168, 108))
	result_right = Control.new()
	result_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk(st, result_right, Vector2(652, 82), Vector2(190, 356))
	result_section(result_right, "OVER BY OVER", Vector2.ZERO, Vector2(190, 240))
	var over_scroll := result_scroll(result_right, Vector2(12, 32), Vector2(166, 196))
	result_over = lab(over_scroll, "", 13, TEAL_D, false)
	result_over.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_over.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_section(result_right, "RUNS PER OVER", Vector2(0, 252), Vector2(190, 104))
	result_graph = ResultGraph.new()
	result_graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk(result_right, result_graph, Vector2(10, 281), Vector2(170, 66))
	m.result_panel = rs
	result_brush = rb
	# pause
	var ps = Control.new()
	ps.visible = false
	ps.mouse_filter = Control.MOUSE_FILTER_STOP
	ps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ps)
	var sc2 = ColorRect.new()
	sc2.color = Color(0.03, 0.06, 0.12, 0.55)
	sc2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ps.add_child(sc2)
	var st2 = Control.new()
	st2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st2.set_anchors_preset(Control.PRESET_CENTER)
	st2.offset_left = -427
	st2.offset_right = 427
	st2.offset_top = -240
	st2.offset_bottom = 240
	ps.add_child(st2)
	# The centered 854x480 stage scales with the viewport. Derive both
	# columns and the audio controls from the same panel insets.
	var panel_rect := Rect2(217, 60, 420, 400)
	var padding := 16.0
	var gutter := 20.0
	var column_width := (panel_rect.size.x - padding * 2.0 - gutter) / 2.0
	var left_x := panel_rect.position.x + padding
	var right_x := panel_rect.end.x - padding - column_width
	var button_size := Vector2(column_width, 46)
	var audio_inset := 46.0
	var audio_width := column_width - audio_inset
	var left_audio_x := left_x + audio_inset
	var right_audio_x := right_x + audio_inset
	var pn2 = Panel2.new()
	mk(st2, pn2, panel_rect.position, panel_rect.size)
	mk_brush(st2, "PAUSED", Vector2(227, 64), Vector2(400, 60), 36, TEAL_D)
	m.pause_score = lab(st2, "", 17, Color(0.14, 0.2, 0.22), false)
	m.pause_score.position = Vector2(227, 128)
	m.pause_score.size = Vector2(400, 40)
	m.pause_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# #166: ball-by-ball mini ticker on the pause page
	m.pause_overs = lab(st2, "", 13, Color(0.30, 0.38, 0.40), false)
	m.pause_overs.position = Vector2(227, 158)
	m.pause_overs.size = Vector2(400, 34)
	m.pause_overs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.pause_overs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pr = mk_btn(st2, "RESUME", "orange", "", Vector2(left_x, 180), button_size, 22)
	pr.pressed.connect(func(): m._on_pause())
	story_pause_exit = mk_btn(st2, "MENU", "teal", "", Vector2(right_x, 180), button_size, 22)
	story_pause_exit.pressed.connect(_exit_pause_menu)
	sens_btn = mk_btn(st2, "SENS: NORMAL", "teal_d", "", Vector2(left_x, 240), button_size, 20)
	sens_btn.pressed.connect(func(): cycle_sens())
	lefty_btn = mk_btn(st2, "LEFTY: OFF", "teal_d", "", Vector2(right_x, 240), button_size, 20)
	lefty_btn.pressed.connect(func(): set_lefty(not lefty))
	if lefty:
		lefty_btn.text = "LEFTY: ON"
	quality_btn = mk_btn(st2, "QUALITY: HIGH", "teal_d", "", Vector2(left_x, 296), button_size, 20)
	quality_btn.pressed.connect(func(): cycle_quality())
	assist_btn = mk_btn(st2, "ASSIST: OFF", "teal_d", "", Vector2(right_x, 296), button_size, 20)
	assist_btn.pressed.connect(func(): toggle_assist())
	walls_btn = mk_btn(st2, "WALLS: ON", "teal_d", "", Vector2(left_x, 352), button_size, 20)
	walls_btn.pressed.connect(func():
		if _story_session() == null: toggle_walls())
	story_pause_rules = lab(st2, "MATCH RULES LOCKED", 15, TEAL_D, false)
	story_pause_rules.position = walls_btn.position
	story_pause_rules.size = walls_btn.size
	story_pause_rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_pause_rules.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_pause_rules.hide()
	# volume sliders (#176) with speaker state icons (#177)
	mus_icon = SoundIcon.new()
	mk(st2, mus_icon, Vector2(right_x, 355), Vector2(40, 40))
	mus_sl = mk_slider(st2, Vector2(right_audio_x, 367), Vector2(audio_width, 22), true)
	mus_lbl = lab(st2, "", 13, Color(0.75, 0.85, 0.85), false)
	mus_lbl.position = Vector2(right_audio_x, 346)
	mus_lbl.size = Vector2(audio_width, 18)
	sfx_icon = SoundIcon.new()
	mk(st2, sfx_icon, Vector2(left_x, 411), Vector2(40, 40))
	sfx_sl = mk_slider(st2, Vector2(left_audio_x, 423), Vector2(audio_width, 22), false)
	sfx_lbl = lab(st2, "", 13, Color(0.75, 0.85, 0.85), false)
	sfx_lbl.position = Vector2(left_audio_x, 402)
	sfx_lbl.size = Vector2(audio_width, 18)
	var glos_btn = mk_btn(st2, "GLOSSARY", "teal_d", "", Vector2(right_x, 408), button_size, 20)
	glos_btn.pressed.connect(func(): toggle_glossary())
	sync_vol_btns.call_deferred()
	sync_quality_btn()
	var score_btn := mk_btn(st2,"CARD","teal_d","",Vector2(left_x, 80),Vector2(80, 30),14)
	score_btn.pressed.connect(func(): show_match_card())
	var pg = RoundBtn.new()
	story_pause_settings = pg
	pg.icon = "gear"
	pg.pressed.connect(func():
		if _story_session() == null: m.meta.toggle_panel())
	mk(st2, pg, Vector2(panel_rect.end.x - padding - 36, 77), Vector2(36, 36))
	m.pause_panel = ps
	_build_glossary(ps)
	build_match_card_overlay()

func _story_session() -> Node:
	if m == null or not "story" in m:
		return null
	var runtime: Node = m.story
	if runtime != null and runtime.has_method("is_active") and runtime.has_method("abort") and runtime.is_active():
		return runtime
	return null

func reset_match_ui() -> void:
	# Clear the abandoned match's display state, not its scorecard or rules.
	for n in [hud_c, hud_l, hud_r, get_node("top_l"), get_node("top_r"), score_pill,
		batting_options, banner, shot_chip, oc_pill, bnd_pill, fh_pill, pp_chip, challenge_pill,
		bat_hint_left, bat_hint_right, card_overlay, glossary_panel, m.swipe_line,
		m.field_bark, m.btn_run, m.chase_ticker]:
		if is_instance_valid(n): n.hide()
	for tw in [banner_tw, shot_chip_tw, m.timing_tw, m.bark_tw]:
		if tw != null and tw.is_valid(): tw.kill()
	show_bowl_hud(false)
	hide_shot_wheel()
	if is_instance_valid(hint_ov):
		hint_ov.hide()
		hint_ov.queue_free()
		hint_ov = null
	batting_menu_button.text = "MENU"
	batting_menu_button.queue_redraw()
	bat_hint_remaining = 0.0
	oc_t = 0.0
	bnd_t = 0.0
	score_pop = 0.0
	wkt_flash = 0.0
	pill_back.bg = TEAMS.get(shield_s.kind, TEAMS.sun)[1]
	pill_back.queue_redraw()
	score_key.clear()
	last_squad_key.clear()
	for l in [m.hud_timing, m.hud_callout, m.chase_ticker, m.pause_score, m.pause_overs]:
		l.text = ""
	m.hud_timing.modulate.a = 0.0
	m.hud_callout.modulate.a = 0.0
	m.flow.hide_hud()
	m.flow.set_free_hit(false)

func _exit_pause_menu() -> void:
	m.pause_panel.hide()
	m.sfx("tap", -10.0)
	var runtime := _story_session()
	if runtime != null:
		# Abort first: temporarily forced chase/rules never leak to a normal lobby.
		var bonus: bool = not runtime.bonus_mode.is_empty()
		var from_record: bool = runtime.is_authentic_replay()
		runtime.abort()
		reset_match_ui()
		if bonus:
			runtime.bonus_mode = ""
			open_tournament()
		elif from_record:
			open_tournament_history()
		else:
			open_story_map()
		return
	if not m.flow.cup_match.is_empty():
		m.bowl.abort_if_stuck()
		reset_match_ui()
		open_tournament()
		return
	m.bowl.abort_if_stuck()
	reset_match_ui()
	m.flow.open_setup()

func build_match_card_overlay():
	card_overlay = Control.new()
	card_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	card_overlay.visible = false
	add_child(card_overlay)
	var dim := ColorRect.new()
	dim.color = Color(.05,.10,.19,.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_overlay.add_child(dim)
	var st := Control.new()
	st.set_anchors_preset(Control.PRESET_CENTER)
	st.offset_left = -427
	st.offset_top = -240
	st.offset_right = 427
	st.offset_bottom = 240
	card_overlay.add_child(st)
	mk(st,Panel2.new(),Vector2(85,54),Vector2(684,372))
	mk_brush(st,"SCORECARD",Vector2(267,68),Vector2(320,58),32,TEAL_D)
	card_batting = lab(st,"",14,TEAL_D,true)
	card_bowling = lab(st,"",14,TEAL_D,true)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["monospace"])
	for label in [card_batting,card_bowling]:
		label.add_theme_font_override("font",mono)
		label.add_theme_constant_override("line_spacing",10)
	card_batting.position = Vector2(113,154)
	card_batting.size = Vector2(350,195)
	card_bowling.position = Vector2(486,154)
	card_bowling.size = Vector2(250,195)
	card_note = lab(st,"",13,TEAL_D,false)
	card_note.position = Vector2(115,358)
	card_note.size = Vector2(619,26)
	card_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := mk_btn(st,"CLOSE","orange","",Vector2(367,383),Vector2(120,32),14)
	btn.pressed.connect(func(): card_overlay.hide())
	var switch_btn := mk_btn(st,"OTHER INNINGS","teal_d","",Vector2(535,383),Vector2(171,32),13)
	story_other_innings = switch_btn
	switch_btn.pressed.connect(func():
		if _story_session() != null: return
		card_show_other = not card_show_other
		fill_match_card())

var card_show_other := false

func show_match_card():
	card_show_other = false
	fill_match_card()
	card_overlay.show()

func fill_match_card():
	var story := _story_session()
	story_other_innings.visible = story == null
	if story != null:
		var participants := _story_participants(story)
		card_batting.text = "ON STRIKE\n%s\n\nNON-STRIKER\n%s" % [_participant(participants, "striker"), _participant(participants, "partner")]
		var objective: String = story.bonus_mode
		var details := "TARGET\n%d" % m.flow.chase_target
		if objective == "defend": details = "DEFEND 10\n%d legal balls left" % maxi(0, m.TOTAL_BALLS - m.bowl.r_balls)
		if objective == "survive": details = "SURVIVE\n%d legal balls left" % maxi(0, m.TOTAL_BALLS - m.balls)
		card_bowling.text = "BOWLER\n%s\n\n%s" % [_participant(participants, "bowler"), details]
		card_note.text = "Active players only" if objective.is_empty() else "Fictional drill / Active players only"
		return
	var other: RefCounted = m.bowl.card if m.bowl and (m.bowl.active or m.first_card == m.bowl.card) else m.first_card
	var card: RefCounted = other if card_show_other or m.bowl.active else m.match_card
	if m.bowl.active and card_show_other: card = m.match_card
	card_batting.text = card.bats_text() if card else "No batting card for this innings"
	card_bowling.text = card.bowling_text() if card else ""
	card_note.text = "* Not out   •   RET Retired" if card else "Only played deliveries appear in the scorecard."

var emote_i := 0
const EMOTES = ["celebrate", "six_pose", "dejected"]

var glossary_panel: Control = null
var grade_rect: ColorRect = null
var team_story: Label = null
var team_btn: Btn = null
var daily_btn: Btn = null  # #167
var amb_btn: Btn = null  # #150
var tourn_lbl: Label = null  # #165
var tourn_rows: Array[Label] = []
var tourn_summary: Label
var tourn_history: Btn
var tourn_primary: Btn

const GLOSSARY_TEXT = """SHOTS
DEFENCE - dead bat, no run. DRIVES (STRAIGHT/COVER/ON) - along the ground through the V, covers or leg side. SQUARE CUT - hard behind point. PULL / HOOK - cross-bat against the short ball. LEG GLANCE - fine off the pads. SWEEP - down on one knee against spin. UPPER CUT - over the slips. LOFTED - over the infield.
FIELDING
SLIP - behind the batter on the off side, catches edges. KEEPER - behind the stumps. POINT / COVER - square and in front on the off side. MID ON / MID OFF - straight, saving singles. FINE LEG / THIRD MAN - behind square. LONG ON / LONG OFF - the rope, straight. DEEP SQUARE - the rope, leg side.
DELIVERIES
YORKER - at the toes, hardest to hit. FULL - up at the bat. GOOD - the classic length. SHORT - rises at the chest. BOUNCER - at the head. SPIN - slow, grips and turns off the roof.
RULES
SIX - over the rope on the full: 6 runs . FOUR - over the rope on the bounce. FREE HIT - after a no-ball, only a run out can get you. SUPER OVER - one over each to break a tie. POWERPLAY - fielders pulled in, gaps everywhere. WIDE / NO BALL - extra run, ball re-bowled."""

func toggle_glossary():
	if glossary_panel == null:
		return
	glossary_panel.visible = not glossary_panel.visible
	m.sfx("tap", -10.0)

func _build_glossary(ps: Control):
	# #177: real cricket terms, one tap from pause
	glossary_panel = Control.new()
	glossary_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glossary_panel.visible = false
	ps.add_child(glossary_panel)
	var stg = Control.new()
	stg.set_anchors_preset(Control.PRESET_CENTER)
	stg.offset_left = -400
	stg.offset_right = 400
	stg.offset_top = -230
	stg.offset_bottom = 230
	glossary_panel.add_child(stg)
	var png = Panel2.new()
	mk(stg, png, Vector2(0, 0), Vector2(800, 460))
	mk_brush(stg, "STREET GLOSSARY", Vector2(10, 6), Vector2(780, 44), 30, TEAL_D)
	var gt = lab(stg, GLOSSARY_TEXT, 14, Color(0.14, 0.2, 0.22), false)
	gt.position = Vector2(20, 58)
	gt.size = Vector2(760, 340)
	gt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var gc = mk_btn(stg, "CLOSE", "orange", "", Vector2(300, 404), Vector2(200, 44), 20)
	gc.pressed.connect(func(): toggle_glossary())

var result_brush: Brush
var result_primary: Btn
var result_left: Control
var result_right: Control
var result_over: Label
var result_graph: ResultGraph

func place_result_label(label: Label, pos: Vector2, extent: Vector2) -> void:
	label.position = pos
	label.size = extent
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func result_section(root: Control, title: String, pos: Vector2, extent: Vector2) -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", U.sbox(CREAM, TEAL, 12, 3))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mk(root, panel, pos, extent)
	var cap := lab(panel, title, 13, CREAM, true)
	cap.size = Vector2(extent.x, 28)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_stylebox_override("normal", U.sbox(TEAL, TEAL, 11, 0))

func result_scroll(root: Control, pos: Vector2, extent: Vector2) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	mk(root, sc, pos, extent)
	return sc

class ResultGraph extends Control:
	var values: Array = []
	func _draw() -> void:
		var baseline := size.y - 5
		draw_line(Vector2(1, baseline), Vector2(size.x - 1, baseline), TEAL, 1.5)
		if values.is_empty():
			return
		var peak := maxi(6, int(values.max()))
		var step := size.x / values.size()
		for i in values.size():
			var width := maxf(1.0, minf(29.0, step * 0.68))
			var height := 2.0 + (baseline - 5.0) * float(values[i]) / peak
			var x := (i + 0.5) * step - width / 2.0
			draw_rect(Rect2(x, baseline - height, width, height), TEAL)
			draw_rect(Rect2(x, baseline - height, width, minf(height, 3.0)), Color(.98,.80,.25))

func refresh_result_analytics() -> void:
	wheel.shots = m.ex.shots
	wheel.queue_redraw()
	pitch_map.spots = m.pitch_spots
	pitch_map.queue_redraw()
	var overs: Array = m.ex.all_overs()
	var totals: Array = m.ex.over_runs()
	var lines := PackedStringArray()
	for i in overs.size():
		lines.append("OVER %d · %d RUNS\n%s" % [i + 1, totals[i], "  ".join(overs[i])])
	result_over.text = "\n\n".join(lines) if not lines.is_empty() else "No deliveries recorded"
	result_graph.values = totals
	result_graph.queue_redraw()
	result_over.get_parent().scroll_vertical = 0
	m.result_stats.get_parent().scroll_vertical = 0


# ---------------------------------------------------------------- per-frame sync
# #161
func boundary_pill(kind: String):
	if bnd_pill == null:
		return
	if is_instance_valid(m.cam_rig) and m.cam_rig.uses_broadcast() and not m.fast:
		bnd_pill.hide()
		bnd_t = 0.0
		return
	bnd_pill.text = kind
	if kind == "SIX":
		bnd_pill.bg = GOLD
		bnd_pill.tc = Color(0.3, 0.15, 0.0)
	else:
		bnd_pill.bg = TEAL_L
		bnd_pill.tc = CREAM
	bnd_pill.visible = true
	bnd_pill.queue_redraw()
	bnd_t = 3.5

# #165
func over_card(ov: int, tokens: Array):
	if oc_pill == null:
		return
	oc_pill.text = "OVER %d:  %s" % [ov, " ".join(tokens)]
	oc_pill.visible = true
	oc_pill.modulate.a = 1.0
	oc_pill.queue_redraw()
	oc_t = 4.0

# #157
func set_vignette(tod: String):
	if vig == null:
		return
	match tod:
		"day": vig.modulate = Color(0.10, 0.14, 0.26, 0.16)
		"golden": vig.modulate = Color(0.28, 0.16, 0.08, 0.22)
		"sunset": vig.modulate = Color(0.30, 0.12, 0.06, 0.26)
		"dusk": vig.modulate = Color(0.13, 0.08, 0.20, 0.15)
		"night": vig.modulate = Color(0.04, 0.06, 0.18, 0.40)
		_: vig.modulate = Color(0.10, 0.12, 0.22, 0.24)

var score_key: Array = []
var rules_button: Btn
var rules_description: Label
var score_updates := 0

func set_hud_pill(p: Pill, value: String):
	if p.text == value: return
	p.text = value
	p.queue_redraw()

func sync_scoreboard(show_hud: bool):
	var fl = m.flow
	var story := _story_session()
	var drill: String = "" if story == null else story.bonus_mode
	var drill_result: bool = not drill.is_empty() and m.state == m.RESULT
	var active_bowl: bool = (m.bowl.active and not m.bowl.challenge) or (drill == "defend" and drill_result)
	var simulated_chase: bool = m.state == m.CHASE or (m.state == m.PAUSED and m.prev_state == m.CHASE)
	var opp := active_bowl or simulated_chase
	var r: int = (m.bowl.r_runs if active_bowl else m.ai_runs) if opp else m.runs
	var w: int = (m.bowl.r_wkts if active_bowl else m.ai_wickets) if opp else m.wickets
	var b: int = (m.bowl.r_balls if active_bowl else m.ai_balls) if opp else m.balls
	var target: int = (m.bowl.target if active_bowl else m.target) if opp else (fl.chase_target if fl.chasing else 0)
	var left: int = maxi(0,m.TOTAL_BALLS-b)
	var historical := ""
	if m.story != null and m.story.is_active():
		historical = str(m.story.level.get("hud_team", ""))
		if drill == "defend": historical = "KES"
		if drill == "survive": historical = "LAN"
	var display_team: String = historical if not historical.is_empty() else ("MON" if opp else TEAMS.get(team_kind(),TEAMS.sun)[0])
	if historical.is_empty() and not fl.cup_match.is_empty():
		var bat_kind: String = fl.cup_match.away if opp else fl.cup_match.home
		if shield_s.kind != bat_kind: set_team(bat_kind)
		display_team = TEAMS.get(bat_kind, TEAMS.sun)[0]
	var simulated_over: bool = m.story != null and m.story.is_simulated_over(b) and target > r and b < m.TOTAL_BALLS and m.state != m.RESULT
	var authentic: bool = m.story != null and m.story.is_authentic_replay()
	var key := [r,w,b,target,left,show_hud,opp,team_kind(),display_team,simulated_over,drill,drill_result,authentic]
	if key == score_key: return
	if not score_key.is_empty():
		if r>score_key[0]: score_pop = 1.0
		if w>score_key[1]: wkt_flash = 1.0
	score_key = key
	score_updates += 1
	var prefer_proxy := preview != "" and not opp
	s_score.text = m.hud_score.text if prefer_proxy else "%d/%d" % [r,w]
	set_hud_pill(s_ov,m.hud_target.text.to_upper() if prefer_proxy else "%d.%d OV" % [floori(b/6.0),b%6])
	s_team.text = display_team
	shield_s.visible = drill.is_empty() and not authentic
	s_target.visible = target > 0 and not drill_result
	if target > 0: set_hud_pill(s_target,"TARGET %d" % target)
	var survival := drill == "survive"
	need_lbl.visible = (target > 0 or survival) and show_hud and not drill_result
	if survival:
		need_lbl.text = "SURVIVE %d LEGAL BALLS" % left
	elif target > 0:
		need_lbl.text = fl.required_text(maxi(0,target-r),left)
		if drill == "defend":
			need_lbl.text = "DEFEND 10  /  %d LEGAL BALLS LEFT" % left
		if simulated_over:
			need_lbl.text = m.story.simulated_over_label() + "\n" + need_lbl.text
	s_live.visible = target == 0 and not opp and drill.is_empty()
	m.chase_ticker.modulate.a = 0.0 if opp and show_hud else 1.0

func _process(delta):
	if m == null:
		return
	if share_gold != null:
		share_gold.visible = m.result_panel != null and m.result_panel.visible and m.tod_name in ["golden", "sunset"]  # #190
	var story := _story_session()
	var is_story := story != null
	if story_ball_switch:
		story_ball_switch.visible = not is_story
	if story_pause_exit and m.pause_panel.visible:
		var pause_label := ("CHALLENGES" if not story.bonus_mode.is_empty() else ("BRACKET" if story.is_authentic_replay() else "MAP")) if is_story else "MENU"
		if story_pause_exit.text != pause_label:
			story_pause_exit.text = pause_label
			story_pause_exit.queue_redraw()
		walls_btn.visible = not is_story
		story_pause_settings.visible = not is_story
		story_pause_rules.visible = is_story
		m.pause_overs.visible = not is_story and not (m.bowl.active and m.bowl.challenge)
		if is_story:
			var needed := maxi(0, int(m.flow.chase_target) - int(m.runs))
			var left := maxi(0, int(m.TOTAL_BALLS) - int(m.balls))
			m.pause_score.text = "%s %d/%d (%s)\n%s" % [s_team.text, m.runs, m.wickets, m.over_text(m.balls), m.flow.required_text(needed, left)]
			if not story.bonus_mode.is_empty(): m.pause_score.text = story.bonus_pause_text()
	var fl = m.flow
	# take over the old flow panels: they stay as logic only, the skin draws the screens
	if fl.panel_setup.visible:
		fl.panel_setup.visible = false
		goto("lobby")
	if fl.panel_toss.visible:
		fl.panel_toss.visible = false
		goto("toss")
	if fl.panel_info.visible:
		fl.panel_info.visible = false
		info_head.text = fl.info_title.text if fl.cup_match else fl.info_title.text.replace("MONSOON STRIKERS", "MIDNIGHT KITES")
		info_head.queue_redraw()
		info_body.text = fl.info_body.text if fl.cup_match else fl.info_body.text.replace("MONSOON STRIKERS", "MIDNIGHT KITES")
		style_info(fl.info_title.text == "PASS THE PHONE")
		goto("info")
	for l in [fl.target_lbl, fl.tip_lbl, fl.prac_lbl, fl.fh_lbl]:
		if l != null:
			l.modulate.a = 0.0
	var in_menu = (cur_screen != "")
	var playing = m.state != 0 and m.state != m.FLOWMENU
	if playing and in_menu and preview == "":
		goto("")
		in_menu = false
	var drill_result: bool = is_story and not story.bonus_mode.is_empty() and m.state == m.RESULT
	var replay_result: bool = is_story and story.is_authentic_replay() and m.state == m.RESULT
	var show_hud = not in_menu and m.state != 0 and not replay_result and not drill_result
	if preview in ["bowl", "tutorial", "hud", "six", "four", "perfect", "runs", "out", "pause", "overcard", "hints"]:
		show_hud = not in_menu
	if m.result_panel.visible:
		show_hud = false
		if is_instance_valid(hint_ov): hint_ov.hide()
		m.hud_timing.modulate.a = 0.0
		m.hud_callout.modulate.a = 0.0
		m.swipe_line.hide()
		m.field_bark.hide()
	# #173: one-time how-to hints on a new player's first match
	if hint_ov == null and (preview == "hints" or (show_hud and m.meta != null and m.meta.stats.get("matches", 0) == 0 and not m.meta.hints_seen and not is_story and not m.bowl.active and m.flow.mode != "practice" and m.balls == 0)):
		build_hints()
	var challenge: bool = m.bowl.active and m.bowl.challenge
	for n in [hud_c, hud_l, hud_r, get_node("top_r")]:
		n.visible = show_hud
	get_node("top_l").visible = show_hud and not challenge
	challenge_pill.visible = show_hud and challenge
	if challenge:
		set_hud_pill(challenge_pill, m.chase_ticker.text)
		m.chase_ticker.modulate.a = 0.0
	else:
		sync_scoreboard(show_hud)
		if show_hud: m.squad_refresh()
	var to_get: int = int(score_key[3])-int(score_key[0]) if score_key.size()>3 else 0
	var near_target := s_target.visible and to_get > 0 and to_get <= 12
	if near_target:
		var pk := 1.0+.07*sin(u_t*7.0)
		s_target.pivot_offset = Vector2(66,18)
		s_target.scale = Vector2(pk,pk)
	elif s_target.scale != Vector2.ONE: s_target.scale = Vector2.ONE
	fh_pill.visible = show_hud and ((fl.fh_lbl != null and fl.fh_lbl.visible) or (m.bowl.active and m.bowl.bowl_free_hit))
	if score_pop > 0.0:
		score_pop = max(0.0, score_pop - delta * 3.0)
		var k = 1.0 + 0.35 * sin(score_pop * PI)
		s_score.pivot_offset = Vector2(26, 16)
		s_score.scale = Vector2(k, k)
	elif s_score.scale != Vector2.ONE:
		s_score.scale = Vector2.ONE
	if wkt_flash > 0.0:
		wkt_flash = max(0.0, wkt_flash - delta * 1.6)
		pill_back.bg = Color(0.06, 0.29, 0.31).lerp(Color(0.78, 0.12, 0.10), wkt_flash)
		pill_back.queue_redraw()
	# #161: boundary pill fades off
	u_t += delta
	if oc_t > 0.0:
		oc_t -= delta
		oc_pill.modulate.a = clamp(oc_t, 0.0, 1.0)
		if oc_t <= 0.0:
			oc_pill.visible = false
	if bnd_t > 0.0:
		bnd_t -= delta
		bnd_pill.modulate.a = clamp(bnd_t, 0.0, 1.0)
		if bnd_t <= 0.0:
			bnd_pill.visible = false
	# timing marker mirrors the old proxy
	var next_marker := clampf((m.tb_marker.offset_left+2.0)/128.0,-1.0,1.0)
	var next_alpha := clampf(m.tb_marker.modulate.a,.35,1.0)
	if not is_equal_approx(timing.marker,next_marker) or not is_equal_approx(timing.marker_a,next_alpha):
		timing.marker = next_marker
		timing.marker_a = next_alpha
		timing.queue_redraw()
	# wagon wheel refresh (#131): redraw once when the result screen opens
	if m.result_panel != null:
		var vis = m.result_panel.visible
		var cup_result: bool = vis and not m.flow.cup_match.is_empty()
		if m.meta.toast != null: m.meta.toast.visible = not cup_result and cur_screen != "tournament"
		var result_action := "BRACKET" if not m.flow.cup_match.is_empty() else "REMATCH"
		if result_primary.text != result_action:
			result_primary.text = result_action
			result_primary.queue_redraw()
		result_left.visible = not cup_result
		result_right.visible = not cup_result
		if vis and not _wheel_was:
			refresh_result_analytics()
		_wheel_was = vis
	# result screen text mirror
	if result_brush != null and m.result_title != null:
		if result_brush.text != m.result_title.text:
			result_brush.text = m.result_title.text
			result_brush.fill = PURPLE if m.result_title.text.begins_with("VICT") else Color(0.62, 0.20, 0.12)
			result_brush.queue_redraw()
	if m.flow.cup_match.is_empty() and m.result_lines.text.contains("Monsoon Strikers"):
		m.result_lines.text = m.result_lines.text.replace("Monsoon Strikers", "Midnight Kites")
	if m.flow.cup_match.is_empty() and m.pause_score.text.contains("Monsoon Strikers"):
		m.pause_score.text = m.pause_score.text.replace("Monsoon Strikers", "Midnight Kites")
	# practice tutorial overlay driven by the real flow logic
	var shot := ""
	var hint_dd: Dictionary = m.hint_delivery()
	var hk: Array = [show_hud,m.state,m.balls,m.aim_idx,m.swipe_ang,m.loft,m.lefty,m.block_mode,hint_dd.get("x_t",0.0),hint_dd.get("h_c",0.0),hint_dd.get("type",""),hint_dd.get("length",""),m.meta.stats.get("matches",0)]
	if hk != hint_key:
		hint_key = hk
		shot = m.first_over_aim_hint() if show_hud else ""
		hint_card.text = "AIM: " + shot
		hint_card.visible = not shot.is_empty()
	var prac = (fl.mode == "practice" and show_hud and not m.bowl.active) or preview == "tutorial"
	if prac:
		var step := 1 if m.balls <= 1 else (2 if m.balls <= 3 else 3)
		var taught := "Swipe when the marker reaches green" if step == 1 else ("Swipe left or right to place the shot" if step == 2 else "Swipe long to loft it for a SIX")
		var guard: bool = m.state == m.BETWEEN or m.state == m.BOWL_RUNUP
		var key := Vector3i(step,fl.prac_shots,fl.prac_best)
		var trainer: bool = not fl.trainer_shot.is_empty()
		var style := "SHOT TRAINER" if trainer else "PRACTICE TUTORIAL"
		var gtxt: String = "%s\n%s" % [fl.trainer_shot,fl.trainer_grade if not fl.trainer_grade.is_empty() else fl.trainer_tip().replace("TAP SWING", "SHORT SWIPE")] if trainer else ("Bat down. Watch for three taps." if guard else taught)
		if tutorial_header.text != style:
			tutorial_header.text = style
			tutorial_header.queue_redraw()
		if tut_bubble.text != gtxt:
			tut_bubble.text = gtxt
			tut_bubble.queue_redraw()
		if practice_hud_key != key or practice_guard != guard:
			practice_hud_key = key
			practice_guard = guard
			tut_step.text = "%d OF %d" % [mini(fl.prac_shots+1,fl.PRACTICE_BALLS),fl.PRACTICE_BALLS] if trainer else "STEP %d OF 3" % step
			tut_step.queue_redraw()
			tut_stats.text = "SHOTS %d/%d\nBEST  %s" % [fl.prac_shots,fl.PRACTICE_BALLS,"-" if fl.prac_best == 0 else str(fl.prac_best)]
	tut_group.visible = prac and show_hud
	score_pill.visible = show_hud and not prac and not challenge
	pause_btn.visible = not prac
	_update_bat_hints(delta, show_hud)
	# finding players sim
	if cur_screen == "finding":
		find_t += delta
		find_found = min(6, 2 + int(find_t / 1.0))
		find_lbl_found.text = "%d/6 PLAYERS FOUND" % find_found
		find_lbl_found.queue_redraw()
		find_lbl_time.text = "00:%02d" % int(find_t)
		find_lbl_time.queue_redraw()
		found_people.n = find_found
		found_people.queue_redraw()
		if find_t > 5.2 and preview != "finding":
			goto("toss")


func _update_bat_hints(delta: float, show_hud: bool):
	var eligible: bool = show_hud and preview == "" and m.batting_gestures_active() and not is_instance_valid(hint_ov)
	if eligible and not bat_hint_seen:
		bat_hint_seen = true
		bat_hint_remaining = 3.2
		var saved := ConfigFile.new()
		saved.set_value("batting", "two_thumb_hint", true)
		saved.save("user://batting-controls.cfg")
	var show_it := eligible and bat_hint_remaining > 0.0
	bat_hint_left.visible = show_it
	bat_hint_right.visible = show_it
	if not show_it: return
	bat_hint_remaining = maxf(0.0, bat_hint_remaining - delta)
	bat_hint_left.position = size * (Vector2(0.34, 0.36) if lefty else Vector2(0.25, 0.78)) - bat_hint_left.size * 0.5
	bat_hint_right.position = size * (Vector2(0.75, 0.78) if lefty else Vector2(0.66, 0.36)) - bat_hint_right.size * 0.5
	bat_hint_left.text = "Swipe to hit" if lefty else "Drag to move"
	bat_hint_right.text = "Drag to move" if lefty else "Swipe to hit"
	bat_hint_left.modulate.a = clampf(bat_hint_remaining / 0.35, 0.0, 1.0)
	bat_hint_right.modulate.a = bat_hint_left.modulate.a
	bat_hint_left.queue_redraw()
	bat_hint_right.queue_redraw()

# ---------------------------------------------------------------- field placement
class FieldMap extends Control:
	var owner_ui = null
	var drag_i := -1
	func world_to_map(w: Vector2) -> Vector2:
		return Vector2((w.x + 19.0) / 38.0 * size.x, (w.y + 19.0) / 28.0 * size.y)
	func map_to_world(p: Vector2) -> Vector2:
		return Vector2(p.x / size.x * 38.0 - 19.0, p.y / size.y * 28.0 - 19.0)
	func _gui_input(e):
		var pressed = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed)
		var released = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed) or (e is InputEventScreenTouch and not e.pressed)
		var motion = e is InputEventMouseMotion or e is InputEventScreenDrag
		if pressed:
			var p = e.position
			var spots = owner_ui.field_spots()
			for i in range(spots.size()):
				if world_to_map(spots[i]).distance_to(p) < 26.0:
					drag_i = i
					break
			accept_event()
		elif released:
			drag_i = -1
			accept_event()
		elif motion and drag_i >= 0:
			owner_ui.apply_field_spot(drag_i, map_to_world(e.position))
			queue_redraw()
			accept_event()
	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.24, 0.20), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.97, 0.92, 0.80, 0.7), false, 2.0)
		# pitch strip
		var pa = world_to_map(Vector2(-1.5, 7.0))
		var pb = world_to_map(Vector2(1.5, -8.6))
		draw_rect(Rect2(pa, pb - pa), Color(0.93, 0.88, 0.72, 0.85), true)
		# keeper (fixed)
		var kp = world_to_map(Vector2(0.15, 8.0))
		draw_circle(kp, 7.0, Color(0.6, 0.6, 0.6))
		# fielders
		var spots = owner_ui.field_spots()
		for i in range(spots.size()):
			var dp = world_to_map(spots[i])
			draw_circle(dp + Vector2(0, 2), 11.0, Color(0, 0, 0, 0.35))
			draw_circle(dp, 11.0, TEAL if i != drag_i else ORANGE)
			draw_arc(dp, 11.0, 0, TAU, 24, CREAM, 2.0, true)
			U.ctext(self, U.F_HEAD, str(i + 1), Rect2(dp.x - 11, dp.y - 9, 22, 18), 13, CREAM, Color(0, 0, 0, 0.5), 2)
			if owner_ui != null and owner_ui.has_method("field_role"):
				var rn = owner_ui.field_role(i)
				if rn != "":
					U.ctext(self, U.F_HEAD, rn, Rect2(dp.x - 30, dp.y + 12, 60, 12), 9, CREAM, Color(0, 0, 0, 0.5), 2)

func field_spots() -> Array:
	var out: Array = []
	if m and m.bowl:
		for h in m.bowl.field_home:
			out.append(Vector2(h.x, h.z))
	return out

func apply_field_spot(i: int, w: Vector2):
	if m and m.bowl:
		m.bowl.set_field_spot(i, w)

var squad_av: Array = []
var squad_ring: ColorRect
var squad_name: Label

var last_squad_key := []

func _story_participants(story: Node) -> Dictionary:
	if story == null or not story.has_method("active_participants"):
		return {}
	var participants: Variant = story.active_participants()
	return participants if participants is Dictionary else {}

func _participant(participants: Dictionary, role: String) -> String:
	var value: Variant = participants.get(role, "")
	return value if value is String and not value.is_empty() else "Not shown"

func squad_update(names: Array, outs: int, you: bool, card: RefCounted = null):
	# batting side lineup: batter index = wickets fallen (last man stays in)
	if squad_av.is_empty() or squad_ring == null:
		return
	var story := _story_session()
	if story != null:
		var participants := _story_participants(story)
		var striker := _participant(participants, "striker")
		var partner := _participant(participants, "partner")
		var key2 := ["story", striker, partner, outs]
		if key2 != last_squad_key:
			last_squad_key = key2
			_story_squad_visible = true
			for i in range(squad_av.size()):
				squad_av[i].visible = i < 2
				squad_av[i].modulate = Color.WHITE
			squad_ring.position = Vector2(12, 44)
			squad_name.text = "%s*  /  %s" % [striker, partner]
		return
	if _story_squad_visible:
		_story_squad_visible = false
		for avatar in squad_av:
			avatar.show()
	var cur = card.striker if card else clampi(outs, 0, squad_av.size() - 1)
	var bits := 0
	for i in range(squad_av.size()):
		if (card.bat[i].out or card.bat[i].retired) if card else i < outs: bits |= 1<<i
	var key := [cur,outs,you,bits]
	if key == last_squad_key: return
	last_squad_key = key
	for i in range(squad_av.size()):
		var unavailable: bool = (bits & (1<<i)) != 0
		squad_av[i].modulate = Color(0.45, 0.45, 0.5, 0.55) if unavailable else Color.WHITE
	squad_ring.position = Vector2(12 + cur * 29, 44)
	# UI pass E178: keep the (YOU) marker on the lineup label (mockup: crown for you)
	var nm = str(names[cur]) + (" (YOU)" if you and not str(names[cur]).contains("(YOU)") else "")  # idempotent: names already carry (YOU) for the player
	squad_name.text = "%s  (%d OUT)" % [nm, outs] if outs > 0 else nm

func toggle_field_panel():
	if field_panel == null:
		return
	field_panel.visible = not field_panel.visible
	if field_panel.visible:
		field_map.queue_redraw()
	m.sfx("tap", -12.0)

func build_field_panel():
	field_panel = Control.new()
	field_panel.visible = false
	field_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	field_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(field_panel)
	var dim = ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.12, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field_panel.add_child(dim)
	var pn = Panel2.new()
	mk(field_panel, pn, Vector2(147, 26), Vector2(560, 428))
	mk_brush(field_panel, "SET FIELD", Vector2(292, -6), Vector2(270, 60), 34, TEAL_D)
	var names = ["ATTACK", "BALANCED", "DEFENSIVE", "BOUNDARY"]
	for i in range(names.size()):
		var b = mk_btn(field_panel, names[i], "teal" if names[i] != "BALANCED" else "orange", "", Vector2(167 + i * 134, 66), Vector2(124, 34), 13)
		var nm = names[i]
		b.pressed.connect(func():
			m.bowl.set_field_preset(nm)
			field_map.queue_redraw()
			m.sfx("tap", -12.0))
	field_map = FieldMap.new()
	field_map.owner_ui = self
	mk(field_panel, field_map, Vector2(177, 112), Vector2(500, 268))
	var hint = lab(field_panel, "Drag a fielder, or tap a preset. They field there every ball.", 13, Color(0.97, 0.92, 0.80, 0.8), false)
	hint.position = Vector2(185, 386)
	hint.size = Vector2(500, 20)
	var rb = mk_btn(field_panel, "RESET", "teal_d", "", Vector2(197, 410), Vector2(120, 36), 15)
	rb.pressed.connect(func():
		m.bowl.reset_field_default()
		m.meta.clear_field()
		field_map.queue_redraw())
	var db = mk_btn(field_panel, "DONE", "orange", "", Vector2(537, 410), Vector2(120, 36), 15)
	db.pressed.connect(func():
		m.meta.save_field(m.bowl.field_home)
		toggle_field_panel())
