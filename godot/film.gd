extends SceneTree
## Contact sheet of a running scene, to LOOK at before anybody else does:
##   godot_console --path . --audio-driver Dummy --fixed-fps 60 --resolution 960x540 --position 6000,6000 -s res://addons/game_maker/film.gd -- res://scenes/intro.tscn C:/out/sheet.png [seconds between pictures = 0.7] [longest seconds = 40]
## Needs a real window (not --headless), kept off screen and silent. Ends at the scene's "finished" signal.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var gap := int((float(a[2]) if a.size() > 2 else 0.7) * 60.0); var last := int((float(a[3]) if a.size() > 3 else 40.0) * 60.0)
	var over := [false]
	var scene = load(a[0]).instantiate()
	if scene.has_signal("finished"): scene.connect("finished", func(): over[0] = true)
	root.add_child(scene); current_scene = scene
	var pics: Array[Image] = []; var i := 0
	while not over[0] and i < last:
		await process_frame
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE     # somebody may be using this computer
		i += 1
		if i % gap: continue
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8); im.resize(480, 270, Image.INTERPOLATE_LANCZOS); pics.append(im)
	if pics.is_empty(): printerr("no pictures"); quit(1); return
	var sheet := Image.create(480 * 5, 270 * ceili(pics.size() / 5.0), false, Image.FORMAT_RGB8)
	for k in pics.size(): sheet.blit_rect(pics[k], Rect2i(0, 0, 480, 270), Vector2i(k % 5 * 480, k / 5 * 270))
	sheet.save_png(a[1]); print(pics.size(), " pictures in ", a[1])
	quit()
