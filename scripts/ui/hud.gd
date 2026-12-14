class_name HUD
extends Control
## In-game overlay: objective, charge and clock, interaction prompt, radio subtitles,
## toasts, scan readings with an approximate-bearing wedge, the dish alignment panel,
## and a marker when terrain hides the explorer.

var main: Node
var _obj_title: Label
var _hint_time := 0.0
var _obj_hint: Label
var _obj_side: VBoxContainer
var _side_sig := ""
var _side_t := 0.0
var _clock: Label
var _charge_box: VBoxContainer
var _charge_bar: ProgressBar
var _charge_label: Label
var _warn: Label
var _prompt_panel: PanelContainer
var _prompt: Label
var _sub_panel: PanelContainer
var _sub_speaker: Label
var _sub_text: Label
var _sub_face: Portrait
var _sub_queue: Array = []
var _sub_time := 0.0
var _toasts: VBoxContainer
var _scan_panel: PanelContainer
var _scan_text: RichTextLabel
var _scan_time := 0.0
var _info_panel: PanelContainer
var _info_title: Label
var _info_text: Label
var _info_time := 0.0
var _align_panel: PanelContainer
var _align_bar: ProgressBar
var _align_label: Label
var _hints: Label
## A pulsing key callout when the objective needs a key press (e.g. [B] to build).
var _key_panel: PanelContainer
var _key_label: Label
var _bearing: Dictionary = {}
var _bearing_time := 0.0
var _t := 0.0
var _charge_shown := false
var _jobs_panel: PanelContainer
var _jobs_label: Label
var _wait_panel: PanelContainer
var _wait_label: Label
var _cold: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Objective (top-left).
	var op := PanelContainer.new()
	op.position = Vector2(16, 16)
	op.custom_minimum_size = Vector2(430, 0)
	op.add_theme_stylebox_override("panel", UITheme.panel_style(0.72))
	add_child(op)
	var ov := VBoxContainer.new()
	op.add_child(ov)
	ov.add_child(UITheme.label("OBJECTIVE", 13, UITheme.COPPER))
	_obj_title = UITheme.label("", 20, UITheme.IVORY)
	ov.add_child(_obj_title)
	_obj_hint = UITheme.wrap_label("", 15, UITheme.DIM, 400)
	ov.add_child(_obj_hint)
	_obj_side = VBoxContainer.new()
	_obj_side.add_theme_constant_override("separation", 2)
	ov.add_child(_obj_side)

	# Status (top-right).
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", UITheme.panel_style(0.72))
	sp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	sp.position = Vector2(-276, 16)
	sp.custom_minimum_size = Vector2(260, 0)
	add_child(sp)
	var sv := VBoxContainer.new()
	sp.add_child(sv)
	_clock = UITheme.label("", 15, UITheme.DIM)
	sv.add_child(_clock)
	_charge_box = VBoxContainer.new()
	sv.add_child(_charge_box)
	_charge_label = UITheme.label("", 15, UITheme.IVORY)
	_charge_box.add_child(_charge_label)
	_charge_bar = ProgressBar.new()
	_charge_bar.custom_minimum_size = Vector2(230, 12)
	_charge_bar.show_percentage = false
	_charge_box.add_child(_charge_bar)
	_warn = UITheme.wrap_label("", 15, UITheme.WARN, 230)
	sv.add_child(_warn)
	_cold = UITheme.wrap_label("", 14, UITheme.CYAN, 230)
	_cold.visible = false
	sv.add_child(_cold)

	# Work status (bottom-right): heavy unit, fabricator, waiting jobs, pump.
	_jobs_panel = PanelContainer.new()
	_jobs_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.7, Color(0.45, 0.45, 0.5)))
	_jobs_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_jobs_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_jobs_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Right edge, above the compass, clear of the bottom-centre radio box.
	_jobs_panel.offset_right = -16
	_jobs_panel.offset_bottom = -104
	_jobs_panel.custom_minimum_size = Vector2(270, 0)
	_jobs_panel.visible = false
	add_child(_jobs_panel)
	var jv := VBoxContainer.new()
	_jobs_panel.add_child(jv)
	jv.add_child(UITheme.label("WORK", 12, UITheme.COPPER))
	_jobs_label = UITheme.wrap_label("", 13, UITheme.IVORY, 250)
	jv.add_child(_jobs_label)

	_wait_panel = PanelContainer.new()
	_wait_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_wait_panel.position = Vector2(-260, 90)
	_wait_panel.custom_minimum_size = Vector2(520, 0)
	_wait_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.88, UITheme.AMBER))
	_wait_panel.visible = false
	add_child(_wait_panel)
	_wait_label = UITheme.wrap_label("", 16, UITheme.AMBER, 490)
	_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait_panel.add_child(_wait_label)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.position = Vector2(-376, 150)
	_toasts.custom_minimum_size = Vector2(360, 0)
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_toasts)

	# Scan readings (left).
	_scan_panel = PanelContainer.new()
	_scan_panel.position = Vector2(16, 190)
	_scan_panel.custom_minimum_size = Vector2(430, 0)
	_scan_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.8, UITheme.CYAN))
	_scan_panel.visible = false
	add_child(_scan_panel)
	_scan_text = RichTextLabel.new()
	_scan_text.bbcode_enabled = true
	_scan_text.fit_content = true
	_scan_text.scroll_active = false
	_scan_text.custom_minimum_size = Vector2(406, 0)
	_scan_text.add_theme_font_size_override("normal_font_size", 15)
	_scan_text.add_theme_font_size_override("bold_font_size", 15)
	_scan_panel.add_child(_scan_text)

	# Bottom area: info, subtitles, prompt.
	_info_panel = PanelContainer.new()
	_info_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_info_panel.custom_minimum_size = Vector2(620, 0)
	_info_panel.position = Vector2(-310, -300)
	_info_panel.visible = false
	add_child(_info_panel)
	var iv := VBoxContainer.new()
	_info_panel.add_child(iv)
	_info_title = UITheme.label("", 17, UITheme.AMBER)
	iv.add_child(_info_title)
	_info_text = UITheme.wrap_label("", 16, UITheme.IVORY, 590)
	iv.add_child(_info_text)

	_sub_panel = PanelContainer.new()
	_sub_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_sub_panel.custom_minimum_size = Vector2(700, 0)
	_sub_panel.position = Vector2(-350, -175)
	_sub_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.8, Color(0.4, 0.4, 0.45)))
	_sub_panel.visible = false
	add_child(_sub_panel)
	var subh := HBoxContainer.new()
	subh.add_theme_constant_override("separation", 10)
	_sub_panel.add_child(subh)
	_sub_face = Portrait.new()
	_sub_face.custom_minimum_size = Vector2(56, 56)
	_sub_face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	subh.add_child(_sub_face)
	var subv := VBoxContainer.new()
	subh.add_child(subv)
	_sub_speaker = UITheme.label("", 14, UITheme.CYAN)
	subv.add_child(_sub_speaker)
	_sub_text = UITheme.wrap_label("", 17, UITheme.IVORY, 610)
	subv.add_child(_sub_text)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.position = Vector2(-300, -92)
	_prompt_panel.custom_minimum_size = Vector2(600, 0)
	_prompt_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.85, UITheme.AMBER))
	_prompt_panel.visible = false
	add_child(_prompt_panel)
	_prompt = UITheme.wrap_label("", 18, UITheme.AMBER, 576)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt)

	_hints = UITheme.label("[WASD] Drive   [E] Use   [Q] Scan   [R] R-2   [M] Map   [J] Journal   [B] Build   [Wheel / + -] Zoom   [Esc] Menu", 14, UITheme.AMBER)
	_hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hints.position = Vector2(16, -30)
	_hints.modulate.a = 0.85
	add_child(_hints)
	_key_panel = PanelContainer.new()
	_key_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_key_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_key_panel.position = Vector2(-230, -150)
	_key_panel.custom_minimum_size = Vector2(460, 0)
	_key_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.9, UITheme.AMBER))
	_key_panel.visible = false
	add_child(_key_panel)
	_key_label = UITheme.wrap_label("", 20, UITheme.AMBER, 440)
	_key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_panel.add_child(_key_label)

	# Dish alignment panel.
	_align_panel = PanelContainer.new()
	_align_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_align_panel.position = Vector2(-260, 130)
	_align_panel.custom_minimum_size = Vector2(520, 0)
	_align_panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.88, UITheme.CYAN))
	_align_panel.visible = false
	add_child(_align_panel)
	var av := VBoxContainer.new()
	_align_panel.add_child(av)
	av.add_child(UITheme.label("DISH ALIGNMENT", 16, UITheme.CYAN))
	_align_label = UITheme.wrap_label("", 16, UITheme.IVORY, 490)
	av.add_child(_align_label)
	_align_bar = ProgressBar.new()
	_align_bar.custom_minimum_size = Vector2(490, 18)
	_align_bar.show_percentage = false
	av.add_child(_align_bar)
	av.add_child(UITheme.label("[A / D] Azimuth   [W / S] Elevation   [E] Lock   [Esc] Leave", 15, UITheme.AMBER))


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	var obj := Mission.objective()
	# Short objective: the title stays, the longer hint shows for a while when the
	# objective changes and then folds away (the arrow keeps pointing the way).
	var ttl := str(obj.get("title", ""))
	if ttl != _obj_title.text:
		_obj_title.text = ttl
		_hint_time = 12.0
	_hint_time = maxf(_hint_time - delta, 0.0)
	_obj_hint.text = str(obj.get("hint", ""))
	_obj_hint.visible = _hint_time > 0.0 and _obj_hint.text != ""
	_obj_hint.modulate.a = clampf(_hint_time, 0.0, 1.0)
	var key := str(obj.get("key", ""))
	var playing: bool = main != null and main.mode == main.Mode.PLAY
	_key_panel.visible = key != "" and playing
	if _key_panel.visible:
		_key_label.text = key
		_key_panel.modulate.a = 0.75 + 0.25 * sin(_t * 4.0) if not Settings.reduced_flashes else 1.0
	_side_t -= delta
	if _side_t <= 0.0:
		_side_t = 0.5
		_update_side()
	_clock.text = GameState.clock_text()
	_update_charge()
	_update_prompt()
	_update_subtitles(delta)
	if _scan_time > 0.0:
		_scan_time -= delta
		_scan_panel.visible = _scan_time > 0.0
	if _info_time > 0.0:
		_info_time -= delta
		_info_panel.visible = _info_time > 0.0
	if _bearing_time > 0.0:
		_bearing_time -= delta
	_update_jobs()
	queue_redraw()


