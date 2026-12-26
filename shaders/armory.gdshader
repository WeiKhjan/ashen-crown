shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Embossed brass on a midnight cloth. The bearing marks stay fixed as motes rise.
float stroke(float d, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, abs(d));
}

float motes(vec2 p, float time) {
	p.y += time;
	vec2 cell = floor(p);
	float seed = fract(sin(dot(cell, vec2(17.1, 31.7))) * 251.157);
	vec2 q = fract(p) - 0.5 + 0.35 * vec2(sin(37.0 * seed + time), cos(31.0 * seed));
	float d = dot(q, q);
	return smoothstep(0.53, 1.0, seed) * (0.4 + 0.6 * abs(sin(time * 2.0 + 74.0 * seed))) *
		(0.2 * exp(-90.0 * d) + exp(-1400.0 * d));
}

void fragment() {
	vec2 p = (UV - 0.5) * 19.7;
	float r = length(p);
	float a = atan(p.x, -p.y);
	float aa = max(fwidth(r), 0.001);
	vec3 brass = vec3(0.98, 0.74, 0.38);
	vec3 cloth = mix(vec3(0.046, 0.069, 0.125), vec3(0.15, 0.31, 0.42), exp(-r * r * 0.54));
	cloth += vec3(0.04, 0.07, 0.11) * exp(-3.0 * abs(p.x + 0.34)) * smoothstep(1.0, 3.0, abs(p.y));
	float tick = abs(fract(a * 96.0 / TAU + 0.5) - 0.5);
	float marks = (1.0 - smoothstep(0.025, 0.10, tick)) * stroke(r - 1.22, 0.023, aa);
	float rim = stroke(r - 1.15, 0.003, aa) + stroke(r - 1.29, 0.007, aa);
	float spoke = abs(fract(a * 12.0 / TAU + 0.5) - 0.5);
	float diamond = spoke * 0.8 + abs(r - 1.29) * 0.42;
	float relief = stroke(diamond - 0.06, 0.004, aa) + stroke(diamond, 0.026, aa);
	float rays = (1.0 - smoothstep(0.0, 0.014, spoke)) * exp(-2.0 * abs(r - 1.29));
	float gleam = 0.31 + 0.15 * cos(a * 4.0);
	cloth = mix(cloth, brass, clamp((rim + 0.62 * marks) * gleam + rays * 0.16 + relief * 0.83, 0.0, 1.0));
	cloth += brass * (motes(p * 3.8, TIME * 0.21) + 0.38 * motes(p * 6.0, TIME * 0.12));
	// Dither the dark gradient before quantization on mobile displays.
	cloth += (fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))) - 0.5) / 130.0;
	ALBEDO = OUTPUT_IS_SRGB ? cloth : pow(cloth, vec3(2.2));
}
