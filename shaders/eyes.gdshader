shader_type spatial;
render_mode diffuse_lambert_wrap;
// Keep the painted pupil and catchlight legible even under a helmet brim.
uniform sampler2D eye_map : source_color, filter_linear_mipmap;
void fragment() {
	vec3 paint = texture(eye_map, UV).rgb;
	float glint = smoothstep(0.68, 0.94, paint.b);
	ALBEDO = paint;
	EMISSION = paint * (OUTPUT_IS_SRGB ? 0.14 : 0.33) + vec3(glint * 0.65);
	ROUGHNESS = 0.36;
	SPECULAR = 0.26;
}