func _update_jobs() -> void:
	var lines: Array = Works.status_lines() if GameState.has_flag(Mission.CH1) else []
	var talking: bool = main != null and main.ui != null and main.ui.dialogue.is_open()
	_jobs_panel.visible = not lines.is_empty() and not _align_panel.visible and not talking
	if _jobs_panel.visible:
		_jobs_label.text = "\n".join(lines)
	if _wait_panel.visible:
		if float(main._wait_until) >= 0.0:
			_wait_label.text = "RESTING UNTIL MORNING — time ×%d\n%s → %s\nShore greenery %.0f m² · [Esc] Stop" % [int(main.NIGHT_SPEED), GameState.clock_text(),
				GameState.clock_text(float(main._wait_until)), Habitat.greenery_area()]
		else:
			_wait_label.text = "RESTING — time ×%d until the jobs finish\n%s\n[Esc] Stop" % [int(main.WAIT_SPEED), GameState.clock_text()]
	var in_cave: bool = main != null and main.world_name == "cave"
	var night_out: bool = main != null and main.world_name == "exterior" and GameState.env_drain > 1.05
	_cold.visible = in_cave or night_out
	if night_out and Weather.in_storm():
		_cold.text = "DUST STORM — charge drains ×%.1f outside, until %s. Get inside the ship." % [GameState.env_drain, GameState.clock_text(Weather.end_time())]
	elif night_out:
		_cold.text = "NIGHT: COLD — charge drains ×%.1f outside until sunrise. Plants are closed; planting waits for daylight." % GameState.env_drain
	elif in_cave and main.player != null:
		_cold.text = "READING: COLD — charge drains ×%.1f here. Return to the ship needs about %d%% charge." % [
			GameState.env_drain, int(ceil(Chapter2.return_estimate(main.player.global_position)))]


