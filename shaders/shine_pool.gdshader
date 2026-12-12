// The ring of light on the floor under an item.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 colour : source_color = vec3(1.0);
uniform float power = 1.0;
uniform float rings = 1.0;   // 0: only the glow

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.28318;
	float glow = pow(max(0.0, 1.0 - r), 1.7) * 0.75;
	float breathe = 0.62 + 0.035 * sin(TIME * 2.2);
	float ring = smoothstep(0.045, 0.0, abs(r - breathe)) * 0.55;
	float ticks = smoothstep(0.035, 0.0, abs(r - 0.84)) * step(0.55, fract(a * 10.0 + TIME * 0.18)) * 0.6;
	ALBEDO = colour;
	ALPHA = clamp((glow + (ring + ticks) * rings) * power, 0.0, 1.0);
}
