shader_type canvas_item;

uniform float vignette_intensity : hint_range(0.0, 2.0) = 0.35;
uniform float vignette_smoothness : hint_range(0.05, 1.0) = 0.55;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.035;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float vig = smoothstep(0.28, 0.28 + vignette_smoothness, length(uv)) * vignette_intensity;
	vec2 p = fract(UV * vec2(123.34, 456.21) + vec2(TIME * 13.7, TIME * 7.3));
	p += dot(p, p + 45.32);
	float grain = (fract(p.x * p.y) - 0.5) * grain_amount;
	COLOR = vec4(vec3(max(grain, 0.0)), clamp(vig + abs(grain) * 0.5, 0.0, 0.92));
}