func show_wait(on: bool) -> void:
	_wait_panel.visible = on


func _update_charge() -> void:
	_charge_shown = GameState.has_flag(Mission.AUX)
	_charge_box.visible = _charge_shown
	var b := GameState.battery()
	_charge_bar.value = b
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(3)
	fill.bg_color = Color(0.55, 0.9, 0.7) if b > GameState.LOW_CHARGE else (Color(1.0, 0.75, 0.3) if b > GameState.CRITICAL_CHARGE else UITheme.WARN)
	_charge_bar.add_theme_stylebox_override("fill", fill)
	var charging: bool = main != null and main.has_method("is_charging") and main.is_charging()
	_charge_label.text = "CHARGE %d%%%s" % [int(round(b)), "  · charging" if charging else ""]
	var w := ""
	if GameState.in_reserve():
		w = "WARNING: RESERVE MODE. Drive slowly back to the ship cradle. Scanner and climbing offline."
	elif b <= GameState.CRITICAL_CHARGE and _charge_shown:
		w = "WARNING: CHARGE CRITICAL. Return to the ship cradle now."
	elif b <= GameState.LOW_CHARGE and _charge_shown:
		w = "WARNING: LOW CHARGE. Recharge at the ship cradle."
	_warn.text = w
	_warn.visible = w != ""
	if w != "" and not Settings.reduced_flashes:
		_warn.modulate.a = 0.7 + 0.3 * sin(_t * 4.0)
	else:
		_warn.modulate.a = 1.0


