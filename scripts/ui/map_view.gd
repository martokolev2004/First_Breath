class_name MapView
extends Control
## Rudimentary map: shaded terrain, the explorer's travelled trail (discovered paths),
## known places, and approximate search areas for targets that are not located yet.

var main: Node
var _tex: ImageTexture
## Chapter 3 survey layers: greenery, water, wildlife, compare (first survey vs now).
var layer := "greenery"
const LAYERS := [["greenery", "Greenery"], ["water", "Water"], ["wildlife", "Wildlife"], ["compare", "Compare with first survey"]]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visible = false


func open() -> void:
	if _tex == null:
		_tex = ImageTexture.create_from_image(Terrain.map_image())
	visible = true
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not GameState.has_flag("ch3_brief"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_4:
			layer = str(LAYERS[k - KEY_1][0])
			queue_redraw()
			get_viewport().set_input_as_handled()


func _map_rect() -> Rect2:
	var s := minf(size.x - 380.0, size.y - 120.0)
	return Rect2(Vector2(40, (size.y - s) * 0.5 + 10.0), Vector2(s, s))


func _to_map(r: Rect2, p: Vector3) -> Vector2:
	var u := (p.x - _view.position.x) / _view.size.x
	var v := (p.z - _view.position.y) / _view.size.y
	return r.position + Vector2(u, v) * r.size


## The part of the valley worth showing: everything E-1 knows about plus a margin, as a
## square, so the map is zoomed in on what matters instead of the whole empty plain.
var _view := Rect2(-Terrain.HALF, -Terrain.HALF, 2.0 * Terrain.HALF, 2.0 * Terrain.HALF)


func _fit_view() -> void:
	var pts: Array[Vector2] = [Terrain.SHIP]
	if main != null and main.player != null and main.world_name == "exterior":
		pts.append(Vector2(main.player.global_position.x, main.player.global_position.z))
	for m in Mission.map_markers():
		var pos: Vector3 = m["pos"]
		if str(m["kind"]) == "offmap":
			continue
		if str(m["kind"]) in ["landmark", "clue", "patch"] and not _seen(pos):
			continue
		pts.append(Vector2(pos.x, pos.z))
	var lo := pts[0]
	var hi := pts[0]
	for q in pts:
		lo = lo.min(q)
		hi = hi.max(q)
	var side := clampf(maxf(hi.x - lo.x, hi.y - lo.y) + 40.0, 80.0, 2.0 * Terrain.HALF)
	var c := (lo + hi) * 0.5
	var pos := (c - Vector2(side, side) * 0.5).clamp(Vector2(-Terrain.HALF, -Terrain.HALF), Vector2(Terrain.HALF - side, Terrain.HALF - side))
	_view = Rect2(pos, Vector2(side, side))


## The texture region (in pixels) that matches the view.
func _src(tex: Texture2D) -> Rect2:
	var k := Vector2(tex.get_width(), tex.get_height()) / (2.0 * Terrain.HALF)
	return Rect2((_view.position + Vector2(Terrain.HALF, Terrain.HALF)) * k, _view.size * k)


const FOG := Color(0.035, 0.035, 0.04, 0.62)
var _fog_tex: ImageTexture
var _legend: Array = []  # [kind, text] for the icons actually on the map


## Dark cover over ground E-1 has not seen yet (soft edges from linear filtering).
func _fog_texture() -> ImageTexture:
	var n := GameState.SEEN_N
	var g := GameState.seen_grid()
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			img.set_pixel(i, j, Color(FOG, 0.0) if g[j * n + i] > 0 else FOG)
	if _fog_tex == null:
		_fog_tex = ImageTexture.create_from_image(img)
	else:
		_fog_tex.update(img)
	return _fog_tex


func _seen(p: Vector3) -> bool:
	return GameState.is_seen(p.x, p.z)


## A label on a dark pill so it reads over any ground.
func _tag(font: Font, at: Vector2, text: String, col: Color, fs := 14) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_rect(Rect2(at + Vector2(-4, -fs + 1), Vector2(w + 8, fs + 6)), Color(0.04, 0.04, 0.05, 0.78))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _icon(kind: String, c: Vector2) -> void:
	match kind:
		"you":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(7, 7), c + Vector2(-7, 7)]), UITheme.AMBER)
		"ship":
			draw_rect(Rect2(c - Vector2(13, 5), Vector2(26, 10)), UITheme.IVORY)
			draw_colored_polygon(PackedVector2Array([c + Vector2(13, -5), c + Vector2(19, 0), c + Vector2(13, 5)]), UITheme.IVORY)
		"target":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0)]), UITheme.CYAN)
			draw_arc(c, 12, 0, TAU, 20, UITheme.CYAN, 1.5)
		"landmark":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 6), c + Vector2(-2, -7), c + Vector2(2, -1), c + Vector2(5, -5), c + Vector2(10, 6)]), Color(0.85, 0.7, 0.55))
		"clue":
			draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), UITheme.AMBER)
			draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color.BLACK, false, 1.0)
		"robot":
			draw_rect(Rect2(c - Vector2(8, 6), Vector2(16, 12)), Color(0.85, 0.62, 0.26))
			draw_rect(Rect2(c - Vector2(8, 6), Vector2(16, 12)), Color.BLACK, false, 1.5)
		"rover":
			draw_circle(c, 6, Color(0.92, 0.92, 0.96))
			draw_arc(c, 6, 0, TAU, 16, UITheme.CYAN, 2.0)
		"patch":
			draw_circle(c, 6, Color(0.3, 0.8, 0.4))
			draw_arc(c, 6, 0, TAU, 16, Color(0.1, 0.3, 0.12), 1.5)
		"area":
			draw_arc(c, 9, 0, TAU, 20, UITheme.CYAN, 1.5)
			draw_circle(c, 9, Color(UITheme.CYAN, 0.15))
		"zone":
			for k in 12:
				if k % 2 == 0:
					draw_arc(c, 9, TAU * k / 12.0, TAU * (k + 1) / 12.0, 4, UITheme.AMBER, 2.0)
		"trail":
			draw_line(c - Vector2(10, 0), c + Vector2(10, 0), Color(1.0, 0.85, 0.55, 0.7), 2.0)
		"pipe":
			draw_line(c - Vector2(10, 0), c + Vector2(10, 0), Color(0.35, 0.75, 1.0), 4.0)
		"lake":
			draw_circle(c, 7, Color(0.3, 0.6, 0.85, 0.9))
		"crate":
			draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), Color(0.75, 0.55, 0.3))
			draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), Color(0.2, 0.12, 0.05), false, 1.5)
			draw_string(ThemeDB.fallback_font, c + Vector2(-3, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.15, 0.08, 0.03))
		"goal":
			draw_arc(c, 9, 0, TAU, 20, Color(1.0, 0.85, 0.3), 3.0)
		"fog":
			draw_rect(Rect2(c - Vector2(9, 7), Vector2(18, 14)), FOG)
			draw_rect(Rect2(c - Vector2(9, 7), Vector2(18, 14)), UITheme.DIM, false, 1.0)


