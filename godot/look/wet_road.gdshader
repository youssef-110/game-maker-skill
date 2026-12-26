shader_type spatial;
// Road with a mirror picture (mirror.gd) in it: sharp in puddles, smeared on wet asphalt, broken by rain rings.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mirror_tex : filter_linear, repeat_disable;
uniform float metres = 4.0;
uniform float textured = 1.0;
uniform float wet = 0.0;           // 0 dry, 1 after an hour of rain
uniform float rain = 0.0;          // rings from falling drops
uniform float strength = 1.0;
uniform float half_width = 7.0;    // painted lines sit relative to this
varying vec3 w;

float h(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
float noise(vec2 v) { vec2 i = floor(v), f = fract(v); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec2 rings(vec2 v, float time) {
	vec2 sum = vec2(0.0); vec2 c = floor(v);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 id = c + vec2(float(x), float(y)); float k = h(id), age = fract(time * 1.1 + k); vec2 at = id + 0.5 + 0.35 * vec2(h(id + 3.1) - 0.5, h(id + 7.7) - 0.5) - v;
		float l = length(at) + 1e-4, front = l - age * 1.1; sum += at / l * sin(front * 32.0) * smoothstep(0.16, 0.0, abs(front)) * (1.0 - age) * (1.0 - age);
	}
	return sum;
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = w.xz / metres; vec3 a = texture(albedo_tex, uv).rgb; vec3 arm = texture(arm_tex, uv).rgb; vec2 nm = texture(normal_tex, uv).xy * 2.0 - 1.0;
	float big = noise(w.xz * vec2(0.35, 0.09) + 4.0) * 0.65 + noise(w.xz * vec2(1.3, 0.5)) * 0.35;      // long along the road, as wheels leave it
	float patch_ = step(0.80, h(floor(w.xz / vec2(3.5, 9.0)))); a *= mix(1.0, 0.7, patch_) * mix(0.72, 1.12, big);
	float x = abs(w.x), worn = smoothstep(0.25, 0.6, noise(w.xz * 5.0) + 0.28);
	float dash = step(abs(x - half_width / 3.0), 0.075) * step(fract(w.z / 9.0), 0.36), edge = step(abs(x - half_width + 0.35), 0.06);
	vec3 paint = mix(vec3(0.75, 0.75, 0.70), vec3(0.75, 0.50, 0.12), edge); float line = max(dash, edge) * mix(1.0, worn, textured);
	vec2 m = mod(w.xz + vec2(4.7, 0.0), vec2(1000.0, 31.0)) - vec2(2.5, 9.0); float lid = step(length(m), 0.42) * textured; a = mix(a, vec3(0.05), lid * (0.5 + 0.5 * step(0.5, fract((m.x + m.y) * 9.0))));
	vec3 base = mix(mix(vec3(0.075, 0.09, 0.115), a, textured), paint, line);
	float puddle = smoothstep(0.50, 0.62, big + (1.0 - arm.r) * 0.25) * wet;
	float far = length(CAMERA_POSITION_WORLD - w); float near = 1.0 / (1.0 + far * 0.10);
	vec2 ring = (rings(w.xz * 2.6, TIME) + rings(w.xz * 4.3 + 9.0, TIME * 1.2 + 0.5) * 0.7) * rain * smoothstep(38.0, 6.0, far);
	vec2 wave = vec2(noise(w.xz * 3.0 + TIME * 0.7), noise(w.xz * 3.0 - TIME * 0.6 + 40.0)) - 0.5;
	vec2 bend = nm * mix(0.055, 0.004, puddle) + ring * 0.020 + wave * 0.018 * (0.3 + rain);
	vec2 suv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + bend * vec2(0.6, 1.6) * near;
	vec3 mirror = vec3(0.0); float spread = mix(0.075, 0.006, puddle) * (0.35 + near), j = h(FRAGCOORD.xy + fract(TIME) * 61.0);
	for (int i = 0; i < 8; i++) { float k = (float(i) + j) / 8.0 - 0.5; mirror += min(texture(mirror_tex, suv + vec2(k * k * 0.05 * sign(k) * spread * 4.0, k * spread * 2.0)).rgb, vec3(9.0)); }
	mirror /= 8.0;
	float graze = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.4);
	float amount = mix(0.04, 1.0, graze) * mix(0.42, 1.0, puddle) * wet * strength * (1.0 - lid * 0.5);
	ALBEDO = base * mix(1.0, mix(0.26, 0.10, puddle), wet); AO = mix(1.0, arm.r, textured);
	ROUGHNESS = mix(mix(0.95, arm.g, textured), mix(0.34, 0.08, puddle), wet); SPECULAR = mix(0.3, 0.5, wet) * (1.0 - amount * 0.7);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nm.x + ring.x * 0.5, 0.0, nm.y + ring.y * 0.5, 0.0)).xyz * mix(0.8, 0.15, puddle) * textured);
	EMISSION = mirror * amount;
}
