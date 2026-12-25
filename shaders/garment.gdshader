shader_type spatial;
render_mode cull_disabled;
// Every garment and piece of armour. Vertex colour is the dye (sRGB); its alpha times ten is
// the stuff: 0 cloth 1 quilt 2 leather 3 mail 4 scale 5 plate 6 gilt 7 ember 8 wool.
// UV is in metres, across and along the limb.
uniform sampler2D weave : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying flat vec4 dye;
varying float high;

void vertex() {
	dye = COLOR;
	high = VERTEX.y;
}

// Overlapping rows of discs: x, y slope and how deep in the gap.
vec3 rows(vec2 p) {
	p.x += step(1.0, mod(p.y, 2.0)) * 0.5;
	vec2 f = fract(p) - 0.5;
	float r = length(f * vec2(1.0, 0.85));
	return vec3(f * smoothstep(0.1, 0.45, r), smoothstep(0.32, 0.52, r));
}

float hash(vec2 p) {
	p = fract(p * vec2(0.3183, 0.3671) + 0.1);
	p *= 19.0;
	return fract(p.x * p.y * (p.x + p.y));
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// The Compatibility renderer shades in sRGB, the others in linear light.
vec3 ink(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(c, vec3(2.2));
}

void fragment() {
	int kind = int(dye.a * 10.0 + 0.5);
	vec3 base = ink(dye.rgb);
	vec3 blot = texture(weave, UV * 2.3).rgb;
	float grime = blot.r * 0.6 + texture(weave, UV * 7.0).g * 0.4;
	vec3 fine = texture(weave, UV * 22.0).rgb;
	vec2 slope = vec2(0.0);
	float shade = 1.0;
	float rough = 0.92;
	float metal = 0.0;
	float spec = 0.3;
	vec3 glow = vec3(0.0);
	float px = max(fwidth(UV.x), fwidth(UV.y));
	if (kind == 0 || kind == 8) {
		slope = (fine.rg - 0.5) * (kind == 8 ? 1.3 : 0.6) + (blot.rg - 0.5) * 0.5;
		shade = 0.78 + 0.44 * grime;
		RIM = 0.3;
		RIM_TINT = 0.7;
	} else if (kind == 1) {
		// Quilting: vertical channels tacked across.
		vec2 q = UV / vec2(0.034, 0.075);
		float near = 1.0 - smoothstep(0.012, 0.03, px);
		float s = sin(q.x * PI);
		slope.x = -cos(q.x * PI) * sign(s) * 0.55 * near;
		float seam = smoothstep(0.35, 0.0, abs(s));
		float tack = smoothstep(0.12, 0.0, abs(fract(q.y) - 0.5));
		slope += (fine.rg - 0.5) * 0.5;
		shade = (0.86 + 0.3 * grime) * (1.0 - 0.45 * seam * near) * (1.0 - 0.2 * tack * near);
	} else if (kind == 2) {
		slope = (fine.rg - 0.5) * 0.7 + (blot.rg - 0.5) * 0.35;
		shade = 0.68 + 0.64 * grime;
		rough = 0.5 + 0.25 * grime;
		spec = 0.45;
	} else if (kind == 3) {
		vec3 r = rows(UV / 0.017);
		float near = 1.0 - smoothstep(0.006, 0.013, px);
		slope = r.xy * 1.6 * near + (blot.rg - 0.5) * 0.5;
		shade = mix(0.62, mix(1.15, 0.2, r.z), near) * (0.8 + 0.4 * grime);
		rough = 0.45;
		metal = 0.75;
		spec = 0.5;
	} else if (kind == 4) {
		vec2 q = UV / vec2(0.045, 0.04);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 f = fract(q);
		float edge = smoothstep(0.0, 0.5, f.y - 0.35 * pow(abs(f.x - 0.5) * 2.0, 2.0));
		slope = vec2((f.x - 0.5) * 0.9, -0.35);
		shade = mix(0.25, 1.1, edge) * (0.8 + 0.4 * grime);
		rough = 0.45;
		metal = 0.6;
	} else if (kind == 5 || kind == 6) {
		// Hammered, scratched steel with soot in the low spots.
		float scratch = texture(weave, vec2(UV.x * 3.0 + UV.y, UV.y * 40.0)).r;
		slope = (blot.rg - 0.5) * 0.28 + (fine.rg - 0.5) * 0.10;
		float soot = smoothstep(0.62, 0.30, grime);
		shade = mix(1.12, 0.55, soot) * (0.92 + 0.16 * scratch);
		rough = mix(0.30, 0.6, soot) + 0.06 * scratch;
		metal = mix(0.88, 0.55, soot);
		spec = 0.5;
	} else if (kind == 7) {
		// Charred armour with embers alive in the cracks.
		vec2 e = UV * 26.0 + (blot.rg - 0.5) * 3.0;
		float crack = smoothstep(0.055, 0.0, abs(noise(e) - 0.5)) * smoothstep(0.45, 0.75, noise(UV * 11.0 + 7.0));
		float breathe = 0.65 + 0.35 * sin(TIME * 1.7 + high * 9.0);
		slope = (blot.rg - 0.5) * 0.9 + (fine.rg - 0.5) * 0.4;
		shade = 0.6 + 0.6 * grime;
		rough = 0.7;
		metal = 0.35;
		glow = vec3(1.0, 0.27, 0.04) * crack * breathe * 2.6;
	}
	// Mud on the hems.
	float mud = smoothstep(0.20, 0.0, high) * (0.35 + 0.5 * grime) * (kind == 7 ? 0.0 : 0.6);
	ALBEDO = mix(base * shade, ink(vec3(0.31, 0.27, 0.225)), mud);
	ROUGHNESS = mix(rough, 0.95, mud);
	METALLIC = metal * (1.0 - mud);
	SPECULAR = spec;
	EMISSION = glow;
	vec3 n = normalize(vec3(slope, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
	if (!FRONT_FACING) {
		ALBEDO *= 0.45;
	}
}
