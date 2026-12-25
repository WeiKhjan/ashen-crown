shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Additive light for blade trails, rings and beams. UV.x runs along, UV.y across.
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float fade = 1.0;
uniform float shape = 0.0; // 0 streak, 1 ring, 2 beam

void fragment() {
	float a = 1.0;
	if (shape < 0.5) {
		a = smoothstep(0.0, 0.25, UV.x) * (1.0 - UV.x) * (1.0 - abs(UV.y - 0.5) * 2.0);
	} else if (shape < 1.5) {
		float r = length(UV - 0.5) * 2.0;
		a = smoothstep(0.62, 0.9, r) * (1.0 - smoothstep(0.9, 1.0, r));
	} else {
		a = pow(1.0 - abs(UV.x - 0.5) * 2.0, 2.0) * smoothstep(0.0, 0.2, UV.y);
	}
	ALBEDO = tint.rgb * 2.0;
	ALPHA = clamp(a * fade * tint.a, 0.0, 1.0);
}
