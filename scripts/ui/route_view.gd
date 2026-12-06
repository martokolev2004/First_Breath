class_name RouteView
extends Control
## Construction view [B]: plan the supply pipe on the map. The intake at the ravine
## mouth is fixed; left-click places anchors toward the basin, right-click or
## [Backspace] removes the last one. Each segment and anchor is checked against the
## same terrain and rocks the valley is built from, and every problem is written out
## (not shown by colour alone). Confirming queues the pipe fabrication and the install.

const REGION := Rect2(-74.0, -40.0, 116.0, 116.0)

var main: Node
var _tex: ImageTexture
var _hover: Variant = null
var _side: VBoxContainer
var _stats: RichTextLabel
var _btn_undo: Button
var _btn_clear: Button
var _btn_confirm: Button
var _btn_wait: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	visible = false
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -410
	panel.offset_right = -16
	panel.offset_top = 16
	panel.offset_bottom = -16
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.92, UITheme.CYAN))
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_side = VBoxContainer.new()
	_side.custom_minimum_size = Vector2(360, 0)
	_side.add_theme_constant_override("separation", 8)
	scroll.add_child(_side)
	_side.add_child(UITheme.label("CONSTRUCTION — SUPPLY ROUTE", 18, UITheme.CYAN))
	_side.add_child(UITheme.wrap_label("[Left click] place an anchor   [Right click / Backspace] remove the last   [B / Esc] close", 14, UITheme.AMBER, 350))
	_stats = RichTextLabel.new()
	_stats.bbcode_enabled = true
	_stats.fit_content = true
	_stats.scroll_active = false
	_stats.custom_minimum_size = Vector2(350, 0)
	_stats.add_theme_font_size_override("normal_font_size", 15)
	_stats.add_theme_font_size_override("bold_font_size", 15)
	_side.add_child(_stats)
	_btn_undo = UITheme.button("Remove last anchor", _undo)
	_side.add_child(_btn_undo)
	_btn_clear = UITheme.button("Clear route", _clear)
	_side.add_child(_btn_clear)
	_btn_confirm = UITheme.button("Confirm route and queue the work", _confirm)
	_side.add_child(_btn_confirm)
	_btn_wait = UITheme.button("Rest until jobs finish", func() -> void:
		var why: String = main.start_wait()
		if why != "":
			main.ui.hud.toast(why, "info"))
	_side.add_child(_btn_wait)
	_side.add_child(UITheme.button("Close", func() -> void: main.close_overlay()))


func open() -> void:
	if _tex == null:
		_tex = ImageTexture.create_from_image(Terrain.map_image())
	visible = true
	grab_focus()
	_refresh()


func _draft() -> Array:
	return (Works.w()["route"]["draft"] as Array).duplicate(true)


func _locked() -> bool:
	return bool(Works.w()["route"]["confirmed"])


func _map_rect() -> Rect2:
	var avail := Vector2(size.x - 460.0, size.y - 80.0)
	var s := minf(avail.x, avail.y)
	return Rect2(Vector2(30.0 + (avail.x - s) * 0.5, 50.0), Vector2(s, s))


func _to_screen(r: Rect2, p: Vector2) -> Vector2:
	return r.position + (p - REGION.position) / REGION.size * r.size


func _to_world(r: Rect2, sp: Vector2) -> Vector2:
	return REGION.position + (sp - r.position) / r.size * REGION.size


func _gui_input(event: InputEvent) -> void:
	var r := _map_rect()
	if event is InputEventMouseMotion:
		var mp := (event as InputEventMouseMotion).position
		_hover = _to_world(r, mp) if r.has_point(mp) else null
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if not r.has_point(mb.position):
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			add_anchor(_to_world(r, mb.position))
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_undo()
			accept_event()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_BACKSPACE:
		_undo()
		accept_event()


func add_anchor(p: Vector2) -> void:
	if _locked():
		main.ui.hud.toast("The route is confirmed. Cancel its jobs in the terminal's work queue to change it.", "info")
		return
	var d := _draft()
	if d.size() >= Works.MAX_ANCHORS:
		Audio.play("deny", -8.0)
		return
	d.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
	Works.set_draft(d)
	Audio.play("ui_click")
	_refresh()


func _undo() -> void:
	if _locked():
		return
	var d := _draft()
	if d.is_empty():
		return
	d.pop_back()
	Works.set_draft(d)
	Audio.play("ui_click", -6.0)
	_refresh()


func _clear() -> void:
	if _locked():
		return
	Works.set_draft([])
	_refresh()


func _confirm() -> void:
	var r := Works.confirm_route()
	if not bool(r["ok"]):
		main.ui.hud.toast(str(r["reason"]), "warn")
		Audio.play("deny", -6.0)
	else:
		Audio.play("confirm", -4.0)
		Mission.say("VESTA", "Route confirmed. Pipe fabrication queued; installation will follow once the site is ready.")
		Mission.autosave_requested.emit("route")
	_refresh()


