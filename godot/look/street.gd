extends Node3D
## Demo and test of the six steps from a toy to a film picture. Keys 0-6 choose the step, A/D steer, W/S speed, H hides the text.
## Read it as an example: each step is one block in set_stage(), and the parts it uses work alone in another game.
const BLOCK := 48.0
const BLOCKS := 9
const HALF := 7.0           # half the road
const WALL := 11.0          # where the houses start
const FLOOR := 3.4
const TITLES := ["Before: boxes and flat colours", "1  Instancing: thousands of copies", "2  Real materials", "3  Mirror in the wet road", "4  Glow: signs, windows, lamps", "5  Light in the air", "6  Colour and lens"]
const WALLS := ["brick", "brick2", "concrete", "plaster"]
@export_range(0, 6) var stage := 6
@export var autopilot := true

var here: String = get_script().resource_path.get_base_dir()
var mats := {}              # name -> material
var parts := {}             # name -> mesh from the kit
var blocks: Array[Node3D] = []
var toys: Array[Node3D] = []
var lamps: Array[Light3D] = []
var glows: Array[Light3D] = []
var mists: Array[FogVolume] = []
var traffic: Array = []
var copies := 0
var rng := RandomNumberGenerator.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var cam := Camera3D.new()
var car := Node3D.new()
var real_car: MeshInstance3D
var toy_car := Node3D.new()
var beams: Array[SpotLight3D] = []
var road := MeshInstance3D.new()
var rain := MultiMeshInstance3D.new()
var lens := ColorRect.new()
var text := Label.new()
var mirror: Node
var speed := 44.0
var side := 1.0
var clock := 0.0


func _ready() -> void:
	rng.seed = 7
	_materials(); _kit()
	for k in BLOCKS: _block(k)
	_road(); _car(); _air(); _screen()
	RenderingServer.environment_set_volumetric_fog_volume_size(128, 128)      # finer steps, or beams are only a haze
	get_viewport().msaa_3d = Viewport.MSAA_4X; get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	set_stage(stage)


func tex(n: String) -> Texture2D:      # with smaller versions for the distance, whatever the import settings say
	var im: Image = (load(here + "/tex/" + n + ".webp") as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)