func _note(kind: String, text: String) -> void:
	for l in _legend:
		if l[0] == kind:
			return
	_legend.append([kind, text])


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()  # the goal ring pulses


## Where the current objective is, in valley coordinates (inside the ship or in the
## cavity counts as the ship or the cave mouth), or null when it has no place.
func _goal() -> Variant:
	var obj := Mission.objective()
	if not obj.has("target"):
		return null
	match str(obj.get("scene", "")):
		"exterior":
			return obj["target"]
		"cave":
			var g := WorldLayout.cave_gap()
			return Vector3(g.x, 0, g.y)
		"interior":
			return Vector3(Terrain.SHIP.x, 0, Terrain.SHIP.y)
	return null


func _draw() -> void:
	var font := ThemeDB.fallback_font
	_legend = []
	_t = Time.get_ticks_msec() / 1000.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.035, 0.94))
	var r := _map_rect()
	draw_string(font, Vector2(40, r.position.y - 16), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UITheme.AMBER)
	_fit_view()
	# Plain sand with the relief only faintly underneath, so the icons stand out.
	draw_rect(r, Color(0.58, 0.42, 0.31))
	draw_texture_rect_region(_tex, r, _src(_tex), Color(1, 1, 1, 0.28))
	var scale := r.size.x / _view.size.x
	# Where E-1 has driven: a thin pale line.
	var trail: Array = GameState.data.get("trail", [])
	for i in range(1, trail.size()):
		var ta: Array = trail[i - 1]
		var tb: Array = trail[i]
		var pa := _to_map(r, Vector3(float(ta[0]), 0, float(ta[1])))
		var pb := _to_map(r, Vector3(float(tb[0]), 0, float(tb[1])))
		if pa.distance_to(pb) < 40.0 * scale:
			draw_line(pa, pb, Color(1.0, 0.92, 0.75, 0.35), 1.5)
	var tags := []  # [position, text, colour, size]
	if GameState.has_flag(Mission.CH1):
		var rt: Dictionary = Works.w()["route"]
		var pts := Works.route_points(rt["draft"])
		for i in range(1, pts.size()):
			var col := Color(0.35, 0.75, 1.0) if (bool(rt["confirmed"]) and i <= int(rt["laid"])) else Color(0.35, 0.75, 1.0, 0.45)
			draw_line(_to_map(r, Vector3(pts[i - 1].x, 0, pts[i - 1].y)), _to_map(r, Vector3(pts[i].x, 0, pts[i].y)), col, 4.0)
		if pts.size() > 1:
			_note("pipe", "Water pipe")
		if Works.lake() > 1.0:
			var lp := _to_map(r, Vector3(Terrain.BASIN.x, 0, Terrain.BASIN.y))
			var lr := 13.0 * scale * clampf(Works.lake() / Works.LAKE_TARGET, 0.3, 1.2)
			draw_circle(lp, lr, Color(0.25, 0.55, 0.9))
			draw_arc(lp, lr, 0, TAU, 32, Color(0.8, 0.93, 1.0), 2.0)
			tags.append([lp + Vector2(-18, 5), "LAKE", Color(0.85, 0.95, 1.0), 15])
			_note("lake", "Lake (%d m³)" % int(Works.lake()))
		if Chapter5.lake2() > 1.0:
			var ch := [Chapter5.GATE, Chapter5.CHANNEL_END]
			draw_line(_to_map(r, Vector3(ch[0].x, 0, ch[0].y)), _to_map(r, Vector3(ch[1].x, 0, ch[1].y)), Color(0.35, 0.65, 0.95), 3.0)
			var lp2 := _to_map(r, Vector3(Chapter5.LOWER.x, 0, Chapter5.LOWER.y))
			var lr2 := maxf(Chapter5.lake2_radius(), 2.0) * scale
			draw_circle(lp2, lr2, Color(0.25, 0.55, 0.9))
			draw_arc(lp2, lr2, 0, TAU, 32, Color(0.8, 0.93, 1.0), 2.0)
			_note("lake", "Lakes (%d m³ and %d m³)" % [int(Works.lake()), int(Chapter5.lake2())])
	var ch3: bool = GameState.has_flag("ch3_brief")
	if ch3:
		_draw_layer(r, scale, font)
	draw_rect(r, UITheme.COPPER, false, 2.0)
	# Places. Only the main ones get a name; the rest are explained by the legend.
	for m in Mission.map_markers():
		var pos: Vector3 = m["pos"]
		var kind := str(m["kind"])
		var label := str(m["label"])
		if kind in ["landmark", "clue", "patch"] and not _seen(pos):
			continue  # only what E-1 has actually seen
		if kind == "offmap":
			var top := Vector2(_to_map(r, Vector3(clampf(pos.x, _view.position.x + 10.0, _view.end.x - 30.0), 0, 0)).x, r.position.y + 14)
			draw_line(top + Vector2(0, 12), top + Vector2(0, -8), UITheme.IVORY, 2.0)
			draw_line(top + Vector2(0, -8), top + Vector2(-6, 0), UITheme.IVORY, 2.0)
			draw_line(top + Vector2(0, -8), top + Vector2(6, 0), UITheme.IVORY, 2.0)
			tags.append([top + Vector2(12, 6), "%s (north)" % label, UITheme.IVORY, 14])
			continue
		var mp := _to_map(r, pos)
		if not r.grow(-4.0).has_point(mp):
			continue
		match kind:
			"ship":
				_icon("ship", mp)
				tags.append([mp + Vector2(24, 6), "SHIP", UITheme.IVORY, 17])
				_note("ship", "Ship (home)")
			"area":
				if label.begins_with("Crate"):
					_icon("crate", mp)
					_note("crate", "Lost crate (about here)")
				else:
					var rad := float(m.get("radius", 30.0)) * scale
					_dashed_circle(mp, rad, UITheme.CYAN)
					tags.append([mp + Vector2(-rad * 0.5, -rad - 6), label, UITheme.CYAN, 15])
					_note("area", "Search somewhere here")
			"zone":
				var zr := float(m.get("radius", 10.0)) * scale
				_dashed_circle(mp, zr, UITheme.AMBER)
				tags.append([mp + Vector2(-zr * 0.5, -zr - 6), label, UITheme.AMBER, 15])
				_note("zone", "Work zone")
			"target":
				_icon("target", mp)
				tags.append([mp + Vector2(15, 5), label, Color(0.8, 0.97, 1.0), 15])
				_note("target", "Known place")
			"robot":
				_icon("robot", mp)
				_note("robot", "Heavy unit")
			"patch":
				_icon("patch", mp)
				_note("patch", "Plant bed")
			"rover":
				_icon("rover", mp)
				_note("rover", "Rover R-2")
			"clue":
				_icon("clue", mp)
				tags.append([mp + Vector2(9, 4), label, UITheme.AMBER, 14])
				_note("clue", "Find")
			_:
				_icon("landmark", mp)
				tags.append([mp + Vector2(12, 5), label, Color(0.96, 0.9, 0.8), 14])
				_note("landmark", "Landmark")
	# E-1.
	var inside: bool = main != null and main.world_name != "exterior"
	var pp := Vector3(Terrain.RAMP_FOOT)
	var yaw := 0.0
	if main != null and main.player != null and not inside:
		pp = main.player.global_position
		yaw = main.player.rotation.y
	var c := _to_map(r, pp)
	if inside and main.world_name == "cave":
		var g := WorldLayout.cave_gap()
		c = _to_map(r, Vector3(g.x, 0, g.y))
	# The goal: a pulsing gold ring and a dashed line from E-1 to it.
	var goal: Variant = _goal()
	if goal != null:
		var gp := _to_map(r, goal as Vector3)
		gp = gp.clamp(r.position + Vector2(10, 10), r.end - Vector2(10, 10))
		if gp.distance_to(c) > 20.0:
			var d := (gp - c).normalized()
			var n := int(c.distance_to(gp) / 12.0)
			for k in n:
				if k % 2 == 0:
					draw_line(c + d * (k * 12.0), c + d * minf((k + 1) * 12.0, c.distance_to(gp)), Color(1.0, 0.85, 0.3, 0.85), 2.5)
		var pulse := 14.0 + 4.0 * sin(_t * 4.0)
		draw_arc(gp, pulse, 0, TAU, 32, Color(1.0, 0.85, 0.3), 3.0)
		draw_arc(gp, pulse + 6.0, 0, TAU, 32, Color(1.0, 0.85, 0.3, 0.35), 2.0)
		tags.append([gp + Vector2(-20, -pulse - 10), "GOAL", Color(1.0, 0.88, 0.35), 17])
		_note("goal", "Your goal now")
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(fwd.y, -fwd.x)
	draw_circle(c, 15, Color(0, 0, 0, 0.35))
	draw_colored_polygon(PackedVector2Array([c + fwd * 13, c - fwd * 8 + side * 8, c - fwd * 8 - side * 8]), UITheme.AMBER)
	var where := ""
	if inside:
		where = " (in the cave)" if main.world_name == "cave" else " (in the ship)"
	tags.push_front([c + Vector2(16, 20), "YOU" + where, UITheme.AMBER, 17])
	# Labels on dark pills, nudged so no two overlap.
	var placed: Array[Rect2] = []
	for t in tags:
		var text := str(t[1])
		var fs := int(t[3])
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
		var at: Vector2 = t[0]
		for dy: float in [0.0, 20.0, -20.0, 40.0, -40.0, 60.0, -60.0]:
			var rect := Rect2(at + Vector2(-4, dy - fs), Vector2(w, fs + 6))
			var free := true
			for q in placed:
				if q.intersects(rect):
					free = false
					break
			if free:
				at.y += dy
				placed.append(rect)
				break
		_tag(font, at, text, t[2], fs)
	# North arrow and scale bar.
	var na := r.position + Vector2(r.size.x - 26, 34)
	draw_colored_polygon(PackedVector2Array([na + Vector2(0, -16), na + Vector2(7, 4), na + Vector2(-7, 4)]), UITheme.IVORY)
	draw_string(font, na + Vector2(-5, 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.IVORY)
	var sb := Vector2(r.position.x + 14, r.end.y - 16)
	var bar := 20.0 if _view.size.x < 120.0 else 50.0
	draw_line(sb, sb + Vector2(bar * scale, 0), UITheme.IVORY, 3.0)
	draw_string(font, sb + Vector2(bar * scale + 8, 5), "%d m" % int(bar), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.IVORY)
	# Side panel: the goal first, then what the icons mean.
	var lx := r.end.x + 30.0
	var ly := r.position.y + 10.0
	draw_string(font, Vector2(lx, ly), "GOAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.AMBER)
	ly += 24.0
	draw_string(font, Vector2(lx, ly), str(Mission.objective().get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 330, 17, Color(1.0, 0.88, 0.35))
	ly += 38.0
	var legend := [["you", "You (E-1)"]] + _legend
	for l in legend:
		_icon(str(l[0]), Vector2(lx + 12, ly - 5))
		draw_string(font, Vector2(lx + 42, ly), str(l[1]), HORIZONTAL_ALIGNMENT_LEFT, 300, 15, UITheme.IVORY)
		ly += 24.0
	ly += 10.0
	if ch3:
		var row := ""
		for i in LAYERS.size():
			if LAYERS[i][0] == layer:
				row = "Showing: %s" % LAYERS[i][1]
		draw_string(font, Vector2(lx, ly), row, HORIZONTAL_ALIGNMENT_LEFT, 330, 15, UITheme.GOOD)
		ly += 21.0
		for t in _layer_notes():
			draw_string(font, Vector2(lx, ly), str(t), HORIZONTAL_ALIGNMENT_LEFT, 330, 14, UITheme.DIM)
			ly += 20.0
		draw_string(font, Vector2(lx, ly), "[1]–[4] change view", HORIZONTAL_ALIGNMENT_LEFT, 330, 14, UITheme.DIM)
		ly += 30.0
	draw_string(font, Vector2(lx, ly), "[M] or [Esc] Close", HORIZONTAL_ALIGNMENT_LEFT, 330, 15, UITheme.AMBER)


var _t := 0.0


func _dashed_circle(c: Vector2, rad: float, col: Color) -> void:
	draw_circle(c, rad, Color(col, 0.1))
	for k in 24:
		if k % 2 == 0:
			draw_arc(c, rad, TAU * k / 24.0, TAU * (k + 1) / 24.0, 4, col, 2.0)


func _draw_layer(r: Rect2, scale: float, font: Font) -> void:
	match layer:
		"greenery", "compare":
			var sv: Dictionary = Habitat.h()["survey"]
			for p in Habitat.PATCH_ORDER:
				var mp := _to_map(r, Vector3(Habitat.patch_pos(p).x, 0, Habitat.patch_pos(p).y))
				var pr := float(Habitat.PATCHES[p]["r"]) * scale * 1.6
				var c := Habitat.total_cov(p)
				if layer == "compare" and not sv.is_empty():
					var before := 0.0
					var bc: Dictionary = (sv["cov"] as Dictionary).get(p, {})
					for k in bc:
						before += float(bc[k])
					draw_circle(mp, pr * clampf(sqrt(before), 0.0, 1.0), Color(0.9, 0.8, 0.4, 0.5))
					if c > before + 0.005:
						draw_arc(mp, pr * clampf(sqrt(c), 0.15, 1.0), 0, TAU, 24, Color(0.4, 1.0, 0.5), 2.5)
				else:
					if c > 0.005:
						draw_circle(mp, pr * clampf(sqrt(c), 0.2, 1.0), Color(0.3, 0.85, 0.4, 0.35 + 0.5 * c))
					for k in Habitat.plants_in(p):
						var st := str(Habitat.plants_in(p)[k]["state"])
						if st in ["dry", "stressed"]:
							draw_arc(mp, pr + 3, 0, TAU, 20, UITheme.WARN, 2.0)
			# Wild plots between and round the patches.
			for pl: Dictionary in Wild.plots():
				var wp := _to_map(r, Vector3(float(pl["x"]), 0, float(pl["z"])))
				var wc := float(pl["cov"])
				var col := Color(0.55, 0.9, 0.85, 0.4 + 0.5 * wc) if Wild.aquatic(str(pl["k"])) else Color(0.3, 0.85, 0.4, 0.3 + 0.5 * wc)
				draw_circle(wp, maxf(Wild.PLOT_R * scale * 1.6 * sqrt(wc), 1.5), col)
		"water":
			for p in Habitat.PATCH_ORDER:
				var mp := _to_map(r, Vector3(Habitat.patch_pos(p).x, 0, Habitat.patch_pos(p).y))
				var pr := float(Habitat.PATCHES[p]["r"]) * scale * 1.6
				var mo := Habitat.moisture(p)
				draw_circle(mp, pr, Color(0.25, 0.55, 1.0, 0.15 + 0.6 * mo))
				draw_string(font, mp + Vector2(-10, pr + 12), "%.2f" % mo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.CYAN)
				if Habitat.has_branch(p):
					var mf := _to_map(r, Vector3(Habitat.MANIFOLD.x, 0, Habitat.MANIFOLD.y))
					var ratio := Habitat.supply_ratio(p)
					var col := Color(0.4, 0.8, 1.0) if ratio > 0.95 else (UITheme.WARN if ratio < 0.5 else Color(1.0, 0.85, 0.3))
					draw_line(mf, mp, col, 2.0)
					draw_string(font, (mf + mp) * 0.5, "%d%%" % int(round(ratio * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		"wildlife":
			var lp := _to_map(r, Vector3(Terrain.BASIN.x, 0, Terrain.BASIN.y))
			draw_string(font, lp + Vector2(-90, -40), "No animal life detected.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM)


func _layer_notes() -> Array:
	var out := []
	match layer:
		"greenery":
			out.append("Filled green — plant cover")
			out.append("Red ring — dry or stressed")
			out.append("Shore greenery: %.0f m² in %d patches" % [Habitat.greenery_area(), Habitat.living_patches()])
		"water":
			out.append("Blue — ground moisture (0–1)")
			out.append("Lines — drip branches, % of demand met")
			out.append(("Manifold: %.1f of %.1f L/min asked" % [Habitat.total_demand(), Habitat.CAPACITY]) if bool(Habitat.h()["manifold"]) else "No drip manifold yet")
		"wildlife":
			out.append("No animals, insects or burrows found yet.")
			out.append("This layer fills in when there is something to see.")
		"compare":
			out.append("Yellow — first survey")
			out.append("Green ring — growth since")
			var sv: Dictionary = Habitat.h()["survey"]
			var cl := Habitat.compare_lines(sv)
			for i in mini(cl.size(), 2):
				out.append(str(cl[i]))
	return out
