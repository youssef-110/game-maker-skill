shader_type canvas_item;
// Last step, over the finished picture and under the interface: grade, lens, drops on the glass. `amount` 0 = off.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0, 1) = 1.0;
uniform vec3 shadows : source_color = vec3(0.45, 0.51, 0.56);      // colour of the dark parts, 0.5 = neutral
uniform vec3 lights : source_color = vec3(0.54, 0.515, 0.475);       // colour of the bright parts
uniform float contrast = 1.14;
uniform float drops = 0.0;
uniform float grain = 0.035;
float h(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
void fragment() {
	vec2 u = SCREEN_UV, c = u - 0.5, asp = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0); float r = dot(c, c);
	vec2 off = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 g = u * asp * (k == 0 ? 7.0 : 13.0); g.y -= TIME * 0.015 * float(k); vec2 id = floor(g); float s = h(id + float(k) * 17.0); if (s < 0.80) continue;
		vec2 at = fract(g) - 0.5 - 0.3 * vec2(h(id + 2.0) - 0.5, h(id + 5.0) - 0.5); float size = 0.05 + 0.13 * h(id + 8.0), life = fract(TIME * 0.07 + s * 9.0);
		float in_ = smoothstep(size, size * 0.6, length(at * vec2(1.15, 0.9))) * smoothstep(1.0, 0.7, life); off -= at * in_ * 0.55;
	}
	u += off * drops * amount;
	float edge = smoothstep(0.10, 0.5, r) * amount; vec2 ca = c * r * 0.010 * amount;
	vec3 col = vec3(textureLod(screen, u + ca, edge * 1.6).r, textureLod(screen, u, edge * 1.6).g, textureLod(screen, u - ca, edge * 1.6).b);
	float l = dot(col, vec3(0.21, 0.72, 0.07)); vec3 g = col * mix(shadows, lights, smoothstep(0.02, 0.55, l)) * 2.0;
	g = clamp(g, 0.0, 1.0); g = mix(g, g * g * (3.0 - 2.0 * g), clamp(contrast - 1.0, 0.0, 1.0) * 1.6); g = mix(vec3(dot(g, vec3(0.21, 0.72, 0.07))), g, 1.08);
	g *= 1.0 - smoothstep(0.14, 0.66, r) * 0.5; g += (h(UV * 917.0 + fract(TIME) * 13.0) - 0.5) * grain * (1.0 - l * 0.6);
	COLOR = vec4(mix(col, g, amount), 1.0);
}
