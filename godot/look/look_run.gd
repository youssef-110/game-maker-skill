extends SceneTree
## One picture and the graphics time of every step of a scene that has set_stage(n):
##   godot_console --path . --audio-driver Dummy --disable-vsync --resolution 1920x1080 --position 6000,6000 -s res://addons/game_maker/look/look_run.gd -- res://addons/game_maker/look/street.tscn C:/out [stages = 0123456] [frames to settle = 90]
## Needs a real window (not --headless), kept off screen. Times are of the graphics card, main picture plus mirror.
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args(); var scene: Node = load(a[0]).instantiate(); root.add_child(scene); current_scene = scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; DirAccess.make_dir_recursive_absolute(a[1])
	var eyes: Array[RID] = [root.get_viewport_rid()]
	for v in scene.find_children("*", "SubViewport", true, false): eyes.append(v.get_viewport_rid())
	for e in eyes: RenderingServer.viewport_set_measure_render_time(e, true)
	if "copies" in scene: print("copies: ", scene.copies)
	for c in (a[2] if a.size() > 2 else "0123456"):
		scene.set_stage(int(c)); var gpu: Array[float] = []; var whole: Array[float] = []; var settle := int(a[3]) if a.size() > 3 else 90; var last := Time.get_ticks_usec()
		for i in settle + 90:
			await process_frame
			var now := Time.get_ticks_usec()
			if i >= settle:
				var ms := 0.0
				for k in eyes.size(): ms += RenderingServer.viewport_get_measured_render_time_gpu(eyes[k]) if k == 0 or scene.mirror.on else 0.0
				gpu.append(ms); whole.append((now - last) / 1000.0)
			last = now
		gpu.sort(); whole.sort()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/stage_%s.png" % [a[1], c])
		print("stage %s: graphics %.1f ms (slowest 5%%: %.1f), whole frame %.1f ms, draw calls %d" % [c, gpu[45], gpu[85], whole[45], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
