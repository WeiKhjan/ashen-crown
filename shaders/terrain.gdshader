shader_type spatial;
// The battlefield's ground: the tile colours are in the vertices; noise breaks them up,
// and a faint grid marks the tiles inside the map (vertex alpha 1).
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float grid = 0.42;
uniform float tile = 2.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float n = texture(detail, wpos.xz * 0.045).r;
	float n2 = texture(detail, wpos.xz * 0.37).r;
	float n3 = texture(detail, wpos.xz * 1.9).r;
	base *= 0.62 + 0.42 * n + 0.26 * n2 + 0.2 * n3;
	vec2 g = abs(fract(wpos.xz / tile) - 0.5);
	float line = smoothstep(0.468, 0.495, max(g.x, g.y));
	base = mix(base, base * 0.45, line * grid * COLOR.a);
	ALBEDO = base;
	ROUGHNESS = 0.96;
	NORMAL_MAP = texture(detail_n, wpos.xz * 0.45).rgb;
	NORMAL_MAP_DEPTH = 0.8;
}
