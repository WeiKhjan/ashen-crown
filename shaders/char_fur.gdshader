shader_type spatial;
render_mode cull_back;
// Shell layers of fur and hair. COLOR.rgb is the dye, COLOR.a the layer (0 hide .. 1 tips);
// UV.xy and UV2.x are the resting position (UV2.x + 10 marks hair, whose strands run down),
// UV2.y how thick the coat is here.
varying vec3 rest;
varying float thick;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	rest = vec3(UV, UV2.x);
	thick = UV2.y;
}

// The Compatibility renderer shades in sRGB, the others in linear light.
vec3 ink(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void fragment() {
	bool hair = rest.z > 5.0;
	vec3 p = rest;
	if (hair) {
		p.z -= 10.0;
	}
	float layer = COLOR.a;
	float strand = hair ? noise(p * vec3(420.0, 60.0, 420.0)) : noise(p * vec3(170.0, 95.0, 170.0));
	float clump = hair ? noise(p * vec3(130.0, 22.0, 130.0)) : noise(p * vec3(48.0, 26.0, 48.0));
	float tall = (0.35 + 0.65 * strand) * (0.45 + 0.75 * clump) * thick * 1.15;
	if (layer > tall || thick < 0.03 + 0.25 * strand * (1.0 - thick)) {
		discard;
	}
	vec3 dye = ink(COLOR.rgb);
	float lit = mix(hair ? 0.5 : 0.28, 1.15, layer) * (0.7 + 0.5 * clump);
	dye = mix(dye, vec3(dot(dye, vec3(0.3, 0.6, 0.1))), 0.2) * 0.8;
	ALBEDO = dye * lit;
	ROUGHNESS = hair ? 0.6 : 0.95;
	SPECULAR = hair ? 0.4 : 0.15;
	RIM = 0.3;
	RIM_TINT = 0.8;
}