func _update_prompt() -> void:
	var p: Explorer = main.player if main != null else null
	if p == null or not is_instance_valid(p) or p.controls_locked or not main.is_playing():
		_prompt_panel.visible = false
		return
	var it := p.focus
	if it == null:
		var free: Dictionary = {} if p.indoor else Wild.prompt_at(Vector2(p.global_position.x, p.global_position.z))
		if free.is_empty():
			_prompt_panel.visible = false
			return
		_prompt.text = ("[E] %s" % short_text(str(free["text"]))) if bool(free["ok"]) else short_text(str(free["text"]))
		_prompt.add_theme_color_override("font_color", UITheme.AMBER if bool(free["ok"]) else UITheme.DIM)
		_prompt_panel.visible = true
		return
	var reason := Mission.availability(it.action_id)
	var text := ""
	var style := UITheme.AMBER
	if p.focus_vertical:
		text = "%s — out of reach from here" % it.display_name
		style = UITheme.DIM
	elif not p.focus_in_range:
		text = "%s — move closer (%.1f m)" % [it.display_name, p.focus_distance]
		style = UITheme.DIM
	elif reason != "":
		text = "%s: %s" % [it.display_name, short_text(reason)]
		style = UITheme.WARN
	else:
		text = "[E] %s" % short_text(Mission.prompt(it.action_id))
	_prompt.text = text
	_prompt.add_theme_color_override("font_color", style)
	_prompt_panel.visible = true


## One sentence is enough on the prompt line: the first, without its full stop.
static func short_text(t: String) -> String:
	var cut := t.find(". ")
	if cut > 12:
		t = t.substr(0, cut)
	return t.trim_suffix(".")


# ------------------------------------------------------------- subtitles

func push_subtitle(speaker: String, text: String, kind: String) -> void:
	_sub_queue.append({"speaker": speaker, "text": text, "kind": kind})
	if not _sub_panel.visible:
		_next_subtitle()


func clear_subtitles() -> void:
	_sub_queue.clear()
	_sub_panel.visible = false
	_sub_time = 0.0


