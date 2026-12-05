class_name DialogueBox
extends Control
## The comms monitor: a full-screen "video call" for transmissions. The person talking
## fills the big feed with their name, role and location; everyone on the channel has a
## card on the right, and the transcript keeps every earlier line with the speaker's
## name in their colour. [E]/[Space]/[Enter] advance, [Tab] skips the rest.
## Finishing and skipping both report through `finished`.

signal finished(id: String, skipped: bool)

var _lines: Array = []
var _i := 0
var _id := ""
var _speaker: Label
var _text: Label
var _hint: Label
var _feed: Portrait
var _plate: PanelContainer
var _plate_name: Label
var _plate_role: Label
var _cards: VBoxContainer
var _card_nodes: Dictionary = {}
var _history: RichTextLabel
var _live: Label
var _link: Label
var _frame: PanelContainer
var _shown := 0.0
var _typing := false
var _t := 0.0
var _talk_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.01, 0.015, 0.9)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Monitor bezel.
	_frame = PanelContainer.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = 36
	_frame.offset_right = -36
	_frame.offset_top = 24
	_frame.offset_bottom = -24
	var bezel := UITheme.panel_style(0.98, Color(0.3, 0.48, 0.55), 14)
	bezel.bg_color = Color(0.025, 0.035, 0.045, 0.98)
	bezel.set_border_width_all(3)
	bezel.shadow_color = Color(0.3, 0.8, 1.0, 0.12)
	bezel.shadow_size = 18
	bezel.set_content_margin_all(16)
	_frame.add_theme_stylebox_override("panel", bezel)
	add_child(_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_frame.add_child(v)
	# Header: which link this is, live light, signal.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	v.add_child(head)
	head.add_child(UITheme.label("HALCYON-3 · COMMS", 15, UITheme.COPPER))
	_link = UITheme.label("", 15, UITheme.CYAN)
	head.add_child(_link)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_live = UITheme.label("● LIVE", 15, UITheme.WARN)
	head.add_child(_live)
	head.add_child(UITheme.label("SIGNAL ▮▮▮▮▯", 15, UITheme.GOOD))
	var rule := ColorRect.new()
	rule.color = Color(0.3, 0.48, 0.55, 0.6)
	rule.custom_minimum_size = Vector2(0, 2)
	v.add_child(rule)
	# Body: big feed on the left, the channel list on the right.
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	v.add_child(body)
	var feed_col := VBoxContainer.new()
	feed_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed_col.add_theme_constant_override("separation", 0)
	body.add_child(feed_col)
	_feed = Portrait.new()
	_feed.big = true
	_feed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feed.custom_minimum_size = Vector2(320, 180)
	feed_col.add_child(_feed)
	_plate = PanelContainer.new()
	feed_col.add_child(_plate)
	var pv := HBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	_plate.add_child(pv)
	_plate_name = UITheme.label("", 24, Color(0.05, 0.05, 0.06))
	pv.add_child(_plate_name)
	_plate_role = UITheme.label("", 16, Color(0.08, 0.08, 0.1))
	_plate_role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_child(_plate_role)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(300, 0)
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)
	side.add_child(UITheme.label("ON THE CHANNEL", 13, UITheme.DIM))
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 8)
	side.add_child(_cards)
	# Transcript: earlier lines above, the current line large below.
	var tr := PanelContainer.new()
	var trs := UITheme.panel_style(0.95, Color(0.22, 0.3, 0.34), 8)
	trs.bg_color = Color(0.02, 0.025, 0.03, 0.95)
	tr.add_theme_stylebox_override("panel", trs)
	v.add_child(tr)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	tr.add_child(tv)
	_history = RichTextLabel.new()
	_history.bbcode_enabled = true
	_history.scroll_following = true
	_history.custom_minimum_size = Vector2(0, 66)
	_history.add_theme_font_size_override("normal_font_size", 14)
	_history.add_theme_font_size_override("bold_font_size", 14)
	_history.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(_history)
	var now := HBoxContainer.new()
	now.add_theme_constant_override("separation", 12)
	tv.add_child(now)
	_speaker = UITheme.label("", 18, UITheme.CYAN)
	_speaker.custom_minimum_size = Vector2(190, 0)
	_speaker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	now.add_child(_speaker)
	_text = UITheme.wrap_label("", 20, UITheme.IVORY, 600)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size.y = 84
	now.add_child(_text)
	_hint = UITheme.label("[E / Space] Next    [Tab] Skip transmission", 14, UITheme.AMBER)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_hint)
	visible = false


func start(id: String, lines: Array) -> void:
	_id = id
	_lines = lines
	_i = 0
	_history.text = ""
	var earth := false
	for l in lines:
		if str(l.get("kind", "")) == "earth":
			earth = true
	_link.text = "DEEP-SPACE LINK · EARTH SETTLEMENT DIRECTORATE, DESK 3" if earth else "SHIP CHANNEL"
	_live.visible = true
	_build_cards()
	visible = true
	# The monitor switches on like an old tube, unless motion is reduced.
	if not Settings.reduced_motion:
		_frame.pivot_offset = _frame.size * 0.5
		_frame.scale = Vector2(1.0, 0.02)
		_frame.modulate = Color(2, 2, 2, 1)
		var tw := create_tween()
		tw.tween_property(_frame, "scale", Vector2(1, 1), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_frame, "modulate", Color(1, 1, 1, 1), 0.4)
	_show_line()


