extends Node
## Entry point. Runs the title menu, the intro, scene switching between the ship
## exterior and interior, input routing, the shared clock and save triggers.
## Run with `-- --dev` for development shortcuts (saves go to a separate folder).

enum Mode { TITLE, INTRO, PLAY, CINEMATIC, DIALOGUE, ALIGN, OVERLAY, MENU, BUSY, WAIT }

const EXTERIOR := preload("res://scenes/exterior.tscn")
const INTERIOR := preload("res://scenes/interior.tscn")
const INTRO := preload("res://scenes/intro.tscn")
const CAVE := preload("res://scenes/cave.tscn")
const WAIT_SPEED := 30.0  # time multiplier while resting until jobs finish
const NIGHT_SPEED := 240.0  # time multiplier while resting until morning
const AUTOSAVE_INTERVAL := 180.0

var mode := Mode.TITLE
var world_root: Node3D
var world: Node3D
var world_name := ""
var player: Explorer
var camera: IsoCamera
var ui: GameUI
var dev_mode := false

var _intro: Node
var _overlay := ""
var _autosave_t := 0.0
var _second_t := 0.0
var _scan_cd := 0.0
var _align_az := 0.0
var _align_el := 0.0
var _align_sound_t := 0.0
var _reveal_tween: Tween
var _pending_autosave := ""
var _low_warned := false
var _mode_before_menu := Mode.PLAY
var _wait_t := 0.0
var _wait_start := 0.0
var _wait_until := -1.0  # resting until this clock time (rest until morning), or -1
var _wait_before: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Terrain.warm_up()
	dev_mode = "--dev" in OS.get_cmdline_user_args()
	if SaveSystem.profile == "normal":
		SaveSystem.set_profile("dev" if dev_mode else "normal")
	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world_root)
	ui = GameUI.new()
	ui.main = self
	add_child(ui)
	Mission.toast.connect(func(t: String, k: String) -> void: ui.hud.toast(t, k))
	Mission.radio_line.connect(func(s: String, t: String, k: String) -> void: ui.hud.push_subtitle(s, t, k))
	Mission.dialogue_requested.connect(_on_dialogue_requested)
	Mission.chapter_completed.connect(_on_chapter_completed)
	Mission.autosave_requested.connect(func(reason: String) -> void: _pending_autosave = reason)
	Settings.changed.connect(func() -> void: Settings.apply_shadows(world))
	ui.dialogue.finished.connect(_on_dialogue_finished)
	Works.fault.connect(_on_works_fault)
	GameState.journal_added.connect(_on_journal_added)
	show_title()


# ------------------------------------------------------------ camera archive

var _snap_queue: Array[String] = []
var _snapping := false


## A discovery note gets a picture through E-1's eyes: the game view without the interface.
func _on_journal_added(entry: Dictionary) -> void:
	if str(entry.get("kind", "")) != "note" or DisplayServer.get_name() == "headless":
		return
	_snap_queue.append(str(entry.get("id", "")))
	if not _snapping:
		_run_snaps()


func _run_snaps() -> void:
	_snapping = true
	while not _snap_queue.is_empty():
		var id: String = _snap_queue.pop_front()
		# Let the scene settle: no fade, a world on screen, not the title or the opening.
		var waited := 0.0
		await get_tree().create_timer(0.6, true).timeout
		while waited < 6.0 and (world == null or mode in [Mode.TITLE, Mode.INTRO] or ui.fader.color.a > 0.05):
			await get_tree().create_timer(0.25, true).timeout
			waited += 0.25
		if world == null or not GameState.active or mode in [Mode.TITLE, Mode.INTRO]:
			continue
		var style := _snap_style(id)
		var cam := _snap_camera(style)
		ui.visible = false
		# Place names and other floating labels are for the player, not for the picture.
		var labels: Array[Node] = world.find_children("*", "Label3D", true, false) if world != null else []
		var hidden: Array[Label3D] = []
		for lb in labels:
			if (lb as Label3D).visible:
				(lb as Label3D).visible = false
				hidden.append(lb)
		Interactable.photo = true
		var rings: Array[Node3D] = []
		for it in get_tree().get_nodes_in_group("interactables"):
			var rg: Node3D = (it as Interactable)._ring
			if rg != null and rg.visible:
				rg.visible = false
				rings.append(rg)
		if cam != null:
			cam.make_current()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if cam != null:
			cam.queue_free()
			if camera != null and is_instance_valid(camera):
				camera.make_current()
		for lb in hidden:
			if is_instance_valid(lb):
				lb.visible = true
		Interactable.photo = false
		for rg in rings:
			if is_instance_valid(rg) and (rg.get_parent() as Interactable)._focused:
				rg.visible = true
		ui.visible = true
		if img != null and not img.is_empty():
			Snapshots.save(id, img, style == "eye")
			ui.hud.snap_flash()
	_snapping = false