func _next_subtitle() -> void:
	if _sub_queue.is_empty():
		_sub_panel.visible = false
		return
	var s: Dictionary = _sub_queue.pop_front()
	var who := str(Mission.NAMES.get(s["speaker"], s["speaker"]))
	_sub_speaker.text = ("RADIO · " if s["kind"] == "earth" else "") + who.to_upper()
	var inf := Portrait.info(str(s["speaker"]))
	_sub_speaker.text = ("RADIO · " if s["kind"] == "earth" else "") + "%s — %s" % [str(inf["name"]).to_upper(), inf["role"]]
	_sub_speaker.add_theme_color_override("font_color", inf["color"])
	_sub_face.who = str(s["speaker"])
	_sub_face.speaking = true
	(_sub_panel.get_theme_stylebox("panel") as StyleBoxFlat).border_color = inf["color"]
	_sub_text.text = str(s["text"])
	_sub_time = clampf(2.2 + str(s["text"]).length() * 0.055, 3.0, 9.0)
	_sub_panel.visible = true
	match str(s["kind"]):
		"computer":
			Audio.play("beep", -6.0)
		"earth":
			Audio.play("radio_blip", -4.0)
		"explorer":
			Audio.play("chirp_curious", -6.0)


func _update_subtitles(delta: float) -> void:
	if not _sub_panel.visible:
		return
	_sub_time -= delta
	if _sub_time <= 0.0:
		_next_subtitle()


func subtitles_busy() -> bool:
	return _sub_panel.visible or not _sub_queue.is_empty()


# ---------------------------------------------------------------- toasts

func toast(text: String, kind := "info") -> void:
	var p := PanelContainer.new()
	var border := UITheme.COPPER
	var color := UITheme.IVORY
	var prefix := ""
	match kind:
		"warn":
			border = UITheme.WARN
			color = UITheme.WARN
			prefix = "WARNING: "
		"reading":
			border = UITheme.CYAN
			color = UITheme.CYAN
			prefix = "READING: "
		"good":
			border = UITheme.GOOD
	# The same message twice: keep the one on screen.
	for c in _toasts.get_children():
		if c.get_meta("text", "") == prefix + text:
			return
	p.add_theme_stylebox_override("panel", UITheme.panel_style(0.85, border))
	p.set_meta("text", prefix + text)
	p.set_meta("important", kind in ["warn", "good"])
	var l := UITheme.wrap_label(prefix + text, 15, color, 330)
	p.add_child(l)
	_toasts.add_child(p)
	# At most three; plain notes make room before warnings do. Remove at once:
	# queue_free alone keeps the child counted until the frame ends.
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		for c in _toasts.get_children():
			if c != p and not bool(c.get_meta("important", false)):
				old = c
				break
		_toasts.remove_child(old)
		old.queue_free()
	# Warnings and good news stay long enough to read twice; plain notes by length.
	var hold := 5.0 + text.length() * 0.04
	if kind in ["warn", "good"]:
		hold = 10.0 + text.length() * 0.05
	var tw := p.create_tween()
	tw.tween_interval(hold)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func show_info(title_text: String, body: String) -> void:
	_info_title.text = title_text
	_info_text.text = body
	_info_panel.visible = true
	_info_time = clampf(3.5 + body.length() * 0.045, 5.0, 12.0)


func hide_info() -> void:
	_info_time = 0.0
	_info_panel.visible = false


# ------------------------------------------------------------------ scan

func show_scan(res: Dictionary) -> void:
	var t := "[color=#8cebff][b]SCAN[/b][/color]\n"
	t += "[color=#8cebff]READING:[/color] %s\n" % res.get("env", "")
	for r in res.get("readings", []):
		t += "[color=#8cebff]READING:[/color] [b]%s[/b] (%d m) — %s\n" % [r["name"], int(r["dist"]), r["text"]]
	for l in res.get("long", []):
		t += "[color=#8cebff]LONG RANGE:[/color] %s\n" % l
	var b: Dictionary = res.get("bearing", {})
	if not b.is_empty():
		if bool(b["exact"]):
			t += "[color=#ffc259]TARGET:[/color] %s — %s, %d m (exact)\n" % [b["label"], Mission.compass_word(float(b["bearing"])), int(b["dist"])]
		else:
			var d := float(b["dist"])
			t += "[color=#ffc259]TARGET:[/color] %s — roughly %s (±%d°), %d–%d m. Estimate, not a waypoint.\n" % [
				b["label"], Mission.compass_word(float(b["bearing"])), int(b["spread"]),
				int(snappedf(d * 0.75, 5.0)), int(snappedf(d * 1.25 + 5.0, 5.0))]
		_bearing = b
		_bearing_time = 10.0
	_scan_text.text = t.strip_edges()
	_scan_panel.visible = true
	_scan_time = 12.0


