shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float fade = 1.0;
uniform float shape = 0.0; // blade, ripple, column, seal, flare, impact

float stroke(float d, float width) {
	float aa = max(0.004, fwidth(d));
	return 1.0 - smoothstep(width, width + aa, abs(d));
}

void fragment() {
	float a;
	float core = 0.0;
	vec2 p = 2.0 * UV - 1.0;
	float r = length(p);
	if (shape < 0.5) {
		float tip = max(0.0, sin(UV.x * PI));
		float edge = (UV.y - 0.78) / max(0.01, tip);
		core = stroke(edge, 0.045) * tip;
		a = (1.0 - smoothstep(0.0, 0.72, abs(edge))) * tip + core;
	} else if (shape < 1.5) {
		core = stroke(r - 0.9, 0.015);
		a = smoothstep(0.51, 0.92, r) * (1.0 - smoothstep(0.89, 0.99, r)) + core;
	} else if (shape < 2.5) {
		core = stroke(p.x, 0.055);
		float streak = 0.72 + 0.28 * sin(p.x * 44.0 + TIME * 4.0);
		a = (pow(max(0.0, 1.0 - abs(p.x)), 2.0) * streak + core) * smoothstep(0.0, 0.3, UV.y);
	} else if (shape < 3.5) {
		float angle = atan(p.y, p.x + 0.0001);
		float spoke = mod(angle + PI / 6.0, PI / 3.0) - PI / 6.0;
		vec2 q = r * vec2(cos(spoke), sin(spoke));
		float diamond = abs(q.x - 0.74) + 1.6 * abs(q.y);
		float star = max(abs(q.y), abs(q.x) * 0.866 + abs(q.y) * 0.5);
		core = stroke(r - 0.95, 0.009) + stroke(diamond - 0.18, 0.012);
		a = core + stroke(star - 0.55, 0.009) + stroke(r - 0.84, 0.007)
			+ stroke(r - 0.63, 0.01) + stroke(r - 0.9, 0.036) * step(0.55, sin(angle * 48.0))
			+ 0.22 * (1.0 - smoothstep(0.32, 0.95, r));
	} else if (shape < 4.5) {
		core = 1.0 - smoothstep(0.03, 0.25, r);
		a = pow(max(0.0, 1.0 - r), 2.6) + 0.6 * exp(-abs(p.x * p.y) * 92.0) * (1.0 - smoothstep(0.05, 0.97, r));
	} else {
		// Alternating long and short rays with a hot core and a fine shock front.
		float angle = atan(p.y, p.x + 0.0001);
		float reach = 0.72 + 0.18 * cos(7.0 * angle) + 0.1 * cos(3.0 * angle);
		float ray = abs(sin(7.0 * angle)) * r;
		float taper = 1.0 - smoothstep(0.09, reach, r);
		core = 1.0 - smoothstep(0.06, 0.20, r);
		a = core + taper * (stroke(ray, 0.16 * taper) + 0.32)
			+ stroke(r - 0.46, 0.009) * 0.38;
	}
	ALBEDO = tint.rgb * 2.2 + vec3(core * 0.85);
	ALPHA = clamp(a * fade * tint.a, 0.0, 1.0);
}
