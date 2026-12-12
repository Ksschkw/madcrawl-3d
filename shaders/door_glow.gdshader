// The soft rim of light round a way you have not been through yet.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.78, 0.36);
uniform float power = 1.0;
uniform vec2 card = vec2(3.0, 3.4);     // the quad, metres
uniform vec2 opening = vec2(2.0, 2.6);  // the doorway inside it, metres

void fragment() {
	// metres from the middle of the floor line of the doorway
	vec2 p = vec2((UV.x - 0.5) * card.x, (1.0 - UV.y) * card.y);
	vec2 d = vec2(abs(p.x) - opening.x * 0.5, p.y - opening.y);
	float out_by = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);   // signed distance to the arch
	float rim = exp(-abs(out_by) * 9.0);
	float spill = exp(-max(out_by, 0.0) * 4.0) * step(0.0, out_by) * 0.35;
	float breathe = 0.78 + 0.22 * sin(TIME * 1.8 + p.y * 1.4);
	ALBEDO = colour;
	ALPHA = clamp((rim * 0.5 + spill) * breathe * power, 0.0, 1.0);
}
