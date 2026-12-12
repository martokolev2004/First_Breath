class_name JournalView
extends PanelContainer
## Expedition Journal: E-1's archive. Discovery notes with the picture E-1 took at the time,
## and the crew's radio words. VESTA's routine status lines are not kept here.

const THUMB := Vector2(288, 162)

var _scroll: ScrollContainer
var _rows: VBoxContainer
var _filter := "all"
var _buttons: Dictionary = {}
var _tex: Dictionary = {}  # entry id -> Texture2D (or null when there is no picture)
var _viewer: Control
var _viewer_img: TextureRect
var _viewer_cap: Label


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
	head.add_child(UITheme.title("EXPEDITION ARCHIVE — E-1"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	for f in [["all", "All"], ["note", "Discoveries"], ["radio", "Radio"]]:
		var b := UITheme.button(f[1], _set_filter.bind(f[0]))
		b.custom_minimum_size = Vector2(130, 36)
		b.toggle_mode = true
		head.add_child(b)
		_buttons[f[0]] = b
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 18)
	_scroll.add_child(_rows)
	v.add_child(UITheme.label("[J] or [Esc] Close    Scroll with the mouse wheel    Click a picture to enlarge", 14, UITheme.AMBER))
	_build_viewer()
	visible = false


func open() -> void:
	visible = true
	_viewer.visible = false
	_tex.clear()
	refresh()
	_scroll.scroll_vertical = 0


func _set_filter(f: String) -> void:
	_filter = f
	refresh()


## Old saves still hold VESTA's status lines; they stay in the save but are not shown.
static func shown(e: Dictionary) -> bool:
	return not (str(e.get("kind", "")) == "radio" and str(e.get("title", "")) == str(Mission.NAMES["VESTA"]))


func refresh() -> void:
	for k in _buttons:
		(_buttons[k] as Button).button_pressed = k == _filter
	for c in _rows.get_children():
		c.queue_free()
	var entries: Array = GameState.data.get("journal", [])
	var n := 0
	for i in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[i]
		var kind := str(e.get("kind", "note"))
		if not shown(e) or (_filter != "all" and kind != _filter):
			continue
		_rows.add_child(_row(e))
		n += 1
	if n == 0:
		_rows.add_child(UITheme.label("No entries yet.", 17, Color(0.66, 0.64, 0.6)))


func _row(e: Dictionary) -> Control:
	var kind := str(e.get("kind", "note"))
	var id := str(e.get("id", ""))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	if kind == "note":
		if not _tex.has(id):
			_tex[id] = Snapshots.load_texture(id)
		var tex: Texture2D = _tex[id]
		if tex != null:
			h.add_child(_thumb(tex, e))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	h.add_child(col)
	var head := RichTextLabel.new()
	head.bbcode_enabled = true
	head.fit_content = true
	head.scroll_active = false
	head.add_theme_font_size_override("bold_font_size", 18)
	head.add_theme_font_size_override("normal_font_size", 16)
	var tag := "DISCOVERY" if kind == "note" else ("RADIO" if kind == "radio" else "EVENT")
	var c := "#ffc259" if kind == "note" else "#8cebff"
	head.text = "[color=%s][b]%s · %s[/b][/color]  [color=#a8a29a]%s[/color]" % [c, tag,
		str(e.get("title", "")).replace("[", "[lb]"), str(e.get("when", ""))]
	col.add_child(head)
	var body := Label.new()
	body.text = str(e.get("text", ""))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 17)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	return h


func _thumb(tex: Texture2D, e: Dictionary) -> Control:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.05)
	sb.border_color = UITheme.AMBER.darkened(0.3)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = THUMB + Vector2(4, 4)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var img := TextureRect.new()
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.custom_minimum_size = THUMB
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(img)
	var cap := UITheme.label("◉ E-1 CAM  %s" % str(e.get("when", "")), 12, Color(1, 1, 1, 0.85))
	cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	cap.size_flags_vertical = Control.SIZE_SHRINK_END
	cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(cap)
	frame.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_show(tex, e))
	return frame


func _build_viewer() -> void:
	_viewer = ColorRect.new()
	(_viewer as ColorRect).color = Color(0, 0, 0, 0.92)
	_viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewer.visible = false
	_viewer.top_level = true
	add_child(_viewer)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 60
	v.offset_right = -60
	v.offset_top = 40
	v.offset_bottom = -40
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewer.add_child(v)
	_viewer_img = TextureRect.new()
	_viewer_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_viewer_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_viewer_img.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewer_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_viewer_img)
	_viewer_cap = UITheme.label("", 17, UITheme.AMBER)
	_viewer_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_viewer_cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_viewer_cap)
	_viewer.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_viewer.visible = false)


func _show(tex: Texture2D, e: Dictionary) -> void:
	_viewer_img.texture = tex
	_viewer_cap.text = "%s · %s    (click to close)" % [str(e.get("title", "")), str(e.get("when", ""))]
	_viewer.visible = true
