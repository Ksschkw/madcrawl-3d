shader_type spatial;
// Dark still water: almost black, with moving glints where torchlight hits ripples.
render_mode blend_mix, specular_schlick_ggx, cull_back, depth_draw_opaque;

uniform vec3 deep : source_color = vec3(0.02, 0.05, 0.06);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 1.6;
	float a = vnoise(p + vec2(TIME * 0.3, TIME * 0.2));
	float b = vnoise(p * 1.7 - vec2(TIME * 0.25, -TIME * 0.15));
	vec3 n = normalize(vec3((a - 0.5) * 0.5, 1.0, (b - 0.5) * 0.5));
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = deep;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ALPHA = 0.88;
}