## Which picture a note gets: through E-1's own lens, over its shoulder, or a low shot of E-1
## with the place behind it. Indoors always the lens (a camera outside E-1 would sit in a wall).
func _snap_style(id: String) -> String:
	if world_name != "exterior":
		return "eye"
	return ["eye", "shoulder", "hero"][absi(hash(id)) % 3]


func _snap_camera(style: String) -> Camera3D:
	if player == null or world == null:
		return null
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 400.0
	world.add_child(cam)
	var p := player.global_position
	var fwd := -player.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var from: Vector3
	var at: Vector3
	match style:
		"eye":
			cam.fov = 64.0
			var hp := player.model.head_pitch
			from = hp.global_transform * Vector3(-0.11, 0.09, -0.34)
			at = from + fwd * 6.0 + Vector3(0, -0.9, 0)
		"shoulder":
			cam.fov = 55.0
			from = p - fwd * 2.6 + right * 1.3 + Vector3(0, 1.7, 0)
			at = p + fwd * 4.0 + Vector3(0, 0.5, 0)
		_:
			cam.fov = 50.0
			from = p + fwd * 2.4 + right * 1.0 + Vector3(0, 0.55, 0)
			at = p + Vector3(0, 0.75, 0) - fwd * 1.5
	if style != "eye":
		# Never under the ground.
		from.y = maxf(from.y, Terrain.height(from.x, from.z) + 0.35)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	return cam


func is_playing() -> bool:
	return mode == Mode.PLAY and player != null


func is_charging() -> bool:
	return world != null and world.has_method("is_charging") and world.is_charging()


# ------------------------------------------------------------------- title

func show_title() -> void:
	mode = Mode.TITLE
	get_tree().paused = false
	_clear_world()
	GameState.close_campaign()
	ui.clear_menus()
	ui.hud.visible = false
	ui.show_title(true)
	Audio.stop_all_loops()
	Audio.play_music("music_pad")


func new_game(difficulty: String) -> void:
	ui.show_title(false)
	ui.clear_menus()
	GameState.new_campaign(difficulty)
	Audio.stop_music(1.0)
	_play_intro()


func continue_game() -> void:
	var slot := SaveSystem.most_recent_valid()
	if slot == "":
		ui.message("Nothing to continue", "There is no readable save yet. Start a new game.")
		return
	load_game(slot)


func load_game(slot: String) -> void:
	var r := SaveSystem.load_slot(slot)
	if not bool(r["ok"]):
		ui.message("Cannot load", "%s\n\nThe slot was left untouched and other saves are still usable." % r["error"])
		return
	get_tree().paused = false
	ui.clear_menus()
	ui.show_title(false)
	ui.hud.clear_subtitles()
	Audio.stop_music(1.0)
	_overlay = ""
	ui.map_view.visible = false
	ui.journal.visible = false
	if not GameState.has_flag(Mission.INTRO):
		_play_intro()
		return
	var p: Dictionary = GameState.data["player"]
	var saved_pos: Variant = null
	var arr: Array = p.get("pos", [])
	if arr.size() == 3:
		saved_pos = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	enter_world(str(p["scene"]), str(p.get("spawn", "start")), saved_pos, float(p.get("yaw", 0.0)))


func quit_to_title() -> void:
	if save_block_reason() == "":
		SaveSystem.save("autosave")
	show_title()


# ------------------------------------------------------------------- intro

func _play_intro() -> void:
	mode = Mode.INTRO
	_clear_world()
	ui.hud.visible = false
	_intro = INTRO.instantiate()
	world_root.add_child(_intro)
	_intro.finished.connect(_on_intro_finished)


func _on_intro_finished() -> void:
	Mission.notice("intro")
	if _intro != null:
		_intro.queue_free()
		_intro = null
	await enter_world("interior", "start", null, 0.0, true)
	player.model.boot_flicker()
	Mission.say("E-1", "Reboot complete. Floor: crooked. Lights: red. Me: present.", "explorer")
	Mission.say("E-1", "Little amber arrows on the floor. I will follow them.", "explorer")
	SaveSystem.save("autosave")


# ------------------------------------------------------------------- world

func _clear_world() -> void:
	for c in world_root.get_children():
		world_root.remove_child(c)
		c.queue_free()
	world = null
	player = null
	camera = null
	world_name = ""
	Audio.set_loop("wind_loop", false)
	Audio.set_loop("tread_loop", false)
	Audio.set_loop("hum_loop", false)


