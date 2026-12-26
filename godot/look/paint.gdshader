shader_type spatial;
// Car paint that has lived: clear coat, chips to primer and metal, road dirt low down, drops when wet.
uniform vec4 colour : source_color = vec4(0.96, 0.66, 0.03, 1.0);
uniform sampler2D metal_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float textured = 1.0;
uniform float wet = 0.0;
varying vec3 p; varying vec3 n;
float h(vec3 v) { v = fract(v * vec3(123.34, 456.21, 87.13)); v += dot(v, v.yzx + 45.32); return fract((v.x + v.y) * v.z); }
float noise(vec3 v) { vec3 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	float rough = noise(p * 9.0) * 0.55 + noise(p * 31.0) * 0.3 + noise(p * 90.0) * 0.15;
	float bend = clamp(length(fwidth(n)) / max(length(fwidth(p)), 1e-4) * 0.018, 0.0, 1.0);      // edges chip first
	float chip = smoothstep(0.80, 0.83, rough + bend * 0.32) * textured, primer = smoothstep(0.76, 0.79, rough + bend * 0.32) * textured;
	float scratch = smoothstep(0.80, 0.86, noise(vec3(p.x * 6.0, p.y * 160.0 + p.x * 30.0, p.z * 5.0))) * smoothstep(0.45, 0.7, noise(p * 3.0)) * textured;
	float mud = smoothstep(0.62, 0.15, p.y + (rough - 0.5) * 0.5) * textured * 0.8;
	vec3 c = colour.rgb * mix(1.0, 0.80 + 0.35 * noise(p * 4.0), textured);
	c = mix(c, vec3(0.42, 0.40, 0.36), max(primer, scratch * 0.6)); c = mix(c, texture(metal_tex, p.xz * 0.8).rgb * 0.35, chip); c = mix(c, vec3(0.05, 0.042, 0.035), mud);
	float drops = smoothstep(0.72, 0.80, noise(p * 70.0)) * wet;
	ALBEDO = c * mix(1.0, 0.8, wet); METALLIC = chip * 0.7; ROUGHNESS = mix(0.8, clamp(0.34 + rough * 0.25 + mud * 0.5 - drops * 0.3 - wet * 0.12, 0.05, 1.0), textured);
	CLEARCOAT = textured * (1.0 - max(chip, mud)); CLEARCOAT_ROUGHNESS = 0.08; NORMAL = normalize(NORMAL + drops * 0.25 * (vec3(noise(p * 140.0), noise(p * 140.0 + 9.0), 0.5) - 0.5));
}
