shader_type canvas_item;
// A midnight wash behind the lettering and slow, windblown embers in the light.
float mote(vec2 uv, float seed) {
	vec2 cell = floor(uv);
	vec2 p = fract(uv) - 0.5;
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233)) + seed) * 437.55);
	p += vec2(h - 0.5, fract(h * 31.4) - 0.5) * 0.65;
	float d = length(p);
	return smoothstep(0.45, 1.0, h) * (0.3 * (1.0 - smoothstep(0.0, 0.09, d)) + 1.0 - smoothstep(0.004, 0.024, d));
}
void fragment() {
	float shade = (1.0 - smoothstep(0.12, 0.50, UV.x)) * 0.95;
	shade += (1.0 - shade) * smoothstep(0.32, 0.72, length((UV - vec2(0.66, 0.47)) * vec2(1.0, 1.14))) * 0.82;
	shade = mix(shade, 0.8, smoothstep(0.8, 1.08, UV.y));
	vec2 world = UV * vec2(10.0, 6.0);
	world.x += 0.13 * sin(2.0 * world.y + TIME * 0.55);
	float ash = mote(world + TIME * vec2(0.09, 0.24), 1.2) + 0.6 * mote(world * 1.55 + TIME * vec2(0.11, 0.18), 2.7);
	ash *= smoothstep(0.25, 0.58, UV.x);
	COLOR = vec4(mix(vec3(0.024, 0.056, 0.11), vec3(1.0, 0.8, 0.4), ash), max(shade, ash));
}
