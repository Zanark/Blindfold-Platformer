shader_type canvas_item;
render_mode unshaded;

uniform float pixel_density = 1.0;

void fragment() {
	vec4 picture = COLOR;
	vec2 logical = UV / TEXTURE_PIXEL_SIZE;
	vec2 scale = 1.0 / max(fwidth(logical), vec2(0.001));
	float density = mix(0.32, 1.0, smoothstep(1.0, 2.5, pixel_density));
	float mask = 0.085 * density * smoothstep(1.15, 2.5, min(scale.x, scale.y));
	float beam = 0.065 * smoothstep(1.35, 2.6, scale.y);

	// One picture tap, with a fixed output-pixel grille and a softer logical scan line.
	float column = mod(floor(FRAGCOORD.x), 5.0);
	vec3 phosphor = 1.0 - smoothstep(vec3(0.0), vec3(2.0), abs(vec3(0.5, 2.0, 3.5) - column));
	float slot = 0.6 + 0.4 * step(2.0, mod(floor(FRAGCOORD.y) + 3.0 * mod(floor(FRAGCOORD.x / 5.0), 2.0), 6.0));
	vec3 pattern = (phosphor * slot - 0.4) * mask
		+ (1.0 - 4.0 * abs(fract(logical.y) - 0.5)) * beam;
	COLOR = vec4(picture.rgb + min(picture.rgb, 1.0 - picture.rgb) * pattern, picture.a);
}
