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
	SaveSystem.delete_all_in_profile()
	get_tree().quit()


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