func _refresh() -> void:
	var locked := _locked()
	var draft := _draft()
	var c := Works.check_route(draft)
	var t := ""
	if locked:
		var rt: Dictionary = Works.w()["route"]
		t += "[color=#8cffa6]ROUTE CONFIRMED[/color] — %d segments, %.0f m. Laid: %d of %d.\n" % [int(rt["segments"]), float(rt.get("length", 0.0)), int(rt["laid"]), int(rt["segments"])]
	t += "Anchors: %d of max %d\n" % [draft.size(), Works.MAX_ANCHORS]
	t += "Length: %.0f m (segments 2–%d m, grade max %d°)\n" % [float(c["length"]), int(Works.SEG_MAX), int(Works.GRADE_MAX)]
	t += "Capacity: %.0f m³/min (pump %d m³/min)\n" % [float(c["capacity"]), int(Works.PUMP_RATE)]
	var lift := 0.0
	for sg in c["segments"]:
		lift = maxf(lift, float(sg["lift"]))
	t += "Lift: highest point %.1f m above the intake (the pump lifts %.1f m)\n" % [lift, Works.LIFT_MAX]
	for f in c["clearing"]:
		if not Works.cleared(str(f)):
			t += "[color=#ffc35a]Clearing first:[/color] the route passes the boulders in the dune saddle. The heavy unit breaks them before laying pipe.\n"
	var cost: Dictionary = c["cost"]
	t += "[b]Cost[/b] (reserved on confirm, used on completion):\n"
	for k in ["polymer", "alloy"]:
		var need := int(cost.get(k, 0))
		var free := Works.available(k)
		var short := "" if locked or free >= need else "  [color=#ff735a]SHORT by %d[/color]" % (need - free)
		t += "  %s ×%d  (free in storage: %d)%s\n" % [Works.item_name(k), need, free, short]
	t += "  Pump unit: ordered separately at the ship terminal.\n"
	if not locked:
		if bool(c["valid"]):
			t += "[color=#8cffa6]VALID ROUTE[/color] — ready to confirm.\n"
		else:
			t += "[color=#ff735a]NOT VALID YET:[/color]\n"
			for p in c["problems"]:
				t += "  ✕ %s\n" % p
	t += "\n[b]Work queue[/b]\n"
	var any := false
	for j in Works.open_jobs():
		t += "  %s — %s\n" % [Works.job_label(j), Works.job_status(j)]
		any = true
	if not any:
		t += "  (empty)\n"
	if not GameState.has_flag(Chapter2.BASIN_MARK) or not GameState.has_flag(Chapter2.ROCK_MARK):
		t += "\nSite work is queued in the field: plant markers at the basin and the ravine rockfall with [E].\n"
	_stats.text = t.strip_edges()
	_btn_undo.disabled = locked or draft.is_empty()
	_btn_clear.disabled = locked or draft.is_empty()
	_btn_confirm.disabled = locked or not bool(c["valid"])
	_btn_wait.disabled = not Works.busy()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.035, 0.95))
	var r := _map_rect()
	draw_string(font, Vector2(r.position.x, 36), "CONSTRUCTION VIEW — west valley: intake to basin", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.AMBER)
	if _tex != null:
		var img_w := float(_tex.get_width())
		var scale_px := img_w / (2.0 * Terrain.HALF + 1.0)
		var src := Rect2((REGION.position + Vector2(Terrain.HALF, Terrain.HALF)) * scale_px, REGION.size * scale_px)
		draw_texture_rect_region(_tex, r, src)
	draw_rect(r, UITheme.COPPER, false, 2.0)
	var px := r.size.x / REGION.size.x
	# No-go areas: the ship and solid obstacles.
	var s0 := _to_screen(r, Vector2(-14, -5.5))
	var s1 := _to_screen(r, Vector2(14, 5.5))
	draw_rect(Rect2(s0, s1 - s0), Color(0.95, 0.9, 0.8, 0.55))
	draw_rect(Rect2(s0, s1 - s0), Color(0.1, 0.1, 0.1), false, 1.5)
	draw_string(font, s0 + Vector2(6, 16), "SHIP (no anchors)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.1, 0.1, 0.1))
	for o in Works.obstacles():
		var op: Vector2 = o["pos"]
		if not REGION.has_point(op):
			continue
		var sp := _to_screen(r, op)
		draw_circle(sp, float(o["r"]) * px, Color(0.12, 0.1, 0.1, 0.75))
		draw_arc(sp, float(o["r"]) * px, 0, TAU, 16, Color(0.95, 0.85, 0.7, 0.5), 1.0)
	# The Long Dune's crest (too high to pump over) and the boulders in its saddle.
	var crest := []
	for k in 33:
		var z := lerpf(Terrain.RIDGE_Z0 - 2.0, Terrain.RIDGE_Z1 + 2.0, float(k) / 32.0)
		crest.append(Vector2(Terrain.RIDGE_X + sin(z * 0.11) * 2.0, z))
	for k in range(1, crest.size()):
		var za: float = (crest[k - 1] as Vector2).y
		if absf(za - Terrain.SADDLE_Z) < 4.5:
			continue
		draw_line(_to_screen(r, crest[k - 1]), _to_screen(r, crest[k]), Color(0.95, 0.75, 0.4, 0.8), 4.0)
	var top := _to_screen(r, crest[3])
	draw_string(font, top + Vector2(8, 0), "LONG DUNE — crest too high to pump over", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.8, 0.5))
	for o in WorldLayout.saddle_boulders():
		if Works.cleared(str(o["clear"])):
			continue
		var sp := _to_screen(r, o["pos"])
		draw_circle(sp, float(o["r"]) * px, Color(0.55, 0.35, 0.12, 0.8))
		draw_arc(sp, float(o["r"]) * px, 0, TAU, 16, UITheme.AMBER, 1.5)
	var sd := _to_screen(r, WorldLayout.saddle())
	draw_string(font, sd + Vector2(14, 4), "SADDLE — loose boulders (heavy unit clears)" if not Works.cleared("saddle") else "SADDLE — cleared", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.AMBER)
	# Intake and basin.
	var ip := _to_screen(r, WorldLayout.intake())
	draw_rect(Rect2(ip - Vector2(7, 7), Vector2(14, 14)), UITheme.CYAN)
	draw_string(font, ip + Vector2(-30, -14), "INTAKE (start)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.CYAN)
	var bp := _to_screen(r, WorldLayout.basin_site())
	draw_arc(bp, WorldLayout.BASIN_END_RADIUS * px, 0, TAU, 40, UITheme.CYAN, 2.0)
	draw_string(font, bp + Vector2(-60, -WorldLayout.BASIN_END_RADIUS * px - 8), "BASIN — end the route inside", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.CYAN)
	# Route.
	var draft := _draft()
	var c := Works.check_route(draft)
	var locked := _locked()
	var laid := int(Works.w()["route"]["laid"]) if locked else 0
	var segs: Array = c["segments"]
	for i in segs.size():
		var sg: Dictionary = segs[i]
		var a := _to_screen(r, sg["a"])
		var b := _to_screen(r, sg["b"])
		var bad := str(sg["reason"]) != ""
		var col := UITheme.GOOD if (locked and i < laid) else (UITheme.WARN if bad else UITheme.CYAN)
		if bad:
			_dashed(a, b, col)
			var mid := (a + b) * 0.5
			draw_string(font, mid + Vector2(6, -4), "✕ S%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.WARN)
		else:
			draw_line(a, b, col, 3.0)
			draw_string(font, (a + b) * 0.5 + Vector2(6, -4), "S%d %.0f m" % [i + 1, float(sg["len"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
	var anchors: Array = c["anchors"]
	for i in anchors.size():
		var an: Dictionary = anchors[i]
		var sp := _to_screen(r, an["pos"])
		var bad := str(an["reason"]) != ""
		draw_circle(sp, 7.0, UITheme.WARN if bad else UITheme.AMBER)
		draw_string(font, sp + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.05, 0.05, 0.05))
		if bad:
			draw_string(font, sp + Vector2(10, 14), "✕ A%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.WARN)
	# Live preview of the next segment under the mouse.
	if _hover != null and not locked and draft.size() < Works.MAX_ANCHORS:
		var hv: Vector2 = _hover
		var pts := Works.route_points(draft)
		var last := pts[pts.size() - 1]
		var preview := Works.check_route(draft + [[hv.x, hv.y]])
		var ps: Dictionary = (preview["segments"] as Array).back()
		var pa: Dictionary = (preview["anchors"] as Array).back()
		var why := str(ps["reason"]) if str(ps["reason"]) != "" else str(pa["reason"])
		var col := UITheme.WARN if why != "" else Color(UITheme.CYAN, 0.7)
		_dashed(_to_screen(r, last), _to_screen(r, hv), col)
		var label := "%.0f m, grade %.0f°, lift %.1f m" % [float(ps["len"]), float(ps["grade"]), float(ps["lift"])]
		if not (ps["clear"] as Array).is_empty() and why == "":
			label += " — needs the saddle cleared"
		if why != "":
			label = "✕ " + why
		var mp := _to_screen(r, hv)
		draw_string(font, mp + Vector2(14, -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
	# Legend.
	var ly := r.end.y + 20.0
	draw_string(font, Vector2(r.position.x, ly), "Solid blue: valid segment   Dashed red ✕: problem (listed on the right)   Dark circles: boulders   Orange: clearable boulders   Green: pipe laid", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.DIM)


func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
	var d := b - a
	var n := maxi(int(d.length() / 10.0), 1)
	for i in n:
		if i % 2 == 0:
			draw_line(a + d * (float(i) / n), a + d * (float(i + 1) / n), col, 3.0)
