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
var journal: JournalView
var fader: ColorRect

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
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.05, 0.035, 0.03))
	grad.set_color(1, Color(0.42, 0.24, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	bg.texture = gt
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	_title.add_child(bg)
	var dust := CPUParticles2D.new()
	dust.amount = 90 if not Settings.reduced_motion else 30
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(700, 400)
	dust.position = Vector2(640, 360)
	dust.direction = Vector2(1, -0.1)
	dust.spread = 20.0
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 10.0
	dust.initial_velocity_max = 40.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 3.0
	dust.color = Color(1.0, 0.8, 0.6, 0.35)
	_title.add_child(dust)
	var v := VBoxContainer.new()
	v.position = Vector2(90, 120)
	v.add_theme_constant_override("separation", 12)
	_title.add_child(v)
	var name_label := UITheme.label("FIRST BREATH", 64, UITheme.IVORY)
	name_label.add_theme_color_override("font_outline_color", Color(0.3, 0.15, 0.08))
	name_label.add_theme_constant_override("outline_size", 10)
	v.add_child(name_label)
	v.add_child(UITheme.label("Chapter 1 — The Last Signal", 22, UITheme.AMBER))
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
	if on:
		refresh_title()


func refresh_title() -> void:
	var slot := SaveSystem.most_recent_valid()
	_continue_btn.disabled = slot == ""
	if slot == "":
		_title_status.text = "No saved campaign yet."
	else:
		for info in SaveSystem.list_slots():
			if info["slot"] == slot:
				var s: Dictionary = info["summary"]
				_title_status.text = "%s — %s — %s" % [info["name"], s.get("clock_text", ""), s.get("objective", "")]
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
		["B", "Construction view (locked in Chapter 1)"],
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

func open_terminal() -> void:
	var parts := _panel("Main terminal — VESTA", 600)
	var v: VBoxContainer = parts[1]
	var f := func(flag: String) -> bool: return GameState.has_flag(flag)
	var rows := [
		["Ship power", "Auxiliary (reactor offline, cold)" if f.call(Mission.AUX) else "None"],
		["Explorer E-1 charge", "%d%%%s" % [int(GameState.battery()), " — reserve mode" if GameState.in_reserve() else ""]],
		["External antenna", "Aligned, beacon on" if f.call(Mission.ALIGNED) else ("Braced, not aligned" if f.call(Mission.STABILIZED) else "Missing — last telemetry north-east")],
		["Earth link", "Established" if f.call(Mission.CONTACT) else ("Carrier waiting" if f.call(Mission.ALIGNED) else "No signal")],
		["Cargo bay", "Unlocked" if f.call(Mission.BAY) else "Sealed by mission control"],
		["Heavy unit", Mission.HEAVY_SERIAL + (" — dormant" if f.call(Mission.HEAVY) else " — not yet inspected")],
		["Work queue", "Empty. Work orders come online with the heavy unit."],
		["Rest / time acceleration", "Not available yet (no running jobs)."],
		["Forecast", "Dust settling. No storm expected today."],
		["Clock", GameState.clock_text()],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	for r in rows:
		grid.add_child(UITheme.label(r[0], 15, UITheme.CYAN))
		grid.add_child(UITheme.wrap_label(r[1], 15, UITheme.IVORY, 330))
	v.add_child(grid)
	v.add_child(UITheme.button("Open journal", func() -> void:
		main.close_overlay()
		main.open_overlay("journal")))
	v.add_child(UITheme.button("Open map", func() -> void:
		main.close_overlay()
		main.open_overlay("map")))
	v.add_child(UITheme.button("Close", func() -> void: main.close_overlay()))
	push(parts[0])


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