func _shader(file: String, set_: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load(here + "/" + file + ".gdshader")
	for k in set_: m.set_shader_parameter(k, set_[k])
	return m


func _materials() -> void:
	var t := {}
	for n in ["asphalt", "brick", "brick2", "concrete", "plaster", "metal", "paving"]: t[n] = {"albedo_tex": tex(n + "_albedo"), "normal_tex": tex(n + "_normal"), "arm_tex": tex(n + "_arm")}
	var of := func(n: String, extra: Dictionary) -> ShaderMaterial: return _shader("surface", t[n].merged(extra))
	mats.brick = of.call("brick", {"tint": Color(.62, .58, .55), "metres": 2.2}); mats.brick2 = of.call("brick2", {"tint": Color(.66, .62, .62), "metres": 2.2})
	mats.concrete = of.call("concrete", {"tint": Color(.62, .64, .68), "metres": 4.0}); mats.plaster = of.call("plaster", {"tint": Color(.58, .56, .54), "metres": 4.0, "dirt": .85})
	mats.wall = mats.concrete; mats.metal = of.call("metal", {"tint": Color(.24, .22, .21), "metres": 1.6}); mats.paving = of.call("paving", {"tint": Color(.62, .66, .70), "metres": 2.4})
	mats.white = of.call("plaster", {"tint": Color(.62, .62, .58), "metres": 1.5, "local": 0.0}); mats.dark = of.call("metal", {"tint": Color(.055, .055, .06), "metres": 1.2}); mats.steel = of.call("metal", {"tint": Color(.45, .47, .5), "metres": 1.0})
	for n in ["white", "dark", "steel"]: var m: ShaderMaterial = mats[n].duplicate(); m.set_shader_parameter("local", 1.0); m.set_shader_parameter("dirt", .35); mats[n + "_car"] = m
	mats.paint = _shader("paint", {"metal_tex": t.metal.albedo_tex}); mats.paint2 = _shader("paint", {"metal_tex": t.metal.albedo_tex, "colour": Color(.50, .50, .46)}); mats.traffic = _shader("paint", {"metal_tex": t.metal.albedo_tex, "colour": Color(.10, .115, .13)})
	mats.road = _shader("wet_road", t.asphalt.merged({"half_width": HALF})); mats.window = _shader("window", {}); mats.sign = _shader("sign", {"sheet": tex("signs")})
	mats.tower = _shader("tower", {}); mats.toy = _shader("tower", {"toy": 1.0})
	for g in [["red", Color(1, .05, .02), 3.2], ["cyan", Color(.12, .72, 1), 4.0], ["amber", Color(1, .72, .36), 14.0]]:
		var m := StandardMaterial3D.new(); m.albedo_color = g[1] * .35; m.roughness = .3; m.emission_enabled = true; m.emission = g[1]; m.set_meta("on", g[2]); mats[g[0]] = m
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(.01, .014, .018); glass.roughness = .05; glass.metallic_specular = .8; mats.glass = glass
	var rubber := StandardMaterial3D.new(); rubber.albedo_color = Color(.018, .018, .02); rubber.roughness = .75; mats.rubber = rubber


func _kit() -> void:
	var scene: Node = load(here + "/street_kit.glb").instantiate()
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = m.mesh.duplicate(); var own := m.name in ["car", "sedan", "van"]; var other := m.name in ["sedan", "van"]
		for i in mesh.get_surface_count():
			var n: String = mesh.surface_get_material(i).resource_name; mesh.surface_set_material(i, mats.traffic if other and n == "paint2" else (mats.get(n + "_car", mats[n]) if own else mats[n]))
		parts[String(m.name)] = mesh
	scene.free()
	var box := BoxMesh.new(); parts.box = box; var quad := QuadMesh.new(); parts.quad = quad
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)      # a slack cable across the road, 1 m sag, x from -0.5 to 0.5
	for i in 16:
		var a := i / 16.0 - .5; var b := (i + 1) / 16.0 - .5; var ya := (a * a - .25) * 4.0; var yb := (b * b - .25) * 4.0
		for q in [[Vector3(a, ya - .02, 0), Vector3(b, yb - .02, 0), Vector3(b, yb + .02, 0)], [Vector3(a, ya - .02, 0), Vector3(b, yb + .02, 0), Vector3(a, ya + .02, 0)]]:
			for v in q: st.set_normal(Vector3.UP); st.add_vertex(v)
	parts.cable = st.commit()


## Collects places for each part and makes ONE MultiMesh of each: that is the whole trick of step 1.
class Batch:
	var all := {}
	func put(part: String, x: Transform3D, mat := "", colour := Color.WHITE, custom := Color(0, 0, 0, 0), layer := 1) -> void:
		all.get_or_add([part, mat, layer], []).append([x, colour, custom])
	func build(to: Node3D, meshes: Dictionary, materials: Dictionary, distance := {}) -> int:
		var n := 0
		for key in all:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = meshes[key[0]]; mm.instance_count = all[key].size(); n += mm.instance_count
			for i in mm.instance_count: mm.set_instance_transform(i, all[key][i][0]); mm.set_instance_color(i, all[key][i][1]); mm.set_instance_custom_data(i, all[key][i][2])
			var node := MultiMeshInstance3D.new(); node.multimesh = mm; node.layers = 1 << (key[2] - 1); to.add_child(node)
			if key[1]: node.material_override = materials[key[1]]
			if distance.has(key[0]): node.visibility_range_end = distance[key[0]]
			if key[2] == 3: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return n


