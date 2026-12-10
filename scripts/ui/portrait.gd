class_name Portrait
extends Control
## A drawn "video feed" of one person on the comms channel: VESTA's core, E-1's head,
## or one of the Meridian crew. The mouth (or core) moves while `speaking` is on.
## Each person has a different face, colour and shape, so who is talking is clear
## even with colour vision differences.

const PEOPLE := {
	"VESTA": {"name": "VESTA", "role": "Ship computer", "where": "HALCYON-3", "color": Color(0.55, 0.92, 1.0)},
	"E-1": {"name": "E-1", "role": "Explorer unit (you)", "where": "ON SITE", "color": Color(1.0, 0.76, 0.35)},
	"VOSS": {"name": "Dr. Amara Voss", "role": "Systems engineer", "where": "MERIDIAN · MISSION DECK", "color": Color(0.96, 0.6, 0.86)},
	"ODUYA": {"name": "Dr. Tomas Oduya", "role": "Hydrologist", "where": "MERIDIAN · MISSION DECK", "color": Color(0.55, 1.0, 0.65)},
	"SATO": {"name": "Dr. Mei Sato", "role": "Botanist", "where": "MERIDIAN · BOTANY LAB", "color": Color(0.75, 0.95, 0.35)},
}

var who := "VESTA"
var speaking := false
var big := false
var _t := 0.0
var _blink := 0.0


static func info(id: String) -> Dictionary:
	return PEOPLE.get(id, {"name": id, "role": "", "where": "", "color": Color(0.9, 0.9, 0.9)})


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_t = randf() * 10.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_blink -= delta
	if _blink < -0.15:
		_blink = randf_range(2.0, 4.5)
	queue_redraw()


func _talk() -> float:
	if not speaking or Settings.reduced_motion:
		return 0.0
	return clampf(0.5 + 0.5 * sin(_t * 17.0) * sin(_t * 6.3 + 1.0), 0.0, 1.0)


func _draw() -> void:
	var s := size
	var c: Color = info(who)["color"]
	# Feed background: dark tint of the person's colour with a soft studio gradient.
	draw_rect(Rect2(Vector2.ZERO, s), c.darkened(0.86))
	for i in 6:
		var k := float(i) / 6.0
		draw_rect(Rect2(Vector2(0, s.y * k), Vector2(s.x, s.y / 6.0)), Color(c.r, c.g, c.b, 0.05 * (1.0 - k)))
	match who:
		"VESTA":
			_draw_vesta(s, c)
		"E-1":
			_draw_e1(s, c)
		"VOSS":
			_draw_person(s, Color(0.86, 0.69, 0.57), Color(0.42, 0.16, 0.12), Color(0.22, 0.34, 0.42), true, false)
		"ODUYA":
			_draw_person(s, Color(0.43, 0.29, 0.2), Color(0.08, 0.07, 0.07), Color(0.34, 0.38, 0.24), false, true)
		_:
			_draw_person(s, Color(0.7, 0.6, 0.5), Color(0.2, 0.2, 0.2), Color(0.3, 0.3, 0.3), false, false)
	# Speaking: a waveform strip along the bottom of a big feed.
	if big:
		var n := 36
		var bw := s.x / float(n)
		for i in n:
			var a := 0.08
			if speaking and not Settings.reduced_motion:
				a = 0.1 + 0.9 * absf(sin(_t * 9.0 + i * 0.7) * sin(_t * 3.1 + i * 0.23))
			var hgt := s.y * 0.1 * a
			draw_rect(Rect2(Vector2(i * bw + 1, s.y - hgt - 4), Vector2(bw - 2, hgt)), Color(c.r, c.g, c.b, 0.75))
	# Scanlines and a vignette edge so it reads as a video feed.
	var step := 3.0 if big else 2.0
	var y := 0.0
	while y < s.y:
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(0, 0, 0, 0.13), 1.0)
		y += step
	var roll := fmod(_t * 40.0, s.y + 40.0) - 20.0
	draw_rect(Rect2(Vector2(0, roll), Vector2(s.x, 10)), Color(1, 1, 1, 0.03))
	draw_rect(Rect2(Vector2.ZERO, s), Color(c.r, c.g, c.b, 0.9 if speaking else 0.25), false, 3.0 if speaking else 1.0)


