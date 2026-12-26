extends Node
## Mirror picture for a flat floor, road or water at height `plane_y`. Give the floor wet_road.gdshader, put it on
## visual layer `floor_layer` only, and add this node with `material` set. Costs a second, smaller drawing of the scene:
## put small things on `skip_layer` so they are not drawn twice.
@export var material: ShaderMaterial
@export var plane_y := 0.0
@export_range(0.2, 1.0) var quality := 0.5
@export var floor_layer := 2
@export var skip_layer := 3
var view: SubViewport
var eye: Camera3D
var on := true: set = _set_on


func _ready() -> void:
	process_priority = 1000      # after everything that moves the camera, or the picture lags one frame
	view = SubViewport.new(); view.use_hdr_2d = true; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.positional_shadow_atlas_size = 0; add_child(view); view.world_3d = get_viewport().find_world_3d()
	eye = Camera3D.new(); view.add_child(eye); eye.current = true
	eye.cull_mask = 0xFFFFF & ~(1 << (floor_layer - 1)) & ~(1 << (skip_layer - 1))
	_set_on(on)


## The mirror needs the scene without lens effects: they are applied once, on the final picture.
func use_environment(e: Environment) -> void:
	var m: Environment = e.duplicate(); m.glow_enabled = false; m.volumetric_fog_enabled = false; m.ssao_enabled = false; m.ssil_enabled = false; m.ssr_enabled = false
	m.tonemap_mode = Environment.TONE_MAPPER_LINEAR; m.tonemap_exposure = 1.0; m.adjustment_enabled = false; eye.environment = m


func _set_on(v: bool) -> void:
	on = v
	if view: view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if v else SubViewport.UPDATE_DISABLED


func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not on or cam == null or cam == eye: return
	var want := Vector2i(Vector2(get_viewport().get_visible_rect().size) * quality).max(Vector2i(64, 64))
	if view.size != want: view.size = want
	var t := cam.global_transform; var flip := Basis.from_scale(Vector3(1, -1, 1))
	var b := flip * t.basis; b.x = -b.x      # left and right swapped keeps it a real camera; the shader swaps back
	eye.global_transform = Transform3D(b, Vector3(t.origin.x, 2.0 * plane_y - t.origin.y, t.origin.z))
	eye.fov = cam.fov; eye.near = cam.near; eye.far = cam.far; eye.keep_aspect = cam.keep_aspect
	material.set_shader_parameter("mirror_tex", view.get_texture())
