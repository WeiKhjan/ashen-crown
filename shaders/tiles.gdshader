shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Highlighted tiles: a soft fill with a brighter rim, gently pulsing.
uniform vec4 tint : source_color = vec4(0.25, 0.55, 1.0, 0.45);
uniform float pulse = 0.12;

void fragment() {
	vec2 e = abs(UV - 0.5) * 2.0;
	float rim = smoothstep(0.84, 0.97, max(e.x, e.y));
	float beat = 1.0 + pulse * sin(TIME * 3.2);
	ALBEDO = tint.rgb * (1.0 + rim * 0.9) * beat;
	ALPHA = clamp(tint.a * (0.42 + 1.1 * rim) * beat, 0.0, 1.0);
}
