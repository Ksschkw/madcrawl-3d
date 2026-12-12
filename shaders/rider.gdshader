shader_type spatial;
// A rider part, with its skin, hair and cloth repainted to the wearer's colours.
// The zones come from a mask (red/green/blue) or, with no mask, from whole_zone.
// A tint keeps the painted light and shade: the texel's brightness against the zone's
// average scales the new colour.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D mask_map : filter_linear_mipmap, hint_default_black;
uniform bool use_mask = false;
uniform vec3 whole_zone = vec3(0.0);
uniform vec4 skin_tint : source_color = vec4(0.0);
uniform vec4 hair_tint : source_color = vec4(0.0);
uniform vec4 cloth_tint : source_color = vec4(0.0);
uniform vec3 zone_light = vec3(0.35, 0.12, 0.2);
uniform vec4 under_tint : source_color = vec4(0.0);	// scalp and jaw under hair (hair_fill.gd)
uniform float roughness_value : hint_range(0.0, 1.0) = 0.7;

vec3 repaint(vec3 now, float light, vec4 tint, float average, float amount) {
	// eased, so the lit side of a pale tint does not burn out to white
	vec3 painted = tint.rgb * min(pow(light / max(average, 0.01), 0.7), 1.12);
	return mix(now, painted, amount * tint.a);
}

void fragment() {
	vec3 base = texture(albedo_map, UV).rgb * base_color.rgb;
	vec3 zone = use_mask ? texture(mask_map, UV).rgb : whole_zone;
	float light = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 c = repaint(base, light, skin_tint, zone_light.x, zone.r);
	c = repaint(c, light, hair_tint, zone_light.y, zone.g);
	c = repaint(c, light, cloth_tint, zone_light.z, zone.b);
	// the head carries in COLOR.r how well it is covered; untouched meshes have alpha 0 here
	c = mix(c, under_tint.rgb, clamp(COLOR.r, 0.0, 1.0) * under_tint.a);
	ALBEDO = c;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