func enter_world(scene: String, spawn: String, saved_pos: Variant = null, saved_yaw := 0.0, from_black := false) -> void:
	mode = Mode.BUSY
	if not from_black:
		await ui.fade_to(1.0, 0.16)
	else:
		ui.fader.color.a = 1.0
	_clear_world()
	var packed: PackedScene = INTERIOR
	if scene == "exterior":
		packed = EXTERIOR
	elif scene == "cave":
		packed = CAVE
	world = packed.instantiate()
	GameState.env_drain = CaveWorld.COLD_DRAIN if scene == "cave" else 1.0
	world_root.add_child(world)
	world_name = scene
	world.transition_requested.connect(_on_transition_requested)
	player = Explorer.new()
	player.name = "Explorer"
	world.add_child(player)
	player.set_indoor(scene != "exterior")
	camera = IsoCamera.new()
	camera.name = "Camera"
	world.add_child(camera)
	camera.target = player
	camera.make_current()
	if scene == "interior":
		camera.configure(6.0, 14.0, 8.5)
	elif scene == "cave":
		camera.configure(6.0, 18.0, 10.0)
	else:
		camera.configure(7.0, 30.0, 13.0)
	player.camera = camera
	player.interact_pressed.connect(_on_interact)
	player.interact_blocked.connect(_on_interact_blocked)
	player.interact_ground.connect(_on_interact_ground)
	var spawn_data: Dictionary = world.get_spawn(spawn)
	var pos: Vector3 = spawn_data["pos"]
	var yaw: float = spawn_data["yaw"]
	if saved_pos != null:
		pos = world.validate_position(saved_pos as Vector3)
		yaw = saved_yaw
	player.global_position = pos
	player.set_yaw(yaw)
	world.setup(player, camera)
	Settings.apply_shadows(world)
	_perf_reset()
	camera.snap()
	GameState.data["player"] = {"scene": scene, "spawn": spawn, "pos": [pos.x, pos.y, pos.z], "yaw": yaw}
	Audio.set_loop("wind_loop", scene == "exterior", -12.0)
	ui.hud.visible = true
	mode = Mode.PLAY
	await ui.fade_to(0.0, 0.28)
	if scene == "exterior":
		Mission.notice("exited")
		if not GameState.has_flag(Mission.REVEAL):
			_start_reveal()
	elif scene == "interior":
		var c := Works.deliver_tow() if GameState.active else ""
		if c != "":
			Chapter2.on_delivered(c)
	elif scene == "cave":
		if GameState.set_flag(Chapter2.CAVE_IN):
			Mission.say("E-1", "Dark. Cold. Glittery. My lamp is the brightest thing down here. The beacon is pinging somewhere below.", "explorer")
			Mission.say("VESTA", "Ambient -21 °C. Charge drain increased. Grip points on the ledges go down only; I see a ramp along the north wall for the way back.")


func _on_transition_requested(scene: String, spawn: String) -> void:
	if mode != Mode.PLAY:
		return
	await enter_world(scene, spawn)
	if mode == Mode.PLAY or mode == Mode.CINEMATIC:
		SaveSystem.save("autosave")


func _capture_player() -> void:
	if player == null or not is_instance_valid(player) or world_name == "":
		return
	var p := player.global_position
	GameState.data["player"] = {"scene": world_name, "spawn": "", "pos": [p.x, p.y, p.z], "yaw": player.rotation.y}
	if camera != null:
		GameState.data["camera_zoom"] = camera.zoom


# ------------------------------------------------------------------ reveal

func _start_reveal() -> void:
	mode = Mode.CINEMATIC
	player.controls_locked = true
	camera.cinematic = true
	ui.hud.show_info("", "")
	ui.hud.hide_info()
	var start := camera.focus
	Mission.say("VESTA", "External optics online. The storm has passed. Dust is settling.")
	Mission.say("VESTA", "Survey designations: Ship Valley around us. The dry ravine to the west. The Wind Plateau on the northern horizon.")
	Mission.say("VESTA", "The antenna is not on its mount. Last telemetry: north-east of the ship.")
	_reveal_tween = create_tween()
	_reveal_tween.set_parallel(false)
	_reveal_tween.tween_property(camera, "size", 70.0, 2.5).set_trans(Tween.TRANS_SINE)
	_reveal_tween.parallel().tween_property(camera, "focus", Vector3(-30, 0, -40), 2.5).set_trans(Tween.TRANS_SINE)
	_reveal_tween.tween_property(camera, "focus", Vector3(-25, 6, -150), 3.0).set_trans(Tween.TRANS_SINE)
	_reveal_tween.parallel().tween_property(camera, "size", 120.0, 3.0)
	_reveal_tween.tween_interval(1.6)
	_reveal_tween.tween_property(camera, "focus", Vector3(40, 2, -40), 2.5).set_trans(Tween.TRANS_SINE)
	_reveal_tween.parallel().tween_property(camera, "size", 55.0, 2.5)
	_reveal_tween.tween_interval(1.0)
	_reveal_tween.tween_property(camera, "focus", start, 2.0).set_trans(Tween.TRANS_SINE)
	_reveal_tween.parallel().tween_property(camera, "size", camera.zoom, 2.0)
	_reveal_tween.tween_callback(_end_reveal)


