
shader_type canvas_item;

// Screen capture
uniform sampler2D screen_texture :
    hint_screen_texture, repeat_disable, filter_linear;

// Your dirt overlay texture (must have alpha)
uniform sampler2D dirt_texture :
    source_color, repeat_disable, filter_linear;

// Controls
uniform float dirt_strength : hint_range(0.0, 1.0) = 0.28;
uniform float darken_strength : hint_range(0.0, 1.0) = 0.35;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float grain_strength : hint_range(0.0, 0.1) = 0.015;

uniform vec2 dirt_scale = vec2(1.0, 1.0);
uniform vec2 dirt_offset = vec2(0.0, 0.0);

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7)))
        * 43758.5453);
}

void fragment() {
    vec2 uv = SCREEN_UV;

    // Original screen
    vec3 scene = textureLod(
        screen_texture, uv, 0.0
    ).rgb;

    // Dirt texture
    vec2 dirt_uv = uv * dirt_scale + dirt_offset;

    vec4 dirt = texture(dirt_texture, dirt_uv);

    float dirt_mask = dirt.a * dirt_strength;

    // Darken dirty areas
    vec3 dirty_scene = scene * mix(
        vec3(1.0),
        dirt.rgb,
        darken_strength
    );

    scene = mix(scene, dirty_scene, dirt_mask);

    // Subtle lens vignette
    vec2 centered = uv - vec2(0.5);
    float vignette = smoothstep(
        0.25, 0.85, length(centered)
    );

    scene *= 1.0 - vignette * vignette_strength;

    // Fine film grain
    float grain = hash(
        floor(uv * vec2(1200.0, 800.0))
    ) - 0.5;

    scene += grain * grain_strength;

    COLOR = vec4(scene, 1.0);
}
