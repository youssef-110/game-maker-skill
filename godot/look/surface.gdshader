shader_type spatial;
// Real material on any mesh without UVs: photo textures projected from three sides, then dirt where dirt collects.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable; // shadow in cracks, roughness, metal
uniform vec4 tint : source_color = vec4(1.0);
uniform float metres = 2.5;        // size of one texture tile in the world
uniform float textured = 1.0;      // 0 = one flat colour, the "before" picture
uniform float wet = 0.0;
uniform float local = 0.0;         // 1 for things that move, or the texture swims over them
uniform float dirt = 0.6;
varying vec3 p; varying vec3 n; varying float up; varying vec3 inst;

float h(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
float noise(vec2 v) { vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	p = mix(w, VERTEX, local); n = mix(wn, NORMAL, local); up = w.y; inst = COLOR.rgb;
}
void fragment() {
	vec3 b = pow(abs(normalize(n)), vec3(6.0)); b /= b.x + b.y + b.z; vec3 q = p / metres;
	vec2 ux = q.zy * vec2(1, -1), uy = q.xz, uz = q.xy * vec2(1, -1);
	vec3 col = texture(albedo_tex, ux).rgb * b.x + texture(albedo_tex, uy).rgb * b.y + texture(albedo_tex, uz).rgb * b.z;
	vec3 arm = texture(arm_tex, ux).rgb * b.x + texture(arm_tex, uy).rgb * b.y + texture(arm_tex, uz).rgb * b.z;
	vec3 nm = (texture(normal_tex, ux).xyz * b.x + texture(normal_tex, uy).xyz * b.y + texture(normal_tex, uz).xyz * b.z) * 2.0 - 1.0;
	float side = p.x + p.z;
	float streak = noise(vec2(side * 3.1, p.y * 0.22)) * noise(vec2(side * 9.0, p.y * 0.5 + 7.0));      // rain has run down here
	float foot = exp(-max(up, 0.0) * 0.9), large = noise(vec2(side, p.y) * 0.16);
	float grime = clamp(streak * 1.3 + foot * 0.55 + (large - 0.45) * 0.6, 0.0, 1.0) * dirt;
	vec3 real = col * tint.rgb * inst * mix(1.0, 0.32, grime);
	ALBEDO = mix(tint.rgb * inst * 0.75, real, textured) * mix(1.0, 0.62, wet * textured);
	AO = mix(1.0, arm.r, textured); ROUGHNESS = mix(0.95, clamp(arm.g + grime * 0.2 - wet * 0.38, 0.12, 1.0), textured);
	METALLIC = arm.b * textured * 0.6; SPECULAR = 0.4;
	// tilt the surface by the texture, in view space, no tangents needed
	vec3 t = normalize(cross(NORMAL, vec3(0.0, 1.0, 0.01))); vec3 bt = cross(NORMAL, t);
	NORMAL = normalize(NORMAL + (t * nm.x + bt * nm.y) * 0.9 * textured);
}
