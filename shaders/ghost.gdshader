// You, drawn once more over a conjured menu, so the circle reads as hanging ahead of you. One
// cheap shader for every part of the body: textured, plain-coloured, baked and repainted.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.85;
uniform float shade = 0.62;             // stands in for the lamps the solid body is lit by
uniform bool vertex_colours = false;    // baked primitives (toon_vc)
// a rider part's repainting (rider.gdshader)
uniform sampler2D mask_map : filter_linear_mipmap, hint_default_black;
uniform bool use_mask = false;
uniform vec3 whole_zone = vec3(0.0);
uniform vec4 skin_tint : source_color = vec4(0.0);
uniform vec4 hair_tint : source_color = vec4(0.0);
uniform vec4 cloth_tint : source_color = vec4(0.0);
uniform vec3 zone_light = vec3(0.35, 0.12, 0.2);

vec3 repaint(vec3 now, float light, vec4 over, float average, float amount) {
	vec3 painted = over.rgb * min(pow(light / max(average, 0.01), 0.7), 1.12);
	return mix(now, painted, amount * over.a);
}

void vertex() {
	// a hair outside its own solid self, so it passes the depth test against it
	VERTEX += NORMAL * 0.006;
}

void fragment() {
	vec3 base = texture(albedo, UV).rgb * tint.rgb;
	if (vertex_colours) {
		base = COLOR.rgb;
	}
	vec3 zone = use_mask ? texture(mask_map, UV).rgb : whole_zone;
	float light = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 c = repaint(base, light, skin_tint, zone_light.x, zone.r);
	c = repaint(c, light, hair_tint, zone_light.y, zone.g);
	c = repaint(c, light, cloth_tint, zone_light.z, zone.b);
	ALBEDO = c * shade;
	ALPHA = alpha;
}
