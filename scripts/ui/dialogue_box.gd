class_name DialogueBox
extends PanelContainer
## Blocking radio dialogue with visible transcript. [E]/[Space]/[Enter] advance,
## [Tab] skips the rest. Finishing and skipping both report through `finished`.

signal finished(id: String, skipped: bool)

var _lines: Array = []
var _i := 0
var _id := ""
var _speaker: Label
var _text: Label
var _hint: Label
var _shown := 0.0
var _typing := false
var _static_on := false


func _ready() -> void:
	# Bottom-centre, 820 px wide. Offsets are set explicitly so the box stays on screen
	# whatever size the parent has when this runs.
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -410.0
	offset_right = 410.0
	offset_top = -240.0
	offset_bottom = -40.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	custom_minimum_size = Vector2(820, 190)
	add_theme_stylebox_override("panel", UITheme.panel_style(0.93, UITheme.CYAN))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	_speaker = UITheme.label("", 16, UITheme.CYAN)
	v.add_child(_speaker)
	_text = UITheme.wrap_label("", 19, UITheme.IVORY, 790)
	_text.custom_minimum_size.y = 96
	v.add_child(_text)
	_hint = UITheme.label("[E / Space] Next    [Tab] Skip transmission", 14, UITheme.AMBER)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_hint)
	visible = false


func start(id: String, lines: Array) -> void:
	_id = id
	_lines = lines
	_i = 0
	visible = true
	_show_line()


func is_open() -> bool:
	return visible


func _show_line() -> void:
	var l: Dictionary = _lines[_i]
	var who := str(Mission.NAMES.get(l["speaker"], l["speaker"]))
	var kind := str(l.get("kind", ""))
	_speaker.text = ("RADIO · " if kind == "earth" else "") + who.to_upper()
	_speaker.add_theme_color_override("font_color", UITheme.AMBER if kind == "explorer" else UITheme.CYAN)
	_text.text = str(l["text"])
	_shown = 0.0
	_typing = not (Settings.text_instant or Settings.reduced_motion)
	_text.visible_characters = 0 if _typing else -1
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


func _process(delta: float) -> void:
	if not visible or not _typing:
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
	Audio.set_loop("static_loop", false)
	finished.emit(_id, skipped)
