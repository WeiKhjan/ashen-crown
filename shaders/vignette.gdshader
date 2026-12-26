shader_type canvas_item;
uniform float strength = 0.28;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.36, 1.9, dot(p, p));
	COLOR = vec4(0.016, 0.031, 0.073, strength * edge);
}