func _end_reveal() -> void:
	if mode != Mode.CINEMATIC:
		return
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	camera.cinematic = false
	camera.snap()
	player.controls_locked = false
	mode = Mode.PLAY
	Mission.notice("revealed")
	if GameState.has_flag(Mission.SURVEYED):
		ui.hud.toast("New objective: find the displaced antenna. [Q] scans for a bearing; [M] opens the map.", "info")
	else:
		ui.hud.toast("New objective: survey the hull damage, then find the antenna. [M] opens the map.", "info")
	SaveSystem.save("autosave")


# ------------------------------------------------------------- interaction

func _on_interact(target: Interactable) -> void:
	if mode != Mode.PLAY:
		return
	var id := target.action_id
	var reason := Mission.availability(id)
	if reason != "":
		_deny(target.display_name, reason)
		return
	var r := Mission.act(id)
	if not bool(r.get("ok", false)):
		_deny(target.display_name, str(r.get("reason", "")))
		return
	player.face(target.global_position)
	Audio.play("confirm", -8.0)
	if world != null and world.has_method("on_action"):
		world.on_action(id)
	if r.has("info"):
		ui.hud.show_info(target.display_name, str(r["info"]))
	if r.has("goto"):
		var g: Array = r["goto"]
		_on_transition_requested(str(g[0]), str(g[1]))
		return
	match str(r.get("anim", "")):
		"tool":
			player.model.deploy_tool(1.0)
			player.model.react("happy")
		"curious":
			player.model.react("curious")
		"happy":
			player.model.react("happy")
		"sample":
			_do_sample(str(r.get("sample", "drip")))
		"climb_up", "climb_down":
			_do_climb(str(r["anim"]))
		"climb":
			_do_climb(str(r.get("climb_id", "")))
	match str(r.get("ui", "")):
		"terminal":
			open_overlay("terminal")
		"align":
			_start_align()
		"catalogue":
			_mode_before_menu = Mode.PLAY
			mode = Mode.MENU
			get_tree().paused = true
			ui.open_catalogue(func() -> void: close_pause())
		"pick_tray":
			_mode_before_menu = Mode.PLAY
			mode = Mode.MENU
			get_tree().paused = true
			ui.open_catalogue(func() -> void: close_pause(), func(k: String) -> void:
				close_pause()
				var r2 := Mission.act("lab", {"species": k})
				if not bool(r2.get("ok", false)):
					_deny("Laboratory", str(r2.get("reason", "")))
					return
				ui.hud.show_info("Laboratory", str(r2.get("info", "")))
				player.model.deploy_tool(1.0)
				if world != null and world.has_method("on_action"):
					world.on_action("lab"))
	if r.has("message"):
		var msg: Array = r["message"]
		_mode_before_menu = Mode.PLAY
		mode = Mode.MENU
		get_tree().paused = true
		ui.message(str(msg[0]), str(msg[1]), "Continue", func() -> void: close_pause())


func _deny(name_text: String, reason: String) -> void:
	ui.hud.toast("%s: %s" % [name_text, reason], "warn")
	Audio.play("deny", -6.0)
	if player != null:
		player.model.react("fail")


## [E] on open ground: plant the carried tray sapling here (Chapter 5 on), else nothing.
func _on_interact_ground(at: Vector2) -> void:
	if mode != Mode.PLAY:
		return
	if Wild.prompt_at(at).is_empty():
		_on_interact_blocked("Nothing to use here.")
		return
	var r := Wild.plant_here(at)
	if not bool(r.get("ok", false)):
		_on_interact_blocked(str(r.get("reason", "")))
		return
	Audio.play("confirm", -8.0)
	player.model.deploy_tool(1.0)
	player.model.react("happy")
	ui.hud.show_info("Planted", str(r["info"]))


func _on_interact_blocked(msg: String) -> void:
	if mode == Mode.PLAY:
		ui.hud.toast(msg, "info")
		Audio.play("deny", -10.0)


## E-1 stands still while it fills a sample vial and stows it.
func _do_sample(kind: String) -> void:
	mode = Mode.BUSY
	player.controls_locked = true
	await player.model.sample(kind)
	player.controls_locked = false
	if mode == Mode.BUSY:
		mode = Mode.PLAY


