class_name GameUI
extends CanvasLayer
## Owns every 2D screen: title menu, pause menu, settings, save/load, controls,
## ship terminal, messages, plus the HUD, dialogue box, map and journal.
## Screens call back into Main for anything that changes the game.

var main: Node
var root: Control
var hud: HUD
var dialogue: DialogueBox
var map_view: MapView
var route_view: RouteView
var journal: JournalView
var fader: ColorRect

var _backdrop: TitleBackdrop
var _title: Control
var _title_status: Label
var _continue_btn: Button
var _menu_layer: Control
var _stack: Array[Control] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.make()
	add_child(root)
	hud = HUD.new()
	hud.main = main
	hud.visible = false
	root.add_child(hud)
	dialogue = DialogueBox.new()
	root.add_child(dialogue)
	map_view = MapView.new()
	map_view.main = main
	root.add_child(map_view)
	route_view = RouteView.new()
	route_view.main = main
	root.add_child(route_view)
	journal = JournalView.new()
	root.add_child(journal)
	_menu_layer = Control.new()
	_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_menu_layer)
	_build_title()
	# Menus opened from the title screen (difficulty, load, settings...) must draw above it.
	root.move_child(_title, _menu_layer.get_index())
	fader = ColorRect.new()
	fader.color = Color(0, 0, 0, 0)
	fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fader)


