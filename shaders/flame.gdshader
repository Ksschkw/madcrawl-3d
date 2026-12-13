shader_type spatial;
// A cartoon flame on a quad that always faces the camera: a fat drop of solid colour in
// three hard bands inside an ink rim, its tongues licking upwards, with flecks breaking off
// the top. Used for torches (one quad) and for burning cells (a MultiMesh;
// INSTANCE_CUSTOM.x offsets the flicker, .y scales the heat).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 core : source_color = vec3(1.0, 0.96, 0.62);
uniform vec3 mid : source_color = vec3(1.0, 0.68, 0.08);
uniform vec3 outer : source_color = vec3(1.0, 0.3, 0.03);
uniform vec3 rim : source_color = vec3(0.45, 0.04, 0.02);

varying float seed;
varying float heat;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// spherical billboard, keeping the instance's scale
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(sc.x, 0, 0, 0), vec4(0, sc.y, 0, 0), vec4(0, 0, sc.z, 0), vec4(0, 0, 0, 1));
	seed = INSTANCE_CUSTOM.x + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.71;
	heat = INSTANCE_CUSTOM.y > 0.0 ? INSTANCE_CUSTOM.y : 1.0;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float h = 1.0 - UV.y;      // 0 at the foot, 1 at the top
	float t = TIME * 3.0 + seed * 10.0;
	float slow = vnoise(vec2(x * 1.8 + seed * 7.0, h * 2.2 - t * 0.9));
	float quick = vnoise(vec2(x * 3.6 - seed * 3.0, h * 3.8 - t * 1.8));
	// it sways more the higher it goes
	float sx = x + (slow - 0.5) * 0.8 * h;
	float w = 0.92 * sqrt(clamp(h / 0.2, 0.0, 1.0)) * pow(clamp(1.02 - h, 0.0, 1.0), 0.72);
	float d = w - abs(sx) + (quick - 0.5) * 0.7 * smoothstep(0.08, 0.55, h);
	float body = smoothstep(0.0, 0.025, d) * smoothstep(0.0, 0.03, h);
	float fleck = smoothstep(0.74, 0.77, vnoise(vec2(x * 4.5 + seed * 5.0, h * 4.0 - t * 1.5)))
		* smoothstep(0.55, 0.7, h) * (1.0 - smoothstep(0.88, 1.0, h)) * (1.0 - smoothstep(0.35, 0.65, abs(x)));
	vec3 col = mix(rim, outer, smoothstep(0.05, 0.08, d));
	col = mix(col, mid, smoothstep(0.23, 0.26, d - h * 0.1));
	col = mix(col, core, smoothstep(0.42, 0.45, d - h * 0.42 + (slow - 0.5) * 0.2));
	col = mix(mid, col, step(fleck, body));
	ALBEDO = col * mix(0.85, 1.1, clamp(heat, 0.0, 1.0));
	ALPHA = max(body, fleck) * 0.95;
}