func _block(k: int) -> void:
	var node := Node3D.new(); add_child(node); blocks.append(node); node.position.z = -k * BLOCK; node.set_meta("k", k)
	var toy := Node3D.new(); add_child(toy); toys.append(toy); toy.position.z = -k * BLOCK
	var b := Batch.new(); var tb := Batch.new(); var warm := [Color(1, .66, .34), Color(1, .78, .5), Color(.95, .9, .8), Color(.6, .85, 1)]
	for s: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, -s * PI / 2); var z := 0.0
		var at := func(along: float, up: float, out := 0.0) -> Transform3D: return Transform3D(turn, Vector3(s * (WALL - out), up, -along))
		b.put("box", Transform3D(Basis.from_scale(Vector3(WALL - HALF, .32, BLOCK)), Vector3(s * (WALL + HALF) / 2, 0, -BLOCK / 2)), "paving"); b.put("box", Transform3D(Basis.from_scale(Vector3(.28, .36, BLOCK)), Vector3(s * (HALF + .1), 0, -BLOCK / 2)), "concrete")
		tb.put("box", Transform3D(Basis.from_scale(Vector3(WALL - HALF, .3, BLOCK)), Vector3(s * (WALL + HALF) / 2, 0, -BLOCK / 2)), "flat", Color(.42, .46, .55))
		while z < BLOCK - .1:
			var wide := minf([12.0, 16.0, 20.0][rng.randi() % 3], BLOCK - z); if BLOCK - z - wide < 11.0: wide = BLOCK - z
			var floors := rng.randi_range(5, 17); var high := floors * FLOOR + .8; var kind: String = WALLS[rng.randi() % 4]; var shade := Color.WHITE * rng.randf_range(.72, 1.1); shade.a = 1; var back := rng.randf_range(0, .5) * float(rng.randi() % 2)
			b.put("box", Transform3D(Basis.from_scale(Vector3(16, high, wide)), Vector3(s * (WALL + 8 + back), high / 2, -z - wide / 2)), kind, shade)
			tb.put("box", Transform3D(Basis.from_scale(Vector3(16, high, wide - .6)), Vector3(s * (WALL + 8), high / 2, -z - wide / 2)), "toy", [Color(.72, .22, .16), Color(.86, .46, .14), Color(.10, .42, .46), Color(.14, .24, .52)][rng.randi() % 4])
			for c in int(wide / 4): b.put("cornice", at.call(z + 2 + c * 4 + fmod(wide, 4) / 2, high, -back)); b.put("cornice", at.call(z + 2 + c * 4 + fmod(wide, 4) / 2, FLOOR + .15, -back))
			var type := "window_a" if rng.randf() < .55 else "window_b"; var gap := 2.4 if type == "window_a" else 3.3; var size := Vector2(1.5, 1.9) if type == "window_a" else Vector2(2.3, 1.8); var n := int((wide - 1.0) / gap); var first := (wide - (n - 1) * gap) / 2; var ladder := rng.randi() % n if rng.randf() < .55 else -1
			for f in range(1, floors):
				for i in n:
					var along := z + first + i * gap; var y := f * FLOOR + .75
					b.put(type, at.call(along, y, -back), "", shade)
					var home := 1.0 if rng.randf() < .42 else 0.0; var frame: Transform3D = at.call(along, y + size.y / 2, .012 - back); frame.basis = frame.basis * Basis.from_scale(Vector3(size.x, size.y, 1))
					b.put("quad", frame, "window", warm[rng.randi() % 4] * rng.randf_range(.5, 1.1), Color(rng.randf(), home, 0))
					if i == ladder and f < 9: b.put("escape", at.call(along, f * FLOOR + .3, -back), "", Color.WHITE, Color(0, 0, 0, 0), 1)
					elif rng.randf() < .13: b.put("ac", at.call(along + .1, y - .74, -back), "", Color.WHITE * rng.randf_range(.5, 1), Color(0, 0, 0, 0), 3)
			for c in 2:
				var along := z + (.35 if c == 0 else wide - .35)
				for f in floors: b.put("pipe" if (c + int(z)) % 2 else "pillar", at.call(along, f * FLOOR, -back), "", shade, Color(0, 0, 0, 0), 3)
			var shops := int(wide / 4)      # ground floor
			for c in shops:
				var along := z + 2 + c * 4 + fmod(wide, 4) / 2
				if rng.randf() < .28: b.put("shutter", at.call(along, .16, -back)); continue
				b.put("shop", at.call(along, .16, -back)); var g: Transform3D = at.call(along, 1.6, .02 - back); g.basis = g.basis * Basis.from_scale(Vector3(3.8, 2.3, 1)); b.put("quad", g, "window", warm[rng.randi() % 4] * rng.randf_range(.9, 1.5), Color(rng.randf(), 1.0 if rng.randf() < .8 else 0.0, 1))
				if rng.randf() < .75:
					var pick := rng.randi() % 16; var q: Transform3D = at.call(along, 3.02, .32 - back); q.basis = q.basis * Basis.from_scale(Vector3(3.3, .82, 1)); b.put("quad", q, "sign", Color(rng.randf(), 0, 0), Color(pick % 4 * .25, (1024 + pick / 4 * 128) / 1536.0, .25, 128 / 1536.0))
			for c in rng.randi_range(1, 3):      # signs that stick out over the pavement
				var p: Transform3D = at.call(z + rng.randf_range(1.5, wide - 1.5), rng.randf_range(6.2, 15), 1.25); b.put("sign_v", p); var pick := rng.randi() % 8
				for f: float in [-1.0, 1.0]: b.put("quad", p * Transform3D(Basis(Vector3.UP, f * PI / 2) * Basis.from_scale(Vector3(1.1, 4.1, 1)), Vector3(f * .13, 0, 0)), "sign", Color(rng.randf(), 0, 0), Color(pick * .125, 0, .125, 1024 / 1536.0))
				if c == 0: _glow(node, p.origin + Vector3(-s * 1.2, -1, 0), [Color(1, .25, .15), Color(.3, .85, 1), Color(1, .3, .6), Color(.3, 1, .6), Color(1, .72, .3), Color(1, .9, .8), Color(1, .5, .2), Color(1, .8, .3)][pick])
			if rng.randf() < .6: b.put("tank", Transform3D(Basis(), Vector3(s * (WALL + 5), high, -z - wide / 2)))
			b.put("box", Transform3D(Basis.from_scale(Vector3(26, high * rng.randf_range(1.2, 2.6) + 20, 22)), Vector3(s * (WALL + 34 + rng.randf_range(0, 22)), high * .6, -z - 8)), "tower", Color(rng.randf_range(.3, .6), .4, rng.randf_range(.35, .6)))
			z += wide
		for c in 12: b.put("bollard", Transform3D(Basis(), Vector3(s * (HALF + .55), .16, -c * 4 - 2)), "", Color.WHITE, Color(0, 0, 0, 0), 3)
		var lz := 12.0 if s < 0 else 36.0; b.put("lamp", Transform3D(turn, Vector3(s * (HALF + .8), .1, -lz))); _lamp(node, Vector3(s * (HALF + .8 - 2.78), 8.1, -lz))
		for c in 3: b.put("bin" if rng.randf() < .4 else "bags", at.call(rng.randf_range(2, BLOCK - 2), .16, .9), "", Color(.6, .7, .6))
	if k % 2 == 0: b.put("gantry", Transform3D(Basis(), Vector3(0, 0, -24)))
	for c in 3: var a := rng.randf_range(-.25, .25); b.put("cable", Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(23, 1.4, 1)), Vector3(0, rng.randf_range(9, 16), -rng.randf_range(2, 46))), "dark", Color.WHITE, Color(0, 0, 0, 0), 3)
	copies += b.build(node, parts, mats, {"ac": 130.0, "bollard": 110.0, "pipe": 150.0, "bags": 90.0, "bin": 120.0, "cable": 160.0, "escape": 220.0})
	if not mats.has("flat"): var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; mats.flat = m
	tb.build(toy, parts, mats)
	var mist := FogVolume.new(); mist.size = Vector3(20, 5, 30); mist.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID; mist.position = Vector3(rng.randf_range(-4, 4), 1.2, -rng.randf_range(8, 40)); var fm := FogMaterial.new(); fm.density = .016; fm.edge_fade = .8; mist.material = fm; node.add_child(mist); mists.append(mist)


