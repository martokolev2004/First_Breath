extends Node
## Rendered end-to-end route through Chapter 1 using the real Main scene and simulated
## input events. Saves go to the isolated "test" profile.
## Run (needs a display; Xvfb works):
##   godot --path . res://tests/playthrough.tscn -- --shots=/some/dir
## Exit code 0 = every check passed.

var main: Node
var shots_dir := ""
var _fails := 0
var _passes := 0


func _ready() -> void:
	SaveSystem.set_profile("test")
	SaveSystem.delete_all_in_profile()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
	# Software rendering here is slow on purpose; keep the quality fixed (not saved).
	Settings.auto_graphics = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _route()
	print("\n==== PLAYTHROUGH: %d passed, %d failed ====" % [_passes, _fails])
	SaveSystem.delete_all_in_profile()
	get_tree().quit(1 if _fails > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		_passes += 1
		print("  PASS  ", what)
	else:
		_fails += 1
		print("  FAIL  ", what)


func secs(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name_text: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shots_dir.path_join(name_text + ".png"))


func tap(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)


func hold(action: String, t: float) -> void:
	Input.action_press(action)
	await secs(t)
	Input.action_release(action)


## Holds the movement keys that drive toward a world direction (input is camera-relative).
func drive(world_dir: Vector3, t: float) -> void:
	var cam: Camera3D = main.camera
	var fwd := -cam.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := cam.global_basis.x
	right.y = 0
	right = right.normalized()
	world_dir.y = 0
	world_dir = world_dir.normalized()
	var x := world_dir.dot(right)
	var y := -world_dir.dot(fwd)
	if x > 0.01:
		Input.action_press("move_right", x)
	elif x < -0.01:
		Input.action_press("move_left", -x)
	if y > 0.01:
		Input.action_press("move_back", y)
	elif y < -0.01:
		Input.action_press("move_forward", -y)
	await secs(t)
	for a in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(a)


func tp(pos: Vector3, yaw: float) -> void:
	var p: Explorer = main.player
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.moving_speed = 0.0
	p.set_yaw(yaw)
	main.camera.snap()
	await frames(4)


func flag(f: String) -> bool:
	return GameState.has_flag(f)


func focus_id() -> String:
	var p: Explorer = main.player
	return p.focus.action_id if p != null and p.focus != null else ""


func find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text == text and (n as Button).is_visible_in_tree():
		return n as Button
	for c in n.get_children():
		var b := find_button(c, text)
		if b != null:
			return b
	return null


## Clicks a button with a real mouse event at its centre, so a screen drawn on
## top of it would swallow the click and the check would fail.
func click(text: String) -> bool:
	var b := find_button(main.ui, text)
	if b == null:
		return false
	var at := b.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await frames(2)
	await frames(4)
	return true


func _route() -> void:
	await frames(10)
	await shot("01_title")
	check(main.mode == main.Mode.TITLE, "title menu shown")

	print("-- 1. Emergency landing")
	check(await click("Controls") and find_button(main.ui, "Back") != null, "Controls screen opens from the title menu")
	await click("Back")
	check(await click("New Game") and find_button(main.ui, "Standard") != null, "New Game opens the difficulty choice")
	await shot("01b_difficulty")
	await click("Standard")
	await secs(4.5)
	await shot("02_intro")
	check(main.mode == main.Mode.INTRO, "intro playing")
	await tap("cutscene_skip")
	await secs(2.0)
	check(main.world_name == "interior" and flag(Mission.INTRO), "skip lands in the dark interior with intro flagged")
	check(FileAccess.file_exists(SaveSystem.slot_path("autosave")), "autosave written after the intro")
	check(main.ui.hud.marker_target() == ShipLayout.AUX_PANEL, "objective marker points at the power panel")
	await secs(1.0)
	await shot("03_interior_dark")
	var p0: Vector3 = main.player.global_position
	await drive(Vector3(1, 0, -1.6), 1.2)
	check(main.player.global_position.distance_to(p0) > 0.8, "WASD drives the explorer (moved %.1f m)" % main.player.global_position.distance_to(p0))

	await tp(Vector3(-3.0, 0.05, -2.8), 0.0)
	check(focus_id() == "aux_power", "aux panel highlighted")
	await tap("interact")
	await secs(3.8)
	check(flag(Mission.AUX), "lever switches auxiliary power on")
	await shot("04_power_on")

	await tp(Vector3(2.0, 0.05, -2.9), 0.0)
	await tap("interact")
	await secs(1.0)
	check(flag(Mission.COMPUTER), "terminal wakes VESTA")
	check(Mission.availability("ramp_control") != "", "VESTA holds the ramp: the cradle is broken")
	await tp(Vector3(-1.6, 0.05, 2.1), 0.0)
	check(focus_id() == "workbench", "workshop highlighted (%s)" % focus_id())
	await tap("interact")
	await secs(1.5)
	check(flag(Mission.SPARE_LEAD), "spare power lead taken")
	await tp(ShipLayout.CRADLE + Vector3(0.1, 0.05, 0.3), PI * 0.5)
	await secs(0.3)
	await shot("04b_cradle_fault")
	check(focus_id() == "cradle", "cradle highlighted (%s)" % focus_id())
	await tap("interact")
	await secs(1.5)
	check(Mission.cradle_ok(), "cradle repaired")
	await tp(ShipLayout.CRADLE + Vector3(0, 0.05, 0), PI * 0.5)
	var chw := 0.0
	while not flag(Mission.CHARGED) and chw < 20.0:
		await secs(0.5)
		chw += 0.5
	await shot("04c_charging")
	check(flag(Mission.CHARGED), "charged to %d%% on the cradle (%.0f%%)" % [int(Mission.CHARGE_NEEDED), GameState.battery()])
	await tp(Vector3(4.6, 0.05, 3.4), 0.6)
	check(focus_id() == "ramp_control", "ramp control highlighted")
	await tap("interact")
	await secs(3.6)
	check(flag(Mission.RAMP), "ramp opened")
	await shot("05_ramp_open")

	print("-- 2. Find the antenna")
	await tp(Vector3(3.5, 0.05, 4.0), PI)
	await drive(Vector3(0, 0, 1), 2.5)
	await secs(1.2)
	check(main.world_name == "exterior", "driving down the ramp goes outside")
	check(main.mode == main.Mode.CINEMATIC, "valley reveal plays on first exit")
	await secs(4.0)
	await shot("06_reveal_plateau")
	await tap("cutscene_skip")
	await secs(0.6)
	check(flag(Mission.REVEAL) and main.mode == main.Mode.PLAY, "reveal skippable, control returns")
	await shot("07_outside")
	print("-- hull survey")
	check(str(Mission.objective()["title"]).begins_with("Survey the hull damage"), "objective: hull survey")
	var away := {"hull_leg": Vector2(0, -1.1), "hull_scorch": Vector2(0, -1.1), "hull_cable": Vector2(0, -1.1), "hull_engines": Vector2(-1.1, 0)}
	for h: String in Mission.HULL_POINTS:
		var hp: Vector3 = Mission.HULL_SPOTS[h]
		var o: Vector2 = away[h]
		await tp(Vector3(hp.x + o.x, Terrain.height(hp.x + o.x, hp.z + o.y) + 0.1, hp.z + o.y), atan2(o.x, o.y))
		if focus_id() != h:
			print("     focus was '", focus_id(), "', wanted '", h, "'")
		await tap("interact")
		await secs(1.2)
		check(flag(h), "%s inspected" % h)
		if h == "hull_leg":
			await shot("07b_hull_leg")
	check(flag(Mission.SURVEYED), "hull survey complete")
	await tp(Vector3(0.0, 0.1, 8.0), PI)
	await secs(0.3)
	await tap("scan")
	await secs(0.8)
	await shot("08_scan")
	var b := Mission.objective_bearing(main.player.global_position, "exterior")
	check(not b.is_empty() and not bool(b["exact"]), "scanner gives an approximate bearing (±%d°)" % int(b.get("spread", 0)))
	check(main.ui.hud.marker_target() == null, "no exact marker while searching for the antenna")

	for c in [["clue_bracket", Terrain.CLUE_BRACKET], ["clue_spool", Terrain.CLUE_SPOOL], ["clue_cover", Terrain.CLUE_COVER]]:
		var cp: Vector2 = c[1]
		var stand := Vector3(cp.x - 1.0, Terrain.height(cp.x - 1.0, cp.y + 1.0) + 0.1, cp.y + 1.0)
		await tp(stand, atan2(1.0, -1.0) * -1.0)
		await tap("interact")
		await secs(0.6)
		check(flag(c[0]), "%s inspected" % c[0])
		if c[0] == "clue_spool":
			main._capture_player()
			check(bool(SaveSystem.save("slot_1", "Mid search")["ok"]), "manual save mid-search")
	await shot("09_clue")
	await tap("map")
	await secs(0.5)
	await shot("10_map")
	check(main.mode == main.Mode.OVERLAY and get_tree().paused, "map open and the world paused")
	await tap("map")
	await secs(0.3)
	check(main.mode == main.Mode.PLAY, "map closes")

	var base := Terrain.climb_base()
	var to_mesa := (Vector3(Terrain.MESA.x, 0, Terrain.MESA.y) - base).normalized()
	await tp(base - to_mesa * 0.5 + Vector3(0, 0.15, 0), atan2(-to_mesa.x, -to_mesa.z))
	check(focus_id() == "climb_up", "climb grip highlighted at the rock step")
	await shot("11_climb_base")
	await tap("interact")
	await secs(1.2)
	await shot("12_climbing")
	var cw := 0.0
	while main.player.is_climbing() and cw < 12.0:
		await secs(0.25)
		cw += 0.25
	await secs(0.3)
	var top := Terrain.climb_top()
	check(main.player.global_position.y > top.y - 0.6, "climbed onto the ledge (y %.1f, top %.1f)" % [main.player.global_position.y, top.y])
	check(flag(Mission.SEEN), "antenna seen")

	var ap := Terrain.antenna_pos()
	await tp(ap + Vector3(0.3, 0.2, 2.6), 0.0)
	await secs(1.2)
	check(flag(Mission.REACHED), "antenna reached")
	await tap("interact")
	await secs(3.0)
	check(flag(Mission.STABILIZED), "mast braced")
	await shot("13_braced")
	await tap("interact")
	await secs(0.3)
	check(main.mode == main.Mode.ALIGN, "dish alignment mode")
	var az0: float = main._align_az
	await hold("move_left", 1.0)
	check(absf(wrapf(main._align_az - az0, -180, 180)) > 20.0, "A/D turns the dish (%.0f° -> %.0f°)" % [az0, main._align_az])
	await tap("interact")
	await secs(0.3)
	check(not flag(Mission.ALIGNED), "weak signal does not lock")
	main._align_az = 50.0
	main._align_el = 30.0
	await hold("move_forward", 0.2)
	await secs(0.2)
	await shot("14_align")
	await tap("interact")
	await secs(1.0)
	check(flag(Mission.ALIGNED) and main.mode == main.Mode.PLAY, "dish locked, radio burst")
	await shot("15_aligned")

	print("-- alternate route down: the scree slope")
	var ra := Terrain.ramp_a().lerp(Terrain.ramp_b(), 0.08)
	var rdir := (Terrain.ramp_b() - Terrain.ramp_a()).normalized()
	await tp(Vector3(ra.x, Terrain.height(ra.x, ra.y) + 0.2, ra.y), atan2(-rdir.x, -rdir.y))
	await drive(Vector3(rdir.x, 0, rdir.y), 5.0)
	var pe: Vector3 = main.player.global_position
	check(pe.y < top.y - 2.0 and Vector2(pe.x, pe.z).distance_to(Terrain.MESA) > 12.0, "drove down the scree slope (y %.1f)" % pe.y)

	print("-- 3. Confirm contact")
	await tp(Vector3(3.0, 0.4, 8.0), 0.0)
	await drive(Vector3(0, 0, -1), 1.5)
	await secs(1.2)
	check(main.world_name == "interior", "ramp leads back inside")
	await tp(Vector3(2.0, 0.05, -2.9), 0.0)
	await tap("interact")
	await secs(0.5)
	check(main.mode == main.Mode.DIALOGUE, "terminal opens the Meridian transmission")
	var screen := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var box: Rect2 = main.ui.dialogue.get_global_rect()
	check(main.ui.dialogue.visible and screen.encloses(box) and box.size.x > 400.0, "transmission box is on screen (%s)" % box)
	var l0: String = main.ui.dialogue._text.text
	await tap("advance")
	await tap("advance")
	check(main.ui.dialogue._text.text != l0, "E advances the transmission")
	await tap("advance")
	await tap("advance")
	await tap("advance")
	await secs(0.4)
	await shot("16_contact")
	await tap("skip")
	await secs(0.5)
	check(flag(Mission.CONTACT) and flag(Mission.BAY), "contact done (skipped), bay unlocked")
	var jcount := GameState.journal_count()
	await tp(Vector3(2.0, 0.05, -2.9), 0.0)
	await tap("interact")
	await secs(0.3)
	check(main.mode == main.Mode.OVERLAY and GameState.journal_count() == jcount, "terminal does not replay contact")
	await shot("17_terminal")
	await tap("pause")
	await secs(3.5)
	await tp(Vector3(-6.2, 0.05, -1.0), PI / 2.0)
	check(focus_id() == "cargo_bay", "cargo bay highlighted")
	await tap("interact")
	await secs(1.0)
	await shot("18_heavy_robot")
	check(flag(Mission.HEAVY) and flag(Mission.CH1), "heavy robot revealed, chapter complete")
	await secs(2.5)
	await shot("19_chapter_card")
	check(bool(SaveSystem.read_slot("checkpoint_ch1")["ok"]), "chapter-end checkpoint saved")
	await tap("pause")
	await secs(0.3)
	check(main.mode == main.Mode.PLAY, "player can keep exploring")

	print("-- save / reload after contact")
	main._capture_player()
	SaveSystem.save("autosave")
	var jbefore := GameState.journal_count()
	main.load_game("autosave")
	await secs(1.5)
	check(main.world_name == "interior" and flag(Mission.CONTACT) and flag(Mission.CH1), "reload keeps contact and chapter state")
	check(GameState.journal_count() == jbefore, "reload does not repeat journal entries")
	await tp(Vector3(2.0, 0.05, -2.9), 0.0)
	await tap("interact")
	await secs(0.3)
	check(main.mode == main.Mode.DIALOGUE and main.ui.dialogue._id == "ch2_site", "after reload the terminal opens Chapter 2's Meridian channel, not the old transmission")
	await tap("skip")
	await secs(0.3)
	await tp(Vector3(3.5, 0.05, 4.0), PI)
	await drive(Vector3(0, 0, 1), 2.5)
	await secs(1.5)
	check(main.world_name == "exterior" and main.mode == main.Mode.PLAY, "second exit has no repeated reveal")
	var rig: AntennaRig = main.world.antenna
	check(absf(rig.mast_pivot.rotation_degrees.z) < 0.5 and rig.braces.visible, "antenna repair persists (upright, braced)")
	await tp(ap + Vector3(-6, 0.2, 9), 0.0)
	main.camera.zoom = 20.0
	await secs(1.0)
	await shot("20_antenna_after_reload")

	print("-- mid-search manual save")
	main.load_game("slot_1")
	await secs(1.5)
	check(main.world_name == "exterior" and flag("clue_spool") and not flag(Mission.STABILIZED), "slot 1 restores the mid-search state")
	var sp := Vector2(main.player.global_position.x, main.player.global_position.z)
	check(sp.distance_to(Terrain.CLUE_SPOOL) < 4.0, "slot 1 restores the exterior position near the spool")
	await shot("21_slot1")