func _do_climb(id: String) -> void:
	if not world.has_method("climb_path"):
		return
	var path: Dictionary = world.climb_path(id)
	mode = Mode.BUSY
	player.controls_locked = true
	await player.climb(path["points"], float(path["yaw"]))
	player.controls_locked = false
	mode = Mode.PLAY
	SaveSystem.save("autosave")


# ------------------------------------------------------------------- scan

func do_scan() -> void:
	if _scan_cd > 0.0:
		return
	if GameState.in_reserve():
		ui.hud.toast("Scanner offline in reserve mode. Recharge at the ship cradle.", "warn")
		Audio.play("deny", -6.0)
		return
	_scan_cd = 1.5
	GameState.drain(0.3)
	Audio.play("scan_ping")
	player.model.scan_pulse()
	world.scan_fx(player.global_position)
	var res := Mission.scan(player.global_position, world_name, get_tree().get_nodes_in_group("scannables"))
	ui.hud.show_scan(res)


# ------------------------------------------------------------- alignment

func _start_align() -> void:
	mode = Mode.ALIGN
	player.controls_locked = true
	var a: Dictionary = GameState.data["antenna"]
	_align_az = float(a.get("azimuth", 205.0))
	_align_el = float(a.get("elevation", 4.0))
	camera.zoom = maxf(camera.zoom_min, 11.0)
	ui.hud.show_align(true)
	Audio.set_loop("static_loop", true, -14.0)
	_update_align(0.0)


func _update_align(delta: float) -> void:
	var dx := Input.get_axis("move_left", "move_right")
	var dy := Input.get_axis("move_back", "move_forward")
	_align_az = fposmod(_align_az + dx * 40.0 * delta, 360.0)
	_align_el = clampf(_align_el + dy * 22.0 * delta, 0.0, 80.0)
	var ant: AntennaRig = world.antenna if world != null and "antenna" in world else null
	if ant != null:
		ant.set_dish(_align_az, _align_el)
	var s := Mission.signal_strength(_align_az, _align_el)
	ui.hud.update_align(_align_az, _align_el, s)
	Audio.set_loop("static_loop", true, lerpf(-10.0, -30.0, s / 100.0))
	_align_sound_t -= delta
	if (absf(dx) > 0.1 or absf(dy) > 0.1) and _align_sound_t <= 0.0:
		Audio.play("servo", -18.0, 1.4)
		_align_sound_t = 0.5


func _try_lock() -> void:
	var r := Mission.act("antenna_lock", {"az": _align_az, "el": _align_el})
	if not bool(r.get("ok", false)):
		_deny("Antenna", str(r.get("reason", "")))
		return
	_end_align()
	player.model.react("happy")


func _end_align() -> void:
	Mission.save_dish(_align_az, _align_el)
	ui.hud.show_align(false)
	Audio.set_loop("static_loop", false)
	player.controls_locked = false
	camera.zoom = 13.0
	mode = Mode.PLAY


# --------------------------------------------------------------- dialogue

func _on_dialogue_requested(id: String, lines: Array) -> void:
	mode = Mode.DIALOGUE
	if player != null:
		player.controls_locked = true
	ui.hud.clear_subtitles()
	ui.hud.hide_info()
	Audio.play_music("music_pad", 3.0)
	ui.dialogue.start(id, lines)


func _on_dialogue_finished(id: String, _skipped: bool) -> void:
	Mission.complete_dialogue(id)
	Audio.stop_music(3.0)
	if player != null:
		player.controls_locked = false
		player.model.react("happy")
	mode = Mode.PLAY


