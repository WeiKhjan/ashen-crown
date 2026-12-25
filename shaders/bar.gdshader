shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled;
// A health bar that always faces the camera.
uniform float frac = 1.0;
uniform vec3 tint : source_color = vec3(0.3, 0.6, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 e = abs(UV - 0.5) * 2.0;
	float edge = clamp(step(0.72, e.y) + step(0.965, e.x), 0.0, 1.0);
	vec3 c = UV.x < frac ? tint * (1.15 - 0.35 * UV.y) : vec3(0.1, 0.08, 0.08);
	ALBEDO = mix(c, vec3(0.01), edge);
	ALPHA = 0.95;
}
