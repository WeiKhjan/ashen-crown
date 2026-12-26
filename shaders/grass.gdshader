shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap;
// A travelling breeze bends the blades together, without displacing their roots.
uniform vec3 base : source_color = vec3(0.18, 0.30, 0.16);
uniform vec3 tips : source_color = vec3(0.71, 0.78, 0.34);
varying float tint;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = max(VERTEX.y - root.y, 0.0);
	float gust = sin(dot(root.xz, vec2(0.92, 0.55)) - TIME * 1.85);
	float flutter = sin(root.x * 4.0 + root.z * 3.0 - TIME * 3.2);
	VERTEX.xz += h * h * vec2(0.67, 0.31) * (0.3 + 0.55 * gust + 0.28 * flutter);
	tint = smoothstep(0.0, 0.35, h) * (0.85 + 0.15 * sin(root.x + root.z));
}
void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + NORMAL * 0.23);
	ALBEDO = mix(base, tips, tint);
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
}