func _on_chapter_completed(chapter: int) -> void:
	_pending_autosave = ""
	SaveSystem.save("autosave")
	var slot := "checkpoint_ch%d" % chapter
	var r := SaveSystem.save(slot, "End of Chapter %d" % chapter)
	var note := "Chapter checkpoint saved." if bool(r["ok"]) else "WARNING: checkpoint could not be saved: %s" % r.get("error", "")
	await get_tree().create_timer(1.8).timeout
	if mode != Mode.PLAY:
		return
	mode = Mode.MENU
	player.controls_locked = true
	get_tree().paused = true
	if chapter == 1:
		ui.message("CHAPTER 1 COMPLETE — THE LAST SIGNAL",
			"Power restored. Antenna recovered and aligned. The Meridian is listening, and the heavy unit %s is waiting for its first work orders.\n\n%s\n\nChapter 2, \"The Dry Bore\", begins now: The Meridian has news. Answer at the main terminal." % [Mission.HEAVY_SERIAL, note],
			"Continue", func() -> void: close_pause())
	elif chapter == 2:
		ui.message("CHAPTER 2 COMPLETE — THE DRY BORE",
			"The first bore came up dry, the drill fell into the dark, and the river under the ravine became a lake. The Meridian verified it: a rover is on its way.\n\n%s\n\nChapter 3, \"Something Green\", begins now: The Meridian has a botanist on the line. Answer at the main terminal." % note,
			"Continue", func() -> void: close_pause())
	elif chapter == 3:
		ui.message("CHAPTER 3 COMPLETE — SOMETHING GREEN",
			"Two starter plants, a drip network, a rare Veilbloom raised in the grow room and planted for good, and a rover from the Meridian. The valley is green past the Meridian's target.\n\n%s\n\nChapter 4, \"Deep Iron\", begins now: The Meridian's engineers want the broken MX-3 running. Answer at the main terminal." % note,
			"Continue", func() -> void: close_pause())
	elif chapter == 4:
		ui.message("CHAPTER 4 COMPLETE — DEEP IRON",
			"The MX-3 repaired, a seismic survey, a drift cut into the rust outcrop, ore hauled to the foundry by R-2, its furnace lit, and the first things ever made here from here: support beams, a cutter drum and windbreaks for the far beds.\n\n%s\n\nChapter 5, \"Canopy\", begins now: the Meridian is sending trees. Answer at the main terminal." % note,
			"Continue", func() -> void: close_pause())
	elif chapter == 5:
		ui.message("CHAPTER 5 COMPLETE — CANOPY",
			"Trees in pits lined with our own metal, shade plants beneath them, a native grass found on the shore and running free, and a second lake fed by a spillway. Half of the valley is green.\n\n%s\n\nChapter 6 is not built yet. The valley keeps growing; explore it freely." % note,
			"Keep exploring", func() -> void: close_pause())


# ---------------------------------------------------------------- overlays

func open_overlay(which: String) -> void:
	if world == null:
		return
	_overlay = which
	mode = Mode.OVERLAY
	get_tree().paused = true
	ui.hud.visible = which == "terminal"
	match which:
		"map":
			ui.map_view.open()
		"journal":
			ui.journal.open()
		"terminal":
			ui.open_terminal()
		"build":
			ui.route_view.open()
	Audio.play("ui_click")


func close_overlay() -> void:
	ui.map_view.visible = false
	ui.route_view.visible = false
	ui.journal.visible = false
	if _overlay == "terminal":
		ui.clear_menus()
	_overlay = ""
	ui.hud.visible = true
	get_tree().paused = false
	mode = Mode.PLAY


# ------------------------------------------------------------ rest / wait

## Rest: time runs fast until every running job ends, the lake reaches its target,
## a fault happens or the player presses Esc.
func start_wait() -> String:
	if not Works.busy():
		return "Nothing is running: no job is in progress and the pump is not filling the lake."
	if _overlay != "":
		close_overlay()
	mode = Mode.WAIT
	_wait_until = -1.0
	_wait_start = GameState.clock()
	if player != null:
		player.controls_locked = true
	ui.hud.show_wait(true)
	Audio.play("confirm", -8.0)
	return ""


## Rest until the next morning (06:30): plants, jobs and the greenhouse keep running.
## Stops early at a fault. A summary of what changed is shown afterwards.
func start_rest_morning() -> String:
	if not GameState.has_flag(Chapter3.BRIEF):
		return "Nothing to wait for overnight yet."
	if _overlay != "":
		close_overlay()
	mode = Mode.WAIT
	_wait_start = GameState.clock()
	_wait_until = Habitat.next_morning(GameState.clock())
	_wait_before = Habitat.snapshot()
	_wait_before["jobs_done"] = _done_jobs()
	if player != null:
		player.controls_locked = true
	ui.hud.show_wait(true)
	Audio.play("confirm", -8.0)
	return ""


func _done_jobs() -> Array:
	var out := []
	for j in Works.jobs():
		if str(j["state"]) == "done":
			out.append(int(j["id"]))
	return out


func rest_summary(before: Dictionary, reason: String) -> String:
	var lines := ["%s → %s. %s" % [GameState.clock_text(float(before["clock"])), GameState.clock_text(), reason], ""]
	var done := []
	for j in Works.jobs():
		if str(j["state"]) == "done" and not int(j["id"]) in (before.get("jobs_done", []) as Array):
			done.append(Works.job_label(j))
	lines.append("Jobs finished: %s." % (", ".join(done) if not done.is_empty() else "none"))
	lines.append("Lake: %.0f → %.0f m³." % [float(before["lake"]), Works.lake()])
	match Works.pump_fault():
		"clog":
			lines.append("WARNING: the lake pump is stopped — intake strainer blocked. The lake only evaporates until it is cleaned (intake, by the ravine).")
		"power":
			lines.append("WARNING: the lake pump tripped on a power overload. Reset its switch at the intake.")
	if Works.pump_fault() == "" and Works.silt() >= 0.8:
		lines.append("The intake strainer is %d%% silted: clean it soon." % int(Works.silt() * 100.0))
	var v: Dictionary = Habitat.h()["veil"]
	if str(v["stage"]) in ["growing", "ready"]:
		lines.append("Veilbloom in the grow room: %d%% grown." % int(float(v["grow"]) * 100.0))
	if str(Habitat.rover()["state"]) == "landed":
		lines.append("The rover's landing pod is down beside the ship.")
	lines.append("")
	lines.append_array(Habitat.compare_lines(before))
	return "\n".join(lines)


