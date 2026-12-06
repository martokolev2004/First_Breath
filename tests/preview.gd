extends Node
## Visual preview helper (not a test): renders the intro at fixed times and a few
## exterior views. Run under a display:
##   godot --path . res://tests/preview.tscn -- --shots=/some/dir [--part=intro|outside]

var main: Node
var dir := "."
var part := "all"


func _ready() -> void:
	SaveSystem.set_profile("test")
	SaveSystem.delete_all_in_profile()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.substr(8)
		if a.begins_with("--part="):
			part = a.substr(7)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	if part in ["all", "intro"]:
		main.new_game("standard")
		var last := 0.0
		for t in [1.5, 4.5, 7.5, 10.0, 12.0, 13.5, 15.0, 16.5, 17.5, 18.3, 18.8, 19.3, 19.8, 20.5, 22.0]:
			await get_tree().create_timer(t - last).timeout
			last = t
			await _shot("intro_%04.1f" % t)
	if part in ["all", "outside"]:
		if not GameState.active:
			GameState.new_campaign("standard")
		main.ui.show_title(false)
		main.dev_mode = true
		await main.dev_jump(5)
		await get_tree().create_timer(1.5).timeout
		await _shot("out_spawn")
		var spots := [Vector3(20, 0, -18), Vector3(-30, 0, 30), Vector3(55, 0, 20), Vector3(-50, 0, -40)]
		for i in spots.size():
			var s: Vector3 = spots[i]
			main.player.global_position = Vector3(s.x, Terrain.height(s.x, s.z) + 0.5, s.z)
			main.camera.snap()
			await get_tree().create_timer(1.0).timeout
			await _shot("out_%d" % i)
	if part in ["ch2"]:
		if not GameState.active:
			GameState.new_campaign("standard")
		main.ui.show_title(false)
		main.dev_mode = true
		await main.dev_jump(13)
		for fl in [Chapter2.SITE_TALK, Chapter2.AWAKE]:
			GameState.set_flag(fl)
		Works.wake_robot()
		await main.enter_world("exterior", "ramp")
		await get_tree().create_timer(1.0).timeout
		# Three posed units: folded (driving), drilling, cooling.
		var c := WorldLayout.PROSPECT_CENTER
		var poses := [["travel", 0.0, Vector2(-6, 0)], ["drill", 0.45, Vector2(0, 0)], ["cool", 0.5, Vector2(6, 0)]]
		for ps in poses:
			var r := HeavyRobot.new()
			main.world.add_child(r)
			var xy: Vector2 = c + ps[2]
			r.position = Vector3(xy.x, Terrain.height(xy.x, xy.y), xy.y)
			r.set_activity(ps[0])
			r.set_progress(ps[1])
		main.player.global_position = Vector3(c.x, Terrain.height(c.x, c.y + 7.0) + 0.5, c.y + 7.0)
		main.camera.snap()
		await get_tree().create_timer(6.0).timeout
		await _shot("ch2_robots")
		main.camera.zoom = 22.0
		await get_tree().create_timer(1.5).timeout
		await _shot("ch2_zone")
		for fl in [Chapter2.HOLLOW, Chapter2.DRILL_LOST]:
			GameState.set_flag(fl)
		await main.enter_world("cave", "entry")
		await get_tree().create_timer(1.5).timeout
		await _shot("cave_entry")
		var cspots := [Vector3(6.5, CaveWorld.LEDGE_A_Y, 0), Vector3(22, CaveWorld.FLOOR_Y, 2), Vector3(27, CaveWorld.FLOOR_Y, -3), Vector3(8, -3.9, 10.5), Vector3(-4, 0.0, 4.0)]
		for i in cspots.size():
			main.player.global_position = cspots[i] + Vector3(0, 0.3, 0)
			main.camera.snap()
			await get_tree().create_timer(1.2).timeout
			await _shot("cave_%d" % i)
	if part in ["ship"]:
		if not GameState.active:
			GameState.new_campaign("standard")
		main.ui.show_title(false)
		main.dev_mode = true
		await main.dev_jump(13)
		await get_tree().create_timer(1.0).timeout
		var views := [["ship_terminal", Vector3(2.0, 0.05, -2.6)], ["ship_cradle", Vector3(-6.2, 0.05, 3.0)],
			["ship_door", Vector3(6.6, 0.05, -1.5)], ["ship_lab", Vector3(11.0, 0.05, -2.4)],
			["ship_tanks", Vector3(13.5, 0.05, -1.0)], ["ship_grow", Vector3(10.2, 0.05, -0.2)],
			["ship_bay", Vector3(-6.5, 0.05, -1.0)]]
		GameState.drain(30.0)
		for vw in views:
			main.player.global_position = vw[1]
			main.camera.snap()
			await get_tree().create_timer(1.5).timeout
			await _shot(vw[0])
		main.camera.zoom = 26.0
		main.player.global_position = Vector3(-5.0, 0.05, -1.0)
		main.camera.snap()
		main.world._heavy_leaves()
		for k in 5:
			await get_tree().create_timer(1.5).timeout
			await _shot("ship_heavy_%d" % k)
		main.open_overlay("terminal")
		await get_tree().create_timer(0.6).timeout
		await _shot("ship_terminal_ui")
		main.close_overlay()
		Mission.dialogue_requested.emit("preview", Mission.CONTACT_LINES)
		await get_tree().create_timer(1.2).timeout
		await _shot("comms_0")
		for k in 4:
			main.ui.dialogue.advance()
			main.ui.dialogue.advance()
			await get_tree().create_timer(0.7).timeout
			await _shot("comms_%d" % (k + 1))
	if part in ["basin"]:
		if not GameState.active:
			GameState.new_campaign("standard")
		main.ui.show_title(false)
		main.dev_mode = true
		await main.dev_jump(13)
		for fl in [Chapter2.SITE_TALK, Chapter2.AWAKE, Chapter2.WATER_TALK, Chapter2.BASIN_MARK]:
			GameState.set_flag(fl)
		Works.wake_robot()
		Works.w()["basin_progress"] = 0.6
		await main.enter_world("exterior", "ramp")
		var b := WorldLayout.basin_site()
		main.player.global_position = Vector3(b.x - 4, Terrain.height(b.x - 4, b.y + 9) + 0.5, b.y + 9)
		main.camera.snap()
		await get_tree().create_timer(2.0).timeout
		await _shot("basin_near")
		main.camera.zoom = 30.0
		await get_tree().create_timer(1.5).timeout
		await _shot("basin_far")
	SaveSystem.delete_all_in_profile()
	get_tree().quit()


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
