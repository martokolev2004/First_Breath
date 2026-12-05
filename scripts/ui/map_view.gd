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
	var u := (p.x + Terrain.HALF) / (2.0 * Terrain.HALF)
	var v := (p.z + Terrain.HALF) / (2.0 * Terrain.HALF)
	return r.position + Vector2(u, v) * r.size


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.035, 0.94))
	var r := _map_rect()
	draw_string(font, Vector2(40, r.position.y - 16), "MAP — SHIP VALLEY", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UITheme.AMBER)
	if main != null and main.world_name == "cave":
		draw_string(font, Vector2(300, r.position.y - 16), "(the cavity is below the valley floor; shown at its entrance)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.DIM)
	draw_texture_rect(_tex, r, false)
	draw_rect(r, UITheme.COPPER, false, 2.0)
	var scale := r.size.x / (2.0 * Terrain.HALF)
	# Trail = discovered paths.
	var trail: Array = GameState.data.get("trail", [])
	for i in range(1, trail.size()):
		var a: Array = trail[i - 1]
		var b: Array = trail[i]
		var pa := _to_map(r, Vector3(float(a[0]), 0, float(a[1])))
		var pb := _to_map(r, Vector3(float(b[0]), 0, float(b[1])))
		if pa.distance_to(pb) < 40.0 * scale:
			draw_line(pa, pb, Color(1.0, 0.85, 0.55, 0.55), 2.0)
	# Chapter 2: planned or laid pipe, and the lake.
	if GameState.has_flag(Mission.CH1):
		var rt: Dictionary = Works.w()["route"]
		var pts := Works.route_points(rt["draft"])
		for i in range(1, pts.size()):
			var col := UITheme.GOOD if (bool(rt["confirmed"]) and i <= int(rt["laid"])) else Color(UITheme.CYAN, 0.7)
			draw_line(_to_map(r, Vector3(pts[i - 1].x, 0, pts[i - 1].y)), _to_map(r, Vector3(pts[i].x, 0, pts[i].y)), col, 2.5)
		if Works.lake() > 1.0:
			var lp := _to_map(r, Vector3(Terrain.BASIN.x, 0, Terrain.BASIN.y))
			draw_circle(lp, 13.0 * scale * clampf(Works.lake() / Works.LAKE_TARGET, 0.3, 1.2), Color(0.3, 0.6, 0.85, 0.8))
			draw_string(font, lp + Vector2(10, 22), "Lake %d m³" % int(Works.lake()), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.CYAN)
	var ch3: bool = GameState.has_flag("ch3_brief")
	if ch3:
		_draw_layer(r, scale, font)
	# Markers.
	for m in Mission.map_markers():
		var pos: Vector3 = m["pos"]
		var kind := str(m["kind"])
		if kind == "offmap":
			var top := Vector2(_to_map(r, Vector3(clampf(pos.x, -100, 100), 0, -Terrain.HALF)).x, r.position.y + 14)
			draw_line(top + Vector2(0, 12), top + Vector2(0, -8), UITheme.AMBER, 2.0)
			draw_line(top + Vector2(0, -8), top + Vector2(-6, 0), UITheme.AMBER, 2.0)
			draw_line(top + Vector2(0, -8), top + Vector2(6, 0), UITheme.AMBER, 2.0)
			draw_string(font, top + Vector2(10, 4), "%s (%d m north)" % [m["label"], int(-pos.z)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.AMBER)
			continue
		var mp := _to_map(r, pos)
		match kind:
			"ship":
				draw_rect(Rect2(mp - Vector2(14, 5), Vector2(28, 10)), UITheme.IVORY)
				draw_string(font, mp + Vector2(16, -6), m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.IVORY)
			"area":
				var rad := float(m.get("radius", 30.0)) * scale
				draw_circle(mp, rad, Color(UITheme.CYAN, 0.12))
				draw_arc(mp, rad, 0, TAU, 40, Color(UITheme.CYAN, 0.8), 1.5)
				draw_string(font, mp + Vector2(-rad, -rad - 6), "%s — approximate" % m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.CYAN)
			"zone":
				var zr := float(m.get("radius", 10.0)) * scale
				draw_circle(mp, zr, Color(1.0, 0.6, 0.2, 0.12))
				for k in 24:
					if k % 2 == 0:
						draw_arc(mp, zr, TAU * k / 24.0, TAU * (k + 1) / 24.0, 4, UITheme.AMBER, 2.0)
				draw_string(font, mp + Vector2(-zr, -zr - 6), str(m["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.AMBER)
			"target":
				draw_circle(mp, 7, UITheme.CYAN)
				draw_arc(mp, 11, 0, TAU, 20, UITheme.CYAN, 2.0)
				draw_string(font, mp + Vector2(14, 5), m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.CYAN)
			"robot":
				draw_rect(Rect2(mp - Vector2(7, 7), Vector2(14, 14)), Color(0.8, 0.62, 0.26))
				draw_rect(Rect2(mp - Vector2(7, 7), Vector2(14, 14)), Color(0, 0, 0), false, 1.5)
				draw_string(font, mp + Vector2(10, 5), m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.75, 0.4))
			"patch":
				var pid := str(m["patch"])
				var pr := float(Habitat.PATCHES[pid]["r"]) * scale * 1.6
				draw_arc(mp, pr, 0, TAU, 24, Color(0.5, 1.0, 0.6, 0.9), 1.5)
				draw_string(font, mp + Vector2(pr + 3, 4), str(m["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 1.0, 0.75))
			"rover":
				draw_rect(Rect2(mp - Vector2(5, 5), Vector2(10, 10)), Color(0.9, 0.9, 0.95))
				draw_rect(Rect2(mp - Vector2(5, 5), Vector2(10, 10)), UITheme.CYAN, false, 1.5)
				draw_string(font, mp + Vector2(8, 5), m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.CYAN)
			"clue":
				draw_rect(Rect2(mp - Vector2(4, 4), Vector2(8, 8)), UITheme.AMBER)
				draw_string(font, mp + Vector2(8, 4), m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.AMBER)
			_:
				draw_circle(mp, 4, UITheme.DIM)
				draw_string(font, mp + Vector2(8, 4), m["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.DIM)
	# Explorer.
	var inside: bool = main != null and main.world_name != "exterior"
	var pp := Vector3(Terrain.RAMP_FOOT)
	var yaw := 0.0
	if main != null and main.player != null and not inside:
		pp = main.player.global_position
		yaw = main.player.rotation.y
	var c := _to_map(r, pp)
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(fwd.y, -fwd.x)
	draw_colored_polygon(PackedVector2Array([c + fwd * 11, c - fwd * 7 + side * 7, c - fwd * 7 - side * 7]), UITheme.AMBER)
	var where := ""
	if inside:
		where = " (in the cavity)" if main.world_name == "cave" else " (inside the ship)"
		if main.world_name == "cave":
			var g := WorldLayout.cave_gap()
			c = _to_map(r, Vector3(g.x, 0, g.y))
	draw_string(font, c + Vector2(12, 16), "E-1" + where, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.AMBER)
	# Legend.
	var lx := r.end.x + 30.0
	var ly := r.position.y + 10.0
	var lines := [
		["LEGEND", UITheme.AMBER],
		["Triangle — E-1 (you)", UITheme.AMBER],
		["White bar — the ship", UITheme.IVORY],
		["Pale line — where you have driven", Color(1.0, 0.85, 0.55)],
		["Blue ring — approximate search area", UITheme.CYAN],
		["Blue dot — located target", UITheme.CYAN],
		["Small squares — clues, bore sites", UITheme.AMBER],
		["Dashed ring — Earth's prospect zone", UITheme.AMBER],
		["Orange square — heavy unit", Color(1.0, 0.75, 0.4)],
		["Blue / green line — planned / laid pipe", UITheme.CYAN],
		["", UITheme.DIM],
		["OBJECTIVE", UITheme.AMBER],
		[str(Mission.objective().get("title", "")), UITheme.IVORY],
		["", UITheme.DIM],
	]
	if ch3:
		lines.append(["LAYERS — keys [1]–[4]", UITheme.AMBER])
		for i in LAYERS.size():
			var on: bool = LAYERS[i][0] == layer
			lines.append(["%s[%d] %s" % ["▶ " if on else "   ", i + 1, LAYERS[i][1]], UITheme.IVORY if on else UITheme.DIM])
		lines.append(["Green rings — survey flags (shore patches)", Color(0.5, 1.0, 0.6)])
		lines.append(["White square — rover", UITheme.CYAN])
		var extra := _layer_notes()
		for t in extra:
			lines.append([t, UITheme.GOOD])
	else:
		lines.append(["Layers (greenery, water, wildlife)", UITheme.DIM])
		lines.append(["come online with later surveys.", UITheme.DIM])
	lines.append(["", UITheme.DIM])
	lines.append(["[M] or [Esc] Close", UITheme.AMBER])
	for l in lines:
		draw_string(font, Vector2(lx, ly), str(l[0]), HORIZONTAL_ALIGNMENT_LEFT, 330, 15, l[1])
		ly += 22.0 if ch3 else 24.0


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