func _draw_person(s: Vector2, skin: Color, hair: Color, cloth: Color, female: bool, beard: bool) -> void:
	var cx := s.x * 0.5
	var head_r := s.y * 0.19
	var hy := s.y * 0.44 + sin(_t * 1.3) * s.y * 0.004
	# Shoulders and collar.
	draw_circle(Vector2(cx, s.y * 1.12), s.y * 0.45, cloth)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - head_r * 0.45, s.y * 0.7), Vector2(cx + head_r * 0.45, s.y * 0.7), Vector2(cx, s.y * 0.82)]), skin.darkened(0.1))
	draw_rect(Rect2(Vector2(cx - head_r * 0.35, hy + head_r * 0.6), Vector2(head_r * 0.7, head_r * 0.7)), skin.darkened(0.12))
	# Hair behind the head.
	if female:
		draw_circle(Vector2(cx, hy - head_r * 0.15), head_r * 1.12, hair)
		draw_circle(Vector2(cx + head_r * 0.2, hy - head_r * 1.15), head_r * 0.42, hair)
		draw_rect(Rect2(Vector2(cx - head_r * 1.1, hy - head_r * 0.2), Vector2(head_r * 2.2, head_r * 1.2)), hair)
	draw_circle(Vector2(cx, hy), head_r, skin)
	if not female:
		draw_arc(Vector2(cx, hy - head_r * 0.08), head_r * 0.98, PI * 1.05, PI * 1.95, 24, hair, head_r * 0.32)
	if beard:
		draw_arc(Vector2(cx, hy + head_r * 0.1), head_r * 0.82, PI * 0.12, PI * 0.88, 20, hair, head_r * 0.38)
	# Eyes (blinking), brows and glasses.
	var ey := hy - head_r * 0.08
	var eh := 0.6 if _blink < 0.0 else head_r * 0.12
	for sx in [-1.0, 1.0]:
		var ex: float = cx + sx * head_r * 0.38
		draw_rect(Rect2(Vector2(ex - head_r * 0.09, ey - eh * 0.5), Vector2(head_r * 0.18, eh)), Color(0.08, 0.06, 0.06))
		draw_line(Vector2(ex - head_r * 0.16, ey - head_r * 0.26), Vector2(ex + head_r * 0.16, ey - head_r * 0.3), hair, maxf(1.0, head_r * 0.07))
		if beard:
			draw_rect(Rect2(Vector2(ex - head_r * 0.25, ey - head_r * 0.18), Vector2(head_r * 0.5, head_r * 0.36)), Color(0.85, 0.85, 0.8), false, maxf(1.0, head_r * 0.05))
	# Mouth moves with speech.
	var mw := head_r * 0.42
	var mh := maxf(1.5, head_r * (0.05 + 0.22 * _talk()))
	var my := hy + head_r * 0.45
	draw_rect(Rect2(Vector2(cx - mw * 0.5, my - mh * 0.5), Vector2(mw, mh)), Color(0.3, 0.08, 0.08) if beard else Color(0.55, 0.18, 0.2))
	# Voss wears a headset.
	if female:
		var hc := Color(0.15, 0.15, 0.17)
		draw_arc(Vector2(cx, hy), head_r * 1.08, PI * 1.05, PI * 1.95, 20, hc, maxf(2.0, head_r * 0.08))
		draw_circle(Vector2(cx - head_r * 1.0, hy), head_r * 0.2, hc)
		draw_line(Vector2(cx - head_r * 1.0, hy), Vector2(cx - head_r * 0.35, my + head_r * 0.05), hc, maxf(1.5, head_r * 0.05))