func stop_wait(reason: String) -> void:
	if mode != Mode.WAIT:
		return
	mode = Mode.PLAY
	if player != null:
		player.controls_locked = false
	ui.hud.show_wait(false)
	var mins := int(GameState.clock() - _wait_start)
	_pending_autosave = "wait"
	if _wait_until >= 0.0:
		_wait_until = -1.0
		_mode_before_menu = Mode.PLAY
		mode = Mode.MENU
		get_tree().paused = true
		ui.message("REST SUMMARY", rest_summary(_wait_before, reason), "Continue", func() -> void: close_pause())
		return
	ui.hud.toast("Rested %d min. %s" % [mins, reason], "info")


func _on_works_fault(text: String) -> void:
	stop_wait("Stopped: " + text)


func open_pause() -> void:
	_mode_before_menu = mode
	mode = Mode.MENU
	get_tree().paused = true
	ui.open_pause()


func close_pause() -> void:
	ui.clear_menus()
	get_tree().paused = false
	mode = Mode.PLAY if world != null else Mode.TITLE
	if player != null:
		player.controls_locked = false


## Safety net when E-1 is wedged somewhere: back to the scene's safe spawn (the ramp foot
## outside, the cave entry, the start spot aboard). Time, charge and progress are kept.
func can_unstick() -> bool:
	return world != null and GameState.active and _mode_before_menu == Mode.PLAY and player != null and not player.is_climbing()


func unstick() -> void:
	if not can_unstick():
		return
	close_pause()
	var spawn: String = str({"exterior": "ramp_outside", "cave": "entry"}.get(world_name, "start"))
	await enter_world(world_name, spawn)
	ui.hud.toast("E-1 moved to a safe spot.", "info")


func save_block_reason() -> String:
	if world == null or not GameState.active:
		return "Nothing to save."
	if _mode_before_menu in [Mode.DIALOGUE, Mode.CINEMATIC, Mode.BUSY, Mode.ALIGN, Mode.WAIT]:
		return "Cannot save during a transmission, climb or cutscene."
	if player != null and player.is_climbing():
		return "Cannot save while climbing."
	return ""


func manual_save(slot: String, label: String) -> void:
	_capture_player()
	var r := SaveSystem.save(slot, label.strip_edges())
	ui.pop()
	if bool(r["ok"]):
		ui.hud.toast("Saved to %s." % SaveSystem.SLOT_NAMES[slot], "info")
		ui.message("Saved", "Campaign saved to %s." % SaveSystem.SLOT_NAMES[slot])
	else:
		ui.message("Save failed", str(r["error"]))


func dev_jump(stage: int) -> void:
	if not dev_mode:
		return
	Mission.dev_jump(stage)
	get_tree().paused = false
	var scene := "interior" if stage < 4 or stage >= 13 else "exterior"
	await enter_world(scene, "ramp_outside" if scene == "exterior" else "start")
	if stage >= 6 and scene == "exterior":
		var top := Terrain.climb_top()
		if stage >= 8:
			player.global_position = top + Vector3(0, 0.2, 0)
		else:
			player.global_position = Terrain.climb_base() + Vector3(-1.5, 0.2, 1.5)
		camera.snap()


# ------------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	match mode:
		Mode.PLAY:
			if event.is_action_pressed("pause"):
				open_pause()
			elif event.is_action_pressed("map"):
				open_overlay("map")
			elif event.is_action_pressed("journal"):
				open_overlay("journal")
			elif event.is_action_pressed("scan"):
				do_scan()
			elif event.is_action_pressed("rover_call"):
				var msg := Chapter3.call_rover(world_name == "exterior")
				if msg != "":
					ui.hud.toast(msg, "info")
			elif event.is_action_pressed("construction"):
				if GameState.has_flag(Chapter2.WATER_TALK):
					open_overlay("build")
				else:
					ui.hud.toast("Construction view is locked. The Meridian opens it once there is water to bring home.", "info")
			elif event.is_action_pressed("dev_menu") and dev_mode:
				mode = Mode.MENU
				get_tree().paused = true
				ui.open_dev()
			else:
				return
		Mode.OVERLAY:
			if event.is_action_pressed("pause") or (event.is_action_pressed("map") and _overlay == "map") \
					or (event.is_action_pressed("journal") and _overlay == "journal") \
					or (event.is_action_pressed("construction") and _overlay == "build"):
				close_overlay()
			else:
				return
		Mode.MENU:
			if event.is_action_pressed("pause"):
				if ui.menu_depth() > 1:
					ui.pop()
				else:
					close_pause()
			else:
				return
		Mode.TITLE:
			if event.is_action_pressed("pause") and ui.menu_depth() > 0:
				ui.pop()
			else:
				return
		Mode.ALIGN:
			if event.is_action_pressed("pause"):
				_end_align()
			elif event.is_action_pressed("interact"):
				_try_lock()
			else:
				return
		Mode.WAIT:
			if event.is_action_pressed("pause"):
				stop_wait("Stopped by you.")
			else:
				return
		Mode.CINEMATIC:
			if event.is_action_pressed("cutscene_skip"):
				ui.hud.clear_subtitles()
				_end_reveal()
			else:
				return
		_:
			return
	get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ update

