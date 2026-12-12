shader_type spatial;
// The comic-book ink line around people, creatures and props: the mesh drawn again, a
// little fatter and inside out, in near-black. Set as material_overlay (works on skinned
// meshes too). The width holds roughly steady on screen instead of growing with distance.
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;

uniform vec4 ink : source_color = vec4(0.03, 0.02, 0.025, 1.0);
uniform float width = 0.012;

void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float grow = width * clamp(-view_pos.z * 0.35, 0.6, 4.0);
	vec3 n = normalize(NORMAL);
	// the scale of the node would grow the line with it: undo it
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX += n * grow / max(s, 0.001);
}

void fragment() {
	ALBEDO = ink.rgb;
}