# ------------------------------------------------------------- alignment

func show_align(on: bool) -> void:
	_align_panel.visible = on


func update_align(az: float, el: float, strength: float) -> void:
	_align_label.text = "Azimuth %03d° (%s)   Elevation %02d°\nSignal %d%%  —  %s" % [
		int(fposmod(az, 360.0)), Mission.compass_word(az), int(el), int(strength),
		"LOCK AVAILABLE: press [E]" if strength >= Mission.LOCK_THRESHOLD else "relay last known: high in the north-east sky"]
	_align_bar.value = strength
	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.GOOD if strength >= Mission.LOCK_THRESHOLD else UITheme.CYAN
	_align_bar.add_theme_stylebox_override("fill", fill)


# ------------------------------------------------------------------ draw

func _draw() -> void:
	if main == null or not main.is_playing():
		return
	var p: Explorer = main.player
	var cam: IsoCamera = main.camera
	if p == null or cam == null or not is_instance_valid(p):
		return
	var origin := p.global_position + Vector3(0, 0.5, 0)
	if cam.is_position_behind(origin):
		return
	var sp := cam.unproject_position(origin)
	if cam.occluded_by_terrain:
		draw_arc(sp, 18.0, 0, TAU, 24, UITheme.AMBER, 2.0)
		draw_string(ThemeDB.fallback_font, sp + Vector2(22, 5), "E-1", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.AMBER)
	if _bearing_time > 0.0 and not _bearing.is_empty():
		var alpha := clampf(_bearing_time / 3.0, 0.0, 1.0)
		var bdeg := float(_bearing["bearing"])
		var spread := maxf(float(_bearing["spread"]), 4.0)
		var pts := PackedVector2Array()
		var steps := 10
		var r_in := 46.0
		var r_out := 120.0
		var outer := []
		for i in steps + 1:
			var a := bdeg - spread + 2.0 * spread * float(i) / steps
			outer.append(_screen_dir(cam, origin, a))
		for i in steps + 1:
			pts.append(sp + (outer[i] as Vector2) * r_out)
		for i in range(steps, -1, -1):
			pts.append(sp + (outer[i] as Vector2) * r_in)
		var col := Color(UITheme.CYAN.r, UITheme.CYAN.g, UITheme.CYAN.b, 0.22 * alpha)
		draw_colored_polygon(pts, col)
		var c := _screen_dir(cam, origin, bdeg)
		draw_line(sp + c * r_in, sp + c * (r_out + 16.0), Color(UITheme.CYAN, 0.9 * alpha), 2.0)
		var label := "%s %s" % [Mission.compass_word(bdeg), "" if bool(_bearing["exact"]) else "(approx.)"]
		draw_string(ThemeDB.fallback_font, sp + c * (r_out + 26.0) - Vector2(30, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UITheme.CYAN, alpha))
	_draw_objective_marker(cam, p)
	_draw_beacon(cam, p, sp)
	_draw_meridian()
	# North indicator.
	var n := _screen_dir(cam, origin, 0.0)
	var corner := Vector2(size.x - 60, size.y - 70)
	draw_circle(corner, 26, Color(0, 0, 0, 0.5))
	draw_line(corner, corner + n * 22.0, UITheme.AMBER, 3.0)
	draw_string(ThemeDB.fallback_font, corner + n * 22.0 + Vector2(-5, 5) + n * 8.0, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.AMBER)


## The colony ship MERIDIAN passes over twice a night: a bright point crossing the top of
## the view from west to east (the camera never shows the sky, so the HUD draws it).
## Returns 0..1 along the pass, or -1 when it is not overhead.
const MERIDIAN_PASSES := [[20.6, 21.8], [3.0, 4.2]]


