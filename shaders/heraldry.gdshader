shader_type canvas_item;
// An illuminated seal behind each promotion preview. Keep the artwork in portrait space.
uniform vec4 accent : source_color;
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.42)) * vec2(1.0, 1.71);
	float r = length(p);
	float a = atan(p.y, p.x + 0.0001);
	float light = 0.32 * (1.0 - smoothstep(0.1, 0.88, r));
	float line = abs(r - 0.426);
	float ring = 1.0 - smoothstep(0.002, 0.009, min(line, abs(line - 0.032)));
	float ticks = smoothstep(0.88, 0.99, cos(24.0 * a + TIME * 0.26)) * (1.0 - smoothstep(0.0, 0.026, line));
	float rays = pow(abs(cos(a * 8.0)), 10.0) * smoothstep(0.15, 0.44, r);
	float shadow = length((UV - vec2(0.50, 0.87)) * vec2(1.0, 4.5));
	vec3 c = accent.rgb * (light + 0.38 * ring + 0.6 * ticks + 0.07 * rays);
	c *= smoothstep(0.0, 0.11, min(UV.x, 1.0 - UV.x));
	COLOR = vec4(c, max(0.9 * (1.0 - smoothstep(0.0, 0.42, shadow)), min(1.0, c.b + c.r)));
}
