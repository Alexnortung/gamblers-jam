shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec3 beam_color : source_color = vec3(1.0, 0.93, 0.82);
uniform float beam_strength : hint_range(0.0, 2.0) = 1.0;

varying float v_y;

void vertex() {
	v_y = VERTEX.y;
}

void fragment() {
	float t = clamp((1.8 - v_y) / 3.6, 0.0, 1.0);
	float inv = 1.0 - t;
	float length_fade = smoothstep(0.0, 0.1, t) * inv * inv;
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = ndv * ndv;
	float alpha = length_fade * fresnel * 0.14 * beam_strength;
	ALBEDO = beam_color;
	ALPHA = clamp(alpha, 0.0, 0.4);
}
