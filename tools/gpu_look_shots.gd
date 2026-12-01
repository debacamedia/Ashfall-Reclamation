extends Node
## Increment 36: the look test's screenshots on a real GPU. Not part of the
## game. In a COPY of the project (never the repo itself), add it as an
## autoload and set the main scene to res://levels/look_test/look_test.tscn,
## then Run: it waits for the look test, takes each view, times 120 frames
## of it (vsync off), writes the pictures and log.txt to _shots/ in that
## copy, and quits. See docs/increments/36_look_test.md.
var out := ""
var lt: LookTest
var log_lines: PackedStringArray = []

func _ready() -> void:
	out = ProjectSettings.globalize_path("res://").path_join("_shots/")
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_run.call_deferred()

func note(s: String) -> void:
	print(s)
	log_lines.append(s)
	var f := FileAccess.open(out + "log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")

func view(pos: Vector3, look: Vector3, hours: float, name: String) -> void:
	lt.set_time(hours)
	lt.camera.global_position = pos
	lt.camera.look_at(look)
	lt._yaw = lt.camera.rotation.y
	lt._pitch = lt.camera.rotation.x
	for i in 30:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var n := 120
	for i in n:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out + name + ".jpg", 0.92)
	note("%s  %.1f ms/frame (%.0f fps)  draws=%d prims=%d objs=%d" % [name, ms, 1000.0 / ms,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for i in 600:
		await get_tree().process_frame
		lt = get_tree().current_scene as LookTest
		if lt != null and lt.camera != null:
			break
	for i in 10:
		await get_tree().process_frame
	if lt == null:
		note("no look test scene")
		get_tree().quit()
		return
	note("GPU: %s · %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	note("loaded in %d ms; placed %s" % [Time.get_ticks_msec() - t0, lt.placed])
	var th := func(x: float, z: float) -> float: return lt.terrain.data.get_height(Vector3(x, 0, z))
	await view(Vector3(2, th.call(2, 44) + 1.8, 44), Vector3(25, th.call(25, 92) + 1.0, 92), 11.5, "36_road_out_of_the_gate")
	await view(Vector3(160, th.call(160, 10) + 1.8, 10), Vector3(250, th.call(250, -250) - 10.0, -250), 15.5, "36_up_at_the_ridge")
	await view(Vector3(150, th.call(150, 118) + 1.8, 120), Vector3(260, th.call(260, 160) + 4, 170), 11.0, "36_down_the_valley")
	await view(Vector3(230, th.call(230, -230) + 2.5, -230), Vector3(0, 0, 0), 12.5, "36_from_the_ridge")
	await view(Vector3(-20, 60, 160), Vector3(60, 0, -60), 12.0, "36_over_outpost_17")
	await view(Vector3(230, th.call(230, -230) + 2.5, -230), Vector3(-200, 0, 100), 18.6, "36_dusk_from_the_ridge")
	await view(Vector3(2, th.call(2, 44) + 1.8, 44), Vector3(25, th.call(25, 92) + 1.0, 92), 6.3, "36_dawn_at_the_gate")
	await view(Vector3(30, 3.0, 80), Vector3(0, 6, 0), 23.0, "36_night_moonlit")
	await view(Vector3(360, th.call(360, -40) + 2.5, -40), Vector3(480, th.call(480, -10), -10), 13.0, "36_toward_the_storm")
	await view(Vector3(120, th.call(120, 140) + 1.6, 140), Vector3(140, th.call(140, 150) + 0.8, 152), 10.0, "36_grass_close_up")
	note("done")
	get_tree().quit()
