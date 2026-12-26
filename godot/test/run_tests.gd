extends SceneTree
## Self-test of the tools: godot_console --headless --path . --fixed-fps 60 -s res://addons/game_maker/test/run_tests.gd
## The wrong scene must be caught, the right one must be clean, a skipped scene must end like a watched one.
const DIR := "res://addons/game_maker/test/"
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", what)
	if not yes: bad += 1


func play(file: String, skip_at := -1.0, lift := false, allow := false) -> Dictionary:
	var s = load(DIR + file + ".tscn").instantiate()
	if skip_at >= 0.0: s.skip_at = skip_at
	if lift: s.lift = true
	var over := [false]
	s.finished.connect(func(): over[0] = true)
	var c := ClipCheck.new()
	root.add_child(s); root.add_child(c); current_scene = s
	for a in get_nodes_in_group("actor"): c.actor(a.name, a)
	if allow: c.allow("Man", "Woman", 1.0)
	await c.start()
	while not over[0] and c.seconds < 60.0: await physics_frame
	var secs := c.seconds
	c.finish()
	var ends := {}
	for a in get_nodes_in_group("actor"): ends[String(a.name)] = [a.global_position, a.rotation.y]
	var kinds := {}; var what := ""
	for e in c.events: kinds[e.kind] = true; what += e.what + "; "
	var stuck: int = s.cs.problems.size() if "cs" in s else 0
	c.queue_free(); s.queue_free()
	await process_frame; await process_frame
	return {"kinds": kinds, "ends": ends, "secs": secs, "stuck": stuck, "what": what}


func _run() -> void:
	var wrong := await play("bad")
	for k in ["through", "teleport", "skating", "camera"]: ok("wrong scene: %s is caught" % k, wrong.kinds.has(k))
	ok("wrong scene: person in person is caught", "Man/Head in Woman" in wrong.what)
	var fine := await play("bad", -1.0, false, true)
	ok("an allowed touch is left out, the rest is still caught", not "in Woman" in fine.what and "in Table" in fine.what)
	var up := await play("ramp")
	ok("slope: no faults", up.kinds.is_empty())
	ok("slope: arrived", up.stuck == 0)
	ok("hanging in the air is caught", (await play("ramp", -1.0, true)).kinds.has("floating"))
	var right := await play("good")
	ok("right scene: no faults", right.kinds.is_empty())
	ok("right scene: everybody arrived", right.stuck == 0)
	for t in [0.0, 2.0, 9.0]:
		var cut := await play("good", t)
		ok("skipped at %.0f s: over at once (%.1f s)" % [t, cut.secs], cut.secs < t + 1.0)
		for id in right.ends:
			var d: float = cut.ends[id][0].distance_to(right.ends[id][0]); var r := absf(angle_difference(cut.ends[id][1], right.ends[id][1]))
			ok("skipped at %.0f s: %s ends in the same place (%.0f cm, %.0f deg)" % [t, id, d * 100.0, rad_to_deg(r)], d < 0.2 and r < 0.2)
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
