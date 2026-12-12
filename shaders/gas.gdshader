shader_type spatial;
// Gas clouds: soft puffs facing the camera, tinted by the instance colour (one colour per
// gas kind), thicker where there is more gas (INSTANCE_CUSTOM.x). Slowly churning so a
// gassy room looks alive and wrong.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

varying float amount;
varying float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	amount = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y;
	VERTEX.y += sin(TIME * 0.7 + seed * 6.0) * 0.12;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = vnoise(UV * 4.0 + vec2(TIME * 0.15, seed * 9.0 - TIME * 0.1));
	float a = (1.0 - smoothstep(0.2, 1.0, r + (n - 0.5) * 0.5)) * clamp(amount, 0.0, 1.0) * 0.32;
	ALBEDO = COLOR.rgb * (0.6 + n * 0.5);
	ALPHA = a;
}
