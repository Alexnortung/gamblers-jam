shader_type canvas_item;

uniform float vignette_intensity : hint_range(0.0, 2.0) = 0.35;
uniform float vignette_smoothness : hint_range(0.05, 1.0) = 0.55;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.035;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv);
	float vig = smoothstep(0.28, 0.28 + vignette_smoothness, dist) * vignette_intensity;
	float noise = fract(sin(dot(UV * 1000.0 + vec2(TIME * 37.0, TIME * 19.0), vec2(12.9898, 78.233))) * 43758.5453);
	float grain = (noise - 0.5) * grain_amount;
	COLOR = vec4(vec3(max(grain, 0.0)), clamp(vig + abs(grain) * 0.5, 0.0, 0.92));
}
