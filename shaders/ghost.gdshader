// The player, faintly, over a conjured menu: it reads as the circle hanging in front of you.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.15;

void vertex() {
	// a hair outside its own solid self, so it passes the depth test against it
	VERTEX += NORMAL * 0.006;
}

void fragment() {
	ALBEDO = texture(albedo, UV).rgb * tint.rgb;
	ALPHA = alpha;
}
