extends SceneTree
## godot_console --headless --path . --fixed-fps 60 -s res://addons/game_maker/test/mover_test.gd
var bad := 0
var world: Node3D
var m: Mover


func _initialize() -> void: _run.call_deferred()


func ok(what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", what)
	if not yes: bad += 1


func block(at: Vector3, size: Vector3, mass := 0.0) -> PhysicsBody3D:
	var b: PhysicsBody3D = StaticBody3D.new() if mass == 0.0 else RigidBody3D.new()
	if mass > 0.0: b.mass = mass
	var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = size
	b.add_child(c); b.position = at; world.add_child(b)
	return b


func start(at: Vector3) -> void:
	if world: world.queue_free(); await process_frame
	world = Node3D.new(); root.add_child(world)
	block(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	m = Mover.new()
	var c := CollisionShape3D.new(); c.shape = CapsuleShape3D.new(); c.shape.radius = 0.3; c.shape.height = 1.8; c.position.y = 0.9
	m.add_child(c); m.position = at; world.add_child(m)
	await ticks(10)


func ticks(n: int) -> void: for i in n: await physics_frame


func _run() -> void:
	await start(Vector3.ZERO)
	m.wish = Vector3.RIGHT; await ticks(12)
	ok("top speed after 0.2 s (%.1f m/s)" % m.velocity.x, m.velocity.x > 4.9)
	m.wish = Vector3.ZERO; await ticks(9)
	ok("stands still 0.15 s after letting go", m.velocity.length() < 0.1)

	var high := 0.0; m.jump()
	for i in 60: await physics_frame; high = maxf(high, m.position.y)
	ok("long jump is as high as set (%.2f m)" % high, absf(high - 1.25) < 0.12)
	var low := 0.0; m.jump(); await ticks(5); m.release_jump()
	for i in 60: await physics_frame; low = maxf(low, m.position.y)
	ok("short press, short jump (%.2f m)" % low, low < high * 0.75)
	m.jump(); await ticks(20)
	while m.position.y > 0.25: await physics_frame
	m.jump(); await ticks(10)
	ok("jump pressed just before landing counts", m.position.y > 0.3)

	await start(Vector3.ZERO)
	for i in 8: block(Vector3(1.5 + i * 0.35 + 2.0, i * 0.2 + 0.1 - 1.0, 0), Vector3(4.0, 0.2 + 2.0, 3))
	m.position = Vector3(-1.0, 0, 0); m.wish = Vector3.RIGHT; await ticks(60)
	ok("walks up stairs (now %.1f m high)" % m.position.y, m.position.y > 1.3)

	await start(Vector3.ZERO)
	block(Vector3(3, 1.5, 0), Vector3(0.1, 3, 6)); m.speed = 60.0; m.accel = 9999.0; m.wish = Vector3.RIGHT; await ticks(60)
	ok("does not go through a 10 cm wall at 60 m/s", m.position.x < 3.0)

	await start(Vector3.ZERO)
	var crate := block(Vector3(1.5, 0.4, 0), Vector3.ONE * 0.8, 20.0); var car := block(Vector3(0, 0.7, 3), Vector3(4, 1.4, 1.8), 1400.0)
	m.wish = Vector3.RIGHT; var fast := 0.0
	for i in 60: await physics_frame; fast = maxf(fast, (crate as RigidBody3D).linear_velocity.length())
	ok("crate is pushed (%.1f m) and never faster than the walker (%.1f m/s)" % [crate.position.x - 1.5, fast], crate.position.x > 2.0 and fast < 5.6)
	m.position = Vector3.ZERO; m.velocity = Vector3.ZERO; m.wish = Vector3.BACK; await ticks(90)
	ok("a car does not move (%.0f cm)" % ((car.position.z - 3.0) * 100.0), absf(car.position.z - 3.0) < 0.1)

	await start(Vector3(0, 3.02, 0))
	block(Vector3(-2, 1.5, 0), Vector3(5, 3, 3)); m.position = Vector3(0, 3.02, 0); m.wish = Vector3.ZERO; await ticks(20)
	m.wish = Vector3.RIGHT
	while m.is_on_floor(): await physics_frame
	await ticks(3); m.jump(); await ticks(3)
	ok("jump just after the edge counts", m.velocity.y > 1.0)
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