func _lamp(to: Node3D, at: Vector3) -> void:
	var l := SpotLight3D.new(); l.position = at; l.rotation.x = -PI / 2; l.spot_range = 17; l.spot_angle = 58; l.spot_angle_attenuation = .7; l.light_color = Color(1, .80, .55); l.light_energy = 30; l.light_volumetric_fog_energy = 1.9; l.light_size = .15
	l.distance_fade_enabled = true; l.distance_fade_begin = 170; l.distance_fade_length = 40; to.add_child(l); lamps.append(l)


func _glow(to: Node3D, at: Vector3, c: Color) -> void:
	var l := OmniLight3D.new(); l.position = at; l.omni_range = 11; l.light_color = c; l.light_energy = 3.4; l.light_volumetric_fog_energy = 2.2; l.distance_fade_enabled = true; l.distance_fade_begin = 90; l.distance_fade_length = 30; to.add_child(l); glows.append(l)


func _road() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(HALF * 2, BLOCK * (BLOCKS + 1)); road.mesh = p; road.material_override = mats.road; road.layers = 2; add_child(road)
	mirror = load(here + "/mirror.gd").new(); mirror.material = mats.road; add_child(mirror)


func _car() -> void:
	add_child(car); real_car = MeshInstance3D.new(); real_car.mesh = parts.car; car.add_child(real_car); car.add_child(toy_car)
	for q in [[Vector3(2, .5, 4.4), Vector3(0, .55, 0), Color(.98, .85, .1)], [Vector3(1.3, .42, 1.8), Vector3(0, 1.0, .1), Color(.5, .78, .92)], [Vector3(1.9, .12, .05), Vector3(0, .62, 2.22), Color(.6, .05, .05)], [Vector3(.3, .3, .1), Vector3(-.4, .3, 2.2), Color(.5, .9, .9)], [Vector3(.3, .3, .1), Vector3(.4, .3, 2.2), Color(.5, .9, .9)]]:
		var m := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = q[0]; m.mesh = bx; m.position = q[1]; var t := StandardMaterial3D.new(); t.albedo_color = q[2]; t.roughness = 1; m.material_override = t; toy_car.add_child(m)
	for x: float in [-.7, .7]:
		var l := SpotLight3D.new(); l.position = Vector3(x, .6, -2.6); l.rotation.x = -.05; l.spot_range = 46; l.spot_angle = 24; l.light_color = Color(.9, .95, 1); l.light_energy = 14; l.light_volumetric_fog_energy = 1.0; l.shadow_enabled = x > 0; car.add_child(l); beams.append(l)
	var tail := OmniLight3D.new(); tail.position = Vector3(0, .45, 3.1); tail.light_color = Color(1, .06, .03); tail.omni_range = 3.2; tail.light_energy = .35; car.add_child(tail); glows.append(tail)
	var fill := OmniLight3D.new(); fill.position = Vector3(-1.5, 3.2, 4.6); fill.omni_range = 6.5; fill.light_energy = 1.5; fill.light_color = Color(.82, .90, 1); fill.light_volumetric_fog_energy = 0; fill.light_specular = .3; car.add_child(fill); glows.append(fill)      # a soft light that follows, so the hero is never lost in the dark
	for i in 9:
		var m := MeshInstance3D.new(); m.mesh = parts["van" if i % 3 == 0 else "sedan"]; add_child(m); m.position = Vector3(-4.7 if i % 2 else 4.7, 0, -40 - i * 41); traffic.append([m, 22.0 if i % 2 else 27.0])      # one speed for each lane, or they drive through each other


