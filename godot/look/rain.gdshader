shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
// Thousands of streaks in a box that follows the camera. One draw call, no particles to simulate.
uniform vec3 box = vec3(26.0, 14.0, 34.0);
uniform vec3 wind = vec3(1.2, -19.0, 0.0);
uniform vec3 travel = vec3(0.0);     // speed of the camera in m/s: streaks lean towards you when you drive
uniform vec3 centre = vec3(0.0);
uniform vec4 colour : source_color = vec4(0.75, 0.82, 0.9, 1.0);
uniform float amount = 1.0;
varying float a;
void vertex() {
	vec3 at = INSTANCE_CUSTOM.xyz * box + wind * TIME * (0.85 + 0.3 * INSTANCE_CUSTOM.w); at = mod(at - centre, box) - box * 0.5 + centre;
	vec3 rel = wind - travel; vec3 s = rel * 0.011; vec3 view = normalize(at - CAMERA_POSITION_WORLD); vec3 side = normalize(cross(rel, view)) * 0.0032 * (1.0 + 0.12 * length(at - CAMERA_POSITION_WORLD));
	vec3 v = at + s * VERTEX.y + side * VERTEX.x * 2.0; float d = length(at - CAMERA_POSITION_WORLD);
	a = smoothstep(0.8, 2.5, d) * smoothstep(box.z * 0.5, box.z * 0.2, d); VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz; NORMAL = vec3(0, 0, 1);
}
void fragment() { ALBEDO = colour.rgb; ALPHA = a * amount * 0.17 * (1.0 - abs(UV.x * 2.0 - 1.0)); }
