shader_type spatial;
// A cartoon flame on a quad that always faces the camera: a teardrop of hot colour with
// an ink-dark rim, licked upwards by scrolling noise. Used for torches (one quad) and for
// burning cells (a MultiMesh; INSTANCE_CUSTOM.x offsets the flicker, .y scales the heat).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 core : source_color = vec3(1.0, 0.92, 0.55);
uniform vec3 mid : source_color = vec3(1.0, 0.45, 0.08);
uniform vec3 outer : source_color = vec3(0.55, 0.08, 0.02);
uniform float intensity = 1.6;

varying float seed;
varying float heat;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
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
	vec2 p = UV * 2.0 - 1.0;  // -1..1, y down
	p.y = -p.y;
	float t = TIME * 2.6 + seed * 10.0;
	float n = vnoise(vec2(p.x * 3.0 + seed * 7.0, p.y * 2.5 - t * 1.7)) * 0.6
		+ vnoise(vec2(p.x * 6.0, p.y * 5.0 - t * 2.9)) * 0.4;
	// teardrop: wide at the bottom, pointed at the top
	float w = mix(0.75, 0.05, clamp((p.y + 0.7) / 1.6, 0.0, 1.0));
	float x = p.x + (n - 0.5) * 0.45 * (p.y + 1.0);
	float d = abs(x) / max(w, 0.01);
	float shape = 1.0 - smoothstep(0.55, 1.0, d + (n - 0.5) * 0.6 + max(0.0, p.y - 0.4) * 1.2);
	shape *= smoothstep(-1.0, -0.65, p.y);
	float hot = 1.0 - smoothstep(0.0, 0.7, d + (p.y + 0.5) * 0.35);
	vec3 col = mix(outer, mid, smoothstep(0.0, 0.5, shape));
	col = mix(col, core, hot * shape);
	ALBEDO = col * shape * intensity * heat;
}