func _air() -> void:
	var we := WorldEnvironment.new(); we.environment = env; add_child(we); sun.rotation_degrees = Vector3(-52, 28, 0); add_child(sun)
	add_child(cam); cam.fov = 58; cam.far = 700; cam.near = .1; cam.current = true
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = QuadMesh.new(); mm.instance_count = 5000
	for i in mm.instance_count: mm.set_instance_transform(i, Transform3D()); mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	rain.multimesh = mm; rain.material_override = _shader("rain", {}); rain.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); rain.layers = 1 << 2; rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rain)


func _screen() -> void:
	var under := CanvasLayer.new(); under.layer = 1; add_child(under); lens.material = _shader("lens", {}); lens.set_anchors_preset(Control.PRESET_FULL_RECT); lens.mouse_filter = Control.MOUSE_FILTER_IGNORE; under.add_child(lens)
	var over := CanvasLayer.new(); over.layer = 2; add_child(over); text.position = Vector2(28, 22); text.add_theme_font_size_override("font_size", 26); text.add_theme_constant_override("outline_size", 6); text.add_theme_color_override("font_outline_color", Color(0, 0, 0, .6)); over.add_child(text)


func set_stage(n: int) -> void:
	stage = clampi(n, 0, 6)
	var on := func(from: int) -> float: return 1.0 if stage >= from else 0.0
	var night := stage >= 4
	# 1 instancing: same street, now built from many small copies
	for b in blocks: b.visible = stage >= 1
	for t in toys: t.visible = stage == 0
	toy_car.visible = stage == 0; real_car.visible = stage >= 1
	for t in traffic: t[0].visible = stage >= 1
	# 2 real materials
	for k in mats: if mats[k] is ShaderMaterial: mats[k].set_shader_parameter("textured", on.call(2)); mats[k].set_shader_parameter("wet", on.call(3)); mats[k].set_shader_parameter("power", on.call(4))
	# 3 mirror in the road
	mirror.on = stage >= 3; mats.road.set_shader_parameter("strength", on.call(3)); mats.road.set_shader_parameter("rain", 1.0 if stage >= 5 else .35 * on.call(3))
	# 4 things that give light are brighter than white, and glow spreads only that
	for n_ in ["red", "cyan", "amber"]: mats[n_].emission_energy_multiplier = mats[n_].get_meta("on") if night else .12
	for l in lamps + glows + beams: l.visible = night
	sun.light_energy = .06 if night else .55; sun.light_color = Color(.5, .65, .9) if night else Color(.85, .9, 1); sun.shadow_enabled = not night and stage >= 1; sun.directional_shadow_max_distance = 120; sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	env.background_mode = Environment.BG_COLOR; env.background_color = (Color(.105, .100, .092) if stage >= 5 else Color(.022, .030, .040)) if night else (Color(.20, .27, .34) if stage >= 2 else Color(.13, .27, .38))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.30, .40, .55) if night else Color(.62, .70, .80); env.ambient_light_energy = .34 if night else .62
	env.fog_enabled = stage >= 1; env.fog_light_color = (Color(.20, .175, .14) if stage >= 5 else Color(.05, .055, .065)) if night else Color(.30, .36, .42); env.fog_density = .0065 if stage >= 5 else .0045; env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if stage >= 2 else Environment.TONE_MAPPER_LINEAR; env.tonemap_exposure = 1.15 if night else (2.1 if stage >= 2 else 1.0)
	env.ssao_enabled = stage >= 2; env.ssao_radius = 1.4; env.ssao_intensity = 2.6
	env.glow_enabled = night; env.glow_normalized = false; env.glow_intensity = .55; env.glow_bloom = .02; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in 7: env.set_glow_level(i, [0.0, .6, .8, .7, .5, .3, .0][i])
	# 5 light in the air: beams under each lamp, mist over the road, rain
	env.volumetric_fog_enabled = stage >= 5; env.volumetric_fog_density = .0065; env.volumetric_fog_albedo = Color(.80, .84, .9); env.volumetric_fog_anisotropy = .35; env.volumetric_fog_length = 170; env.volumetric_fog_detail_spread = 1.6; env.volumetric_fog_ambient_inject = .0; env.volumetric_fog_sky_affect = .6
	for m in mists: m.visible = stage >= 5
	rain.visible = stage >= 5
	# 6 colour and lens, over the finished picture
	lens.visible = stage >= 6; lens.material.set_shader_parameter("drops", 1.0)
	mirror.use_environment(env)
	if stage >= 5: mirror.eye.environment.fog_light_color = Color(.55, .46, .34)      # the mirror has no light in the air: brighter haze instead