## Frame-rate watch: when the game keeps running below about 24 frames a second while
## playing, drop the graphics one step (once per step) and say so.
var _perf_t := 0.0
var _perf_frames := 0
var _perf_settle := 0.0


func _perf_reset() -> void:
	_perf_t = 0.0
	_perf_frames = 0
	_perf_settle = 4.0


func _watch_perf(delta: float) -> void:
	if not Settings.auto_graphics or Settings.graphics <= 0 or mode != Mode.PLAY or DisplayServer.get_name() == "headless":
		_perf_reset()
		return
	if _perf_settle > 0.0:
		_perf_settle -= delta
		return
	_perf_t += delta
	_perf_frames += 1
	if _perf_t < 8.0:
		return
	var fps := _perf_frames / _perf_t
	_perf_reset()
	if fps < 24.0:
		var lower := Settings.graphics - 1
		Settings.set_and_save("graphics", lower)
		ui.hud.toast("Graphics lowered to %s for smoother play (%d fps). Settings → Graphics quality. Fewer stones from the next area you enter." % [Settings.GRAPHICS_NAMES[lower], int(fps)], "info")


func _process(delta: float) -> void:
	if not GameState.active or world == null:
		return
	_watch_perf(delta)
	var running := mode in [Mode.PLAY, Mode.DIALOGUE, Mode.ALIGN, Mode.CINEMATIC, Mode.BUSY, Mode.WAIT] and not get_tree().paused
	if not running:
		return
	var speed := 1.0
	if mode == Mode.WAIT:
		speed = NIGHT_SPEED if _wait_until >= 0.0 else WAIT_SPEED
	var game_minutes := delta * GameState.TIME_SCALE * speed
	if _wait_until >= 0.0 and mode == Mode.WAIT:
		game_minutes = minf(game_minutes, maxf(_wait_until - GameState.clock(), 0.0))
	GameState.advance_clock(game_minutes)
	Works.step(game_minutes)
	if mode == Mode.WAIT:
		_wait_t += delta
		if _wait_until >= 0.0:
			if GameState.clock() >= _wait_until - 0.01:
				stop_wait("Morning.")
		elif not Works.busy():
			stop_wait("All jobs finished.")
		elif GameState.clock() - _wait_start > 600.0:
			stop_wait("Ten hours passed.")
	GameState.data["playtime"] = float(GameState.data.get("playtime", 0.0)) + delta
	_scan_cd = maxf(_scan_cd - delta, 0.0)
	if mode == Mode.ALIGN:
		_update_align(delta)
	if player != null:
		var moving := player.moving_speed > 0.3
		Audio.set_loop("tread_loop", moving, -16.0, 0.8 + player.moving_speed * 0.08)
		_check_battery()
	_second_t += delta
	if _second_t >= 1.0:
		_second_t = 0.0
		world.tick_second()
	_autosave_t += delta
	if mode == Mode.PLAY and _pending_autosave != "":
		_pending_autosave = ""
		_capture_player()
		SaveSystem.save("autosave")
		_autosave_t = 0.0
	elif mode == Mode.PLAY and _autosave_t > AUTOSAVE_INTERVAL:
		_autosave_t = 0.0
		_capture_player()
		SaveSystem.save("autosave")


func _check_battery() -> void:
	var b := GameState.battery()
	if b <= GameState.LOW_CHARGE and not _low_warned and GameState.has_flag(Mission.AUX):
		_low_warned = true
		ui.hud.toast("Charge low (%d%%). The ship cradle recharges me." % int(b), "warn")
		Audio.play("alarm", -10.0)
	elif b > GameState.LOW_CHARGE + 5.0:
		_low_warned = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and GameState.active and world != null and save_block_reason() == "":
		_capture_player()
		SaveSystem.save("autosave")