func meridian_pass() -> float:
	if main == null or main.world_name != "exterior" or not GameState.active:
		return -1.0
	if Weather.intensity() > 0.2:
		return -1.0
	var h := GameState.hour_of_day()
	for ps: Array in MERIDIAN_PASSES:
		if h >= float(ps[0]) and h <= float(ps[1]):
			return (h - float(ps[0])) / (float(ps[1]) - float(ps[0]))
	return -1.0


func _draw_meridian() -> void:
	var u := meridian_pass()
	if u < 0.0:
		return
	if not GameState.has_flag("meridian_seen") and u > 0.1:
		GameState.set_flag("meridian_seen")
		Mission.say("VESTA", "That bright point crossing the sky is the Meridian. Everyone we talk to is up there, and everything they send comes down from her.")
	var fade := clampf(minf(u, 1.0 - u) * 8.0, 0.0, 1.0)
	var x0 := size.x * 0.37
	var x1 := size.x * 0.76
	var at := Vector2(lerpf(x0, x1, u), 64.0 - 26.0 * sin(u * PI))
	# A short fading tail behind it.
	for k in 8:
		var uu := maxf(u - 0.012 * float(k + 1), 0.0)
		var q := Vector2(lerpf(x0, x1, uu), 64.0 - 26.0 * sin(uu * PI))
		draw_circle(q, 1.6, Color(1.0, 0.95, 0.85, 0.35 * fade * (1.0 - float(k) / 8.0)))
	var tw := 0.75 + 0.25 * sin(_t * 5.0)
	draw_circle(at, 7.0, Color(0.85, 0.9, 1.0, 0.18 * fade * tw))
	draw_circle(at, 2.6, Color(1.0, 1.0, 0.95, 0.95 * fade))
	draw_string(ThemeDB.fallback_font, at + Vector2(-30, 22), "MERIDIAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.9, 1.0, 0.7 * fade))


## World position of the objective marker in the current scene, or null for none.
## A target in the other scene points at the ship's ramp instead. The antenna search
## has no marker on purpose: the scanner wedge is the only guide there.
func marker_target() -> Variant:
	if main == null or not Settings.objective_markers:
		return null
	var obj := Mission.objective()
	var scene := str(obj.get("scene", ""))
	if scene == "" or not obj.has("target"):
		return null
	var here: String = main.world_name
	if scene != here:
		if here == "exterior":
			if scene == "cave":
				return Chapter2.ground(WorldLayout.cave_gap())
			return Terrain.RAMP_FOOT + Vector3(0, 0.3, 1.5)
		if here == "interior":
			return Vector3(ShipLayout.RAMP_X, 0, 5.5)
		if here == "cave":
			return CaveWorld.EXIT
		return null
	if not bool(obj.get("marker", false)):
		return null
	return obj["target"]


func _draw_objective_marker(cam: Camera3D, p: Explorer) -> void:
	var tv: Variant = marker_target()
	if tv == null:
		return
	var target: Vector3 = tv
	var dist := Vector2(target.x, target.z).distance_to(Vector2(p.global_position.x, p.global_position.z))
	var head := target + Vector3(0, 3.5 if main.world_name == "exterior" else 2.4, 0)
	if cam.is_position_behind(head):
		return
	var sp := cam.unproject_position(head)
	var margin := 48.0
	var screen := Rect2(Vector2(margin, margin + 120), size - Vector2(margin * 2, margin * 2 + 190))
	var col := UITheme.AMBER
	var bob := 0.0 if Settings.reduced_motion else sin(_t * 4.0) * 5.0
	if screen.has_point(sp):
		if dist < 1.8:
			return  # close enough: the [E] prompt takes over
		# Downward chevron hovering over the target, with the distance.
		var tip := sp + Vector2(0, bob)
		var pts := PackedVector2Array([tip + Vector2(-14, -20), tip + Vector2(14, -20), tip])
		draw_colored_polygon(pts, Color(col, 0.95))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.7), 2.0)
		draw_string(ThemeDB.fallback_font, tip + Vector2(-20, -28), "%d m" % int(round(dist)), HORIZONTAL_ALIGNMENT_CENTER, 40, 15, col)
	else:
		# Off screen: an arrow on the screen edge pointing toward it.
		var c := size * 0.5
		var d := (sp - c).normalized()
		# Where the ray from the screen centre leaves the safe rectangle.
		var tx := INF if absf(d.x) < 0.001 else ((screen.end.x if d.x > 0 else screen.position.x) - c.x) / d.x
		var ty := INF if absf(d.y) < 0.001 else ((screen.end.y if d.y > 0 else screen.position.y) - c.y) / d.y
		var at := c + d * minf(tx, ty)
		at += d * bob * 0.6
		var side := Vector2(-d.y, d.x)
		var pts := PackedVector2Array([at + d * 18.0, at - d * 10.0 + side * 13.0, at - d * 10.0 - side * 13.0])
		draw_circle(at, 24.0, Color(0, 0, 0, 0.45))
		draw_colored_polygon(pts, Color(col, 0.95))
		draw_string(ThemeDB.fallback_font, at - d * 40.0 + Vector2(-20, 5), "%d m" % int(round(dist)), HORIZONTAL_ALIGNMENT_CENTER, 40, 14, col)


