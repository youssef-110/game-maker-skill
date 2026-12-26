shader_type spatial;
render_mode cull_disabled;
// Lit signs from one picture sheet. INSTANCE_CUSTOM = place on the sheet (x, y, width, height); COLOR.r = random, for the broken ones.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform float power = 0.0;
uniform float energy = 3.2;
uniform float textured = 1.0;
varying flat vec4 part; varying flat float r;
void vertex() { part = INSTANCE_CUSTOM; r = COLOR.r; }
void fragment() {
	vec3 c = texture(sheet, part.xy + UV * part.zw).rgb; float bad = step(0.88, r) * step(0.4, fract(sin(floor(TIME * 13.0) * 12.9898 + r * 99.0) * 43758.5));
	ALBEDO = mix(vec3(0.3), c * 0.5, textured); ROUGHNESS = 0.5; EMISSION = c * c * energy * power * (1.0 - 0.85 * bad);
}
