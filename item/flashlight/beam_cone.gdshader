shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

uniform vec3 beam_color : source_color = vec3(1.0, 0.93, 0.82);
uniform float beam_strength : hint_range(0.0, 2.0) = 1.0;

varying float v_y;

void vertex() {
	v_y = VERTEX.y;
}

void fragment() {
	float t = clamp((2.25 - v_y) / 4.5, 0.0, 1.0);
	float length_fade = smoothstep(0.0, 0.08, t) * pow(1.0 - t, 1.85);
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	float alpha = length_fade * fresnel * 0.13 * beam_strength;
	ALBEDO = beam_color;
	ALPHA = clamp(alpha, 0.0, 0.45);
}
