shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
uniform vec4 secondary : source_color = vec4(0.0);
uniform float pulse = 0.12;
uniform bool cursor = false;

void fragment() {
	vec2 e = abs(UV - 0.5) * 2.0;
	float edge = max(e.x, e.y);
	float corner = smoothstep(0.42, 0.56, min(e.x, e.y));
	float rim = smoothstep(cursor ? 0.81 : 0.91, 0.98, edge);
	float beat = 1.0 + pulse * sin(TIME * 3.2);
	float strength = rim * (0.48 + 0.52 * corner);
	vec4 fill = tint;
	if (secondary.a > 0.0) {
		fill = mix(tint, secondary, smoothstep(0.975, 1.025, UV.x + UV.y));
	}
	ALBEDO = fill.rgb * (0.92 + strength * 1.35) * beat;
	ALPHA = min(1.0, fill.a * (cursor ? 0.1 : 0.64) * beat + strength * 0.8);
}
