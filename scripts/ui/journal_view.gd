class_name JournalView
extends PanelContainer
## Expedition Journal: E-1's dated entries, radio transcripts and story events.

var _list: RichTextLabel
var _filter := "all"
var _buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 80
	offset_right = -80
	offset_top = 50
	offset_bottom = -50
	add_theme_stylebox_override("panel", UITheme.panel_style(0.96))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(UITheme.title("EXPEDITION JOURNAL — E-1"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	for f in [["all", "All"], ["note", "Notes"], ["radio", "Radio"]]:
		var b := UITheme.button(f[1], _set_filter.bind(f[0]))
		b.custom_minimum_size = Vector2(110, 36)
		b.toggle_mode = true
		head.add_child(b)
		_buttons[f[0]] = b
	_list = RichTextLabel.new()
	_list.bbcode_enabled = true
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.scroll_following = false
	_list.add_theme_font_size_override("normal_font_size", 17)
	_list.add_theme_font_size_override("bold_font_size", 18)
	v.add_child(_list)
	v.add_child(UITheme.label("[J] or [Esc] Close    Scroll with the mouse wheel", 14, UITheme.AMBER))
	visible = false


func open() -> void:
	visible = true
	refresh()


func _set_filter(f: String) -> void:
	_filter = f
	refresh()


func refresh() -> void:
	for k in _buttons:
		(_buttons[k] as Button).button_pressed = k == _filter
	var entries: Array = GameState.data.get("journal", [])
	var t := ""
	for i in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[i]
		var kind := str(e.get("kind", "note"))
		if _filter != "all" and kind != _filter:
			continue
		var tag := "NOTE" if kind == "note" else ("RADIO" if kind == "radio" else "EVENT")
		var col := "#ffc259" if kind == "note" else "#8cebff"
		t += "[color=%s][b]%s · %s[/b][/color]  [color=#a8a29a]%s[/color]\n" % [col, tag, str(e.get("title", "")), str(e.get("when", ""))]
		t += str(e.get("text", "")).replace("[", "[lb]") + "\n\n"
	if t == "":
		t = "[color=#a8a29a]No entries yet.[/color]"
	_list.text = t
