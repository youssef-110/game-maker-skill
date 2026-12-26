shader_type spatial;
render_mode cull_back;
// One flat square per window. The room behind it is computed, so it shifts when you pass: no room is built.
// INSTANCE_CUSTOM: x = random, y = is somebody home (0-1), z = 1 for a shop. COLOR = lamp colour.
uniform float power = 0.0;         // 0 = day, 1 = lamps on
uniform float energy = 1.6;
uniform float flat_look = 0.0;
varying vec3 lp; varying vec3 cam; varying flat vec4 info; varying flat vec2 size; varying flat vec3 lamp;

float h(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }

void vertex() {
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	lp = VERTEX * vec3(size, 1.0); cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * vec3(size, 1.0);
	info = INSTANCE_CUSTOM; lamp = COLOR.rgb;
}
void fragment() {
	vec3 d = normalize(lp - cam); d.z = min(d.z, -0.02); vec2 hs = size * 0.5; float r = info.x, shop = step(0.5, info.z), deep = mix(2.6, 3.6, shop);
	vec3 inv = 1.0 / (abs(d) + 1e-4) * vec3(sign(d.x), sign(d.y), -1.0);
	float tx = (hs.x * sign(d.x) - lp.x) / (d.x + 1e-5 * sign(d.x)), ty = (hs.y * sign(d.y) - lp.y) / (d.y + 1e-5 * sign(d.y)), tz = -deep / d.z;
	float t = min(min(abs(tx), abs(ty)), tz); vec3 q = lp + d * t; vec2 u = q.xy / hs;
	bool on_side = t == abs(tx); vec3 wall = mix(vec3(0.55, 0.5, 0.44), vec3(0.35, 0.42, 0.45), h(vec2(r, 3.0))); vec3 c = wall;
	if (t == abs(ty)) c = d.y > 0.0 ? vec3(0.9) : vec3(0.16, 0.12, 0.09);
	else if (t == tz || (on_side && shop > 0.5)) {
		if (shop > 0.5) {      // shelves with goods
			vec2 g = vec2((on_side ? q.z + 20.0 : q.x) * 5.0, (q.y + hs.y) * 2.6); vec2 id = floor(g), f = fract(g); float tall = 0.35 + 0.5 * h(id + r * 91.0);
			vec3 good = mix(vec3(0.15 + 0.8 * h(id + r + 2.0)), vec3(h(id + r), h(id + r + 5.0), h(id + r + 9.0)), 0.45);
			c = f.y < 0.08 ? vec3(0.05) : (f.y < tall && abs(f.x - 0.5) < 0.4 ? good : vec3(0.16, 0.13, 0.10)); c *= 0.8;
		} else {               // a picture, a cupboard, sometimes a person-high plant or shelf
			vec2 a = vec2(h(vec2(r, 1.0)) - 0.5, 0.25); c *= abs(u.x - a.x) < 0.24 && abs(u.y - a.y) < 0.22 ? 0.35 : 1.0;
			c = u.y < -0.35 && abs(u.x + a.x) < 0.4 ? vec3(0.13, 0.08, 0.05) : c;
		}
	}
	float fall = 1.35 / (1.0 + dot(q - vec3(0.0, hs.y * 0.9, -deep * 0.5), q - vec3(0.0, hs.y * 0.9, -deep * 0.5)) * 0.35);
	vec2 cu = (lp.xy + d.xy * (-0.18 / d.z)) / hs;      // curtains hang just behind the glass
	float open = h(vec2(r, 7.0)) * 1.3; bool cloth = shop < 0.5 && abs(cu.x) > open; bool blind = shop < 0.5 && h(vec2(r, 11.0)) > 0.72 && cu.y > h(vec2(r, 13.0)) * 1.6 - 0.8;
	if (cloth) { c = vec3(0.62, 0.52, 0.42) * (0.6 + 0.4 * sin(cu.x * 38.0 + r * 40.0)); fall = 0.55; }
	if (blind) { c = vec3(0.7, 0.66, 0.58) * (0.55 + 0.45 * step(0.35, fract(cu.y * 14.0))); fall = 0.5; }
	float home = step(0.5, info.y); vec3 day = c * 0.10, night = c * lamp * fall * energy * home + c * 0.004;
	float dust = 0.75 + 0.25 * h(floor(lp.xy * 40.0));
	ALBEDO = mix(vec3(0.012, 0.015, 0.018), vec3(0.09, 0.2, 0.32), flat_look); ROUGHNESS = mix(0.06, 0.9, flat_look); SPECULAR = 0.6 * (1.0 - flat_look);
	EMISSION = mix(day, night, power) * dust * (1.0 - flat_look);
}