func fade_to(alpha: float, dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(fader, "color:a", alpha, dur)
	await tw.finished


# -------------------------------------------------------------- stacking

func push(panel: Control) -> void:
	if not _stack.is_empty():
		_stack.back().visible = false
	_stack.append(panel)
	_menu_layer.add_child(panel)
	_focus_first(panel)


func pop() -> void:
	if _stack.is_empty():
		return
	var p: Control = _stack.pop_back()
	p.queue_free()
	if not _stack.is_empty():
		_stack.back().visible = true
		_focus_first(_stack.back())


func clear_menus() -> void:
	for p in _stack:
		p.queue_free()
	_stack.clear()


func menu_depth() -> int:
	return _stack.size()


func _focus_first(n: Node) -> void:
	for c in n.get_children():
		if c is Button and not (c as Button).disabled:
			(c as Button).grab_focus.call_deferred()
			return
		_focus_first(c)
		if get_viewport().gui_get_focus_owner() != null:
			return


func _panel(title_text: String, width := 520.0) -> Array:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(bg)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(width, 0)
	p.add_theme_stylebox_override("panel", UITheme.panel_style(0.97, UITheme.COPPER))
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	if title_text != "":
		v.add_child(UITheme.title(title_text))
	return [center, v]


# ------------------------------------------------------------------ title

func _build_title() -> void:
	_title = Control.new()
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_title)
	_backdrop = TitleBackdrop.new()
	_title.add_child(_backdrop)
	# Dark wash on the left so the menu reads over the picture.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.02, 0.02, 0.86))
	grad.set_color(1, Color(0.03, 0.02, 0.02, 0.0))
	grad.add_point(0.55, Color(0.03, 0.02, 0.02, 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.custom_minimum_size = Vector2(760, 0)
	shade.size.x = 760
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shade)
	var v := VBoxContainer.new()
	v.position = Vector2(90, 120)
	v.add_theme_constant_override("separation", 12)
	_title.add_child(v)
	var name_label := UITheme.label("FIRST BREATH", 64, UITheme.IVORY)
	name_label.add_theme_color_override("font_outline_color", Color(0.3, 0.15, 0.08))
	name_label.add_theme_constant_override("outline_size", 10)
	v.add_child(name_label)
	v.add_child(UITheme.label("Make a dead valley ready for two thousand sleepers", 20, UITheme.AMBER))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	v.add_child(gap)
	_continue_btn = UITheme.button("Continue", func() -> void: main.continue_game())
	v.add_child(_continue_btn)
	_title_status = UITheme.wrap_label("", 14, UITheme.DIM, 420)
	v.add_child(_title_status)
	v.add_child(UITheme.button("New Game", _open_difficulty))
	v.add_child(UITheme.button("Load Game", func() -> void: open_saveload(false)))
	v.add_child(UITheme.button("Settings", open_settings))
	v.add_child(UITheme.button("Controls", open_controls))
	v.add_child(UITheme.button("Quit", func() -> void: get_tree().quit()))
	var foot := UITheme.label("Offline · original procedural art and sound · Godot 4.3", 13, UITheme.DIM)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(90, -40)
	_title.add_child(foot)


func show_title(on: bool) -> void:
	_title.visible = on
	_backdrop.set_process(on)
	_backdrop._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		refresh_title()


func refresh_title() -> void:
	var slot := SaveSystem.most_recent_valid()
	_continue_btn.disabled = slot == ""
	_backdrop.set_chapter(1)
	if slot == "":
		_title_status.text = "No saved campaign yet."
	else:
		for info in SaveSystem.list_slots():
			if info["slot"] == slot:
				var s: Dictionary = info["summary"]
				var ch := int(s.get("chapter", 1))
				var names: Array = GameState.CHAPTER_NAMES
				var cname: String = names[clampi(ch, 1, names.size()) - 1]
				_backdrop.set_chapter(ch)
				_title_status.text = "Chapter %d · %s — %s\n%s" % [ch, cname, s.get("clock_text", ""), s.get("objective", "")]
	if main != null and main.dev_mode:
		_title_status.text += "\n[DEV MODE: saves go to user://dev_saves, F1 opens stage jumps]"
	if not _continue_btn.disabled:
		_continue_btn.grab_focus.call_deferred()


func _open_difficulty() -> void:
	var parts := _panel("New campaign — difficulty", 620)
	var v: VBoxContainer = parts[1]
	v.add_child(UITheme.wrap_label("The story and objectives are the same on every preset. You can see the preset on each save.", 15, UITheme.DIM, 590))
	for key in ["relaxed", "standard", "hard"]:
		var d: Dictionary = GameState.DIFFICULTY[key]
		var b := UITheme.button(str(d["label"]), func() -> void:
			clear_menus()
			main.new_game(key))
		v.add_child(b)
		v.add_child(UITheme.wrap_label(str(d["desc"]), 14, UITheme.DIM, 590))
	v.add_child(UITheme.button("Back", pop))
	push(parts[0])


# ---------------------------------------------------------------- pause

func open_pause() -> void:
	var parts := _panel("Paused", 420)
	var v: VBoxContainer = parts[1]
	v.add_child(UITheme.label(GameState.clock_text() + " · " + str(GameState.DIFFICULTY[str(GameState.data.get("difficulty", "standard"))]["label"]), 15, UITheme.DIM))
	v.add_child(UITheme.button("Resume", func() -> void: main.close_pause()))
	var save_btn := UITheme.button("Save Game", func() -> void: open_saveload(true))
	var why: String = main.save_block_reason()
	save_btn.disabled = why != ""
	v.add_child(save_btn)
	if why != "":
		v.add_child(UITheme.wrap_label(why, 14, UITheme.DIM, 380))
	v.add_child(UITheme.button("Load Game", func() -> void: open_saveload(false)))
	if main.can_unstick():
		v.add_child(UITheme.button("Stuck? Move E-1 to a safe spot", func() -> void: main.unstick()))
	v.add_child(UITheme.button("Journal", func() -> void:
		main.close_pause()
		main.open_overlay("journal")))
	v.add_child(UITheme.button("Settings", open_settings))
	v.add_child(UITheme.button("Controls", open_controls))
	v.add_child(UITheme.button("Save and quit to title", func() -> void: main.quit_to_title()))
	push(parts[0])


# ------------------------------------------------------------- settings

func open_settings() -> void:
	var parts := _panel("Settings", 560)
	var v: VBoxContainer = parts[1]
	v.add_child(UITheme.label("Stored on this computer; separate from campaign saves.", 14, UITheme.DIM))
	for s in [["master_volume", "Master volume"], ["music_volume", "Music volume"], ["sfx_volume", "Effects volume"]]:
		var h := HBoxContainer.new()
		var l := UITheme.label(s[1], 16)
		l.custom_minimum_size = Vector2(180, 0)
		h.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(Settings.get(s[0]))
		sl.custom_minimum_size = Vector2(300, 24)
		var key: String = s[0]
		sl.value_changed.connect(func(val: float) -> void:
			Settings.set_and_save(key, val)
			Audio.play("ui_click"))
		h.add_child(sl)
		v.add_child(h)
	for s in [["reduced_motion", "Reduced motion (less shake, sway and particle drift)"],
			["reduced_flashes", "Reduced flashes (no strobing warnings or flickers)"],
			["text_instant", "Show dialogue text instantly"],
			["objective_markers", "Objective markers (arrow to the next exact target)"],
			["fullscreen", "Fullscreen"]]:
		var cb := CheckBox.new()
		cb.text = s[1]
		cb.button_pressed = bool(Settings.get(s[0]))
		var key2: String = s[0]
		cb.toggled.connect(func(on: bool) -> void: Settings.set_and_save(key2, on))
		v.add_child(cb)
	var gh := HBoxContainer.new()
	var gl := UITheme.label("Graphics quality", 16)
	gl.custom_minimum_size = Vector2(180, 0)
	gh.add_child(gl)
	var ob := OptionButton.new()
	for nm in Settings.GRAPHICS_NAMES:
		ob.add_item(nm)
	ob.selected = Settings.graphics
	ob.item_selected.connect(func(i: int) -> void: Settings.set_and_save("graphics", i))
	gh.add_child(ob)
	v.add_child(gh)
	v.add_child(UITheme.wrap_label("Low: no shadows, fewer stones — for weak or office graphics. Shadows change at once; ground detail from the next area you enter.", 14, UITheme.DIM, 520))
	var ab := CheckBox.new()
	ab.text = "Lower the quality by itself when the game stutters"
	ab.button_pressed = Settings.auto_graphics
	ab.toggled.connect(func(on: bool) -> void: Settings.set_and_save("auto_graphics", on))
	v.add_child(ab)
	v.add_child(UITheme.wrap_label("Radio and computer lines are always shown as on-screen transcripts.", 14, UITheme.DIM, 520))
	v.add_child(UITheme.button("Back", pop))
	push(parts[0])


func open_controls() -> void:
	var parts := _panel("Controls", 640)
	var v: VBoxContainer = parts[1]
	var rows := [
		["W A S D / arrows", "Drive (relative to the camera)"],
		["E", "Use the highlighted object"],
		["Q", "Scan: nearby readings and an approximate bearing"],
		["M", "Map"],
		["J", "Expedition Journal"],
		["B", "Construction view: plan the supply route (opens in Chapter 2)"],
		["Mouse wheel / + -", "Zoom"],
		["E / Space / Enter", "Next line in a transmission"],
		["Tab", "Skip a transmission (same result as listening)"],
		["Space / Enter / Esc", "Skip a cutscene"],
		["Esc", "Pause menu / close a screen"],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	for r in rows:
		grid.add_child(UITheme.label("[%s]" % r[0], 16, UITheme.AMBER))
		grid.add_child(UITheme.label(r[1], 16))
	v.add_child(grid)
	v.add_child(UITheme.button("Back", pop))
	push(parts[0])


# ------------------------------------------------------------ save/load

func open_saveload(saving: bool) -> void:
	var parts := _panel("Save Game" if saving else "Load Game", 720)
	var v: VBoxContainer = parts[1]
	_fill_saveload(v, saving)
	push(parts[0])


func _fill_saveload(v: VBoxContainer, saving: bool) -> void:
	for info in SaveSystem.list_slots():
		var slot: String = info["slot"]
		if saving and not slot in SaveSystem.MANUAL_SLOTS:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var desc := VBoxContainer.new()
		desc.custom_minimum_size = Vector2(430, 0)
		var head := str(info["name"])
		if str(info.get("label", "")) != "":
			head += " — " + str(info["label"])
		desc.add_child(UITheme.label(head, 17, UITheme.IVORY))
		if bool(info["ok"]):
			var s: Dictionary = info["summary"]
			desc.add_child(UITheme.wrap_label("%s · %s · %s · %s" % [s.get("clock_text", ""), s.get("location", ""), s.get("objective", ""), str(s.get("difficulty", "")).capitalize()], 14, UITheme.DIM, 430))
			desc.add_child(UITheme.label("Saved %s" % str(info.get("saved_at_text", "")).replace("T", " "), 13, UITheme.DIM))
		elif bool(info["missing"]):
			desc.add_child(UITheme.label("Empty", 14, UITheme.DIM))
		else:
			desc.add_child(UITheme.wrap_label("WARNING: unreadable save. %s Other slots are not affected." % info["error"], 14, UITheme.WARN, 430))
		row.add_child(desc)
		if saving:
			var name_edit := LineEdit.new()
			name_edit.placeholder_text = "Name (optional)"
			name_edit.text = str(info.get("label", ""))
			name_edit.custom_minimum_size = Vector2(150, 36)
			name_edit.max_length = 32
			row.add_child(name_edit)
			var b := UITheme.button("Save", func() -> void: main.manual_save(slot, name_edit.text))
			b.custom_minimum_size = Vector2(90, 36)
			row.add_child(b)
		else:
			var b2 := UITheme.button("Load", func() -> void: main.load_game(slot))
			b2.custom_minimum_size = Vector2(90, 36)
			b2.disabled = not bool(info["ok"])
			row.add_child(b2)
		v.add_child(row)
	v.add_child(UITheme.button("Back", pop))


# ------------------------------------------------------------- terminal

var _terminal_page := "status"


func open_terminal(page := "") -> void:
	if page != "":
		_terminal_page = page
	clear_menus()
	var parts := _panel("", 900)
	var v: VBoxContainer = parts[1]
	# Dress the panel as the console's big monitor: cyan bezel, glow, a status header.
	var mon: PanelContainer = (parts[0] as Control).get_child(1)
	var bezel := UITheme.panel_style(0.98, Color(0.3, 0.6, 0.7), 12)
	bezel.bg_color = Color(0.02, 0.035, 0.045, 0.98)
	bezel.set_border_width_all(3)
	bezel.shadow_color = Color(0.3, 0.8, 1.0, 0.15)
	bezel.shadow_size = 16
	bezel.set_content_margin_all(18)
	mon.add_theme_stylebox_override("panel", bezel)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(UITheme.title("VESTA · MAIN TERMINAL", 24))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(UITheme.label("● ONLINE", 15, UITheme.GOOD))
	head.add_child(UITheme.label("MERIDIAN LINK: " + ("OPEN" if GameState.has_flag(Mission.CONTACT) else "—"), 15, UITheme.CYAN))
	v.add_child(head)
	var rule := ColorRect.new()
	rule.color = Color(0.3, 0.6, 0.7, 0.5)
	rule.custom_minimum_size = Vector2(0, 2)
	v.add_child(rule)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	var pages := [["status", "Status"], ["queue", "Work queue"], ["fab", "Fabrication"], ["water", "Water & power"]]
	var ch2: bool = GameState.has_flag(Mission.CH1)
	var ch3: bool = GameState.has_flag(Chapter3.BRIEF)
	if ch3:
		pages.append(["irrigation", "Irrigation & shore"])
	elif _terminal_page == "irrigation":
		_terminal_page = "status"
	for pg in pages:
		var key: String = pg[0]
		var b := UITheme.button(("> " if key == _terminal_page else "") + str(pg[1]), func() -> void: open_terminal(key))
		b.disabled = key != "status" and not ch2
		tabs.add_child(b)
	v.add_child(tabs)
	match _terminal_page:
		"queue":
			_terminal_queue(v)
		"fab":
			_terminal_fab(v)
		"water":
			_terminal_water(v)
		"irrigation":
			_terminal_irrigation(v)
		_:
			_terminal_status(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var wait_btn := UITheme.button("Rest until jobs finish", func() -> void:
		var why: String = main.start_wait()
		if why != "":
			hud.toast(why, "info"))
	wait_btn.disabled = not Works.busy()
	row.add_child(wait_btn)
	if ch3:
		row.add_child(UITheme.button("Rest until morning", func() -> void:
			var nm := Habitat.next_morning(GameState.clock())
			var body := "Time runs fast until %s (%.1f hours). Plants grow, jobs run, the greenhouse keeps going. Resting stops early if something fails.\n\nReserves: E-1 charge %d%%%s. Lake %.0f m³. Storage: polymer %d, alloy %d, control boards %d.\nIrrigation: %s.\nForecast: %s" % [
				GameState.clock_text(nm), (nm - GameState.clock()) / 60.0, int(GameState.battery()), " (charges in the cradle)" if main.world_name == "interior" else "",
				Works.lake(), Works.inv("polymer"), Works.inv("alloy"), Works.inv("circuit"),
				"running, %.1f of %.1f L/min asked" % [Habitat.total_demand(), Habitat.CAPACITY] if Habitat.manifold_ok() else ("STOPPED" if str(Habitat.h()["fault"]) != "" else "not installed"),
				Weather.forecast_text()]
			confirm("REST UNTIL MORNING", body, "Rest", func() -> void:
				var why: String = main.start_rest_morning()
				if why != "":
					hud.toast(why, "info"))))
	row.add_child(UITheme.button("Journal", func() -> void:
		main.close_overlay()
		main.open_overlay("journal")))
	row.add_child(UITheme.button("Map", func() -> void:
		main.close_overlay()
		main.open_overlay("map")))
	row.add_child(UITheme.button("Close", func() -> void: main.close_overlay()))
	v.add_child(row)
	if not Works.busy():
		v.add_child(UITheme.wrap_label("Rest until jobs finish is available while a job runs or the pump fills the lake. It stops at the first fault." + (" Rest until morning is always available." if ch3 else ""), 13, UITheme.DIM, 680))
	push(parts[0])


func _grid(v: VBoxContainer, rows: Array, width := 450.0) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	for r in rows:
		grid.add_child(UITheme.label(r[0], 15, UITheme.CYAN))
		grid.add_child(UITheme.wrap_label(r[1], 15, UITheme.IVORY, width))
	v.add_child(grid)


func _terminal_status(v: VBoxContainer) -> void:
	var f := func(flag: String) -> bool: return GameState.has_flag(flag)
	var heavy := Mission.HEAVY_SERIAL + (" — dormant" if f.call(Mission.HEAVY) else " — not yet inspected")
	if bool(Works.robot()["awake"]):
		var sl: Array = Works.status_lines()
		heavy = str(sl[0]) if not sl.is_empty() else heavy
	var jobs := Works.open_jobs()
	var rows := [
		["Ship power", "Auxiliary, %.0f of %.0f kW in use" % [float(Works.power_load()["total"]), Works.POWER_CAP] if f.call(Mission.AUX) else "None"],
		["Explorer E-1 charge", "%d%%%s" % [int(GameState.battery()), " — reserve mode" if GameState.in_reserve() else ""]],
		["External antenna", "Aligned, beacon on" if f.call(Mission.ALIGNED) else ("Braced, not aligned" if f.call(Mission.STABILIZED) else "Missing — last telemetry north-east")],
		["Meridian link", "Established" if f.call(Mission.CONTACT) else ("Carrier waiting" if f.call(Mission.ALIGNED) else "No signal")],
		["Cargo bay", "Unlocked · crates home: %d of 6" % Works.crates_home() if f.call(Mission.BAY) else "Sealed by mission control"],
		["Heavy unit", heavy],
		["Work queue", ("%d open job%s — see Work queue" % [jobs.size(), "" if jobs.size() == 1 else "s"]) if not jobs.is_empty() else ("Empty." if f.call(Mission.CH1) else "Empty. Work orders come online with the heavy unit.")],
		["Lake", "%.0f m³ (target %.0f)" % [Works.lake(), Works.LAKE_TARGET] if bool(Works.w()["water"]["pump"]) else "No supply yet"],
		["Forecast", Weather.forecast_text()],
		["Clock", GameState.clock_text()],
	]
	_grid(v, rows)


func _terminal_queue(v: VBoxContainer) -> void:
	v.add_child(UITheme.wrap_label("Jobs run in order. The heavy unit takes the first job that is not blocked; blocked jobs say what they wait for. Inputs are reserved once and used on completion; cancelling releases them.", 14, UITheme.DIM, 680))
	var any := false
	for j in Works.jobs():
		var st := str(j["state"])
		if st == "cancelled":
			continue
		if st == "done" and GameState.clock() - float(j.get("done_at", 0.0)) > 240.0:
			continue
		any = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var desc := VBoxContainer.new()
		desc.custom_minimum_size = Vector2(540, 0)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var unit := "Heavy unit" if str(Works.KINDS[str(j["kind"])]["unit"]) == "robot" else "Fabricator"
		desc.add_child(UITheme.label("#%d  %s  (%s)" % [int(j["id"]), Works.job_label(j), unit], 16, UITheme.IVORY))
		var col := UITheme.WARN if st == "waiting" else (UITheme.GOOD if st == "done" else UITheme.CYAN)
		desc.add_child(UITheme.wrap_label(("WAITING: " if st == "waiting" else "") + Works.job_status(j), 14, col, 540))
		var res: Dictionary = j["reserve"]
		if not res.is_empty():
			var items := []
			for k in res:
				items.append("%s ×%d" % [Works.item_name(k), int(res[k])])
			var tag := "used" if st == "done" else ("reserved" if bool(j["reserved"]) else "not reserved yet")
			desc.add_child(UITheme.wrap_label("Inputs (%s): %s" % [tag, ", ".join(items)], 13, UITheme.DIM, 540))
		row.add_child(desc)
		if st != "done" and not bool(j.get("fixed", false)):
			var id := int(j["id"])
			var b := UITheme.button("Cancel", func() -> void:
				var why := Works.cancel(id)
				if why != "":
					hud.toast(why, "warn")
				open_terminal("queue"))
			b.custom_minimum_size = Vector2(100, 34)
			b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(b)
		v.add_child(row)
	if not any:
		v.add_child(UITheme.label("No jobs. Queue work in the field ([E] on markers) or in the construction view [B].", 15, UITheme.DIM))


func _terminal_fab(v: VBoxContainer) -> void:
	var rows := []
	for k in ["alloy", "polymer", "circuit", "pump_impeller", "pipe_segment", "pump_unit"]:
		rows.append([Works.item_name(k), "%d in storage · %d reserved · %d free" % [Works.inv(k), Works.reserved(k), Works.available(k)]])
	_grid(v, rows, 380.0)
	var pump_done := Works.has_open("fab_pump") or Works.was_done("fab_pump")
	var needs := []
	for k in Works.PUMP_COST:
		needs.append("%s ×%d" % [Works.item_name(k), int(Works.PUMP_COST[k])])
	var miss := Works.missing_text(Works.PUMP_COST)
	v.add_child(UITheme.wrap_label("Pump unit: %s. %s" % [", ".join(needs),
		"Ordered." if pump_done else ("All parts free in storage." if miss == "" else "Missing now: %s — it will wait for them." % miss)], 15, UITheme.IVORY, 680))
	var b := UITheme.button("Queue: fabricate the pump unit", func() -> void:
		var r := Works.queue_pump()
		if not bool(r["ok"]):
			hud.toast(str(r["reason"]), "warn")
		else:
			Mission.autosave_requested.emit("pump_ordered")
		open_terminal("fab"))
	b.disabled = pump_done or not GameState.has_flag(Chapter2.WATER_TALK)
	v.add_child(b)
	v.add_child(UITheme.wrap_label("Pipe segments are queued by confirming a route in the construction view [B].", 14, UITheme.DIM, 680))
	var crates := []
	for k in WorldLayout.CRATES:
		var st := Works.crate_state(k)
		var where: String = {"field": "in the valley", "towing": "in tow", "delivered": "in the bay — reclaim at the work area", "reclaimed": "reclaimed"}.get(st, st)
		crates.append("%s: %s" % [k.insert(1, "-"), where])
	v.add_child(UITheme.wrap_label("Cargo crates — " + "; ".join(crates) + ".", 14, UITheme.DIM, 680))


func _terminal_water(v: VBoxContainer) -> void:
	var ws := Works.water_status()
	for l in ws["lines"]:
		var line := str(l)
		var urgent := line.contains("STOPPED") or line.contains("DISCONNECTED") or line.contains("OVERLOAD") or line.contains("LOW PRODUCTION")
		v.add_child(UITheme.wrap_label(("WARNING: " if urgent else "") + line, 15, UITheme.WARN if urgent else UITheme.IVORY, 680))
	var pw := Works.power_load()
	var parts := []
	for p in pw["parts"]:
		parts.append("%s %.0f kW" % [p[0], float(p[1])])
	v.add_child(UITheme.wrap_label("Power draw: " + ", ".join(parts) + ".", 14, UITheme.DIM, 680))


func _terminal_irrigation(v: VBoxContainer) -> void:
	for l in Chapter3.irrigation_lines():
		var line := str(l)
		var urgent := line.contains("STOPPED") or line.contains("OVER CAPACITY") or line.contains("CLOSED")
		v.add_child(UITheme.wrap_label(line, 15, UITheme.WARN if urgent else UITheme.IVORY, 820))
	var any := false
	for p in Habitat.PATCH_ORDER:
		if not Habitat.has_branch(p):
			continue
		any = true
		var b: Dictionary = Habitat.branches()[p]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl := UITheme.label("%s branch" % Habitat.patch_name(p), 15, UITheme.CYAN)
		lbl.custom_minimum_size = Vector2(220, 0)
		row.add_child(lbl)
		var on := bool(b["on"])
		var prio := int(b["prio"])
		var pid: String = p
		row.add_child(UITheme.button("Valve: " + ("open" if on else "closed"), func() -> void:
			Habitat.set_branch(pid, not on, prio)
			open_terminal("irrigation")))
		for pr in [1, 2, 3]:
			var pv: int = pr
			var pb := UITheme.button(("> " if pv == prio else "") + ["", "Low", "Normal", "High"][pv], func() -> void:
				Habitat.set_branch(pid, on, pv)
				open_terminal("irrigation"))
			row.add_child(pb)
		v.add_child(row)
	if not any:
		v.add_child(UITheme.wrap_label("No drip branches yet. Connect them at the survey flags once the manifold is installed.", 14, UITheme.DIM, 820))
	v.add_child(UITheme.wrap_label("SHORE PATCHES", 15, UITheme.AMBER, 820))
	for p in Habitat.PATCH_ORDER:
		v.add_child(UITheme.wrap_label(Habitat.reading(p), 13, UITheme.IVORY if not Habitat.plants_in(p).is_empty() else UITheme.DIM, 820))
	var sv: Dictionary = Habitat.h()["survey"]
	if not sv.is_empty():
		v.add_child(UITheme.wrap_label("Since the first survey (%s): greenery %.0f → %.0f m²." % [GameState.clock_text(float(sv["clock"])), float(sv["area"]), Habitat.greenery_area()], 14, UITheme.GOOD, 820))


# -------------------------------------------------------------- plant catalogue

func open_catalogue(cb: Callable, on_pick := Callable()) -> void:
	var cat := PlantCatalog.new()
	cat.pick_mode = on_pick.is_valid()
	cat.closed.connect(func() -> void:
		pop()
		if cb.is_valid():
			cb.call())
	cat.picked.connect(func(k: String) -> void:
		pop()
		on_pick.call(k))
	push(cat)


# -------------------------------------------------------------- message

func message(title_text: String, body: String, button_text := "Continue", cb: Callable = Callable()) -> void:
	var parts := _panel(title_text, 640)
	var v: VBoxContainer = parts[1]
	v.add_child(UITheme.wrap_label(body, 17, UITheme.IVORY, 600))
	v.add_child(UITheme.button(button_text, func() -> void:
		pop()
		if cb.is_valid():
			cb.call()))
	push(parts[0])


func confirm(title_text: String, body: String, yes_text: String, cb: Callable) -> void:
	var parts := _panel(title_text, 600)
	var v: VBoxContainer = parts[1]
	v.add_child(UITheme.wrap_label(body, 17, UITheme.IVORY, 560))
	v.add_child(UITheme.button(yes_text, func() -> void:
		pop()
		cb.call()))
	v.add_child(UITheme.button("Cancel", pop))
	push(parts[0])


# ------------------------------------------------------------------ dev

func open_dev() -> void:
	var parts := _panel("DEV — stage jump (dev saves only)", 520)
	var v: VBoxContainer = parts[1]
	var stages := [
		[2, "Power on"], [4, "Ramp open, outside"], [6, "Outside, antenna seen"],
		[8, "Antenna reached"], [9, "Antenna braced"], [10, "Antenna aligned"], [12, "Contact done, bay open"],
		[13, "Chapter 1 complete (start Chapter 2)"],
		[20, "Chapter 2 complete (start Chapter 3)"],
	]
	for s in stages:
		var n: int = s[0]
		v.add_child(UITheme.button(s[1], func() -> void:
			clear_menus()
			main.dev_jump(n)))
	v.add_child(UITheme.button("Fill charge", func() -> void:
		GameState.charge(100.0)
		clear_menus()
		main.close_pause()))
	v.add_child(UITheme.button("Close", func() -> void:
		clear_menus()
		main.close_pause()))
	push(parts[0])
