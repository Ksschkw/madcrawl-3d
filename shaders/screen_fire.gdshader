shader_type canvas_item;
// Your own clothes alight: toon tongues of flame up from the bottom of the screen and licking
// the sides, in the same bands as the flames in the world.

uniform float amount = 1.0;
uniform float aspect = 1.78;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x * aspect;
	float up = 1.0 - UV.y;
	float t = TIME * 2.4;
	// tallest in the corners, low in the middle so you can still see what you are doing
	float side = smoothstep(0.18, 0.5, abs(UV.x - 0.5));
	float reach = mix(0.045, 0.24, side) * amount;
	float n = vnoise(vec2(x * 5.0, up * 4.0 - t * 1.4)) * 0.6 + vnoise(vec2(x * 11.0, up * 8.0 - t * 2.6)) * 0.4;
	float tongue = pow(vnoise(vec2(x * 11.0 + (up * 3.0 - t) * 0.6, t * 0.9)), 2.0);
	float d = reach * (0.35 + tongue * 1.7) - up + (n - 0.5) * 0.12;
	float body = smoothstep(0.0, 0.006, d);
	vec3 col = mix(vec3(0.45, 0.04, 0.02), vec3(1.0, 0.3, 0.03), smoothstep(0.008, 0.012, d));
	col = mix(col, vec3(1.0, 0.68, 0.08), smoothstep(0.04, 0.046, d));
	col = mix(col, vec3(1.0, 0.96, 0.62), smoothstep(0.125, 0.132, d));
	COLOR = vec4(col, body * mix(0.55, 0.85, side) * clamp(amount * 1.5, 0.0, 1.0));
}