## The drill's intermittent beacon in the cavity: a short pulse every few seconds that
## shows its direction and distance (no permanent marker).
func _draw_beacon(cam: Camera3D, p: Explorer, sp: Vector2) -> void:
	if main.world_name != "cave" or GameState.has_flag(Chapter2.HEAD) or not main.world.has_method("beacon_phase"):
		return
	var ph: float = main.world.beacon_phase()
	if ph > 1.1:
		return
	var alpha := clampf(1.0 - ph / 1.1, 0.0, 1.0)
	var tgt := CaveWorld.DRILL_HEAD
	var d := cam.unproject_position(tgt) - cam.unproject_position(p.global_position)
	if d.length() < 1.0:
		return
	var dir := d.normalized()
	var r := 70.0 + (1.0 - alpha) * 30.0
	draw_arc(sp, r, dir.angle() - 0.35, dir.angle() + 0.35, 12, Color(1.0, 0.45, 0.3, alpha), 4.0)
	var tip := sp + dir * (r + 16.0)
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 14.0 + side * 9.0, tip - dir * 14.0 - side * 9.0]), Color(1.0, 0.45, 0.3, alpha))
	var dist := p.global_position.distance_to(tgt)
	draw_string(ThemeDB.fallback_font, tip + Vector2(8, -6), "DRILL SIGNAL · %d m · intermittent" % int(dist), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.6, 0.45, alpha))


func _screen_dir(cam: Camera3D, origin: Vector3, bearing: float) -> Vector2:
	var a := deg_to_rad(bearing)
	var w := origin + Vector3(sin(a), 0, -cos(a)) * 4.0
	return (cam.unproject_position(w) - cam.unproject_position(origin)).normalized()


## Side objectives, one under another below the main one.
func _update_side() -> void:
	var side := Mission.side_objectives()
	var sig := ""
	for o: Dictionary in side:
		sig += str(o["title"]) + str(o.get("done", false)) + ";"
	if sig == _side_sig:
		return
	_side_sig = sig
	for c in _obj_side.get_children():
		c.queue_free()
	for o: Dictionary in side:
		var done := bool(o.get("done", false))
		var l := UITheme.wrap_label(("✓ " if done else "• ") + str(o["title"]), 15, UITheme.GOOD if done else UITheme.AMBER, 400)
		_obj_side.add_child(l)


## Camera shutter after E-1 takes a picture for the archive: a short white flash and a note.
func snap_flash() -> void:
	var fl := ColorRect.new()
	fl.color = Color(1, 1, 1, 0.0 if Settings.reduced_flashes else 0.35)
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fl)
	var lab := UITheme.label("◉ E-1 CAM · picture saved to the archive [J]", 15, UITheme.AMBER)
	lab.position = Vector2(24, get_viewport_rect().size.y - 92)
	add_child(lab)
	var tw := create_tween()
	tw.tween_property(fl, "color:a", 0.0, 0.35)
	tw.tween_callback(fl.queue_free)
	var tw2 := create_tween()
	tw2.tween_interval(2.6)
	tw2.tween_property(lab, "modulate:a", 0.0, 0.6)
	tw2.tween_callback(lab.queue_free)
