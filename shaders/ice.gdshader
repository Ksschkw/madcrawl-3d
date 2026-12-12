shader_type spatial;
// Frozen solid: a skin of ice laid over whatever is underneath, palest at the edges. Set as
// material_overlay with the ink line as its next pass (see Look.chill).
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 core : source_color = vec3(0.22, 0.55, 1.0);
uniform vec3 edge_colour : source_color = vec3(0.85, 0.96, 1.0);

void vertex() {
	VERTEX += normalize(NORMAL) * 0.002;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(core, edge_colour, edge);
	ALPHA = 0.36 + edge * 0.5;
}