func _process(d: float) -> void:
	clock += d
	if not autopilot: speed = clampf(speed + (Input.get_axis("ui_down", "ui_up") + float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))) * 18 * d, 0, 70)
	var steer := sin(clock * .5) if autopilot else Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)); var before := side
	side = lerpf(side, steer * 1.3, 1 - exp(-2.0 * d)) if autopilot else clampf(side + clampf(steer, -1, 1) * 7 * d, -5.4, 5.4)
	for t in traffic:      # keep a distance: beside a car no steering into it, behind it no faster than it
		var gap: float = car.position.z - t[0].position.z; var beside: float = side - t[0].position.x
		if absf(beside) > 2.15 or gap > 5.6 + speed * d or gap < -5.6: continue
		if absf(before - t[0].position.x) > 2.1: side = t[0].position.x + signf(before - t[0].position.x) * 2.16
		elif gap > 0: speed = minf(speed, t[1])
	var slide := (side - before) / maxf(d, 1e-4); car.position = Vector3(side, sin(clock * 23) * .004, car.position.z - speed * d); car.rotation = Vector3(0, -slide * .035, slide * .012)
	var want := Vector3(side * .72, 2.25, car.position.z + 6.3); cam.position = Vector3(lerpf(cam.position.x, want.x, 1 - exp(-6 * d)), want.y + sin(clock * 31) * .004, want.z); cam.rotation = Vector3(-.105, 0, -slide * .006)
	for i in BLOCKS:
		if blocks[i].position.z - BLOCK > cam.position.z + 4: blocks[i].position.z -= BLOCK * BLOCKS; toys[i].position.z = blocks[i].position.z
	for l in lamps: l.light_volumetric_fog_energy = 1.9 * smoothstep(10.0, 45.0, cam.position.z - l.global_position.z)      # lit fog right at the eye flashes the whole picture at every lamp
	for t in traffic:
		t[0].position.z -= t[1] * d
		if t[0].position.z > cam.position.z + 8: t[0].position.z -= 370
	road.position = Vector3(0, 0, cam.position.z - BLOCK * BLOCKS / 2 + 8); rain.material_override.set_shader_parameter("travel", Vector3(0, 0, -speed)); rain.material_override.set_shader_parameter("centre", cam.position + Vector3(0, 1, -12))
	text.text = "%s\n%d km/h" % [TITLES[stage], speed * 3.6]


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed: return
	if e.physical_keycode >= KEY_0 and e.physical_keycode <= KEY_6: set_stage(e.physical_keycode - KEY_0)
	if e.physical_keycode in [KEY_A, KEY_D, KEY_W, KEY_S]: autopilot = false
	if e.physical_keycode == KEY_H: text.visible = not text.visible