## Mei Sato: short black bob with a fringe, a green lab coat collar, and a sprig
## clipped to her collar.
func _draw_sato(s: Vector2) -> void:
	var skin := Color(0.93, 0.8, 0.66)
	var hair := Color(0.06, 0.05, 0.06)
	var cx := s.x * 0.5
	var head_r := s.y * 0.19
	var hy := s.y * 0.44 + sin(_t * 1.1) * s.y * 0.004
	draw_circle(Vector2(cx, s.y * 1.12), s.y * 0.45, Color(0.9, 0.92, 0.88))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - head_r * 0.6, s.y * 0.7), Vector2(cx + head_r * 0.6, s.y * 0.7), Vector2(cx, s.y * 0.9)]), Color(0.35, 0.55, 0.3))
	draw_rect(Rect2(Vector2(cx - head_r * 0.35, hy + head_r * 0.6), Vector2(head_r * 0.7, head_r * 0.7)), skin.darkened(0.12))
	# Bob: wide behind the head, cut level at the jaw.
	draw_circle(Vector2(cx, hy - head_r * 0.05), head_r * 1.15, hair)
	draw_rect(Rect2(Vector2(cx - head_r * 1.15, hy - head_r * 0.1), Vector2(head_r * 2.3, head_r * 0.95)), hair)
	draw_circle(Vector2(cx, hy + head_r * 0.05), head_r * 0.95, skin)
	# Fringe.
	draw_rect(Rect2(Vector2(cx - head_r * 0.95, hy - head_r * 0.95), Vector2(head_r * 1.9, head_r * 0.55)), hair)
	var ey := hy + head_r * 0.0
	var eh := 0.6 if _blink < 0.0 else head_r * 0.1
	for sx in [-1.0, 1.0]:
		var ex: float = cx + sx * head_r * 0.36
		draw_rect(Rect2(Vector2(ex - head_r * 0.1, ey - eh * 0.5), Vector2(head_r * 0.2, eh)), Color(0.08, 0.06, 0.06))
	var mw := head_r * 0.36
	var mh := maxf(1.5, head_r * (0.05 + 0.2 * _talk()))
	draw_rect(Rect2(Vector2(cx - mw * 0.5, hy + head_r * 0.5 - mh * 0.5), Vector2(mw, mh)), Color(0.62, 0.25, 0.28))
	# A sprig on the collar.
	var sp := Vector2(cx + head_r * 1.1, s.y * 0.82)
	draw_line(sp, sp + Vector2(0, -head_r * 0.5), Color(0.3, 0.6, 0.3), 2.0)
	for k in 3:
		draw_circle(sp + Vector2((-1 if k % 2 == 0 else 1) * head_r * 0.12, -head_r * (0.15 + k * 0.14)), head_r * 0.09, Color(0.45, 0.8, 0.4))


func _draw_vesta(s: Vector2, c: Color) -> void:
	var ctr := s * 0.5
	var r := minf(s.x, s.y) * 0.32
	var pulse := _talk()
	for i in 4:
		var rr := r * (1.0 - i * 0.2)
		draw_arc(ctr, rr, _t * (0.4 + i * 0.3) * (1 if i % 2 == 0 else -1), _t * (0.4 + i * 0.3) * (1 if i % 2 == 0 else -1) + TAU * 0.78, 40, Color(c.r, c.g, c.b, 0.35 + 0.15 * i), maxf(1.5, r * 0.05))
	draw_circle(ctr, r * (0.22 + 0.08 * pulse), Color(c.r, c.g, c.b, 0.35))
	draw_circle(ctr, r * (0.13 + 0.05 * pulse), c.lightened(0.4))
	for k in 12:
		var a := TAU * k / 12.0
		draw_line(ctr + Vector2(cos(a), sin(a)) * r * 1.08, ctr + Vector2(cos(a), sin(a)) * r * 1.18, Color(c.r, c.g, c.b, 0.5), 2.0)


func _draw_e1(s: Vector2, c: Color) -> void:
	var cx := s.x * 0.5
	var hy := s.y * 0.48 + sin(_t * 2.0) * s.y * 0.006
	var w := s.y * 0.62
	var h := s.y * 0.4
	var body := Color(0.88, 0.85, 0.78)
	# Neck, head shell, visor band.
	draw_rect(Rect2(Vector2(cx - w * 0.12, hy + h * 0.45), Vector2(w * 0.24, s.y)), Color(0.35, 0.33, 0.32))
	draw_rect(Rect2(Vector2(cx - w * 0.5, hy - h * 0.5), Vector2(w, h)), body)
	draw_rect(Rect2(Vector2(cx - w * 0.5, hy - h * 0.5), Vector2(w, h * 0.14)), c)
	draw_rect(Rect2(Vector2(cx - w * 0.44, hy - h * 0.25), Vector2(w * 0.88, h * 0.62)), Color(0.1, 0.1, 0.12))
	# Two lenses: left focused, right "curious" and larger. They glow brighter when talking.
	var glow := 0.55 + 0.45 * _talk()
	var shut := _blink < 0.0
	for side in [[-0.2, 0.12], [0.2, 0.16]]:
		var lp := Vector2(cx + w * float(side[0]), hy + h * 0.05)
		var lr: float = h * float(side[1])
		draw_circle(lp, lr * 1.25, Color(0.25, 0.25, 0.28))
		if shut:
			draw_line(lp - Vector2(lr, 0), lp + Vector2(lr, 0), c, 3.0)
		else:
			draw_circle(lp, lr, Color(c.r, c.g, c.b, glow))
			draw_circle(lp - Vector2(lr * 0.3, lr * 0.3), lr * 0.28, Color(1, 1, 1, 0.7))
	# Antenna.
	draw_line(Vector2(cx + w * 0.3, hy - h * 0.5), Vector2(cx + w * 0.38, hy - h * 0.95), Color(0.4, 0.4, 0.42), 3.0)
	draw_circle(Vector2(cx + w * 0.38, hy - h * 0.95), h * 0.05, c)