func is_open() -> bool:
	return visible


func _build_cards() -> void:
	for c in _cards.get_children():
		c.queue_free()
	_card_nodes = {}
	for l in _lines:
		var who := str(l["speaker"])
		if _card_nodes.has(who):
			continue
		var inf := Portrait.info(who)
		var card := PanelContainer.new()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var p := Portrait.new()
		p.who = who
		p.custom_minimum_size = Vector2(72, 72)
		h.add_child(p)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		h.add_child(cv)
		cv.add_child(UITheme.label(str(inf["name"]), 16, inf["color"]))
		cv.add_child(UITheme.label(str(inf["role"]), 13, UITheme.IVORY))
		cv.add_child(UITheme.label(str(inf["where"]), 12, UITheme.DIM))
		var state := UITheme.label("", 12, inf["color"])
		cv.add_child(state)
		_cards.add_child(card)
		_card_nodes[who] = {"card": card, "portrait": p, "state": state}


func _show_line() -> void:
	var l: Dictionary = _lines[_i]
	var who_id := str(l["speaker"])
	var inf := Portrait.info(who_id)
	var col: Color = inf["color"]
	var kind := str(l.get("kind", ""))
	# Earlier line goes into the transcript.
	if _i > 0:
		var prev: Dictionary = _lines[_i - 1]
		var pinf := Portrait.info(str(prev["speaker"]))
		_history.append_text("[color=#%s][b]%s:[/b][/color] [color=#b8b0a6]%s[/color]\n" % [
			(pinf["color"] as Color).to_html(false), str(pinf["name"]).to_upper(), str(prev["text"])])
	_feed.who = who_id
	_plate_name.text = str(inf["name"]).to_upper()
	_plate_role.text = "%s  ·  %s" % [inf["role"], inf["where"]]
	var ps := StyleBoxFlat.new()
	ps.bg_color = col
	ps.set_content_margin_all(8)
	ps.content_margin_left = 14
	_plate.add_theme_stylebox_override("panel", ps)
	_speaker.text = ("RADIO · " if kind == "earth" else "") + str(inf["name"]).to_upper()
	_speaker.add_theme_color_override("font_color", col)
	_text.text = str(l["text"])
	for k in _card_nodes:
		var cn: Dictionary = _card_nodes[k]
		var on: bool = k == who_id
		var cs := UITheme.panel_style(0.95, (Portrait.info(k)["color"] as Color) if on else Color(0.2, 0.22, 0.24), 6)
		cs.set_content_margin_all(6)
		if on:
			cs.set_border_width_all(3)
			cs.bg_color = (Portrait.info(k)["color"] as Color).darkened(0.8)
		(cn["card"] as PanelContainer).add_theme_stylebox_override("panel", cs)
		(cn["card"] as PanelContainer).modulate = Color(1, 1, 1, 1.0 if on else 0.55)
		(cn["state"] as Label).text = "▶ SPEAKING" if on else "listening"
	_shown = 0.0
	_typing = not (Settings.text_instant or Settings.reduced_motion)
	_text.visible_characters = 0 if _typing else -1
	_talk_left = clampf(_text.text.length() / 45.0, 1.0, 6.0)
	_set_speaking(who_id, true)
	match kind:
		"earth":
			Audio.play("radio_blip")
			Audio.set_loop("static_loop", true, -26.0)
		"computer":
			Audio.play("beep", -4.0)
			Audio.set_loop("static_loop", false)
		"explorer":
			Audio.play("chirp_happy" if _i % 2 == 0 else "chirp_curious", -4.0)
			Audio.set_loop("static_loop", false)


func _set_speaking(who_id: String, on: bool) -> void:
	_feed.speaking = on
	for k in _card_nodes:
		(_card_nodes[k]["portrait"] as Portrait).speaking = on and k == who_id


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_live.modulate.a = 1.0 if Settings.reduced_motion else 0.55 + 0.45 * absf(sin(_t * 2.5))
	if _talk_left > 0.0:
		_talk_left -= delta
		if _talk_left <= 0.0:
			_set_speaking("", false)
	if not _typing:
		return
	_shown += delta * 55.0
	_text.visible_characters = int(_shown)
	if _shown >= _text.text.length():
		_typing = false
		_text.visible_characters = -1


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("skip"):
		get_viewport().set_input_as_handled()
		_end(true)
	elif event.is_action_pressed("advance") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		advance()


func advance() -> void:
	if _typing:
		_typing = false
		_text.visible_characters = -1
		return
	_i += 1
	if _i >= _lines.size():
		_end(false)
	else:
		_show_line()


func _end(skipped: bool) -> void:
	if not visible:
		return
	visible = false
	_frame.scale = Vector2.ONE
	_frame.modulate = Color.WHITE
	Audio.set_loop("static_loop", false)
	finished.emit(_id, skipped)
