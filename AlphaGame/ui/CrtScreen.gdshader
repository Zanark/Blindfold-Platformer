shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform vec4 geometry = vec4(0.030, 0.050, 0.085, 0.020);
uniform vec2 guard_pixels = vec2(10.0, 8.0);
uniform float pixel_density = 1.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec3 beam_weights(float phase, float radius) {
	float before = 0.5 * (1.0 - smoothstep(0.0, radius, phase));
	float after = 0.5 * (1.0 - smoothstep(0.0, radius, 1.0 - phase));
	return vec3(before, 1.0 - before - after, after);
}

vec3 halo_weights(float phase) {
	float before = 0.5 * (1.0 - phase) * (1.0 - phase);
	float after = 0.5 * phase * phase;
	return vec3(before, 1.0 - before - after, after);
}

vec3 highlights(vec3 signal) {
	float peak = max(signal.r, max(signal.g, signal.b));
	float level = max(dot(signal, vec3(0.2126, 0.7152, 0.0722)), 0.84 * peak);
	return signal * smoothstep(0.68, 0.95, level);
}

vec3 slot_mask(vec2 screen_pixel) {
	// Five output pixels per RGB triad. The next triad's six-pixel slots are shifted by half a slot.
	float triad = screen_pixel.x / 5.0;
	vec3 columns = cos(TAU * (fract(triad) - vec3(1.0, 3.0, 5.0) / 6.0));
	float slot = cos(TAU * (screen_pixel.y / 6.0 + 0.5 * mod(floor(triad), 2.0) - 0.5));
	// The horizontal harmonics include a one-pixel box filter; both carriers have unit mean.
	vec3 phosphors = 1.0 + 1.24732 * columns + 0.25228 * (2.0 * columns * columns - 1.0);
	float gates = 1.0 + 0.65 * slot - 0.18 * (2.0 * slot * slot - 1.0);
	return phosphors * gates;
}

void fragment() {
	// Keep these coordinates identical to TubeGeometry.from_display().
	vec2 p = UV * 2.0 - 1.0;
	vec2 edge = 1.0 - geometry.w - geometry.xy * p.yx * p.yx;
	vec2 q = p * (1.0 + (1.0 / edge - 1.0) * pow(abs(p), vec2(6.0)));
	vec2 source_uv = q * (0.5 + guard_pixels * TEXTURE_PIXEL_SIZE) + 0.5;

	ivec2 image_size = textureSize(TEXTURE, 0);
	vec2 guarded_size = vec2(image_size) + 2.0 * guard_pixels;
	vec2 half_size = vec2(guarded_size.x / guarded_size.y, 1.0);
	vec2 corner = (abs(q) - 1.0) * half_size + geometry.z;
	float distance_to_glass = length(max(corner, vec2(0.0))) +
			min(max(corner.x, corner.y), 0.0) - geometry.z;
	float coverage = 1.0 - smoothstep(-max(fwidth(distance_to_glass), 0.0001), 0.0, distance_to_glass);

	vec2 logical = source_uv * vec2(image_size);
	vec2 footprint = max(fwidth(logical), vec2(0.0001));
	COLOR = vec4(0.0);
	if (coverage > 0.0) {
		float effect = clamp(strength, 0.0, 1.0);
		vec2 edge_distance = min(logical, vec2(image_size) - logical);
		// All taps address the original texture; the guard repeats its edge texels.
		vec2 sample_at = clamp(logical, vec2(0.5), vec2(image_size) - 0.5);
		vec2 phase = fract(sample_at);
		vec2 radius = min(clamp(0.5 * footprint, vec2(0.20), vec2(1.0)), max(edge_distance, vec2(0.5)));
		vec3 core_x = beam_weights(phase.x, radius.x);
		vec3 core_y = beam_weights(phase.y, radius.y);
		vec3 halo_x = halo_weights(phase.x);
		vec3 halo_y = halo_weights(phase.y);
		ivec2 center = ivec2(floor(sample_at));
		vec4 picture = vec4(0.0);
		vec3 spill = vec3(0.0);
		for (int y = 0; y < 3; y++) {
			for (int x = 0; x < 3; x++) {
				ivec2 tap_at = clamp(center + ivec2(x - 1, y - 1), ivec2(0), image_size - ivec2(1));
				vec4 tap = texelFetch(TEXTURE, tap_at, 0);
				picture += vec4(tap.rgb * tap.a, tap.a) * core_x[x] * core_y[y];
				spill += highlights(tap.rgb) * tap.a * halo_x[x] * halo_y[y];
			}
		}

		vec3 signal = picture.rgb / max(picture.a, 0.0001);
		float inside_picture = smoothstep(0.0, 1.0, min(edge_distance.x, edge_distance.y));
		vec3 halo = max(spill - highlights(signal), vec3(0.0));
		signal = min(signal + 0.22 * effect * inside_picture * halo * vec3(1.0, 0.86, 0.72), vec3(1.0));
		float peak = max(signal.r, max(signal.g, signal.b));
		signal *= 1.0 - 0.10 * effect * smoothstep(0.72, 1.0, peak);

		vec2 scale = 1.0 / footprint;
		float mask_gain = mix(0.32, 1.0, smoothstep(1.0, 2.5, pixel_density));
		float mask_depth = 0.30 * effect * mask_gain * smoothstep(1.15, 2.5, min(scale.x, scale.y));
		float beam_width = PI * min(footprint.y, 1.0);
		float beam_depth = 0.24 * effect * smoothstep(1.35, 2.6, scale.y) * sin(beam_width) / beam_width;
		float beam = beam_depth * cos(TAU * (fract(logical.y) - 0.5));
		// Add the logical beam instead of multiplying the fixed grille, avoiding beat bands.
		vec3 pattern = mask_depth * (slot_mask(FRAGCOORD.xy) - 1.0) + beam;
		vec3 reserve = min(signal, (1.0 - signal) / max(1.0, 3.0 * mask_depth + beam_depth));
		float rim = 1.0 - 0.16 * effect * smoothstep(-0.075, 0.0, distance_to_glass);
		COLOR = vec4((signal + reserve * pattern) * rim, coverage * picture.a) * tint;
	}
}
