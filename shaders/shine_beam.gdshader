// The light that stands over an item: a soft cone, bright at the floor and gone by the top,
// with slow bands and a few sparks climbing it. One upright card that turns to the camera.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 colour : source_color = vec3(1.0);
uniform float power = 1.0;
uniform float seed = 0.0;
uniform vec2 card = vec2(1.4, 3.6);   // metres: width, height

void vertex() {
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 fwd = cross(right, vec3(0.0, 1.0, 0.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float h = 1.0 - UV.y;
	float half_w = mix(0.95, 0.32, pow(h, 0.7));
	float across = x / half_w;
	float body = exp(-across * across * 2.4);
	float core = exp(-across * across * 40.0);
	float fade = pow(1.0 - h, 1.15) * smoothstep(0.0, 0.05, h);
	float bands = 0.82 + 0.18 * sin(h * 17.0 - TIME * 2.6 + seed + x * 2.0);
	float sparks = 0.0;
	for (int i = 0; i < 7; i++) {
		float n = float(i);
		float rise = fract(n * 0.317 + seed * 0.13 + TIME * (0.11 + 0.025 * mod(n, 3.0)));
		float side = sin(n * 7.31 + seed) * 0.62 * mix(0.95, 0.32, rise) + 0.06 * sin(TIME * 2.0 + n);
		vec2 d = vec2((x - side) * card.x * 0.5, (h - rise) * card.y);
		sparks += smoothstep(0.05, 0.0, length(d)) * (1.0 - rise);
	}
	ALBEDO = mix(colour, vec3(1.0), clamp(core * 0.45 + sparks, 0.0, 0.8));
	ALPHA = clamp(((body * 0.85 + core * 0.55) * fade * bands + sparks * 0.9) * power, 0.0, 1.0);
}
