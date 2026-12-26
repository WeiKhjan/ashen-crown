shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

// Diffuse ground shadow for softly lit portraits, including the mobile renderer.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float cover = 1.0 - smoothstep(0.1, 1.0, dot(p, p));
	ALBEDO = vec3(0.015, 0.009, 0.022);
	ALPHA = cover * cover * 0.64;
}
