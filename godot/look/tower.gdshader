shader_type spatial;
// Far houses: one box each, windows painted by the shader. `toy` = the flat "before" picture.
uniform float power = 0.0;
uniform float toy = 0.0;
varying vec3 w; varying vec3 n; varying flat vec3 tint; varying flat float seed;
float h(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); tint = COLOR.rgb; seed = COLOR.r * 31.0 + COLOR.b * 17.0; }
void fragment() {
	float s = abs(n.x) > 0.5 ? w.z - NODE_POSITION_WORLD.z : w.x; vec2 g = vec2(s / mix(2.4, 3.4, toy), w.y / 3.4), id = floor(g), f = fract(g); float hole = step(0.2, f.x) * step(f.x, 0.8) * step(0.25, f.y) * step(f.y, 0.82) * step(abs(n.y), 0.5);
	float lit = step(0.80, h(id + seed)); vec3 lamp = mix(vec3(1.0, 0.66, 0.32), vec3(0.75, 0.9, 1.0), step(0.75, h(id + seed + 4.0)));
	ALBEDO = mix(mix(tint * 0.35, vec3(0.03, 0.04, 0.05), hole), vec3(0.0), toy); ROUGHNESS = 0.9;
	EMISSION = mix(lamp * hole * lit * power * 1.1, mix(tint, vec3(1.0, 0.78, 0.36), hole) * mix(1.0, 0.72, step(0.5, abs(n.z))), toy);
}
