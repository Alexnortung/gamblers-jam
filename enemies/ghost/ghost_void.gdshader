shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.015, 0.015, 0.02, 1.0);
uniform vec4 rim_color : source_color = vec4(0.06, 0.08, 0.12, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.92;
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	float band = floor(VERTEX.y * 14.0 + TIME * 18.0);
	float j = (hash12(vec2(band, floor(TIME * 24.0))) - 0.5) * 2.0;
	VERTEX.x += j * glitch_amount * 0.09;
	VERTEX.z += (hash12(vec2(band + 7.0, floor(TIME * 20.0))) - 0.5) * glitch_amount * 0.06;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float grain = hash12(floor(UV * vec2(28.0, 48.0)) + floor(TIME * 8.0));
	float mask = smoothstep(dissolve - 0.18, dissolve + 0.12, grain + (1.0 - fresnel) * 0.35);
	ALBEDO = mix(base_color.rgb, rim_color.rgb, fresnel * 0.45);
	ROUGHNESS = roughness_val;
	ALPHA = clamp((1.0 - fresnel * 0.55) * mask, 0.0, 1.0);
}
